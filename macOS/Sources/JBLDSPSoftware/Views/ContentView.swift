import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var vm = DSPViewModel()

    @State private var showMixMatrix = false
    @State private var showDriverSetup = false
    @State private var showPowerDelay = false
    @State private var showAbout = false
    @State private var savePresetSlot: Int?
    @State private var showFactoryResetAlert = false
    @State private var selectedPortPath: String = ""
    @State private var alertMessage: String?

    private var zh: Bool { vm.language == .zh }
    private let jblOrange = Color(red: 1.0, green: 0.349, blue: 0.004)

    var body: some View {
        VStack(spacing: 8) {
            topToolbar
            mainMiddleArea
            ChannelStripView(vm: vm)
            bottomControlBar
        }
        .padding(10)
        .frame(minWidth: 1180, minHeight: 780)
        .background(Color(red: 0.075, green: 0.085, blue: 0.105))
        .preferredColorScheme(.dark)
        .onWindowArrowKeys { dir, shift in
            vm.handleArrowKey(dir, shift: shift, inMixerSheet: false)
        }
        .onAppear {
            vm.refreshPortsAndDriver()
            if let first = vm.availablePorts.first {
                selectedPortPath = first.path
            }
        }
        .onChange(of: vm.availablePorts) { _, ports in
            if !ports.contains(where: { $0.path == selectedPortPath }) {
                selectedPortPath = ports.first?.path ?? ""
            }
        }
        .sheet(isPresented: $showMixMatrix) {
            MixVolumeView(vm: vm)
        }
        .sheet(isPresented: $showDriverSetup) {
            DriverSetupView(vm: vm)
        }
        .sheet(isPresented: $showPowerDelay) {
            PowerDelaySheet(vm: vm)
        }
        .sheet(isPresented: $showAbout) {
            AboutSheet(vm: vm)
        }
        .sheet(item: Binding(
            get: { savePresetSlot.map { PresetSlotIdentifier(id: $0) } },
            set: { savePresetSlot = $0?.id }
        )) { item in
            PresetSaveSheet(vm: vm, slotIndex: item.id)
        }
        .alert(zh ? "恢复出厂设置？" : "Restore Factory Defaults?", isPresented: $showFactoryResetAlert) {
            Button(zh ? "取消" : "Cancel", role: .cancel) {}
            Button(zh ? "确认重置" : "Reset", role: .destructive) {
                vm.resetToFactory()
            }
        } message: {
            Text(zh ? "将清除所有声道 EQ、分频、延时、音量和混音设置并同步到已连接的设备。" : "This resets all channel EQ, crossover, delay, gain, and mixer settings.")
        }
        .alert("JBL DSP", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage ?? "")
        }
    }

    private var topToolbar: some View {
        HStack(spacing: 10) {
            ResourceLoader.swiftUIImage(named: "jbl_logo")
                .aspectRatio(contentMode: .fit)
                .frame(height: 28)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(vm.deviceModelName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                    Text(vm.isConnected ? (zh ? "已连接" : "CONNECTED") : (zh ? "离线演示" : "OFFLINE DEMO"))
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(vm.isConnected ? Color.green.opacity(0.28) : Color.orange.opacity(0.25))
                        .foregroundColor(vm.isConnected ? .green : .orange)
                        .cornerRadius(4)
                }
                Text(vm.statusMessage)
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.65))
                    .lineLimit(1)
            }

            Spacer()

            // Port selection & Connect controls
            HStack(spacing: 6) {
                Picker("", selection: $selectedPortPath) {
                    if vm.availablePorts.isEmpty {
                        Text(zh ? "无 USB 串口" : "No USB Serial").tag("")
                    } else {
                        ForEach(vm.availablePorts) { port in
                            Text(port.name).tag(port.path)
                        }
                    }
                }
                .frame(width: 175)
                .controlSize(.small)

                if vm.isConnected {
                    Button(zh ? "断开" : "Disconnect") {
                        vm.disconnect()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else {
                    Button(zh ? "自动连接" : "Auto Connect") {
                        vm.autoConnect()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(jblOrange)
                    .controlSize(.small)

                    if !selectedPortPath.isEmpty {
                        Button(zh ? "连选定端口" : "Connect Port") {
                            vm.connectToPort(selectedPortPath)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            Divider().frame(height: 22)

            Button {
                showMixMatrix = true
            } label: {
                Label(zh ? "混音矩阵" : "Mixer", systemImage: "slider.horizontal.3")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                importScenePanel()
            } label: {
                Label(zh ? "导入 .bin" : "Load .bin", systemImage: "folder")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                exportScenePanel()
            } label: {
                Label(zh ? "导出 .bin" : "Save .bin", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Menu {
                Menu(zh ? "离线机型 (Offline Model)" : "Offline Model") {
                    Button("DSP 4086 (8-Ch)") { vm.setOfflineModel(2) }
                    Button("DSP 2544 (6-Ch)") { vm.setOfflineModel(3) }
                    Button("DSP 4425 (6-Ch)") { vm.setOfflineModel(4) }
                    Button("MSDP (6-Ch)") { vm.setOfflineModel(1) }
                }
                .disabled(vm.isConnected)
                Divider()
                Button(zh ? "USB 驱动与串口诊断..." : "USB Driver & Serial Diagnostics...") {
                    showDriverSetup = true
                }
                Button(zh ? "开关机延时设置..." : "Power On/Off Delay...") {
                    showPowerDelay = true
                }
                Divider()
                Button(zh ? "恢复出厂设置..." : "Restore Factory Defaults...", role: .destructive) {
                    showFactoryResetAlert = true
                }
                Divider()
                Button(zh ? "切换语言 (EN / 中文)" : "Language (EN / 中文)") {
                    vm.language = (vm.language == .en) ? .zh : .en
                }
                Button(zh ? "关于 JBL DSP..." : "About JBL DSP...") {
                    showAbout = true
                }
            } label: {
                Label(zh ? "设置 / 驱动" : "Setup & Driver", systemImage: "gearshape")
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(red: 0.11, green: 0.125, blue: 0.155))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var mainMiddleArea: some View {
        HStack(spacing: 8) {
            CarDiagramView(vm: vm)
                .frame(width: 260)

            EQChartView(vm: vm)
                .frame(maxWidth: .infinity)
        }
        .frame(maxHeight: .infinity)
    }

    private var bottomControlBar: some View {
        HStack(spacing: 12) {
            // Master Volume + Mute
            let isMasterActive = (vm.activeBar == .masterVolume)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(zh ? "主音量 (MASTER)" : "MASTER VOL")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.8))
                    Spacer()
                    DirectNumericField(
                        value: vm.masterVolume,
                        range: -60.0...0.0,
                        step: 0.5,
                        coarseStep: 2.0,
                        decimals: 1,
                        suffix: " dB",
                        fontSize: 10.5,
                        textColor: jblOrange,
                        accentColor: jblOrange,
                        alignment: .right,
                        isHighlighted: isMasterActive,
                        commitKey: "master-vol",
                        onBeginEdit: { vm.activateBar(.masterVolume, resignTextFocus: false) },
                        onCommit: { vm.setMasterVolume($0) }
                    )
                    .frame(width: 66, height: 18)
                }
                HStack(spacing: 6) {
                    AdjustableHorizontalBar(
                        value: Binding(
                            get: { vm.masterVolume },
                            set: { vm.setMasterVolume(($0 * 2).rounded() / 2) }
                        ),
                        range: -60.0...0.0,
                        step: 0.5,
                        tint: jblOrange,
                        isActive: isMasterActive,
                        trackHeight: 5,
                        thumbDiameter: 12,
                        onActivate: { vm.activateBar(.masterVolume) }
                    )
                    .frame(width: 140)

                    Button {
                        vm.toggleMasterMute()
                    } label: {
                        Text(vm.isMasterMuted ? "MUTE" : "ON")
                            .font(.system(size: 10, weight: .bold))
                            .frame(width: 44, height: 22)
                            .background(vm.isMasterMuted ? Color.red : Color.green.opacity(0.3))
                            .foregroundColor(.white)
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(width: 190)

            Divider().frame(height: 36)

            // Sub Volume
            let isSubActive = (vm.activeBar == .subVolume)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(zh ? "低音音量 (SUB)" : "SUB VOL")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.8))
                    Spacer()
                    DirectNumericField(
                        value: vm.subVolume,
                        range: -60.0...0.0,
                        step: 0.5,
                        coarseStep: 2.0,
                        decimals: 1,
                        suffix: " dB",
                        fontSize: 10.5,
                        textColor: .cyan,
                        accentColor: .cyan,
                        alignment: .right,
                        isHighlighted: isSubActive,
                        commitKey: "sub-vol",
                        onBeginEdit: { vm.activateBar(.subVolume, resignTextFocus: false) },
                        onCommit: { vm.setSubVolume($0) }
                    )
                    .frame(width: 64, height: 18)
                }
                AdjustableHorizontalBar(
                    value: Binding(
                        get: { vm.subVolume },
                        set: { vm.setSubVolume(($0 * 2).rounded() / 2) }
                    ),
                    range: -60.0...0.0,
                    step: 0.5,
                    tint: .cyan,
                    isActive: isSubActive,
                    trackHeight: 5,
                    thumbDiameter: 12,
                    onActivate: { vm.activateBar(.subVolume) }
                )
                .frame(width: 132)
            }
            .frame(width: 132)

            Divider().frame(height: 36)

            // Input Level (read-only hardware switch reported via 0x52, matching Windows app)
            VStack(alignment: .leading, spacing: 4) {
                Text(zh ? "输入电平 (机身开关)" : "INPUT LEVEL")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                HStack(spacing: 6) {
                    Text(vm.isConnected ? vm.inputLevelDisplayLabel : "--")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(vm.isConnected ? jblOrange : .white.opacity(0.45))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.08))
                        .cornerRadius(5)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(vm.isConnected ? jblOrange.opacity(0.45) : Color.white.opacity(0.1), lineWidth: 1)
                        )
                        .help(zh
                              ? "由功放机身上的 HI/LOW 物理开关决定，软件仅同步显示（与原厂 Windows 软件一致）。"
                              : "Read-only status of the physical HI/LOW input-level switch on the amplifier (matches Windows JBL DSP Software).")

                    if vm.isConnected && vm.audioInputRouteRaw != 0 {
                        Button(zh ? "恢复模拟音源" : "Restore Analog") {
                            vm.restoreAnalogAudioInput()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .controlSize(.mini)
                        .help(zh
                              ? "当前功放音源被切换至非模拟输入 (0x03=\(vm.audioInputRouteRaw))，点击恢复模拟主输入 (0x00)。"
                              : "Audio input route is set to non-analog (0x03=\(vm.audioInputRouteRaw)). Click to restore Analog Main (0x00).")
                    }
                }
            }

            Divider().frame(height: 36)

            // AMP Telemetry
            VStack(alignment: .leading, spacing: 3) {
                Text(zh ? "功放状态" : "AMP STATUS")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                HStack(spacing: 8) {
                    Text(String(format: "%.1fV", vm.ampVoltage))
                    Text("\(vm.ampTemp)°C")
                    Text("\(vm.ampOutput)W")
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.green)
            }

            Divider().frame(height: 36)

            // Presets P1..P10
            VStack(alignment: .leading, spacing: 4) {
                Text(zh ? "音效预设 (单击加载 / 右键保存或删除)" : "PRESETS (Click Load / Right-Click Save)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                HStack(spacing: 5) {
                    ForEach(vm.presets) { preset in
                        let isActive = (vm.curSceneIndex == preset.id)
                        Button {
                            if preset.exists {
                                vm.selectPreset(preset.id)
                            } else {
                                savePresetSlot = preset.id
                            }
                        } label: {
                            VStack(spacing: 1) {
                                Text("P\(preset.id)")
                                    .font(.system(size: 10, weight: .bold))
                                Text(preset.exists ? (preset.name.isEmpty ? "Saved" : preset.name) : "Empty")
                                    .font(.system(size: 8))
                                    .lineLimit(1)
                            }
                            .frame(width: 64, height: 28)
                            .background(isActive ? jblOrange : (preset.exists ? Color.white.opacity(0.14) : Color.white.opacity(0.05)))
                            .foregroundColor(.white)
                            .cornerRadius(5)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .stroke(isActive ? Color.white : Color.white.opacity(0.1), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if preset.exists {
                                Button(zh ? "加载 P\(preset.id)" : "Recall P\(preset.id)") {
                                    vm.selectPreset(preset.id)
                                }
                            }
                            Button(zh ? "保存到 P\(preset.id)..." : "Save to P\(preset.id)...") {
                                savePresetSlot = preset.id
                            }
                            if preset.exists {
                                Divider()
                                Button(zh ? "删除 P\(preset.id)" : "Delete P\(preset.id)", role: .destructive) {
                                    vm.deletePreset(preset.id)
                                }
                            }
                        }
                    }
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(red: 0.11, green: 0.125, blue: 0.155))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func importScenePanel() {
        let panel = NSOpenPanel()
        panel.title = zh ? "导入 JBL DSP 场景文件 (.bin)" : "Load JBL DSP Scene File (.bin)"
        panel.allowedContentTypes = [UTType(filenameExtension: "bin") ?? .data]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try vm.importScene(from: url)
                alertMessage = zh ? "已导入场景文件: \(url.lastPathComponent) (\(vm.deviceModelName))" : "Loaded scene file: \(url.lastPathComponent) (\(vm.deviceModelName))"
            } catch {
                alertMessage = (zh ? "导入失败: " : "Import failed: ") + error.localizedDescription
            }
        }
    }

    private func exportScenePanel() {
        let panel = NSSavePanel()
        panel.title = zh ? "导出 JBL DSP 场景文件 (.bin)" : "Export JBL DSP Scene File (.bin)"
        panel.nameFieldStringValue = "jbl_dsp_scene.bin"
        panel.allowedContentTypes = [UTType(filenameExtension: "bin") ?? .data]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try vm.exportScene(to: url)
                alertMessage = (zh ? "已导出到: " : "Exported to: ") + url.lastPathComponent
            } catch {
                alertMessage = (zh ? "导出失败: " : "Export failed: ") + error.localizedDescription
            }
        }
    }
}

private struct PresetSlotIdentifier: Identifiable {
    let id: Int
}
