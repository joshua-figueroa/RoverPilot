// Drive rules with no Arduino dependencies, so they can be tested on a computer.
#pragma once
#include <stdint.h>

const uint32_t TIMEOUT_MS = 300;  // stop when no valid command arrives for this long
const int DEADBAND = 5;           // ignore levels below this, in percent
const int MIN_PWM = 90;           // lowest PWM expected to turn a wheel; tune on the floor
const int MAX_PWM = 255;          // speed cap, out of 255; use 200 if the motor supply is above 5 V
const int RAMP_STEP = 4;          // percent per 10 ms tick, ~250 ms to full speed

struct Command {
  bool stop;
  int throttle;  // -100 (reverse) to 100 (forward)
  int steer;     // -100 (left) to 100 (right)
};

enum LineResult { LINE_NONE, LINE_OK, LINE_BAD };

// Reads "D <throttle> <steer>" and "S" lines. Anything malformed is rejected whole.
class LineParser {
 public:
  LineParser() : len_(0), overflow_(false) {}

  LineResult push(char c, Command &out) {
    if (c == '\r') return LINE_NONE;
    if (c != '\n') {
      if (len_ < sizeof(buf_) - 1) buf_[len_++] = c;
      else overflow_ = true;
      return LINE_NONE;
    }
    bool overflow = overflow_;
    bool empty = len_ == 0;
    buf_[len_] = '\0';
    len_ = 0;
    overflow_ = false;
    if (overflow) return LINE_BAD;
    if (empty) return LINE_NONE;
    return parse(out) ? LINE_OK : LINE_BAD;
  }

 private:
  static bool number(const char *&p, int &value) {
    bool negative = *p == '-';
    if (negative) p++;
    int v = 0;
    uint8_t digits = 0;
    while (*p >= '0' && *p <= '9') {
      if (++digits > 3) return false;
      v = v * 10 + (*p++ - '0');
    }
    if (digits == 0 || v > 100) return false;
    value = negative ? -v : v;
    return true;
  }

  bool parse(Command &out) const {
    if (buf_[0] == 'S' && buf_[1] == '\0') {
      out.stop = true;
      out.throttle = out.steer = 0;
      return true;
    }
    if (buf_[0] != 'D' || buf_[1] != ' ') return false;
    const char *p = buf_ + 2;
    int throttle, steer;
    if (!number(p, throttle) || *p++ != ' ' || !number(p, steer) || *p != '\0') return false;
    out.stop = false;
    out.throttle = throttle;
    out.steer = steer;
    return true;
  }

  char buf_[16];
  uint8_t len_;
  bool overflow_;
};

enum DriveState { LOCKED, READY };

// Starts LOCKED and returns there on a stop or timeout. Only a neutral command
// (D 0 0) unlocks it, so a held stick can't move the car after a reconnect.
class DriveGuard {
 public:
  DriveGuard() : state_(LOCKED), throttle_(0), steer_(0), last_(0) {}

  void command(const Command &c, uint32_t now) {
    if (c.stop) {
      lock();
      return;
    }
    if (state_ == LOCKED && (c.throttle != 0 || c.steer != 0)) return;
    state_ = READY;
    throttle_ = c.throttle;
    steer_ = c.steer;
    last_ = now;
  }

  void tick(uint32_t now) {
    if (state_ == READY && (uint32_t)(now - last_) >= TIMEOUT_MS) lock();
  }

  DriveState state() const { return state_; }
  int throttle() const { return throttle_; }
  int steer() const { return steer_; }

 private:
  void lock() {
    state_ = LOCKED;
    throttle_ = steer_ = 0;
  }

  DriveState state_;
  int throttle_, steer_;
  uint32_t last_;
};

struct Sides {
  int left, right;
};

inline int magnitude(int v) { return v < 0 ? -v : v; }

inline Sides mix(int throttle, int steer) {
  Sides s = {throttle + steer, throttle - steer};
  int peak = magnitude(s.left) > magnitude(s.right) ? magnitude(s.left) : magnitude(s.right);
  if (peak > 100) {
    s.left = s.left * 100 / peak;
    s.right = s.right * 100 / peak;
  }
  return s;
}

// Speeds up gradually, slows down at once, and passes through zero to reverse.
inline int rampLevel(int current, int target) {
  if ((current > 0 && target < 0) || (current < 0 && target > 0)) return 0;
  if (magnitude(target) <= magnitude(current)) return target;
  int next = magnitude(current) + RAMP_STEP;
  if (next > magnitude(target)) next = magnitude(target);
  return target < 0 ? -next : next;
}

inline uint8_t levelToPwm(int level) {
  int m = magnitude(level);
  if (m < DEADBAND) return 0;
  return MIN_PWM + (long)(MAX_PWM - MIN_PWM) * m / 100;
}
