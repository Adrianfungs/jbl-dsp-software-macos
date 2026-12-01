import AppKit
import SwiftUI

struct DriverSetupView: View {
    @ObservedObject var vm: DSPViewModel
    @Environment(\.dismiss) private var dismiss

    private var zh: Bool { vm.language == .zh }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(zh ? "macOS USB 驱动与串口诊断 (CH340 / CH341)" : "macOS USB Driver & Serial Diagnostics (CH340 / CH341)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    Text(zh ? "Windows 的 usb drive.EXE 为 CH340/CH341 驱动；macOS 27 已内置 Apple DriverKit CH340 驱动。" : "Windows usb drive.EXE installs WCH CH340/CH341; macOS 27 includes Apple's built-in DriverKit CH340 driver.")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.65))
                }
                Spacer()
                Button(zh ? "刷新检测" : "Refresh") {
                    vm.refreshPortsAndDriver()
                }
                .buttonStyle(.bordered)

                Button(zh ? "完成" : "Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 1.0, green: 0.349, blue: 0.004))
            }

            Divider()

            HStack(alignment: .top, spacing: 12) {
                // Left: System & Driver status
                VStack(alignment: .leading, spacing: 10) {
                    GroupBox {
                        VStack(alignment: .leading, spacing: 6) {
                            statusRow(
                                title: zh ? "系统环境" : "System",
                                value: "\(vm.driverReport.macOSVersion) (\(vm.driverReport.architecture))",
                                ok: true
                            )
                            statusRow(
                                title: "AppleUSBCHCOM.dext",
                                value: vm.driverReport.appleCHCOMDextPresent
                                    ? (zh ? "已内置 (无需安装额外 .exe)" : "Built-in Ready")
                                    : (zh ? "未找到" : "Not Found"),
                                ok: vm.driverReport.appleCHCOMDextPresent
                            )
                            if !vm.driverReport.appleCHCOMSupportedIDs.isEmpty {
                                Text("Supported IDs: \(vm.driverReport.appleCHCOMSupportedIDs.joined(separator: ", "))")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                            statusRow(
                                title: zh ? "第三方 WCH DriverKit" : "3rd-party WCH Ext",
                                value: vm.driverReport.thirdPartyWCHExtStatus,
                                ok: !vm.driverReport.hasPendingUserApprovalWCH
                            )
                            if vm.driverReport.hasPendingUserApprovalWCH {
                                Text(zh
                                     ? "提示: WCH 驱动处于等待系统批准状态；若下方已绑定 AppleUSBCHCOM 并出现 /dev/cu.usbserial-*，系统内置驱动可直接使用。"
                                     : "Note: WCH extension is awaiting approval in Privacy & Security; Apple's built-in AppleUSBCHCOM already provides /dev/cu.usbserial-* when bound below.")
                                    .font(.system(size: 10))
                                    .foregroundColor(.orange.opacity(0.9))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(4)
                    } label: {
                        Text(zh ? "1. 驱动状态" : "1. Driver Status")
                            .font(.system(size: 12, weight: .semibold))
                    }

                    GroupBox {
                        VStack(alignment: .leading, spacing: 6) {
                            if vm.driverReport.detectedUSBDevices.isEmpty {
                                Text(zh ? "未检测到 USB 串口设备。请将 JBL DSP 通过 USB 线连接到 Mac。" : "No USB serial hardware detected. Connect JBL DSP via USB cable.")
                                    .font(.system(size: 11))
                                    .foregroundColor(.orange)
                            } else {
                                ForEach(vm.driverReport.detectedUSBDevices) { dev in
                                    HStack(alignment: .top) {
                                        Image(systemName: dev.isDriverBound ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                            .foregroundColor(dev.isDriverBound ? .green : .orange)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(dev.name)  (\(dev.vendorID):\(dev.productID) bcd \(dev.bcdDevice))")
                                                .font(.system(size: 11, weight: .semibold))
                                            Text("Driver: \(dev.driverMatched)\(dev.calloutDevice.map { " → \($0)" } ?? "")")
                                                .font(.system(size: 10, design: .monospaced))
                                                .foregroundColor(.white.opacity(0.75))
                                            if let bundle = dev.driverBundleID {
                                                Text(bundle)
                                                    .font(.system(size: 9.5, design: .monospaced))
                                                    .foregroundColor(.white.opacity(0.5))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                    } label: {
                        Text(zh ? "2. 已连接的 USB 硬件" : "2. Connected USB Devices")
                            .font(.system(size: 12, weight: .semibold))
                    }

                    GroupBox {
                        VStack(alignment: .leading, spacing: 6) {
                            if vm.availablePorts.isEmpty {
                                Text(zh ? "未发现可用串口节点 (/dev/cu.*)" : "No serial ports (/dev/cu.*) available")
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.6))
                            } else {
                                ForEach(vm.availablePorts) { port in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(port.name)
                                                .font(.system(size: 11, weight: .semibold))
                                            Text(port.path)
                                                .font(.system(size: 10, design: .monospaced))
                                                .foregroundColor(.white.opacity(0.65))
                                        }
                                        Spacer()
                                        if vm.connectedPort == port.path && vm.isConnected {
                                            Button(zh ? "断开" : "Disconnect") {
                                                vm.disconnect()
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.small)
                                        } else {
                                            Button(zh ? "连接" : "Connect") {
                                                vm.connectToPort(port.path)
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .tint(Color(red: 1.0, green: 0.349, blue: 0.004))
                                            .controlSize(.small)
                                        }
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                    } label: {
                        Text(zh ? "3. macOS 串口节点" : "3. macOS Serial Ports")
                            .font(.system(size: 12, weight: .semibold))
                    }

                    HStack(spacing: 8) {
                        Button(zh ? "打开系统安全性设置" : "Open Privacy & Security Settings") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(zh ? "运行串口脚本检测" : "Open System Information (USB)") {
                            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/System Information.app"))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .frame(width: 400)

                // Right: Live TX/RX Frame Log
                GroupBox {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(zh ? "实时通信报文日志 (115200 8N1)" : "Live Serial Log (115200 8N1)")
                                .font(.system(size: 11, weight: .semibold))
                            Spacer()
                            Toggle(zh ? "原始包" : "Verbose RX", isOn: $vm.verboseSerialLog)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 10))
                            Button(zh ? "清空" : "Clear") {
                                vm.commLogs.removeAll()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }

                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 2) {
                                ForEach(Array(vm.commLogs.enumerated()), id: \.offset) { _, line in
                                    Text(line)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(line.contains("[ERR]") ? .red : .green.opacity(0.85))
                                        .textSelection(.enabled)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(4)
                        }
                        .background(Color.black.opacity(0.45))
                        .cornerRadius(6)
                    }
                } label: {
                    Text(zh ? "4. 通信监视器" : "4. Protocol Monitor")
                        .font(.system(size: 12, weight: .semibold))
                }
            }
        }
        .padding(16)
        .frame(width: 860, height: 520)
        .background(Color(red: 0.11, green: 0.125, blue: 0.155))
        .preferredColorScheme(.dark)
        .onAppear {
            vm.refreshPortsAndDriver()
        }
    }

    private func statusRow(title: String, value: String, ok: Bool) -> some View {
        HStack {
            Circle()
                .fill(ok ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
            Text(title + ":")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.8))
            Spacer()
            Text(value)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.white)
        }
    }
}
