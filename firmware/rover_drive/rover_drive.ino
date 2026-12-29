#include <AFMotor.h>
#include <Servo.h>
#include "drive_logic.h"

// H repeats every 150 ms. Allow for jitter, then silence the horn on link loss.
const int HORN_PIN = 52;
const uint32_t HORN_MS = 225;
bool hornOn = false;
uint32_t lastHonk = 0;

void setHorn(bool on) {
  if (on) lastHonk = millis();
  hornOn = on;
  digitalWrite(HORN_PIN, on ? HIGH : LOW);
}

Servo cameraPan;
const int PAN_PIN = 22;
void setPan(int offset) {
  if (!cameraPan.attached()) cameraPan.attach(PAN_PIN, 1000, 2000);
  cameraPan.writeMicroseconds(1500 - offset * 5);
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
  pinMode(HORN_PIN, OUTPUT);
  digitalWrite(HORN_PIN, LOW);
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
