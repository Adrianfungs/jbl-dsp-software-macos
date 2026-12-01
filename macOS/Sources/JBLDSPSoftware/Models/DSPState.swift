import AppKit
import Foundation
import SwiftUI

enum SpeakerOption: Int, CaseIterable, Identifiable {
    case notUsed = 0
    case flFull = 1
    case frFull = 2
    case center1 = 3
    case center2 = 4
    case flTw = 5
    case frTw = 6
    case flMr = 7
    case frMr = 8
    case flWf = 9
    case frWf = 10
    case rlFull = 11
    case rrFull = 12
    case rlTw = 13
    case rrTw = 14
    case rlMr = 15
    case rrMr = 16
    case rlWf = 17
    case rrWf = 18
    case sub1 = 19
    case sub2 = 20

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .notUsed: return "NOT USED"
        case .flFull: return "FL FULL"
        case .frFull: return "FR FULL"
        case .center1: return "CENTER1"
        case .center2: return "CENTER2"
        case .flTw: return "FL TW"
        case .frTw: return "FR TW"
        case .flMr: return "FL MR"
        case .frMr: return "FR MR"
        case .flWf: return "FL WF"
        case .frWf: return "FR WF"
        case .rlFull: return "RL FULL"
        case .rrFull: return "RR FULL"
        case .rlTw: return "RL TW"
        case .rrTw: return "RR TW"
        case .rlMr: return "RL MR"
        case .rrMr: return "RR MR"
        case .rlWf: return "RL WF"
        case .rrWf: return "RR WF"
        case .sub1: return "SUB1"
        case .sub2: return "SUB2"
        }
    }

    static let speakerPosArray: [UInt8] = [
        0, 2, 3, 1, 6, 2, 3, 2, 3, 2,
        3, 4, 5, 4, 5, 4, 5, 4, 5, 7, 8
    ]

    static let speakerTypeArray: [UInt8] = [
        0, 4, 4, 7, 8, 3, 3, 2, 2, 1,
        1, 4, 4, 3, 3, 2, 2, 1, 1, 6, 6
    ]

    var pos: UInt8 { Self.speakerPosArray[rawValue] }
    var type: UInt8 { Self.speakerTypeArray[rawValue] }

    static func from(pos: UInt8, type: UInt8) -> SpeakerOption {
        if pos == 0 || type == 0 { return .notUsed }
        for opt in allCases where opt.pos == pos && opt.type == type {
            return opt
        }
        return .notUsed
    }

    var defaultCrossover: (hiFreq: Int, hiSlope: Int, loFreq: Int, loSlope: Int) {
        switch type {
        case 1: return (200, 4, 800, 4)
        case 2: return (800, 4, 5000, 4)
        case 3: return (5000, 4, 20000, 0)
        case 6: return (20, 0, 200, 4)
        case 7, 8: return (200, 4, 20000, 0)
        default: return (20, 0, 20000, 0)
        }
    }
}

enum DelayUnit: Int, CaseIterable, Identifiable {
    case ms = 0
    case cm = 1
    case inch = 2

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .ms: return "ms"
        case .cm: return "cm"
        case .inch: return "inch"
        }
    }
}

enum InputSourceType: Int, CaseIterable, Identifiable {
    case low = 0
    case hi1 = 1
    case hi2 = 2
    case bluetooth = 3

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .low: return "LOW"
        case .hi1: return "HI1"
        case .hi2: return "HI2"
        case .bluetooth: return "BLUETOOTH"
        }
    }
}

enum SlopeOption: Int, CaseIterable, Identifiable {
    case off = 0, db6 = 1, db12 = 2, db18 = 3, db24 = 4, db30 = 5, db36 = 6, db42 = 7, db48 = 8
    var id: Int { rawValue }
    var label: String {
        rawValue == 0 ? "OFF" : "\(rawValue * 6)dB/Oct"
    }
}

struct DSPChannelState: Identifiable {
    let id: Int // 0..7
    var speakerIndex: Int = 0
    var speakerPos: UInt8 = 0
    var speakerType: UInt8 = 0
    var volGain: Double = 0.0 // -60.0 ... +6.0 dB
    var isMuted: Bool = false
    var phase180: Bool = false
    var isClipped: Bool = false
    var delayRaw: UInt16 = 0 // 0..1000 (0.00..10.00 ms; hardware wire units are 0.01 ms)
    var linkedChannel: Int? = nil // 0..7 partner
    var hiPassFreq: Int = 20
    var hiSlopeIndex: Int = 0
    var lowPassFreq: Int = 20000
    var lowSlopeIndex: Int = 0
    var freqs: [Int] = EQMath.defaultFreqs
    var gains: [Double] = [Double](repeating: 0.0, count: 31)
    var lastGains: [Double] = [Double](repeating: 0.0, count: 31)
    var qValues: [Double] = [Double](repeating: 3.0, count: 31)
    var isBypassEQ: Bool = false
    var showOverlayLine: Bool = false
    var mixerInputs: [Int] = [0, 0, 0, 0, 0, 0] // 0..100% for IN1..IN6

    var bitMask: UInt8 { UInt8(1 << id) }

    var channelColor: Color {
        switch id {
        case 0: return .green
        case 1: return .yellow
        case 2: return .blue
        case 3: return .cyan
        case 4: return Color(red: 1.0, green: 0.35, blue: 0.05)
        case 5: return .red
        case 6: return Color(red: 0.6, green: 0.85, blue: 0.2)
        default: return .teal
        }
    }

    var speakerOption: SpeakerOption {
        SpeakerOption(rawValue: speakerIndex) ?? .notUsed
    }

    mutating func setSpeaker(pos: UInt8, type: UInt8) {
        let opt = SpeakerOption.from(pos: pos, type: type)
        speakerPos = opt.pos
        speakerType = opt.type
        speakerIndex = opt.rawValue
    }

    mutating func setSpeakerOption(_ opt: SpeakerOption) {
        speakerPos = opt.pos
        speakerType = opt.type
        speakerIndex = opt.rawValue
    }

    mutating func resetEQ() {
        lastGains = gains
        gains = [Double](repeating: 0.0, count: 31)
        freqs = EQMath.defaultFreqs
        qValues = [Double](repeating: 3.0, count: 31)
        isBypassEQ = false
    }

    mutating func restoreEQ() {
        if !isBypassEQ {
            lastGains = gains
            gains = [Double](repeating: 0.0, count: 31)
            isBypassEQ = true
        } else {
            gains = lastGains
            isBypassEQ = false
        }
    }
}

struct PresetSlot: Identifiable {
    let id: Int // 1..10
    var exists: Bool = false
    var name: String
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case en = "English"
    case zh = "中文"
    var id: String { rawValue }
}

enum AdjustableBarTarget: Equatable, Hashable {
    case eqBand(Int)
    case channelGain(Int)
    case channelDelay(Int)
    case masterVolume
    case subVolume
    case mixer(outputCh: Int, inputIdx: Int)
}

@MainActor
final class DSPViewModel: ObservableObject {
    /// User-facing time delay range: 0.00 ... 10.00 ms (wire protocol uses 0.01 ms raw ticks: 0 ... 1000).
    static let maxDelayRaw = 1000
    static let maxDelayMs: Double = 10.0
    /// Physical distance-to-time ratios matching Windows JBL DSP Software (12.00 ms = 415.0 cm = 163.38 in).
    static let cmPerRaw: Double = 415.0 / 1200.0
    static let inchPerRaw: Double = 163.38 / 1200.0
    static let maxDelayCm: Double = (Double(maxDelayRaw) * cmPerRaw).rounded()     // 346 cm
    static let maxDelayInch: Double = (Double(maxDelayRaw) * inchPerRaw).rounded() // 136 in

    @Published var channels: [DSPChannelState] = (0..<8).map { DSPChannelState(id: $0) }
    @Published var selectedChannelIndex: Int = 0
    @Published var selectedEQBand: Int = 0
    @Published var activeBar: AdjustableBarTarget? = nil
    @Published var isParametricEQ: Bool = false

    @Published var masterVolume: Double = 0.0 // -60.0..+6.0
    @Published var isMasterMuted: Bool = false
    @Published var subVolume: Double = 0.0 // -60.0..+6.0
    @Published var gain40Hz: Int = 0
    @Published var inputSource: InputSourceType = .low
    /// Hardware HI/LOW input-level switch reported by MCU via 0x52 (`signalLevel`). Read-only on hardware.
    @Published var signalLevelRaw: Int = 0
    /// Internal audio input source mux reported by MCU via 0x03 (`inputSource`). `0` = Analog Main (HI/LOW).
    @Published var audioInputRouteRaw: Int = 0
    @Published var delayUnit: DelayUnit = .ms

    @Published var ampVoltage: Double = 0.0
    @Published var ampTemp: Int = 0
    @Published var ampOutput: Int = 0

    @Published var curSceneIndex: Int = 1 // 1..10
    @Published var sceneExistBitmask: UInt16 = 0
    @Published var presets: [PresetSlot] = (1...10).map { PresetSlot(id: $0, exists: false, name: "Preset \($0)") }

    @Published var powerOnDelaySec: Int = 0
    @Published var powerOffDelaySec: Int = 0

    @Published var mcuType: UInt8 = 2 // 2 = JBL DSP 4086
    @Published var mcuVersion: UInt8 = 0
    @Published var isConnected: Bool = false
    @Published var isSyncingParameters: Bool = false
    @Published var connectedPort: String? = nil
    @Published var availablePorts: [SerialPortInfo] = []
    @Published var statusMessage: String = "Disconnected (Offline Mode)"
    @Published var commLogs: [String] = []
    @Published var language: AppLanguage = .en
    @Published var driverReport: DriverDiagnosticReport = DriverDiagnostics.run()
    @Published var verboseSerialLog: Bool = false {
        didSet {
            serial.verboseRxLogging = verboseSerialLog
        }
    }

    private let serial = SerialPortManager()
    private static let logDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    private enum HandshakePhase {
        case idle
        case probingMcuInfo
        case awaitingLink
        case syncingStage(Int)
        case settlingEQ
        case synced
    }

    private var handshakePhase: HandshakePhase = .idle
    private var handshakeStage: Int = 0
    private var isDataReady: Bool = false
    private var probeTimer: Timer?
    private var handshakeRetryTimer: Timer?
    private var syncSettleTimer: Timer?
    private var syncSettleDeadline: Date?
    private var handshakeRetriesRemaining: Int = 0
    private var activePortsToProbe: [SerialPortInfo] = []
    private var probeIndex: Int = 0
    private var waitingForProbeReply: Bool = false

    var deviceModelName: String {
        switch mcuType {
        case 1: return "MSDP"
        case 3: return "DSP 2544"
        case 4: return "DSP 4425"
        default: return "DSP 4086"
        }
    }

    var activeChannelCount: Int {
        (mcuType == 1 || mcuType == 3 || mcuType == 4) ? 6 : 8
    }

    var activeInputCount: Int {
        (mcuType == 1 || mcuType == 3 || mcuType == 4) ? 4 : 6
    }

    /// Matches HaokeSet.Model.GlobalDevice::set_InputSrcNo in Windows JBL DSP Software.exe.
    /// DSP 2544 / 4425 show "LOW" or "HI"; DSP 4086 shows "LOW", "HI1", or "HI2".
    var inputLevelDisplayLabel: String {
        switch signalLevelRaw {
        case 0:
            return "LOW"
        case 1:
            return (mcuType == 3 || mcuType == 4) ? "HI" : "HI1"
        default:
            return (mcuType == 3 || mcuType == 4) ? "HI" : "HI2"
        }
    }

    func setOfflineModel(_ type: UInt8) {
        guard !isConnected else { return }
        mcuType = type
        if selectedChannelIndex >= activeChannelCount {
            selectedChannelIndex = 0
        }
        sanitizeActiveBarForActiveModel()
        applyDefaultSpeakerLayout(empty: false)
    }

    private func sanitizeActiveBarForActiveModel() {
        switch activeBar {
        case .channelGain(let ch), .channelDelay(let ch):
            if ch >= activeChannelCount { activeBar = nil }
        case .mixer(let outCh, let inIdx):
            if outCh >= activeChannelCount || inIdx >= activeInputCount { activeBar = nil }
        default:
            break
        }
    }

    init() {
        applyDefaultSpeakerLayout(empty: false)
        setupSerialCallbacks()
        refreshPortsAndDriver()
    }

    private func setupSerialCallbacks() {
        serial.onRawLog = { [weak self] msg in
            Task { @MainActor in
                self?.appendLog(msg)
            }
        }
        serial.onFramesReceived = { [weak self] frames in
            Task { @MainActor in
                guard let self else { return }
                for frame in frames {
                    self.handleIncomingFrame(frame)
                }
            }
        }
        serial.onDisconnect = { [weak self] reason in
            Task { @MainActor in
                guard let self else { return }
                self.stopAllConnectionTimers()
                self.handshakePhase = .idle
                self.handshakeStage = 0
                self.isDataReady = false
                self.isConnected = false
                self.isSyncingParameters = false
                self.connectedPort = nil
                self.statusMessage = reason
                self.appendLog(reason)
            }
        }
    }

    func appendLog(_ line: String) {
        commLogs.append("[\(Self.logDateFormatter.string(from: Date()))] \(line)")
        if commLogs.count > 200 {
            commLogs.removeFirst(commLogs.count - 200)
        }
    }

    func refreshPortsAndDriver() {
        driverReport = DriverDiagnostics.run()
        availablePorts = driverReport.serialPorts
    }

    // MARK: - Connection & Handshake

    func autoConnect() {
        refreshPortsAndDriver()
        let candidates = availablePorts.sorted { a, b in
            if a.isLikelyCH340 != b.isLikelyCH340 { return a.isLikelyCH340 }
            return a.path < b.path
        }
        guard !candidates.isEmpty else {
            statusMessage = "No USB-Serial ports found. Check USB Driver."
            appendLog("Auto-connect: no /dev/cu.* USB serial ports found.")
            return
        }
        activePortsToProbe = candidates
        probeIndex = 0
        tryNextProbePort()
    }

    func connectToPort(_ path: String) {
        stopAllConnectionTimers()
        waitingForProbeReply = false
        startPortConnection(path)
    }

    private func startPortConnection(_ path: String) {
        do {
            isConnected = false
            isSyncingParameters = false
            isDataReady = false
            handshakeStage = 0
            handshakePhase = .probingMcuInfo
            try serial.openPort(path: path)
            connectedPort = path
            statusMessage = "Probing \(path)..."
            sendCommand(.getMcuInfo, payload: [0x00, 0x01])
            scheduleHandshakeRetry(interval: 0.7, maxRetries: 2) { [weak self] in
                guard let self else { return }
                if case .probingMcuInfo = self.handshakePhase {
                    self.sendCommand(.getMcuInfo, payload: [0x00, 0x01])
                }
            }
        } catch {
            handshakePhase = .idle
            statusMessage = error.localizedDescription
            appendLog(error.localizedDescription)
        }
    }

    func disconnect() {
        stopAllConnectionTimers()
        if isConnected {
            sendCommand(.linkComplete, payload: [0x00, 0x00])
        }
        serial.closePort(waitForCleanup: true)
        handshakePhase = .idle
        handshakeStage = 0
        isConnected = false
        isSyncingParameters = false
        isDataReady = false
        connectedPort = nil
        statusMessage = "Disconnected (Offline Mode)"
    }

    private func tryNextProbePort() {
        stopAllConnectionTimers()
        guard probeIndex < activePortsToProbe.count else {
            serial.closePort(waitForCleanup: true)
            handshakePhase = .idle
            connectedPort = nil
            statusMessage = "No JBL DSP device responded (Offline Mode)"
            return
        }
        let port = activePortsToProbe[probeIndex]
        probeIndex += 1
        waitingForProbeReply = true
        startPortConnection(port.path)
        probeTimer = Timer.scheduledTimer(withTimeInterval: 1.8, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.waitingForProbeReply, !self.isConnected else { return }
                if case .probingMcuInfo = self.handshakePhase {
                    self.appendLog("Timeout on \(port.path), trying next port...")
                    self.tryNextProbePort()
                }
            }
        }
    }

    private func stopProbeTimer() {
        probeTimer?.invalidate()
        probeTimer = nil
        waitingForProbeReply = false
    }

    private func stopHandshakeRetryTimer() {
        handshakeRetryTimer?.invalidate()
        handshakeRetryTimer = nil
        handshakeRetriesRemaining = 0
    }

    private func stopSyncSettleTimer() {
        syncSettleTimer?.invalidate()
        syncSettleTimer = nil
        syncSettleDeadline = nil
    }

    private func stopAllConnectionTimers() {
        stopProbeTimer()
        stopHandshakeRetryTimer()
        stopSyncSettleTimer()
    }

    private func scheduleHandshakeRetry(interval: TimeInterval, maxRetries: Int, action: @escaping @MainActor () -> Void) {
        stopHandshakeRetryTimer()
        handshakeRetriesRemaining = maxRetries
        handshakeRetryTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self else {
                    timer.invalidate()
                    return
                }
                guard self.handshakeRetriesRemaining > 0 else {
                    timer.invalidate()
                    self.handshakeRetryTimer = nil
                    if !self.isConnected {
                        self.statusMessage = "DSP did not respond on \(self.connectedPort ?? "port")"
                        self.appendLog("Handshake timed out waiting for DSP response.")
                    }
                    return
                }
                self.handshakeRetriesRemaining -= 1
                action()
            }
        }
    }

    private func requestSyncStage(_ stage: Int, delay: TimeInterval) {
        handshakePhase = .syncingStage(stage)
        handshakeStage = stage
        stopHandshakeRetryTimer()
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, case .syncingStage(let current) = self.handshakePhase, current == stage else { return }
            self.sendCommand(.requestParameter, payload: [0x00, UInt8(stage)])
            self.scheduleHandshakeRetry(interval: 1.0, maxRetries: 3) { [weak self] in
                guard let self, case .syncingStage(let cur) = self.handshakePhase, cur == stage else { return }
                self.sendCommand(.requestParameter, payload: [0x00, UInt8(stage)])
            }
        }
    }

    private func touchSyncSettleTimer() {
        guard case .settlingEQ = handshakePhase else { return }
        if syncSettleDeadline == nil {
            syncSettleDeadline = Date().addingTimeInterval(2.8)
        }
        syncSettleTimer?.invalidate()
        let remainingDeadline = max(0.05, syncSettleDeadline?.timeIntervalSinceNow ?? 0.5)
        let waitInterval = min(0.45, remainingDeadline)
        syncSettleTimer = Timer.scheduledTimer(withTimeInterval: waitInterval, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.finishInitialParameterSync()
            }
        }
    }

    private func finishInitialParameterSync() {
        stopHandshakeRetryTimer()
        stopSyncSettleTimer()
        guard case .settlingEQ = handshakePhase else { return }
        handshakePhase = .synced
        handshakeStage = 4
        isDataReady = true
        isSyncingParameters = false
        statusMessage = "Connected (\(deviceModelName) v\(mcuVersion)) — Synced"
        appendLog("Parameter sync completed (\(deviceModelName) v\(mcuVersion)).")
    }

    private func sendCommand(_ cmd: DSPCommand, payload: [UInt8]) {
        guard serial.isOpen else { return }
        serial.send(DSPFraming.encode(cmd, payload: payload))
    }

    // MARK: - Incoming Frame Dispatch (1:1 with XiongQiDSPToolDll.dll ProcessDispathData)

    private func handleIncomingFrame(_ frame: DSPFrame) {
        let p = frame.payload
        guard let cmd = DSPCommand(rawValue: frame.command) else {
            if isBenignSyncMarker(frame.command) {
                if frame.command == 0x31 {
                    touchSyncSettleTimer()
                }
            } else {
                appendLog(String(format: "Unknown cmd 0x%02X len=%d", frame.command, p.count))
            }
            return
        }

        switch cmd {
        case .mcuVersion:
            guard p.count >= 2 else { return }
            let detectedType = p[0] == 0 ? UInt8(1) : p[0]
            if mcuType != detectedType { mcuType = detectedType }
            if mcuVersion != p[1] { mcuVersion = p[1] }
            if activeChannelCount == 6 {
                channels[6].setSpeakerOption(.notUsed)
                channels[7].setSpeakerOption(.notUsed)
                if selectedChannelIndex >= 6 {
                    selectedChannelIndex = 0
                }
                sanitizeActiveBarForActiveModel()
            }
            stopProbeTimer()
            if case .probingMcuInfo = handshakePhase, !isConnected {
                handshakePhase = .awaitingLink
                appendLog("Detected \(deviceModelName) v\(mcuVersion) (type=\(mcuType))")
                statusMessage = "Found \(deviceModelName) v\(mcuVersion), linking..."
                sendCommand(.linkComplete, payload: [0x00, 0x01])
                scheduleHandshakeRetry(interval: 0.8, maxRetries: 3) { [weak self] in
                    guard let self, case .awaitingLink = self.handshakePhase else { return }
                    self.sendCommand(.linkComplete, payload: [0x00, 0x01])
                }
            }
        case .linkComplete:
            guard p.count >= 1 else { return }
            let linkByte = p.count >= 2 ? p[1] : p[0]
            let linked = (linkByte & 0x01) != 0
            if linked && !isConnected {
                stopHandshakeRetryTimer()
                isConnected = true
                isSyncingParameters = true
                isDataReady = false
                statusMessage = "Connected (\(deviceModelName) v\(mcuVersion)) — Syncing..."
                appendLog("Linked with \(deviceModelName) v\(mcuVersion)")
                requestSyncStage(1, delay: 0.15)
            } else if !linked {
                stopAllConnectionTimers()
                handshakePhase = .idle
                isConnected = false
                isSyncingParameters = false
                isDataReady = false
                statusMessage = "Disconnected"
            }
        case .requestParameter:
            guard p.count >= 1 else { return }
            let stage = Int(p.count >= 2 ? p[1] : p[0])
            guard case .syncingStage(let expected) = handshakePhase, stage == expected else { return }
            stopHandshakeRetryTimer()
            switch stage {
            case 1:
                requestSyncStage(2, delay: 0.12)
            case 2:
                requestSyncStage(3, delay: 0.25)
            case 3:
                requestSyncStage(4, delay: 0.40)
            case 4:
                handshakePhase = .settlingEQ
                handshakeStage = 4
                syncSettleDeadline = Date().addingTimeInterval(2.8)
                touchSyncSettleTimer()
            default:
                break
            }
        case .mainVolume:
            let raw = p.count >= 2 ? p[1] : p.first
            if let v = raw {
                let db = Double(v) / 2.0 - 60.0
                if masterVolume != db { masterVolume = db }
            }
        case .muteState:
            let raw = p.count >= 2 ? p[1] : p.first
            if let v = raw {
                let muted = (v != 0)
                if isMasterMuted != muted { isMasterMuted = muted }
            }
        case .subLevel:
            let raw = p.count >= 2 ? p[1] : p.first
            if let v = raw {
                let db = Double(v) / 2.0 - 60.0
                if subVolume != db { subVolume = db }
            }
        case .inputSource:
            // 0x03 is the internal audio routing source (0 = Analog HI/LOW main input).
            // Never overwrite the hardware HI/LOW switch status (0x52) with 0x03.
            let raw = p.count >= 2 ? p[1] : p.first
            if let v = raw, audioInputRouteRaw != Int(v) {
                audioInputRouteRaw = Int(v)
            }
        case .signalLevel:
            // 0x52 is the read-only physical HI/LOW input-level switch reported by the amplifier.
            let raw = p.count >= 2 ? p[1] : p.first
            if let v = raw {
                let level = Int(v)
                if signalLevelRaw != level {
                    signalLevelRaw = level
                }
                if let src = InputSourceType(rawValue: level), inputSource != src {
                    inputSource = src
                }
            }
        case .gain40Hz:
            let raw = p.count >= 2 ? p[1] : p.first
            if let v = raw, gain40Hz != Int(v) {
                gain40Hz = Int(v)
            }
        case .clip:
            let raw = p.count >= 2 ? p[1] : p.first
            if let mask = raw {
                for ch in 0..<8 {
                    let clipped = (mask & UInt8(1 << ch)) != 0
                    if channels[ch].isClipped != clipped {
                        channels[ch].isClipped = clipped
                    }
                }
            }
        case .ampStatus:
            guard p.count >= 3 else { return }
            let v = Double(p[0]) / 10.0
            let o = Int(p[1])
            let t = Int(Int8(bitPattern: p[2]))
            if ampVoltage != v { ampVoltage = v }
            if ampOutput != o { ampOutput = o }
            if ampTemp != t { ampTemp = t }
        case .speakerAssign:
            let count = min(8, p.count / 2)
            for ch in 0..<count {
                channels[ch].setSpeaker(pos: p[ch * 2], type: p[ch * 2 + 1])
            }
        case .analogInputPercent:
            guard p.count >= 7 else { return }
            let inputs = (1...6).map { Int(p[$0]) }
            for ch in channelsForMask(p[0]) where channels[ch].mixerInputs != inputs {
                channels[ch].mixerInputs = inputs
            }
        case .chEqState:
            guard p.count >= 8 else { return }
            let chMask = p[0]
            let band = Int(p[1]) + 20 // 1..10 -> 21..30
            let freq = (Int(p[2]) << 8) | Int(p[3])
            let gain = Double(((Int(p[4]) << 8) | Int(p[5])) - 150) / 10.0
            let q = Double(p[7]) / 10.0
            applyReceivedEQ(chMask: chMask, bandIndex: band, freq: freq, gain: gain, q: q)
            touchSyncSettleTimer()
        case .inEqState:
            guard p.count >= 8 else { return }
            let chMask = p[0]
            let band = Int(p[1]) - 1 // 1..21 -> 0..20
            let freq = (Int(p[2]) << 8) | Int(p[3])
            let gain = Double(((Int(p[4]) << 8) | Int(p[5])) - 150) / 10.0
            let q = Double(p[7]) / 10.0
            applyReceivedEQ(chMask: chMask, bandIndex: band, freq: freq, gain: gain, q: q)
            touchSyncSettleTimer()
        case .copyParameter:
            guard p.count >= 1 else { return }
            let mask = p[0]
            for ch in stride(from: 0, to: 8, by: 2) {
                let linked = ((mask & UInt8(1 << ch)) != 0) && ((mask & UInt8(1 << (ch + 1))) != 0)
                channels[ch].linkedChannel = linked ? (ch + 1) : nil
                channels[ch + 1].linkedChannel = linked ? ch : nil
            }
        case .hiSlope:
            guard p.count >= 3 else { return }
            let val = Int(p[2])
            for ch in channelsForMask(p[0]) where channels[ch].hiSlopeIndex != val {
                channels[ch].hiSlopeIndex = val
            }
        case .hiFreq:
            guard p.count >= 3 else { return }
            let f = (Int(p[1]) << 8) | Int(p[2])
            for ch in channelsForMask(p[0]) where channels[ch].hiPassFreq != f {
                channels[ch].hiPassFreq = f
            }
        case .loSlope:
            guard p.count >= 3 else { return }
            let val = Int(p[2])
            for ch in channelsForMask(p[0]) where channels[ch].lowSlopeIndex != val {
                channels[ch].lowSlopeIndex = val
            }
        case .loFreq:
            guard p.count >= 3 else { return }
            let f = (Int(p[1]) << 8) | Int(p[2])
            for ch in channelsForMask(p[0]) where channels[ch].lowPassFreq != f {
                channels[ch].lowPassFreq = f
            }
        case .chAllSlope:
            guard p.count >= 7 else { return }
            let ch = Int(p[0]) - 1
            if ch >= 0 && ch < 8 {
                let hp = (Int(p[1]) << 8) | Int(p[2])
                let lp = (Int(p[3]) << 8) | Int(p[4])
                let hs = Int(p[5])
                let ls = Int(p[6])
                if channels[ch].hiPassFreq != hp { channels[ch].hiPassFreq = hp }
                if channels[ch].lowPassFreq != lp { channels[ch].lowPassFreq = lp }
                if channels[ch].hiSlopeIndex != hs { channels[ch].hiSlopeIndex = hs }
                if channels[ch].lowSlopeIndex != ls { channels[ch].lowSlopeIndex = ls }
            }
        case .chMuteState:
            guard p.count >= 3 else { return }
            let muted = (p[2] != 0)
            for ch in channelsForMask(p[0]) where channels[ch].isMuted != muted {
                channels[ch].isMuted = muted
            }
        case .phase180:
            guard p.count >= 3 else { return }
            let ph = (p[2] != 0)
            for ch in channelsForMask(p[0]) where channels[ch].phase180 != ph {
                channels[ch].phase180 = ph
            }
        case .delay:
            guard p.count >= 3 else { return }
            let d = (UInt16(p[1]) << 8) | UInt16(p[2])
            for ch in channelsForMask(p[0]) where channels[ch].delayRaw != d {
                channels[ch].delayRaw = d
            }
        case .ch1Level, .ch2Level, .ch3Level, .ch4Level, .ch5Level, .ch6Level, .ch7Level, .ch8Level:
            let raw = p.count >= 2 ? p[1] : p.first
            if let v = raw {
                let idx = Int(cmd.rawValue - DSPCommand.ch1Level.rawValue)
                if idx >= 0 && idx < 8 {
                    let newGain = Double(v) / 2.0 - 60.0
                    if channels[idx].volGain != newGain {
                        channels[idx].volGain = newGain
                    }
                }
            }
        case .managerPreset:
            if p.count >= 2 {
                curSceneIndex = max(1, min(10, Int(p[1])))
                if isDataReady {
                    isSyncingParameters = false
                }
            }
        case .savePreset:
            setSceneExists(curSceneIndex, exists: true)
            isSyncingParameters = false
        case .deletePreset:
            setSceneExists(curSceneIndex, exists: false)
            isSyncingParameters = false
        case .curScene:
            if p.count >= 2 {
                sceneExistBitmask = (UInt16(p[0]) << 8) | UInt16(p[1])
                updatePresetExistence()
            }
        case .sceneName:
            if p.count >= 2 {
                let idx = Int(p[0]) - 1
                if idx >= 0 && idx < 10 {
                    let nameData = Data(p[1...]).prefix(while: { $0 != 0 })
                    if let name = String(data: nameData, encoding: .utf8) ?? String(data: nameData, encoding: .ascii), !name.isEmpty {
                        presets[idx].name = name
                    }
                }
            }
        case .powerOnTime:
            if p.count >= 2 { powerOnDelaySec = (Int(p[0]) << 8) | Int(p[1]) }
        case .powerOffTime:
            if p.count >= 2 { powerOffDelaySec = (Int(p[0]) << 8) | Int(p[1]) }
        case .resetToFactory:
            isSyncingParameters = false
        default:
            break
        }
    }

    // Also swallow MCU sync progress markers (0x30 / 0x31) in unknown-cmd guard without polluting logs.
    private func isBenignSyncMarker(_ command: UInt8) -> Bool {
        command == 0x30 || command == 0x31
    }

    private func channelsForMask(_ mask: UInt8) -> [Int] {
        // Also handle 1-based scalar index fallback if only bitmask used
        var res: [Int] = []
        for ch in 0..<8 where (mask & UInt8(1 << ch)) != 0 {
            res.append(ch)
        }
        return res
    }

    private func applyReceivedEQ(chMask: UInt8, bandIndex: Int, freq: Int, gain: Double, q: Double) {
        guard bandIndex >= 0 && bandIndex < 31 else { return }
        let clampedFreq = min(max(20, freq), 20000)
        let clampedGain = min(max(-15.0, gain), 10.0)
        let clampedQ = min(max(0.1, q), 9.0)
        for ch in channelsForMask(chMask) {
            if channels[ch].freqs[bandIndex] != clampedFreq {
                channels[ch].freqs[bandIndex] = clampedFreq
            }
            if channels[ch].gains[bandIndex] != clampedGain {
                channels[ch].gains[bandIndex] = clampedGain
            }
            if channels[ch].qValues[bandIndex] != clampedQ {
                channels[ch].qValues[bandIndex] = clampedQ
            }
            if clampedGain != 0.0 && channels[ch].isBypassEQ {
                channels[ch].isBypassEQ = false
            }
        }
    }

    // MARK: - Outgoing User Actions

    func setMasterVolume(_ db: Double) {
        let clamped = min(max(-60.0, (db * 2.0).rounded() / 2.0), 6.0)
        masterVolume = clamped
        let raw = UInt8(min(max(0, Int(((60.0 + clamped) * 2.0).rounded())), 132))
        sendCommand(.mainVolume, payload: [0x00, raw])
    }

    func toggleMasterMute() {
        isMasterMuted.toggle()
        sendCommand(.muteState, payload: [0x00, isMasterMuted ? 1 : 0])
    }

    func setSubVolume(_ db: Double) {
        let clamped = min(max(-60.0, (db * 2.0).rounded() / 2.0), 6.0)
        subVolume = clamped
        let raw = UInt8(min(max(0, Int(((60.0 + clamped) * 2.0).rounded())), 132))
        sendCommand(.subLevel, payload: [0x00, raw])
    }

    /// Restores the internal DSP audio input routing (0x03) back to Analog Main (0x00),
    /// which carries both HI-level and LOW-level inputs according to the amplifier's physical switch.
    func restoreAnalogAudioInput() {
        audioInputRouteRaw = 0
        sendCommand(.inputSource, payload: [0x00, 0x00])
        appendLog("Restored audio input routing to Analog Main (cmd 0x03 = 0x00).")
    }

    func setChannelGain(_ ch: Int, db: Double) {
        let clamped = min(max(-60.0, (db * 2.0).rounded() / 2.0), 6.0)
        channels[ch].volGain = clamped
        let raw = UInt8(min(max(0, Int(((60.0 + clamped) * 2.0).rounded())), 132))
        let cmd = DSPCommand(rawValue: DSPCommand.ch1Level.rawValue + UInt8(ch))!
        sendCommand(cmd, payload: [0x00, raw])
        if let partner = channels[ch].linkedChannel {
            channels[partner].volGain = clamped
            let pCmd = DSPCommand(rawValue: DSPCommand.ch1Level.rawValue + UInt8(partner))!
            sendCommand(pCmd, payload: [0x00, raw])
        }
    }

    func toggleChannelMute(_ ch: Int) {
        let next = !channels[ch].isMuted
        channels[ch].isMuted = next
        sendCommand(.chMuteState, payload: [channels[ch].bitMask, 0x00, next ? 1 : 0])
        if let partner = channels[ch].linkedChannel {
            channels[partner].isMuted = next
            sendCommand(.chMuteState, payload: [channels[partner].bitMask, 0x00, next ? 1 : 0])
        }
    }

    func toggleChannelPhase(_ ch: Int) {
        let next = !channels[ch].phase180
        channels[ch].phase180 = next
        sendCommand(.phase180, payload: [channels[ch].bitMask, 0x00, next ? 1 : 0])
    }

    var maxDelayDisplay: Double {
        switch delayUnit {
        case .ms: return Self.maxDelayMs
        case .cm: return Self.maxDelayCm
        case .inch: return Self.maxDelayInch
        }
    }

    var delayStep: Double {
        switch delayUnit {
        case .ms: return 0.01
        case .cm: return 1.0
        case .inch: return 1.0
        }
    }

    var delayCoarseStep: Double {
        switch delayUnit {
        case .ms: return 0.10
        case .cm: return 10.0
        case .inch: return 5.0
        }
    }

    var delayUnitSuffix: String {
        switch delayUnit {
        case .ms: return " ms"
        case .cm: return " cm"
        case .inch: return " in"
        }
    }

    func setChannelDelay(_ ch: Int, displayValue: Double) {
        let rawInt: Int
        switch delayUnit {
        case .ms:
            rawInt = Int((displayValue * 100.0).rounded())
        case .cm:
            rawInt = Int((displayValue / Self.cmPerRaw).rounded())
        case .inch:
            rawInt = Int((displayValue / Self.inchPerRaw).rounded())
        }
        let raw = UInt16(min(max(0, rawInt), Self.maxDelayRaw))
        guard channels[ch].delayRaw != raw else { return }
        channels[ch].delayRaw = raw
        sendCommand(.delay, payload: [channels[ch].bitMask, UInt8((raw >> 8) & 0xFF), UInt8(raw & 0xFF)])
    }

    func delayDisplayValue(for raw: UInt16) -> Double {
        switch delayUnit {
        case .ms: return Double(raw) / 100.0
        case .cm: return (Double(raw) * Self.cmPerRaw).rounded()
        case .inch: return (Double(raw) * Self.inchPerRaw).rounded()
        }
    }

    func formattedDelay(for raw: UInt16) -> String {
        switch delayUnit {
        case .ms: return String(format: "%.2f ms", Double(raw) / 100.0)
        case .cm: return "\(Int(delayDisplayValue(for: raw))) cm"
        case .inch: return "\(Int(delayDisplayValue(for: raw))) in"
        }
    }

    func activateBar(_ target: AdjustableBarTarget, resignTextFocus: Bool = true) {
        if resignTextFocus,
           let window = NSApp.keyWindow,
           let responder = window.firstResponder,
           responder is NSTextView || responder is NSTextField {
            window.makeFirstResponder(nil)
        }
        if case .eqBand(let band) = target, band >= 0 && band < 31 {
            if selectedEQBand != band {
                selectedEQBand = band
            }
        }
        if activeBar != target {
            activeBar = target
        }
    }

    func handleArrowKey(_ direction: ArrowDirection, shift: Bool, inMixerSheet: Bool) -> Bool {
        if inMixerSheet {
            guard case .mixer(let outCh, let inIdx) = activeBar,
                  outCh >= 0, outCh < activeChannelCount,
                  inIdx >= 0, inIdx < activeInputCount else {
                return false
            }
            let delta = shift ? 5 : 1
            let current = channels[outCh].mixerInputs[inIdx]
            switch direction {
            case .up, .right:
                setMixerValue(outputCh: outCh, inputIdx: inIdx, value: current + delta)
            case .down, .left:
                setMixerValue(outputCh: outCh, inputIdx: inIdx, value: current - delta)
            }
            return true
        }

        guard let target = activeBar else { return false }
        switch target {
        case .eqBand(let band):
            guard band >= 0 && band < 31, selectedChannelIndex < activeChannelCount else { return false }
            let ch = selectedChannelIndex
            switch direction {
            case .up:
                let step = shift ? 1.0 : 0.1
                let cur = channels[ch].isBypassEQ ? 0.0 : channels[ch].gains[band]
                updateEQBand(ch: ch, band: band, gain: cur + step)
            case .down:
                let step = shift ? 1.0 : 0.1
                let cur = channels[ch].isBypassEQ ? 0.0 : channels[ch].gains[band]
                updateEQBand(ch: ch, band: band, gain: cur - step)
            case .left:
                let prev = max(0, band - 1)
                selectedEQBand = prev
                activeBar = .eqBand(prev)
            case .right:
                let next = min(30, band + 1)
                selectedEQBand = next
                activeBar = .eqBand(next)
            }
            return true

        case .channelGain(let ch):
            guard ch >= 0 && ch < activeChannelCount else { return false }
            let step = shift ? 2.0 : 0.5
            switch direction {
            case .up, .right:
                setChannelGain(ch, db: channels[ch].volGain + step)
            case .down, .left:
                setChannelGain(ch, db: channels[ch].volGain - step)
            }
            return true

        case .channelDelay(let ch):
            guard ch >= 0 && ch < activeChannelCount else { return false }
            let step = shift ? delayCoarseStep : delayStep
            let cur = min(delayDisplayValue(for: channels[ch].delayRaw), maxDelayDisplay)
            switch direction {
            case .up, .right:
                setChannelDelay(ch, displayValue: cur + step)
            case .down, .left:
                setChannelDelay(ch, displayValue: cur - step)
            }
            return true

        case .masterVolume:
            let step = shift ? 2.0 : 0.5
            switch direction {
            case .up, .right:
                setMasterVolume(min(0.0, masterVolume + step))
            case .down, .left:
                setMasterVolume(max(-60.0, masterVolume - step))
            }
            return true

        case .subVolume:
            let step = shift ? 2.0 : 0.5
            switch direction {
            case .up, .right:
                setSubVolume(min(0.0, subVolume + step))
            case .down, .left:
                setSubVolume(max(-60.0, subVolume - step))
            }
            return true

        case .mixer:
            return false
        }
    }

    func setChannelSpeaker(_ ch: Int, option: SpeakerOption) {
        channels[ch].setSpeakerOption(option)
        let def = option.defaultCrossover
        channels[ch].hiPassFreq = def.hiFreq
        channels[ch].hiSlopeIndex = def.hiSlope
        channels[ch].lowPassFreq = def.loFreq
        channels[ch].lowSlopeIndex = def.loSlope

        var assignPayload: [UInt8] = []
        for i in 0..<activeChannelCount {
            assignPayload.append(channels[i].speakerPos)
            assignPayload.append(channels[i].speakerType)
        }
        sendCommand(.speakerAssign, payload: assignPayload)
    }

    func setCrossover(ch: Int, hiFreq: Int? = nil, hiSlope: Int? = nil, loFreq: Int? = nil, loSlope: Int? = nil) {
        var mask = channels[ch].bitMask
        if let partner = channels[ch].linkedChannel {
            mask |= channels[partner].bitMask
        }

        if let f = hiFreq {
            let clamped = min(max(20, f), 20000)
            channels[ch].hiPassFreq = clamped
            if let p = channels[ch].linkedChannel { channels[p].hiPassFreq = clamped }
            sendCommand(.hiFreq, payload: [mask, UInt8((clamped >> 8) & 0xFF), UInt8(clamped & 0xFF)])
        }
        if let s = hiSlope {
            let clamped = min(max(0, s), 8)
            channels[ch].hiSlopeIndex = clamped
            if let p = channels[ch].linkedChannel { channels[p].hiSlopeIndex = clamped }
            sendCommand(.hiSlope, payload: [mask, 0x00, UInt8(clamped)])
        }
        if let f = loFreq {
            let clamped = min(max(20, f), 20000)
            channels[ch].lowPassFreq = clamped
            if let p = channels[ch].linkedChannel { channels[p].lowPassFreq = clamped }
            sendCommand(.loFreq, payload: [mask, UInt8((clamped >> 8) & 0xFF), UInt8(clamped & 0xFF)])
        }
        if let s = loSlope {
            let clamped = min(max(0, s), 8)
            channels[ch].lowSlopeIndex = clamped
            if let p = channels[ch].linkedChannel { channels[p].lowSlopeIndex = clamped }
            sendCommand(.loSlope, payload: [mask, 0x00, UInt8(clamped)])
        }
    }

    func updateEQBand(ch: Int, band: Int, freq: Int? = nil, gain: Double? = nil, q: Double? = nil) {
        guard band >= 0 && band < 31 else { return }
        if let f = freq {
            let c = min(max(20, f), 20000)
            channels[ch].freqs[band] = c
            if let p = channels[ch].linkedChannel { channels[p].freqs[band] = c }
        }
        if let g = gain {
            let c = min(max(-15.0, (g * 10.0).rounded() / 10.0), 10.0)
            channels[ch].gains[band] = c
            if let p = channels[ch].linkedChannel { channels[p].gains[band] = c }
        }
        if let qVal = q {
            let c = min(max(0.1, (qVal * 10.0).rounded() / 10.0), 9.0)
            channels[ch].qValues[band] = c
            if let p = channels[ch].linkedChannel { channels[p].qValues[band] = c }
        }
        channels[ch].isBypassEQ = false
        if let p = channels[ch].linkedChannel { channels[p].isBypassEQ = false }

        var mask = channels[ch].bitMask
        if let p = channels[ch].linkedChannel { mask |= channels[p].bitMask }

        let fVal = channels[ch].freqs[band]
        let gRaw = min(max(0, Int((channels[ch].gains[band] * 10.0 + 150.0).rounded())), 300)
        let qRaw = UInt8(min(max(1, Int((channels[ch].qValues[band] * 10.0).rounded())), 100))

        if band < 21 {
            sendCommand(.inEqState, payload: [
                mask, UInt8(band + 1),
                UInt8((fVal >> 8) & 0xFF), UInt8(fVal & 0xFF),
                UInt8((gRaw >> 8) & 0xFF), UInt8(gRaw & 0xFF),
                0x07, qRaw, 0x01
            ])
        } else {
            sendCommand(.chEqState, payload: [
                mask, UInt8(band - 21 + 1),
                UInt8((fVal >> 8) & 0xFF), UInt8(fVal & 0xFF),
                UInt8((gRaw >> 8) & 0xFF), UInt8(gRaw & 0xFF),
                0x07, qRaw, 0x01
            ])
        }
    }

    func resetChannelEQ(_ ch: Int) {
        channels[ch].resetEQ()
        var mask = channels[ch].bitMask
        if let p = channels[ch].linkedChannel {
            channels[p].resetEQ()
            mask |= channels[p].bitMask
        }
        sendCommand(.resetEq, payload: [mask, 0x00])
    }

    func restoreChannelEQ(_ ch: Int) {
        channels[ch].restoreEQ()
        var mask = channels[ch].bitMask
        if let p = channels[ch].linkedChannel {
            channels[p].restoreEQ()
            mask |= channels[p].bitMask
        }
        // Per HaokeSet.MainWindow::ResetRestoreEQParameter: bit set = active/restored, cleared = bypassed.
        let typeByte: UInt8 = channels[ch].isBypassEQ ? 0x00 : mask
        sendCommand(.restoreEq, payload: [mask, typeByte])
    }

    func linkPair(pairIndex: Int, copyLeftToRight: Bool) {
        let left = pairIndex * 2
        let right = left + 1
        let src = copyLeftToRight ? left : right
        let dst = copyLeftToRight ? right : left

        channels[dst].freqs = channels[src].freqs
        channels[dst].gains = channels[src].gains
        channels[dst].qValues = channels[src].qValues
        channels[dst].isMuted = channels[src].isMuted
        channels[dst].volGain = channels[src].volGain
        channels[dst].hiPassFreq = channels[src].hiPassFreq
        channels[dst].hiSlopeIndex = channels[src].hiSlopeIndex
        channels[dst].lowPassFreq = channels[src].lowPassFreq
        channels[dst].lowSlopeIndex = channels[src].lowSlopeIndex
        channels[left].linkedChannel = right
        channels[right].linkedChannel = left

        sendCommand(.copyParameter, payload: [linkedMask(), 0x00, copyLeftToRight ? 0 : 1])
    }

    func unlinkPair(pairIndex: Int) {
        let left = pairIndex * 2
        let right = left + 1
        channels[left].linkedChannel = nil
        channels[right].linkedChannel = nil
        sendCommand(.copyParameter, payload: [linkedMask(), 0x00, 0x00])
    }

    private func linkedMask() -> UInt8 {
        var mask: UInt8 = 0
        for ch in stride(from: 0, to: 8, by: 2) {
            if channels[ch].linkedChannel != nil {
                mask |= UInt8((1 << ch) | (1 << (ch + 1)))
            }
        }
        return mask
    }

    func applyDefaultSpeakerLayout(empty: Bool) {
        if empty {
            for ch in 0..<8 {
                channels[ch].setSpeakerOption(.notUsed)
                let def = SpeakerOption.notUsed.defaultCrossover
                channels[ch].hiPassFreq = def.hiFreq
                channels[ch].hiSlopeIndex = def.hiSlope
                channels[ch].lowPassFreq = def.loFreq
                channels[ch].lowSlopeIndex = def.loSlope
            }
            if isConnected { sendCommand(.resetFilter, payload: [0x00, 0xFF]) }
        } else {
            let defaults: [SpeakerOption] = activeChannelCount == 6
                ? [.flFull, .frFull, .rlFull, .rrFull, .sub1, .sub2, .notUsed, .notUsed]
                : [.flTw, .frTw, .flWf, .frWf, .rlFull, .rrFull, .sub1, .sub2]
            for ch in 0..<8 {
                channels[ch].setSpeakerOption(defaults[ch])
                let def = defaults[ch].defaultCrossover
                channels[ch].hiPassFreq = def.hiFreq
                channels[ch].hiSlopeIndex = def.hiSlope
                channels[ch].lowPassFreq = def.loFreq
                channels[ch].lowSlopeIndex = def.loSlope
            }
            if isConnected { sendCommand(.resetFilter, payload: [0x01, 0xFF]) }
        }
    }

    func setMixerValue(outputCh: Int, inputIdx: Int, value: Int) {
        var clamped = min(max(0, value), 100)
        let otherSum = (0..<6).filter { $0 != inputIdx }.reduce(0) { $0 + channels[outputCh].mixerInputs[$1] }
        if otherSum + clamped > 100 {
            clamped = max(0, 100 - otherSum)
        }
        channels[outputCh].mixerInputs[inputIdx] = clamped
        var payload: [UInt8] = [channels[outputCh].bitMask]
        payload.append(contentsOf: channels[outputCh].mixerInputs.map { UInt8($0) })
        sendCommand(.analogInputPercent, payload: payload)
    }

    func selectPreset(_ slot: Int) {
        curSceneIndex = slot
        if isConnected {
            isSyncingParameters = true
            sendCommand(.managerPreset, payload: [0x00, UInt8(slot)])
        }
    }

    func savePreset(_ slot: Int, name: String) {
        curSceneIndex = slot
        let trimmed = String(name.prefix(10))
        presets[slot - 1].name = trimmed
        setSceneExists(slot, exists: true)
        if isConnected {
            var namePayload: [UInt8] = [UInt8(slot)]
            namePayload.append(contentsOf: trimmed.utf8.prefix(10))
            sendCommand(.sceneName, payload: namePayload)
            sendCommand(.savePreset, payload: [0x00, UInt8(slot)])
        }
    }

    func deletePreset(_ slot: Int) {
        curSceneIndex = slot
        setSceneExists(slot, exists: false)
        if isConnected {
            sendCommand(.deletePreset, payload: [0x00, UInt8(slot)])
        }
    }

    func setPowerTimes(onSec: Int, offSec: Int) {
        powerOnDelaySec = min(max(0, onSec), 300)
        powerOffDelaySec = min(max(0, offSec), 300)
        sendCommand(.powerOnTime, payload: [UInt8((powerOnDelaySec >> 8) & 0xFF), UInt8(powerOnDelaySec & 0xFF)])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self else { return }
            self.sendCommand(.powerOffTime, payload: [UInt8((self.powerOffDelaySec >> 8) & 0xFF), UInt8(self.powerOffDelaySec & 0xFF)])
        }
    }

    func resetToFactory() {
        channels = (0..<8).map { DSPChannelState(id: $0) }
        applyDefaultSpeakerLayout(empty: false)
        masterVolume = 0.0
        subVolume = 0.0
        isMasterMuted = false
        if isConnected {
            isSyncingParameters = true
            sendCommand(.resetToFactory, payload: [0x00, 0x00])
        }
    }

    func exportScene(to url: URL) throws {
        let data = SceneFileCodec.exportScene(channels: channels, curScene: curSceneIndex, mcuType: mcuType, mcuVersion: mcuVersion)
        try data.write(to: url)
        appendLog("Exported scene to \(url.lastPathComponent) (\(data.count) bytes)")
    }

    func importScene(from url: URL) throws {
        let data = try Data(contentsOf: url)
        var copy = channels
        let ok = SceneFileCodec.importScene(data: data, into: &copy, expectedMcuType: mcuType)
        guard ok else {
            throw NSError(
                domain: "JBLDSP",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Invalid or incompatible .bin scene file."]
            )
        }
        channels = copy
        if !isConnected, let fileMcu = data.first, [1, 2, 3, 4].contains(fileMcu) {
            mcuType = fileMcu
            if selectedChannelIndex >= activeChannelCount {
                selectedChannelIndex = 0
            }
        }
        appendLog("Imported scene from \(url.lastPathComponent)")
    }

    private func setSceneExists(_ slot: Int, exists: Bool) {
        let bit = slot <= 8 ? (slot - 1 + 8) : (slot - 9)
        if exists {
            sceneExistBitmask |= UInt16(1 << bit)
        } else {
            sceneExistBitmask &= ~UInt16(1 << bit)
        }
        updatePresetExistence()
        if isConnected {
            sendCommand(.curScene, payload: [UInt8((sceneExistBitmask >> 8) & 0xFF), UInt8(sceneExistBitmask & 0xFF)])
        }
    }

    private func updatePresetExistence() {
        for i in 0..<10 {
            let slot = i + 1
            let bit = slot <= 8 ? (slot - 1 + 8) : (slot - 9)
            presets[i].exists = (sceneExistBitmask & UInt16(1 << bit)) != 0
        }
    }
}
