# RoverPilot

A phone-controlled rover. Your phone joins the rover's own Wi-Fi, opens a web page, and drives with two joysticks.

```
Phone ──Wi-Fi──► ESP32 ──one wire──► Arduino Mega ──► motor shield ──► 4 motors
```

## Status

| Part | State |
|---|---|
| Motors, direction and safety stop over USB | Tested with the wheels off the ground |
| Phone to ESP32 to Mega | Tested on an iPhone with both joysticks and STOP |
| Driving from the phone on a 5 V power bank | Works |
| Floor run and Wi-Fi range test | Not recorded yet |
| Camera (ESP32-CAM) | Not started |

## Folders

| Path | What it is |
|---|---|
| `firmware/rover_drive` | Mega: drives the motors and enforces the safety stop |
| `firmware/rover_link` | ESP32: Wi-Fi, drive page, and passing commands to the Mega |
| `firmware/tests` | Tests for the drive rules, run on a computer |

## Parts

- Arduino Mega 2560
- HW-130 motor shield (V1 style, L293D chips)
- ESP32 Development Board
- 4 DC gear motors
- USB power for the Mega and the ESP32
- Motor power. For now, a second 5 V output from the power bank. A single 9 V block is too weak for four motors. The plan is a 7.4 V 2S lithium pack with a protection board, rated for at least 3 A.

## Wiring

The front of the rover is the end the Mega's USB port faces.

| From | To |
|---|---|
| Front right motor | M1 |
| Front left motor | M2 |
| Rear left motor | M3 |
| Rear right motor | M4 |
| Motor power + | EXT_PWR M+ |
| Motor power − | EXT_PWR GND |
| ESP32 GPIO17 (TX2) | Mega pin 19 (RX1) |
| ESP32 GND | Mega GND |
| ESP32 V5 | Mega 5V, only when the ESP32 has no USB power of its own |

- **Keep the shield's PWR jumper off** while the Mega has USB power.
- **Set `MAX_PWM` in `firmware/rover_drive/drive_logic.h` to suit the motor power:** 255 for 5 V, 200 for anything higher.
- On the 38-pin ESP32, the pin next to V5 is CMD, not GND. GND is the sixth pin from the USB end.
- **Leave Mega pin 18 empty.** Its 5 V signal can damage the ESP32.
- If one wheel turns the wrong way, swap that motor's two wires.

## Set up

You need [Arduino CLI](https://arduino.github.io/arduino-cli/) or the Arduino IDE. With the CLI:

```sh
arduino-cli config add board_manager.additional_urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core update-index
arduino-cli core install arduino:avr esp32:esp32
arduino-cli lib install "Adafruit Motor Shield library"
```

Create the Wi-Fi settings, then choose your own password in `secrets.h`. Git ignores that file.

```sh
cp firmware/rover_link/secrets.example.h firmware/rover_link/secrets.h
```

Disconnect the motor power, find each board's port with `arduino-cli board list`, and upload:

```sh
arduino-cli compile --upload -p <mega-port> --fqbn arduino:avr:mega firmware/rover_drive
arduino-cli compile --upload -p <esp32-port> --board-options UploadSpeed=460800 --fqbn esp32:esp32:esp32 firmware/rover_link
```

## Drive

1. Lift the wheels off the ground for the first run after any change.
2. Power the Mega and the ESP32, then connect the motor power.
3. On your phone, join the Wi-Fi network from `secrets.h` (`RoverPilot` by default). Stay connected if it warns about no internet.
4. Open `http://192.168.4.1` in the browser.

The right joystick drives forward and backward. The left joystick steers, and turns the rover on the spot when the right one is centered. The page is always landscape. If your phone's rotation is locked, hold it sideways.

## Safety

- The Mega stops the motors when no command arrives for 300 ms, for example when Wi-Fi drops.
- After power-up, a stop or a lost connection, it stays locked until both joysticks are released.
- Leaving the page or pressing STOP stops the rover.
- Only one phone can drive at a time.

## Commands

The Mega accepts one command per line at 115200 baud, over USB or from the ESP32.

| Command | Meaning |
|---|---|
| `D <throttle> <steer>` | Drive. Each value is -100 to 100; forward and right are positive. |
| `S` | Stop |

Send `D 0 0` once to unlock, then repeat commands at least every 300 ms.

## Test

```sh
c++ -std=c++11 -Wall -Wextra -o /tmp/drive_test firmware/tests/test_drive_logic.cpp && /tmp/drive_test
```
