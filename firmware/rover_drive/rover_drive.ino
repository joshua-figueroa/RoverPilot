#include <AFMotor.h>
#include <Servo.h>
#include "drive_logic.h"

// H repeats every 150 ms. Allow for jitter, then silence the horn on link loss.
const int HORN_PIN = 53;  // + of the 2-pin active buzzer
const int HORN_IDLE = LOW;  // use HIGH if the buzzer sounds when it should be quiet
const uint32_t HORN_MS = 225;
bool hornOn = false;
uint32_t lastHonk = 0;

void setHorn(bool on) {
  if (on) lastHonk = millis();
  hornOn = on;
  digitalWrite(HORN_PIN, on ? !HORN_IDLE : HORN_IDLE);
}

// Drives a small LED through a resistor, or a transistor for anything brighter.
const int HEADLIGHT_PIN = 52;

// Shield versions differ on whether Servo 1 is pin 9 or 10, so drive both.
// Leave the shield's other servo header empty.
const int PAN_PINS[] = {9, 10};
Servo cameraPan[2];
void setPan(int offset) {
  for (int i = 0; i < 2; i++) {
    if (!cameraPan[i].attached()) cameraPan[i].attach(PAN_PINS[i], 1000, 2000);
    cameraPan[i].writeMicroseconds(1500 - offset * 5);
  }
}

struct Wheel {
  AF_DCMotor motor;
  bool left;
  bool inverted;
};

// The camera faces away from the Mega's USB port. Sides are camera-relative.
Wheel wheels[] = {
    {AF_DCMotor(1, MOTOR34_1KHZ), true, true},   // M1: rear left
    {AF_DCMotor(2, MOTOR34_1KHZ), false, true},  // M2: rear right
    {AF_DCMotor(3, MOTOR34_1KHZ), false, true},  // M3: front right
    {AF_DCMotor(4, MOTOR34_1KHZ), true, true},   // M4: front left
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
    if (r == LINE_OK) {
      guard.command(c, millis());
      if (c.stop) setHorn(false);
    } else if (r == LINE_HORN) setHorn(true);
    else if (r == LINE_PAN) setPan(parser.panOffset);
    else if (r == LINE_LIGHT) digitalWrite(HEADLIGHT_PIN, parser.lightOn ? HIGH : LOW);
    else if (r == LINE_BAD) Serial.println(F("ERR"));
  }
}

void reportState() {
  if (guard.state() == reported) return;
  reported = guard.state();
  Serial.println(reported == READY ? F("READY") : F("LOCKED"));
}

void setup() {
  applyMotors();
  digitalWrite(HORN_PIN, HORN_IDLE);
  pinMode(HORN_PIN, OUTPUT);
  pinMode(HEADLIGHT_PIN, OUTPUT);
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
  if (hornOn && now - lastHonk >= HORN_MS) setHorn(false);
  if (now - lastTick >= TICK_MS) {
    lastTick = now;
    Sides target = mix(guard.throttle(), guard.steer());
    level.left = rampLevel(level.left, target.left);
    level.right = rampLevel(level.right, target.right);
    applyMotors();
  }
  reportState();
}
