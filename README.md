# EchoScan

An iPhone and iPad visual simulator that turns a camera feed into an ultrasound-style display. It cannot perform ultrasound, see inside objects, or provide medical information.

## Run

1. Open `EchoScan.xcodeproj` on a Mac with Xcode 15 or newer.
2. Select the EchoScan target and choose your development team under Signing & Capabilities. Change the example bundle identifier if needed.
3. Choose an iPhone or iPad and run. The camera source requires a physical device and camera permission.

The app starts with an animated abstract demo. Select Camera to use the rear camera, Freeze frame to hold the current image, and Resume scan to continue. Gain adjusts display brightness and depth changes the visual zoom. The depth markings are decorative and uncalibrated. Camera frames are processed locally and are not saved or transmitted.

## Files

- `EchoScan/EchoScanApp.swift` contains the SwiftUI interface and procedural demo.
- `EchoScan/ScanCamera.swift` contains the AVFoundation capture and Core Image processing.

## Unsigned IPA

The **Build iPhone IPA** GitHub Actions workflow runs on pushes to `main` or can be started manually from the Actions tab. It builds for a generic physical iOS device with signing disabled, then uploads `EchoScan-unsigned.ipa` as the `EchoScan-unsigned` artifact for seven days.

Download the artifact from the completed workflow run. The IPA must be signed with a suitable certificate and provisioning profile before installation on an iPhone. The simulator build is not an IPA.

## Simulated anatomy

Select **Camera** and point it at a visible hand or person. Apple Vision detects surface landmarks on the device. The optional overlay draws a schematic hand skeleton or a body skeleton with illustrative ribs, aligned to those landmarks. Freeze frame holds the current image and overlay. Detection can be intermittent and depends on visibility and lighting.

The overlay is fictional and has no knowledge of the subject’s internal anatomy. It is not a medical imaging or diagnostic feature. Frames and landmarks are processed locally and are not saved.
