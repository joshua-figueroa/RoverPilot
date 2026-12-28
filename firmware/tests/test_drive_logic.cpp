// Host tests: c++ -std=c++11 -Wall -Wextra -o /tmp/t firmware/tests/test_drive_logic.cpp && /tmp/t
#include <cstdio>
#include "../rover_drive/drive_logic.h"

static int failures = 0;
#define CHECK(c) do { if (!(c)) { failures++; printf("FAIL line %d: %s\n", __LINE__, #c); } } while (0)

static LineResult feed(LineParser &p, const char *s, Command &out) {
  LineResult last = LINE_NONE;
  for (; *s; s++) {
    LineResult r = p.push(*s, out);
    if (r != LINE_NONE) last = r;
  }
  return last;
}

static Command cmd(int t, int s) { Command c; c.stop = false; c.throttle = t; c.steer = s; return c; }
static Command stopCmd() { Command c; c.stop = true; c.throttle = 0; c.steer = 0; return c; }

static void parser() {
  LineParser p; Command c;
  CHECK(feed(p, "D 50 -20\n", c) == LINE_OK && !c.stop && c.throttle == 50 && c.steer == -20);
  CHECK(feed(p, "D -100 100\r\n", c) == LINE_OK && c.throttle == -100 && c.steer == 100);
  CHECK(feed(p, "S\n", c) == LINE_OK && c.stop);
  const char *bad[] = {"D 101 0\n", "D 0 -101\n", "D 50\n", "D 50 \n", "D  5 5\n", "D 5 5 5\n", "D 5x 5\n",
                       "D - 5\n", "D 9999 0\n", "S1\n", "d 5 5\n", "X\n", "D 50 20 junk that is far too long\n"};
  for (const char *b : bad) CHECK(feed(p, b, c) == LINE_BAD);
  CHECK(feed(p, "\r\n", c) == LINE_NONE);
  CHECK(feed(p, "junk junk junk junk junk D 50 0\n", c) == LINE_BAD);
  CHECK(feed(p, "D 1 2\n", c) == LINE_OK && c.throttle == 1 && c.steer == 2);  // recovers
}

static void mixing() {
  Sides s = mix(100, 0);   CHECK(s.left == 100 && s.right == 100);
  s = mix(-60, 0);         CHECK(s.left == -60 && s.right == -60);
  s = mix(0, 50);          CHECK(s.left == 50 && s.right == -50);   // turn right in place
  s = mix(50, -25);        CHECK(s.left == 25 && s.right == 75);    // forward, bearing left
  s = mix(100, 100);       CHECK(s.left == 100 && s.right == 0);    // scaled, never above 100
  s = mix(0, 0);           CHECK(s.left == 0 && s.right == 0);
}

static void levels() {
  CHECK(levelToPwm(0) == 0 && levelToPwm(4) == 0 && levelToPwm(-4) == 0);
  CHECK(levelToPwm(5) >= MIN_PWM && levelToPwm(100) == MAX_PWM && levelToPwm(-100) == MAX_PWM);
  CHECK(rampLevel(0, 100) == RAMP_STEP);
  CHECK(rampLevel(98, 100) == 100);
  CHECK(rampLevel(100, 0) == 0);        // slowing down is immediate
  CHECK(rampLevel(100, 30) == 30);
  CHECK(rampLevel(100, -100) == 0);     // reversing passes through zero
  CHECK(rampLevel(0, -100) == -RAMP_STEP);
}

static void safety() {
  DriveGuard g;
  CHECK(g.state() == LOCKED);
  g.command(cmd(80, 0), 0);    CHECK(g.state() == LOCKED && g.throttle() == 0);  // boots locked
  g.command(cmd(0, 0), 10);    CHECK(g.state() == READY);
  g.command(cmd(80, 10), 20);  CHECK(g.state() == READY && g.throttle() == 80 && g.steer() == 10);
  g.tick(20 + TIMEOUT_MS - 1); CHECK(g.throttle() == 80);
  g.tick(20 + TIMEOUT_MS);     CHECK(g.state() == LOCKED && g.throttle() == 0 && g.steer() == 0);
  g.command(cmd(80, 0), 900);  CHECK(g.throttle() == 0);   // link back, stick still held: stay stopped
  g.command(cmd(0, 0), 910);
  g.command(cmd(40, 0), 920);  CHECK(g.throttle() == 40);  // released, then fresh input
  g.command(stopCmd(), 930);   CHECK(g.state() == LOCKED && g.throttle() == 0);
  g.command(cmd(40, 0), 940);  CHECK(g.throttle() == 0);

  DriveGuard w;  // millis() rollover
  w.command(cmd(0, 0), 0xFFFFFFF0ul);
  w.command(cmd(50, 0), 0xFFFFFFF0ul);
  w.tick(0x00000005ul);        CHECK(w.throttle() == 50);
  w.tick((uint32_t)(0xFFFFFFF0ul + TIMEOUT_MS)); CHECK(w.throttle() == 0);
}

int main() {
  parser(); mixing(); levels(); safety();
  printf(failures ? "%d FAILED\n" : "all passed\n", failures);
  return failures != 0;
}
