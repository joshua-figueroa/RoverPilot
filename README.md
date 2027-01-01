# RoverPilot

Drive a four-wheel rover from your phone, with live video. The rover creates its own Wi-Fi network and serves its own control page, so there is no app to install and no internet needed.

The left joystick steers and the right one drives forward and back. Steering works like a car: it does nothing on its own and curves the rover while it drives. A slider between them turns the camera. The page also has a horn and a headlight switch.

The gauge at the upper left sets the speed. Each tap moves on to the next one: slow (yellow), mid (orange), fast (red). The door icon at the upper right asks first, then disconnects and frees the rover for another phone. The button below it leaves full screen, which also stops the rover.

The page looks like the iPhone app. Its start screen turns yellow and the rover wakes up once the real one answers, and you can turn the rover with a finger. It runs in full screen. Safari on iPhone only allows that for Home Screen apps, so open the Share menu, tap **Add to Home Screen** and start RoverPilot from its icon.

It is the next version of [Resurgence Rover](https://github.com/joshua-figueroa/resurgence-rover), which used a USB gamepad.

<p align="center">
  <img src="docs/start-page.png" alt="Yellow start screen with the RoverPilot name, the words Rover connected, a Start driving button and a 3D rover with a capybara driver on a turntable" width="640">
  <br>
  <img src="docs/drive-page.png" alt="Drive page with a speed gauge, connection status, and disconnect and exit full screen buttons along the top, and a steering joystick, horn and headlight buttons, camera slider and drive joystick along the bottom, over a photo of a puppy and a golden-haired dog facing each other" width="640">
  <br>
  <sub>The start screen and the drive page, with a photo standing in for the live video.</sub>
</p>

## How it works

```mermaid
flowchart LR
  Phone -- Wi-Fi --> ESP32[ESP32-CAM] -- serial --> Mega[Arduino Mega] --> Shield[Motor shield] --> Motors[4 motors]
```

- **ESP32-CAM** serves live video and the drive page and passes drive, camera pan, horn and headlight commands to the Mega.
- **Arduino Mega** runs the motors, camera servo, horn and headlight, and decides when it is safe to move.

## Game controller

The iPhone app in [`ios`](ios) also works with a game controller.

| Control | Does |
|---|---|
| Left stick | Turn |
| R2 / RT | Forward, faster the harder it is pressed |
| L2 / LT | Reverse, faster the harder it is pressed |
| Right stick | Turn the camera. It returns to centre on release |
| Cross / A | Horn |
| Circle / B | Light on or off |
| Square / X | Next speed: slow, mid, fast |
| Triangle / Y | Save a photo from the camera to the phone |
| Options / Menu | Stop and ask to disconnect. Then Cross / A disconnects and Circle / B keeps driving |

The controller buzzes once when the link gets weak and twice when the rover stops itself, if it can vibrate.

## Safety

- The motors stop if no command arrives for 300 ms, such as when Wi-Fi drops.
- The page stops the rover if live video is lost while you are driving.
- After a stop, a lost connection or power-up, the rover waits until steering and driving are both released.
- Only one phone can drive at a time.

## Hardware

Arduino Mega 2560, HW-130 motor shield (L293D), AI Thinker ESP32-CAM with OV2640, four DC gear motors, a camera pan servo, a horn, and a USB power bank with two outputs.

| From | To |
|---|---|
| Front right, front left motors | M3, M4 |
| Rear left, rear right motors | M1, M2 |
| Power bank output 1 | Mega USB |
| Power bank output 2 (+, −) | Shield EXT_PWR (M+, GND) |
| Camera pan servo | Shield Servo 1 (leave Servo 2 empty) |
| Buzzer +, − | Mega 53, GND |
| Headlight signal (not fitted yet) | Mega 52 |
| ESP32-CAM IO13 | Mega 19 (RX1) |
| ESP32-CAM GND | Mega GND |
| ESP32-CAM 5V | Mega 5V |

The front is the camera end, opposite the Mega's USB port.

> [!WARNING]
> - Keep the shield's **PWR jumper off**.
> - Leave **Mega pin 18** empty. Its 5 V signal can damage the ESP32.
> - Disconnect the camera from the Mega before powering it from the USB adapter.
> - Keep `MAX_PWM` at 200 in [`drive_logic.h`](firmware/rover_drive/drive_logic.h) for the 7.4 V battery. Use 255 only with 5 V motor power.

## Get started

Install [Arduino CLI](https://arduino.github.io/arduino-cli/), then the board tools and motor library:

```sh
arduino-cli config add board_manager.additional_urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core update-index
arduino-cli core install arduino:avr esp32:esp32
arduino-cli lib install "Adafruit Motor Shield library" Servo
```

Set your Wi-Fi and update passwords in `secrets.h`, which git ignores:

```sh
cp firmware/rover_link/secrets.example.h firmware/rover_link/secrets.h
```

Disconnect motor power before uploading. For the first camera upload, use the 38-pin ESP32 dev board as a USB adapter. Later ones can go [over Wi-Fi](#update-the-camera-over-wi-fi). With USB unplugged and both boards disconnected from the rover, wire the following pins.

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

### Update the camera over Wi-Fi

The rover stops and the page disconnects during an update. Lift the wheels first, keep the power on until the camera restarts, and join the `RoverPilot` Wi-Fi on your computer.

In the Arduino IDE, select the **AI Thinker ESP32-CAM** board and the `roverpilot` network port, then upload and enter `OTA_PASSWORD` from `secrets.h`. With Arduino CLI:

```sh
arduino-cli compile --fqbn esp32:esp32:esp32cam firmware/rover_link
arduino-cli upload -p 192.168.4.1 --discovery-timeout 10s --fqbn esp32:esp32:esp32cam firmware/rover_link
```

If macOS asks, allow local network access and incoming connections. If an update is interrupted, the current version stays. If a new version resets before its Wi-Fi starts, the camera returns to the previous one. Keep the USB adapter for an update that starts Wi-Fi but breaks later updates.

## Development

| Path | Purpose |
|---|---|
| [`firmware/rover_drive`](firmware/rover_drive) | Mega code: motors and safety rules |
| [`firmware/rover_link`](firmware/rover_link) | ESP32-CAM code: Wi-Fi, video, drive page and command link |
| [`firmware/tests`](firmware/tests) | Tests for the safety rules |

After editing [`page.html`](firmware/rover_link/page.html) or [`rover_model.js`](firmware/rover_link/rover_model.js), the 3D rover on its start screen, run `firmware/rover_link/build_page.sh` and upload the ESP32 again.

Run the tests on your computer:

```sh
c++ -std=c++11 -o /tmp/drive_test firmware/tests/test_drive_logic.cpp && /tmp/drive_test
```

<details>
<summary>Command format</summary>

One command per line at 115200 baud, from the ESP32 or over USB:

| Command | Meaning |
|---|---|
| `D <throttle> <steer>` | Drive, each from -100 to 100. Forward and right are positive. Steer sets how much the inner wheels slow down, and at 100 they stop. With no throttle the rover stays still. |
| `P <offset>` | Pan the camera, from -60 to 60. Moving the slider right is positive. |
| `H` | Sound the horn for 225 ms. Repeat to keep it on. |
| `L <0 or 1>` | Turn the headlight off or on |
| `S` | Stop the motors and horn. The headlight stays as it is. |

Send `D 0 0` once to unlock, then repeat `D` commands less than 300 ms apart.

</details>

## Roadmap

- [x] Motor control with a safety stop
- [x] Drive from a phone
- [x] Live video from an ESP32-CAM
- [ ] Lighter 7.4 V battery
- [ ] Native iPhone app with game controller support
