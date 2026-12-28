// Resurgence rover: Arduino Mega + V1 (L293D / AFMotor) motor shield.
//
// Takes text commands, one per line, at 115200 baud from either
//   USB (Serial) for bench tests, or Serial1 (RX1 = pin 19, TX1 = pin 18) for the ESP32:
//     D <throttle> <steer>   each -100..100; forward and right are positive
//     S                      stop
// Repeat commands at least every 300 ms or the motors stop. After power-up, a
// stop or a timeout, send "D 0 0" once before the car will move again.
#include <AFMotor.h>
#include "drive_logic.h"

struct Wheel {
  AF_DCMotor motor;
  bool left;
  bool inverted;  // true: the motor's BACKWARD drives the car forward
};

// Front is the end the Mega's USB port faces. Check this on the bench whenever
// the board or motor wires move.
Wheel wheels[] = {
    {AF_DCMotor(1, MOTOR34_1KHZ), false, false},  // M1: front right
    {AF_DCMotor(2, MOTOR34_1KHZ), true, false},   // M2: front left
    {AF_DCMotor(3, MOTOR34_1KHZ), true, false},   // M3: rear left
    {AF_DCMotor(4, MOTOR34_1KHZ), false, false},  // M4: rear right
};

const uint32_t TICK_MS = 10;
LineParser usbParser, linkParser;
DriveGuard guard;
Sides level = {0, 0};
DriveState reported = LOCKED;
uint32_t lastTick = 0;

void applyMotors() {
  for (Wheel &w : wheels) {
    int l = w.left ? level.left : level.right;
    uint8_t pwm = levelToPwm(l);
    w.motor.setSpeed(pwm);
    if (pwm == 0) w.motor.run(RELEASE);
    else w.motor.run((l > 0) != w.inverted ? FORWARD : BACKWARD);
  }
}

void readCommands(Stream &port, LineParser &parser) {
  Command c;
  while (port.available()) {
    LineResult r = parser.push(port.read(), c);
    if (r == LINE_OK) guard.command(c, millis());
    else if (r == LINE_BAD) port.println(F("ERR"));
  }
}

void reportState() {
  if (guard.state() == reported) return;
  reported = guard.state();
  const __FlashStringHelper *text = reported == READY ? F("READY") : F("LOCKED");
  Serial.println(text);
  Serial1.println(text);
}

void setup() {
  applyMotors();
  Serial.begin(115200);
  Serial1.begin(115200);
  pinMode(19, INPUT_PULLUP);  // keeps RX1 quiet while no ESP32 is connected
  Serial.println(F("rover_drive LOCKED"));
}

void loop() {
  readCommands(Serial, usbParser);
  readCommands(Serial1, linkParser);

  uint32_t now = millis();
  guard.tick(now);
  if (now - lastTick >= TICK_MS) {
    lastTick = now;
    Sides target = mix(guard.throttle(), guard.steer());
    level.left = rampLevel(level.left, target.left);
    level.right = rampLevel(level.right, target.right);
    applyMotors();
  }
  reportState();
}
