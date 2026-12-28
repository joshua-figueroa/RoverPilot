// Bench test for Arduino Mega + V1 (L293D / AFMotor) motor shield.
// Nothing spins until a command arrives over Serial at 115200 baud:
//   1-4  run that motor FORWARD for 1 s, then BACKWARD for 1 s
//   x    stop: release all motors, also mid-test
#include <AFMotor.h>

const uint8_t TEST_SPEED = 180;  // 0-255
const unsigned long RUN_MS = 1000;
const unsigned long PAUSE_MS = 500;

// MOTOR34_1KHZ on all four: on the Mega it is the /64 prescaler (~1 kHz) for
// every motor timer, while MOTOR12_1KHZ would give ~244 Hz.
AF_DCMotor m1(1, MOTOR34_1KHZ);
AF_DCMotor m2(2, MOTOR34_1KHZ);
AF_DCMotor m3(3, MOTOR34_1KHZ);
AF_DCMotor m4(4, MOTOR34_1KHZ);
AF_DCMotor *motors[] = {&m1, &m2, &m3, &m4};

// Labels from the original Resurgence firmware; confirm them on the bench.
const char *labels[] = {"upper right", "upper left", "lower left", "lower right"};

void releaseAll() {
  for (uint8_t i = 0; i < 4; i++) motors[i]->run(RELEASE);
}

// Waits for ms; returns false as soon as 'x' is received.
bool waitOrStop(unsigned long ms) {
  unsigned long start = millis();
  while (millis() - start < ms) {
    if (Serial.available() && Serial.read() == 'x') return false;
  }
  return true;
}

void testMotor(uint8_t i) {
  Serial.print(F("M"));
  Serial.print(i + 1);
  Serial.print(F(" (was "));
  Serial.print(labels[i]);
  Serial.println(F("): FORWARD"));

  motors[i]->setSpeed(TEST_SPEED);
  motors[i]->run(FORWARD);
  bool ok = waitOrStop(RUN_MS);
  motors[i]->run(RELEASE);

  if (ok) ok = waitOrStop(PAUSE_MS);
  if (ok) {
    Serial.println(F("  BACKWARD"));
    motors[i]->run(BACKWARD);
    ok = waitOrStop(RUN_MS);
  }

  releaseAll();
  Serial.println(ok ? F("  done") : F("  STOPPED"));
}

void setup() {
  releaseAll();
  Serial.begin(115200);
  Serial.println(F("motor_bench ready. Send 1-4 to test a motor, x to stop."));
}

void loop() {
  if (!Serial.available()) return;
  char c = Serial.read();
  if (c >= '1' && c <= '4') {
    testMotor(c - '1');
  } else if (c == 'x') {
    releaseAll();
    Serial.println(F("STOPPED"));
  }
}
