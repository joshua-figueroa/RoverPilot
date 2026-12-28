# RoverPilot

Drive a four-wheel rover from your phone. The rover creates its own Wi-Fi network and serves a two-joystick page, so there is no app to install and no internet needed.

It is the next version of [Resurgence Rover](https://github.com/joshua-figueroa/resurgence-rover), which used a USB gamepad.

<p align="center">
  <img src="docs/drive-page.png" alt="Drive page with a steering joystick, speed buttons, a STOP button and a drive joystick" width="640">
</p>

## How it works

```mermaid
flowchart LR
  Phone -- Wi-Fi --> ESP32[ESP32-CAM] -- serial --> Mega[Arduino Mega] --> Shield[Motor shield] --> Motors[4 motors]
```

- **ESP32-CAM** serves live video and the drive page and passes joystick commands to the Mega.
- **Arduino Mega** runs the motors and decides when it is safe to move.

## Safety

- The motors stop if no command arrives for 300 ms, such as when Wi-Fi drops.
- After a stop, a lost connection or power-up, the rover waits until both joysticks are released.
- Only one phone can drive at a time.

## Hardware

Arduino Mega 2560, HW-130 motor shield (L293D), AI Thinker ESP32-CAM with OV2640, four DC gear motors, and a USB power bank with two outputs.

| From | To |
|---|---|
| Front right, front left motors | M3, M4 |
| Rear left, rear right motors | M1, M2 |
| Power bank output 1 | Mega USB |
| Power bank output 2 (+, −) | Shield EXT_PWR (M+, GND) |
| ESP32-CAM IO13 | Mega 19 (RX1) |
| ESP32-CAM GND | Mega GND |
| ESP32-CAM 5V | Mega 5V |

The front is the camera end, opposite the Mega's USB port.

> [!WARNING]
> - Keep the shield's **PWR jumper off**.
> - Leave **Mega pin 18** empty. Its 5 V signal can damage the ESP32.
> - Disconnect the camera from the Mega before powering it from the USB adapter.
> - Above 5 V motor power, set `MAX_PWM` to 200 in [`drive_logic.h`](firmware/rover_drive/drive_logic.h) first.

## Get started

Install [Arduino CLI](https://arduino.github.io/arduino-cli/), then the board tools and motor library:

```sh
arduino-cli config add board_manager.additional_urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core update-index
arduino-cli core install arduino:avr esp32:esp32
arduino-cli lib install "Adafruit Motor Shield library"
```

Set your Wi-Fi password in `secrets.h`, which git ignores:

```sh
cp firmware/rover_link/secrets.example.h firmware/rover_link/secrets.h
```

Disconnect motor power before uploading. For the camera upload, use the 38-pin ESP32 dev board as a USB adapter. With USB unplugged and both boards disconnected from the rover, wire the following pins.

| Dev board | ESP32-CAM |
|---|---|
| V5 | 5V |
| GND | GND |
| TXD | U0T |
| RXD | U0R |

Connect EN to GND on the dev board and IO0 to GND on the camera. Leave VCC and 3V3 empty. Plug the dev board into USB. `arduino-cli board list` shows the ports.

```sh
arduino-cli compile --upload -p <mega-port> --fqbn arduino:avr:mega firmware/rover_drive
arduino-cli compile --upload -p <esp32-port> --fqbn esp32:esp32:esp32cam firmware/rover_link
```

After uploading, unplug USB, remove the IO0 jumper and disconnect the adapter. Reconnect the camera to the unpowered Mega using the hardware table above. Lift the wheels before powering on. Join the `RoverPilot` Wi-Fi on your phone and open `http://192.168.4.1`.

## Development

| Path | Purpose |
|---|---|
| [`firmware/rover_drive`](firmware/rover_drive) | Mega code: motors and safety rules |
| [`firmware/rover_link`](firmware/rover_link) | ESP32-CAM code: Wi-Fi, video, drive page and command link |
| [`firmware/tests`](firmware/tests) | Tests for the safety rules |

After editing [`page.html`](firmware/rover_link/page.html), run `firmware/rover_link/build_page.sh` and upload the ESP32 again.

Run the tests on your computer:

```sh
c++ -std=c++11 -o /tmp/drive_test firmware/tests/test_drive_logic.cpp && /tmp/drive_test
```

<details>
<summary>Command format</summary>

One command per line at 115200 baud, from the ESP32 or over USB:

| Command | Meaning |
|---|---|
| `D <throttle> <steer>` | Drive, each from -100 to 100. Forward and right are positive. |
| `S` | Stop |

Send `D 0 0` once to unlock, then repeat commands at least every 300 ms.

</details>

## Roadmap

- [x] Motor control with a safety stop
- [x] Drive from a phone
- [x] Live video from an ESP32-CAM
- [ ] Lighter 7.4 V battery
- [ ] Native iPhone app with game controller support
