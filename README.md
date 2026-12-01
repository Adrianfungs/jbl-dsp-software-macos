# JBL DSP Software for macOS

English | [简体中文](README.zh-CN.md)

A native macOS (Swift / SwiftUI) tuning and control application for **JBL DSP** car audio amplifiers, built for **Apple Silicon** (`arm64`) and **macOS 14.0+** (including macOS 27), communicating directly over USB-to-Serial (WCH CH340/CH341) using Apple's built-in `AppleUSBCHCOM.dext` DriverKit driver.

---

## Supported Hardware Models

| Model | Channels | Status |
| :--- | :--- | :--- |
| **JBL DSP 4086** | 8-Channel | Supported (default) |
| **JBL DSP 2544** | 6-Channel | Supported |
| **JBL DSP 4425** | 6-Channel | Supported |
| **MSDP** | 6-Channel | Supported |

> **Offline Demo Mode**: You can switch between any of the four models under **Setup & Driver → Offline Model** without connecting physical hardware.

---

## Features

- **31-Band Graphic & Parametric EQ (GEQ / PEQ)**
  - Interactive logarithmic frequency-response curve (`20 Hz – 20 kHz`, `-20 dB` to `+10 dB`)
  - Per-band frequency (`20–20000 Hz`), gain, and Q factor editing
  - Per-channel EQ **Bypass / Restore** and **Reset EQ**
- **Active Crossovers**
  - Independent High-Pass (HPF) and Low-Pass (LPF) filters per channel
  - Draggable crossover handles directly on the EQ graph
  - Selectable slopes: `OFF`, `6 dB/Oct` through `48 dB/Oct`
- **Channel Strips, Time Alignment & L/R Linking**
  - Speaker position assignment (`FL/FR/RL/RR` Full / TW / MR / WF, `CENTER1/2`, `SUB1/2`)
  - Interactive **Car Speaker Map** showing active speaker placements
  - Channel gain (`-60.0` to `+6.0 dB`), Mute, 180° Phase inversion, and Clipping indicator
  - Time delay alignment in `ms` (`0–10 ms`), `cm`, or `inch`
  - Pairwise **L & R Channel Linking** (copy Left → Right or Right → Left)
- **Input Mixer Matrix**
  - Configurable routing matrix (`0–100%`) from inputs (`IN 1–6`) to output channels (`CH 1–6` / `CH 1–8`)
- **Master Controls, Presets & Scene Files**
  - Master volume & mute, Subwoofer level, and live amplifier telemetry (voltage, temperature, output wattage)
  - Read-only display of the hardware **HI/LOW** input-level switch and quick **Restore Analog** input route recovery
  - 10 onboard hardware preset slots (`P1–P10`): recall, save (up to 10 ASCII characters), and delete
  - **`.bin` Scene Import / Export** compatible with the Windows JBL DSP Software scene format
  - Configurable **Power-On / Power-Off Delay** (`0–25 s`) and **Restore Factory Defaults**
- **Built-in USB Driver & Serial Diagnostics**
  - Inspects `AppleUSBCHCOM.dext`, third-party WCH system extensions, IORegistry USB-Serial devices, and `/dev/cu.*` port nodes
  - Auto-connect probing (`115200` baud) or manual port selection
- **Bilingual UI**
  - Instant switching between **English** and **简体中文** inside the app (**Setup & Driver → Language**)

---

## Requirements

- **macOS 14.0 or later** (Apple Silicon `arm64`)
- **Swift 5.9+** (Xcode or Apple Command Line Tools)
- **USB Cable** connected to a compatible JBL DSP amplifier (typically uses a WCH CH340/CH341 USB-to-UART bridge, VID `0x1A86`)

---

## Build & Run

### Option 1: Build the `.app` Bundle (Recommended)

```bash
./macOS/build_app.sh
open "JBL DSP Software.app"
```

`build_app.sh` compiles an `arm64` release binary via SwiftPM, assembles `JBL DSP Software.app` at the repository root with `AppIcon.icns` and PNG resources, writes `Info.plist`, and applies ad-hoc code signing (`codesign --force --deep --sign -`).

> **Note for Command Line Tools users**: If the active `MacOSX27.0.sdk` in Command Line Tools lacks `SwiftUIMacros.StateMacro`, `build_app.sh` automatically falls back to `MacOSX15.2.sdk` or `MacOSX26.5.sdk` when available.

### Option 2: Run Directly with Swift Package Manager

```bash
cd macOS
swift run JBLDSPSoftware
```

---

## USB Driver Notes (CH340 / CH341 on macOS)

Unlike Windows (which requires a separate CH340 driver installer), modern macOS includes Apple's native DriverKit extension:

```text
/System/Library/DriverExtensions/com.apple.DriverKit-AppleUSBCHCOM.dext
```

If your DSP is not detected when plugged in:

1. Run the included diagnostic script in Terminal (or double-click it in Finder):
   ```bash
   ./"Check USB Driver (macOS).command"
   ```
2. Or open **Setup & Driver → USB Driver & Serial Diagnostics...** inside the app.
3. If macOS prompts in **System Settings → Privacy & Security** to allow a USB accessory or DriverKit extension, click **Allow** and reconnect the USB cable.

---

## Repository Structure

```text
.
├── Check USB Driver (macOS).command   # Standalone macOS CH340/CH341 DriverKit diagnostic script
├── README.md                          # English documentation
├── README.zh-CN.md                    # Chinese documentation
└── macOS/
    ├── AppIcon.icns                   # macOS application icon
    ├── Package.swift                  # SwiftPM manifest (macOS 14+, Swift 5.9)
    ├── build_app.sh                   # Release build & .app bundle packaging script
    └── Sources/JBLDSPSoftware/
        ├── App.swift                  # App entry point & NSApplicationDelegate
        ├── Driver/
        │   └── DriverDiagnostics.swift
        ├── Models/
        │   ├── DSPState.swift
        │   ├── EQMath.swift
        │   └── SceneFileCodec.swift
        ├── Resources/                 # UI PNG assets (jbl_logo, car, indicators)
        ├── Serial/
        │   ├── DSPProtocol.swift
        │   └── SerialPortManager.swift
        └── Views/
            ├── AdjustableControls.swift
            ├── CarDiagramView.swift
            ├── ChannelStripView.swift
            ├── ContentView.swift
            ├── DriverSetupView.swift
            ├── EQChartView.swift
            ├── MixVolumeView.swift
            ├── ResourceLoader.swift
            └── SettingsDialogs.swift
```

---

## Disclaimer

This is an independent, community-developed macOS control client built for compatibility with JBL DSP amplifiers. It is not affiliated with, endorsed by, or supported by Harman International or JBL. Use at your own risk when modifying amplifier crossover, gain, and EQ parameters.
