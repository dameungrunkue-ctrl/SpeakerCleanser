# SpeakerCleanse (iOS)

A native SwiftUI iOS utility that generates precision acoustic waves, frequency sweeps, pulsed air-displacement tones, and synchronized CoreHaptics vibrations to expel trapped water droplets and dislodge dust from iPhone speakers.

## Features

- **Real-Time DSP Audio Engine (`AVAudioEngine` + `AVAudioSourceNode`)**: Lock-protected, allocation-free waveform synthesis with 30 ms click-free fade-in/out ramps.
- **5 Cleaning Modes**:
  - **Water Eject (165 Hz)**: Resonant low-frequency pulsed sine wave to push trapped water droplets out of the speaker grille.
  - **Dust Clear (140–2,400 Hz)**: Logarithmic frequency sweep with rhythmic amplitude bursts to agitate fine dust and lint.
  - **Deep Purge (85–220 Hz)**: Heavy low-end harmonic excursion for stubborn moisture or muffled sound.
  - **Top Mesh (320–3,200 Hz)**: Targeted sweep routed to the top earpiece receiver mesh.
  - **Custom Tone (50–10,000 Hz)**: Logarithmic frequency slider, waveform selector (`Sine`, `Triangle`, `Pulse Wave`, `Sweep`), pulse burst rate, and output gain controls.
- **Speaker Target & Stereo Channel Routing**: Switch between `Main Speaker` and `Earpiece`, plus isolate `Left`, `Right`, or `Both` channels in the **Sound Test** tab.
- **Synchronized Haptics (`CoreHaptics`)**: Loops tactile vibration bursts matched to the acoustic pulse rate (with `UIImpactFeedbackGenerator` fallback).
- **Safety & Diagnostics**: Detects low media volume, alerts when Bluetooth/headphones are connected, keeps the screen awake during a cycle, and includes a built-in cleaning guide.

## Opening & Running in Xcode

Because iOS apps require macOS and Xcode to compile and deploy:

1. Copy the `SpeakerCleanse` folder to a Mac with **Xcode 15 or Xcode 16+** installed.
2. Open `SpeakerCleanse.xcodeproj`.
3. Select the **SpeakerCleanse** target -> **Signing & Capabilities** and choose your Apple Developer Team.
4. Connect a physical iPhone (recommended, since the Simulator lacks `CoreHaptics` and physical speaker acoustics) and press **Run (`Cmd + R`)**.
5. Run unit tests via **Product -> Test (`Cmd + U`)** to execute `SpeakerCleanseTests`.
