// Untethered floor test for Arduino Mega + V1 (L293D / AFMotor) motor shield.
// Power-up or RESET starts a countdown, drives one short sequence, then stops.
//
// It stays still until the next RESET when:
//   - this is the first boot after an upload
//   - the last run was cut short (RESET pressed to stop it, or the battery
//     sagged and reset the board), so it can't restart itself in a loop
// Over Serial at 115200 baud, 'x' cancels the countdown or stops the run.
#include <AFMotor.h>
#include <EEPROM.h>
#include <util/crc16.h>

const uint8_t DRIVE_SPEED = 200;  // 0-255
const unsigned long COUNTDOWN_MS = 5000;
const unsigned long FORWARD_MS = 1500;
const unsigned long BACKWARD_MS = 1500;
const unsigned long TURN_MS = 800;
const unsigned long PAUSE_MS = 500;
const unsigned long RAMP_STEP_MS = 15;  // ~300 ms ramp, eases the battery load

// MOTOR34_1KHZ is ~1 kHz on every motor timer of the Mega.
AF_DCMotor frontRight(1, MOTOR34_1KHZ);
AF_DCMotor frontLeft(2, MOTOR34_1KHZ);
AF_DCMotor rearLeft(3, MOTOR34_1KHZ);
AF_DCMotor rearRight(4, MOTOR34_1KHZ);

struct State {
  uint16_t build;
  uint8_t running;
};
State state;

uint16_t buildId() {
  uint16_t crc = 0xFFFF;
  for (const char *p = __DATE__ __TIME__; *p; p++) crc = _crc16_update(crc, *p);
  return crc;
}

void setSpeedAll(uint8_t speed) {
  frontRight.setSpeed(speed);
  frontLeft.setSpeed(speed);
  rearLeft.setSpeed(speed);
  rearRight.setSpeed(speed);
}

void stopAll() {
  setSpeedAll(0);
  frontRight.run(RELEASE);
  frontLeft.run(RELEASE);
  rearLeft.run(RELEASE);
  rearRight.run(RELEASE);
}

// Waits for ms; returns false as soon as 'x' is received.
bool waitOrStop(unsigned long ms) {
  unsigned long start = millis();
  while (millis() - start < ms) {
    if (Serial.available() && Serial.read() == 'x') return false;
  }
  return true;
}

// Runs each side FORWARD, BACKWARD or RELEASE for ms, then stops and pauses.
bool drive(const __FlashStringHelper *name, uint8_t left, uint8_t right, unsigned long ms) {
  Serial.println(name);
  unsigned long start = millis();
  setSpeedAll(0);
  frontLeft.run(left);
  rearLeft.run(left);
  frontRight.run(right);
  rearRight.run(right);

  bool ok = true;
  for (int s = 0; ok && s < DRIVE_SPEED; s += 10) {
    setSpeedAll(s);
    ok = waitOrStop(RAMP_STEP_MS);
  }
  if (ok) {
    setSpeedAll(DRIVE_SPEED);
    ok = waitOrStop(ms - (millis() - start));
  }
  stopAll();
  return ok && waitOrStop(PAUSE_MS);
}

// Turns drive one side and let the other coast, like the original firmware.
bool sequence() {
  return drive(F("forward"), FORWARD, FORWARD, FORWARD_MS) &&
         drive(F("backward"), BACKWARD, BACKWARD, BACKWARD_MS) &&
         drive(F("turn left"), RELEASE, FORWARD, TURN_MS) &&
         drive(F("turn right"), FORWARD, RELEASE, TURN_MS);
}

void setup() {
  stopAll();
  Serial.begin(115200);

  EEPROM.get(0, state);
  bool newUpload = state.build != buildId();
  bool interrupted = !newUpload && state.running == 1;
  state.build = buildId();
  state.running = 0;
  EEPROM.put(0, state);

  if (newUpload || interrupted) {
    Serial.println(newUpload ? F("HOLD: new upload. Press RESET to start.")
                             : F("HOLD: last run was cut short. Press RESET to start."));
    return;
  }

  Serial.println(F("COUNTDOWN: 5 s"));
  if (!waitOrStop(COUNTDOWN_MS)) {
    Serial.println(F("CANCELLED"));
    return;
  }

  state.running = 1;
  EEPROM.put(0, state);
  bool ok = sequence();
  stopAll();
  state.running = 0;
  EEPROM.put(0, state);
  Serial.println(ok ? F("DONE") : F("STOPPED"));
}

void loop() {}
