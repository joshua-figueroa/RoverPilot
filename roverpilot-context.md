# RoverPilot project context

RoverPilot is a working name for a phone-controlled RC car with a forward-facing live camera. Resurgence is the first rover. The first driving interface will be Tinkerbin’s mobile web UI. A native SwiftUI client can follow with physical controller support.

## Starting point

- The original [Resurgence Rover firmware](https://github.com/joshua-figueroa/resurgence-rover/blob/master/car_project.ino) drives four DC motors through `AFMotor`, reads a USB gamepad, and checks an ultrasonic sensor. The obstacle branch currently signals an alert while leaving the previous motor command in effect.
- The Resurgence parts are disassembled. Its Arduino Mega, motor driver, and four motors are loose reuse candidates, pending inventory, fit, and function checks. A photo shows the bare RoverPilot base chassis with pre-cut mounting slots and holes; it does not establish reliable dimensions or identify the front. The exact motor driver model, ESP32 variant, camera, and battery still need confirmation. A possibly separate Arduino UNO R4 is not needed for this build; it can be treated as spare/unconfirmed.
- Tinkerbin already has a React UI, a Go server, and parts inventory. The rover can start as a single configured device with a Drive page. Use the inventory to record the hardware as it’s identified.

## Architecture direction

- **Driving:** The browser and future Swift app use the same local drive interface. It accepts proportional throttle and steering plus a stop command. Proposed path: an ESP32 Wi-Fi bridge passes commands to the Mega, if that hardware path is used. The Mega keeps the watchdog, starts with motor output disabled, and stops the motors when commands expire. A reconnect requires fresh driver input.
- **Video:** The camera publishes its own local stream. Start by checking whether the available ESP32 can support a camera. A compatible ESP32 camera board can be evaluated with MJPEG. A Pi with WebRTC remains an option if the prototype’s video delay or reliability makes it hard to drive.
- **Tinkerbin:** The Drive page combines the stream, touch controls, and connection status. Keep video and motor control independent of the inventory database and optional bench vision service. Choose the exact endpoint setup once the board and iPhone browser behavior are known.
- **Native iPhone app:** Reuse the drive interface and camera stream. Use Apple’s Game Controller framework to read a compatible controller paired to the phone over Bluetooth. Treat controller disconnect, app backgrounding, and a stalled feed as reasons to stop driving. Keep the command timeout on the rover itself.

## Milestones

1. **Inventory and dry-fit the drive parts.** Identify the loose Mega, motor driver, and four motors; check the chassis mounting slots and holes, then dry-fit the motors and wheels. Confirm the driver model and record hardware as identified.
2. **Lay out the electronics.** Lay out the boards and battery, and center the camera using the existing mounting slots if they fit. Identify the ESP32 variant, read the battery label, and check for a camera or camera connector.
3. **Bench-check the motor stack.** Function-check the driver and four motors before choosing firmware targets or buying parts.
4. **Prove video on the bench.** Open the actual camera feed on the iPhone over local Wi‑Fi. Measure camera-to-screen delay and check how the feed behaves at the intended driving range.
5. **Prove motor control with the wheels lifted.** Verify steering, throttle, and neutral. Verify that the rover stops on input release, a stale command, and network loss. If the ultrasonic sensor is reused as a stop input, verify that it actually stops the motors.
6. **Drive from Tinkerbin.** Add one mobile-friendly Drive page with video, touch controls, and status. Complete a low-speed floor run and verify that backgrounding the page or losing the live feed stops driving. Check vehicle speed and video delay separately before changing the drivetrain.
7. **Add the SwiftUI client.** Test a Bluetooth gamepad with the same rover and verify that disconnecting the controller stops driving.

The first usable release is a low-speed drive from iPhone Safari with the live feed visible and the rover stopping on link loss. Multi-rover discovery, MQTT telemetry, and the native client can follow once that works on real hardware.
