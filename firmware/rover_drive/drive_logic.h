#pragma once
#include <stdint.h>

const uint32_t TIMEOUT_MS = 300;
const int DEADBAND = 5;
const int MIN_PWM = 90;
const int MAX_PWM = 200;  // For the 7.4 V battery. Use 255 only with 5 V motor power.
const int RAMP_STEP = 4;          // percent per 10 ms tick, ~250 ms to full speed

struct Command {
  bool stop;
  int throttle;
  int steer;
};

enum LineResult { LINE_NONE, LINE_OK, LINE_PAN, LINE_HORN, LINE_LIGHT, LINE_BAD };

class LineParser {
 public:
  LineParser() : len_(0), overflow_(false) {}

  int panOffset = 0;
  bool lightOn = false;

  LineResult push(char c, Command &out) {
    if (c == '\r') return LINE_NONE;
    if (c != '\n') {
      if (len_ < sizeof(buf_) - 1) buf_[len_++] = c;
      else overflow_ = true;
      return LINE_NONE;
    }
    bool overflow = overflow_;
    uint8_t length = len_;
    buf_[len_] = '\0';
    len_ = 0;
    overflow_ = false;
    if (overflow) return LINE_BAD;
    if (!length) return LINE_NONE;
    if (length == 1 && buf_[0] == 'H') return LINE_HORN;
    if (length == 3 && buf_[0] == 'L' && buf_[1] == ' ' && (buf_[2] == '0' || buf_[2] == '1')) {
      lightOn = buf_[2] == '1';
      return LINE_LIGHT;
    }
    if (buf_[0] == 'P' && buf_[1] == ' ') {
      const char *p = buf_ + 2;
      if (!number(p, panOffset) || p != buf_ + length || panOffset < -60 || panOffset > 60)
        return LINE_BAD;
      return LINE_PAN;
    }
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

// Require neutral after a stop or timeout so reconnecting cannot restart motion.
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

// Steers like a car. The inner side slows down, so steering alone never moves the rover and the outer side
// never goes above the throttle.
inline Sides mix(int throttle, int steer) {
  int inner = throttle * (100 - magnitude(steer)) / 100;
  Sides s = {steer < 0 ? inner : throttle, steer > 0 ? inner : throttle};
  return s;
}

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
