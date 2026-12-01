import Foundation

struct USBSerialDeviceInfo: Identifiable {
    let id = UUID()
    let name: String
    let vendorID: String
    let productID: String
    let bcdDevice: String
    let driverMatched: String
    let driverBundleID: String?
    let calloutDevice: String?

    var isWCHCH340: Bool {
        vendorID.lowercased() == "0x1a86"
    }
    var isDriverBound: Bool {
        calloutDevice != nil
    }
}

struct DriverDiagnosticReport {
    let macOSVersion: String
    let architecture: String
    let appleCHCOMDextPresent: Bool
    let appleCHCOMSupportedIDs: [String]
    let thirdPartyWCHExtStatus: String
    let hasPendingUserApprovalWCH: Bool
    let detectedUSBDevices: [USBSerialDeviceInfo]
    let serialPorts: [SerialPortInfo]
}

enum DriverDiagnostics {
    static let appleCHCOMDextPath = "/System/Library/DriverExtensions/com.apple.DriverKit-AppleUSBCHCOM.dext"

    static func run() -> DriverDiagnosticReport {
        let osVer = ProcessInfo.processInfo.operatingSystemVersionString
        #if arch(arm64)
        let arch = "arm64 (Apple Silicon)"
        #else
        let arch = "x86_64"
        #endif

        let fm = FileManager.default
        let dextExists = fm.fileExists(atPath: appleCHCOMDextPath)
        var supportedIDs: [String] = []
        if dextExists,
           let plistData = try? Data(contentsOf: URL(fileURLWithPath: "\(appleCHCOMDextPath)/Info.plist")),
           let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any],
           let personalities = plist["IOKitPersonalities"] as? [String: [String: Any]] {
            var seen = Set<String>()
            for (_, props) in personalities {
                if let vid = props["idVendor"] as? Int, let pid = props["idProduct"] as? Int {
                    let pair = String(format: "VID 0x%04X : PID 0x%04X", vid, pid)
                    if seen.insert(pair).inserted {
                        supportedIDs.append(pair)
                    }
                }
            }
            supportedIDs.sort()
        }

        let sysExtOut = runCommand("/usr/bin/systemextensionsctl", args: ["list"])
        let wchLines = sysExtOut.split(separator: "\n").filter {
            $0.localizedCaseInsensitiveContains("ch34") || $0.localizedCaseInsensitiveContains("wch")
        }.map(String.init)
        let pendingWCH = wchLines.contains { $0.localizedCaseInsensitiveContains("waiting for user") }
        let thirdPartyStatus: String
        if wchLines.isEmpty {
            thirdPartyStatus = "Not installed (using Apple built-in DriverKit CH340 driver)"
        } else {
            thirdPartyStatus = wchLines.joined(separator: "\n")
        }

        let usbDevices = scanIOServiceUSBSerialDevices()
        let ports = SerialPortManager.listAvailablePorts()

        return DriverDiagnosticReport(
            macOSVersion: osVer,
            architecture: arch,
            appleCHCOMDextPresent: dextExists,
            appleCHCOMSupportedIDs: supportedIDs,
            thirdPartyWCHExtStatus: thirdPartyStatus,
            hasPendingUserApprovalWCH: pendingWCH,
            detectedUSBDevices: usbDevices,
            serialPorts: ports
        )
    }

    private static func scanIOServiceUSBSerialDevices() -> [USBSerialDeviceInfo] {
        // Query IOService tree under IOUSBHostDevice in XML plist form so child DriverKit/IOSerialBSDClient nodes are preserved.
        guard let data = runCommandData("/usr/sbin/ioreg", args: ["-r", "-c", "IOUSBHostDevice", "-l", "-a"]),
              !data.isEmpty,
              let rootNodes = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]] else {
            return []
        }

        var devices: [USBSerialDeviceInfo] = []
        var seenKeys = Set<String>()
        collectUSBSerialDevices(in: rootNodes, seenKeys: &seenKeys, into: &devices)
        return devices
    }

    private static func collectUSBSerialDevices(in nodes: [[String: Any]], seenKeys: inout Set<String>, into devices: inout [USBSerialDeviceInfo]) {
        for node in nodes {
            let children = node["IORegistryEntryChildren"] as? [[String: Any]] ?? []
            // Match actual USB device entries (which carry USB Address / bcdDevice), not child driver/interface nodes.
            let isUSBDeviceNode = (node["USB Address"] != nil || node["kUSBAddress"] != nil) && node["bcdDevice"] != nil
            if isUSBDeviceNode,
               let vid = node["idVendor"] as? Int,
               let pid = node["idProduct"] as? Int {
                let deviceClass = node["bDeviceClass"] as? Int ?? 0
                let locationID = node["locationID"] as? Int ?? 0
                let name = (node["USB Product Name"] as? String)
                    ?? (node["kUSBProductString"] as? String)
                    ?? (node["IORegistryEntryName"] as? String)
                    ?? "USB Serial Device"

                let descendantSerial = findSerialDescendantInfo(in: children)
                let isKnownBridgeVID = (vid == 0x1A86 || vid == 0x0403 || vid == 0x10C4 || vid == 0x067B)
                let hasSerialName = name.localizedCaseInsensitiveContains("serial")
                    || name.localizedCaseInsensitiveContains("uart")
                    || name.localizedCaseInsensitiveContains("dsp")
                    || name.localizedCaseInsensitiveContains("jbl")

                if deviceClass != 9 && (isKnownBridgeVID || hasSerialName || descendantSerial.calloutDevice != nil) {
                    let key = "\(vid):\(pid):\(locationID):\(descendantSerial.calloutDevice ?? "")"
                    if seenKeys.insert(key).inserted {
                        let bcd = node["bcdDevice"] as? Int ?? 0
                        devices.append(USBSerialDeviceInfo(
                            name: name,
                            vendorID: String(format: "0x%04X", vid),
                            productID: String(format: "0x%04X", pid),
                            bcdDevice: String(format: "0x%04X", bcd),
                            driverMatched: descendantSerial.driverLabel ?? "Unbound USB Device (no serial driver matched)",
                            driverBundleID: descendantSerial.bundleID,
                            calloutDevice: descendantSerial.calloutDevice
                        ))
                    }
                }
            }
            if !children.isEmpty {
                collectUSBSerialDevices(in: children, seenKeys: &seenKeys, into: &devices)
            }
        }
    }

    private static func findSerialDescendantInfo(in nodes: [[String: Any]]) -> (driverLabel: String?, bundleID: String?, calloutDevice: String?) {
        var foundDriver: String?
        var foundBundle: String?
        var foundCallout: String?

        func walk(_ list: [[String: Any]]) {
            for item in list {
                let entryName = item["IORegistryEntryName"] as? String ?? ""
                let ioClass = item["IOClass"] as? String ?? ""
                let bundleID = item["CFBundleIdentifier"] as? String
                let userServer = item["IOUserServerName"] as? String

                if ioClass == "IOSerialBSDClient", let callout = item["IOCalloutDevice"] as? String {
                    foundCallout = callout
                }

                if foundDriver == nil {
                    if entryName.localizedCaseInsensitiveContains("AppleUSBCHCOM") || bundleID == "com.apple.DriverKit-AppleUSBCHCOM" {
                        foundDriver = "AppleUSBCHCOM (DriverKit CH340)"
                        foundBundle = bundleID ?? userServer
                    } else if entryName.localizedCaseInsensitiveContains("CH34x") || (bundleID?.localizedCaseInsensitiveContains("wch") == true) {
                        foundDriver = "\(entryName.isEmpty ? "CH34xVCPDriver" : entryName) (WCH DriverKit)"
                        foundBundle = bundleID ?? userServer
                    } else if ioClass == "IOUserSerial" {
                        foundDriver = "\(entryName.isEmpty ? "IOUserSerial" : entryName) (DriverKit Serial)"
                        foundBundle = bundleID ?? userServer
                    } else if let bundleID,
                              bundleID != "com.apple.driver.usb.AppleUSBHostCompositeDevice",
                              bundleID != "com.apple.iokit.IOSerialFamily",
                              !bundleID.contains("UserClient"),
                              (bundleID.localizedCaseInsensitiveContains("serial")
                                || bundleID.localizedCaseInsensitiveContains("ftdi")
                                || bundleID.localizedCaseInsensitiveContains("silabs")
                                || bundleID.localizedCaseInsensitiveContains("prolific")) {
                        foundDriver = entryName.isEmpty ? ioClass : entryName
                        foundBundle = bundleID
                    }
                }

                if let kids = item["IORegistryEntryChildren"] as? [[String: Any]], !kids.isEmpty {
                    walk(kids)
                }
            }
        }

        walk(nodes)
        return (foundDriver, foundBundle, foundCallout)
    }

    private static func runCommand(_ launchPath: String, args: [String]) -> String {
        guard let data = runCommandData(launchPath, args: args) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private static func runCommandData(_ launchPath: String, args: [String]) -> Data? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: launchPath)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return data
        } catch {
            return nil
        }
    }
}
