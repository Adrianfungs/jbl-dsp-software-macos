import SwiftUI

struct PowerDelaySheet: View {
    @ObservedObject var vm: DSPViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var onSec: Int = 5
    @State private var offSec: Int = 0

    private var zh: Bool { vm.language == .zh }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(zh ? "开关机延时设置" : "Power On / Off Delay")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            HStack {
                Text(zh ? "开机延时 (0–25 秒):" : "Power-On Delay (0–25 s):")
                Spacer()
                Stepper("\(onSec) s", value: $onSec, in: 0...25)
            }

            HStack {
                Text(zh ? "关机延时 (0–25 秒):" : "Power-Off Delay (0–25 s):")
                Spacer()
                Stepper("\(offSec) s", value: $offSec, in: 0...25)
            }

            Spacer()

            HStack {
                Spacer()
                Button(zh ? "取消" : "Cancel") { dismiss() }
                Button(zh ? "应用" : "Apply") {
                    vm.setPowerTimes(onSec: onSec, offSec: offSec)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 1.0, green: 0.349, blue: 0.004))
            }
        }
        .padding(18)
        .frame(width: 340, height: 190)
        .background(Color(red: 0.12, green: 0.135, blue: 0.165))
        .preferredColorScheme(.dark)
        .onAppear {
            onSec = vm.powerOnDelaySec
            offSec = vm.powerOffDelaySec
        }
    }
}

struct PresetSaveSheet: View {
    @ObservedObject var vm: DSPViewModel
    let slotIndex: Int
    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""

    private var zh: Bool { vm.language == .zh }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(zh ? "保存音效预设 P\(slotIndex)" : "Save Preset P\(slotIndex)")
                .font(.system(size: 15, weight: .bold))

            TextField(zh ? "预设名称 (最多 10 个 ASCII 字符)" : "Preset name (max 10 ASCII chars)", text: $name)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button(zh ? "取消" : "Cancel") { dismiss() }
                Button(zh ? "保存" : "Save") {
                    let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(10))
                    vm.savePreset(slotIndex, name: trimmed.isEmpty ? "Preset \(slotIndex)" : trimmed)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 1.0, green: 0.349, blue: 0.004))
            }
        }
        .padding(18)
        .frame(width: 340, height: 150)
        .background(Color(red: 0.12, green: 0.135, blue: 0.165))
        .preferredColorScheme(.dark)
        .onAppear {
            let idx = max(0, min(vm.presets.count - 1, slotIndex - 1))
            let current = vm.presets[idx].name
            name = current.isEmpty ? "Preset \(slotIndex)" : current
        }
    }
}

struct AboutSheet: View {
    @ObservedObject var vm: DSPViewModel
    @Environment(\.dismiss) private var dismiss

    private var zh: Bool { vm.language == .zh }

    var body: some View {
        VStack(spacing: 12) {
            ResourceLoader.swiftUIImage(named: "jbl_logo")
                .aspectRatio(contentMode: .fit)
                .frame(height: 44)

            Text("JBL DSP Software for macOS")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            Text(zh ? "原生 Apple Silicon / macOS 27 版本\n支持 DSP 4086 / 2544 / 4425 / MSDP 协议与 CH340 USB 串口" : "Native macOS 27 Edition\nSupports JBL DSP 4086 / 2544 / 4425 / MSDP protocol & CH340 USB Serial")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.75))
                .multilineTextAlignment(.center)

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text("Device Model: \(vm.deviceModelName)")
                Text("MCU Firmware Rev: \(vm.mcuVersion)")
                Text("macOS: \(vm.driverReport.macOSVersion) (\(vm.driverReport.architecture))")
                Text("CH340 DriverKit: \(vm.driverReport.appleCHCOMDextPresent ? "Installed" : "Missing")")
            }
            .font(.system(size: 11, design: .monospaced))
            .foregroundColor(.white.opacity(0.8))

            Spacer()

            Button(zh ? "关闭" : "Close") { dismiss() }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 1.0, green: 0.349, blue: 0.004))
        }
        .padding(18)
        .frame(width: 380, height: 290)
        .background(Color(red: 0.11, green: 0.125, blue: 0.155))
        .preferredColorScheme(.dark)
    }
}
