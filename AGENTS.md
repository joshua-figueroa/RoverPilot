# RoverPilot

A four-wheel rover driven from a phone over the rover's own Wi-Fi, with live video. See [README.md](README.md)
for hardware, wiring, setup and the command format.

## Layout

| Path | What it is |
|---|---|
| `firmware/rover_drive` | Arduino Mega: motors, servo, horn, headlight and the safety rules |
| `firmware/rover_link` | ESP32-CAM: Wi-Fi, video, the web drive page and the command link |
| `firmware/tests` | Tests for the Mega's safety rules, run on a computer |
| `ios` | Native SwiftUI app (`RoverPilot.xcodeproj`, scheme `RoverPilot`) |
| `docs/superpowers` | Agent design notes. Ignored by git, never commit them |

## Commits

- One line: `prefix: summary`, for example `feat: add controller support`. No body.
- Prefixes in use: `feat`, `fix`, `docs`, `refactor`, `chore`.
- Write the summary in plain words, lower case after the prefix, no full stop. One commit can list several
  changes joined with commas and "and".
- No AI signature, no `Co-Authored-By` line.
- Commit straight to `main`. Commit or push only when asked.

## Build and check

```sh
# iOS app (new files under ios/RoverPilot are picked up by themselves)
xcodebuild -project ios/RoverPilot.xcodeproj -scheme RoverPilot \
  -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO

# Mega safety rules
c++ -std=c++11 -o /tmp/drive_test firmware/tests/test_drive_logic.cpp && /tmp/drive_test

# Firmware
arduino-cli compile --fqbn arduino:avr:mega firmware/rover_drive
arduino-cli compile --fqbn esp32:esp32:esp32cam firmware/rover_link
```

After editing `page.html` or `rover_model.js` in `firmware/rover_link`, run `firmware/rover_link/build_page.sh`.

The web page copies the look of the iOS app: same colours, lettering, signs, controls and 3D rover. When one changes,
change the other.

## Safety rules, never weaken them

- The rover stops when commands stop arriving, the link is weak, video is lost while driving, the app is
  paused or a controller disconnects.
- After any stop it waits until both joysticks or sticks are released.
- The command timeout lives on the Mega. The app and page add their own stops on top, never instead.
- Keep `MAX_PWM` at 200 in `firmware/rover_drive/drive_logic.h` for the 7.4 V battery.
- A change to driving behaviour is not done until it is tried on the real rover. Say so when it was not.

## iOS app

- iOS 26.0 minimum, landscape only, Swift with main-actor isolation by default.
- No unit or UI test targets.
- Never close or quit Xcode. Edit files in place.
- Folders: `App`, `Design`, `Features/<Screen>`, `Services`.
- The touch controls and the game controller both set the same values on `DriveController`
  (`steer`, `throttle`, `pan`, horn, light). Add new inputs the same way so every safety rule applies.
- Look: DIN road-sign lettering (`Font.sign`), the yellow sign popup, chunky `GameButtonStyle` buttons and
  the `ink`, `paper`, `night`, `horn` colours from `Design/Theme.swift`. No system alerts, no plain
  system-font pills, no stretched extra-bold system font.
- Leave clear space beside the Dynamic Island.
- The drive screen is left with the exit icon (a door with an arrow) at the upper right, which asks first. No
  close (X) button.

## Firmware

- Disconnect motor power before a USB upload, and lift the wheels before powering on.
- Send ESP32-CAM updates over Wi-Fi (see README). The USB adapter is the fallback.
- Secrets live in `firmware/rover_link/secrets.h`, which git ignores. Never commit it.

## Writing

- Comments and docs use short, plain sentences and say why, not what.
- Keep README.md up to date when wiring, controls or setup change.
