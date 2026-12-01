import Foundation

/// Commands matching commonData.commandID and XiongQiDSPToolDll.dll wire protocol.
enum DSPCommand: UInt8 {
    case mainVolume = 0x00
    case muteState = 0x01
    case subLevel = 0x02
    case inputSource = 0x03
    case linkComplete = 0x04
    case inputLevel = 0x05
    case managerPreset = 0x06
    case savePreset = 0x07
    case deletePreset = 0x08
    case askUploadPreset = 0x09
    case extControlSwitch = 0x0A
    case maxInputLevel = 0x0B
    case maxOutputLevel = 0x0C
    case speakerAssign = 0x0D
    case analogInputPercent = 0x0E
    case digitalInputPercent = 0x0F
    case chEqState = 0x10
    case inEqState = 0x11
    case copyParameter = 0x12
    case hiSlopeMode = 0x13
    case hiSlope = 0x14
    case hiFreq = 0x15
    case loSlope = 0x16
    case loFreq = 0x17
    case chMuteState = 0x18
    case phase180 = 0x19
    case delay = 0x1A
    case distance = 0x1B
    case ch1Level = 0x1C
    case ch2Level = 0x1D
    case ch3Level = 0x1E
    case ch4Level = 0x1F
    case ch5Level = 0x20
    case ch6Level = 0x21
    case ch7Level = 0x22
    case ch8Level = 0x23
    case requestParameter = 0x24
    case resetEq = 0x25
    case resetFilter = 0x26
    case mcuVersion = 0x27
    case getMcuInfo = 0x28
    case spdifPercent = 0x33
    case updateMemory = 0x39
    case curScene = 0x45
    case ampStatus = 0x46
    case powerOnTime = 0x47
    case powerOffTime = 0x48
    case resetToFactory = 0x49
    case restoreEq = 0x50
    case sceneName = 0x51
    case signalLevel = 0x52
    case gain40Hz = 0x53
    case clip = 0x54
    case chAllSlope = 0x55
    case speakerFreqSlope = 0x56
    case inputSrcPercent = 0x57
}

struct DSPFrame: Equatable {
    let command: UInt8
    let payload: [UInt8]
}

/// Wire framing & incremental stream parser reverse-engineered from XiongQiDSPToolDll.dll.
///
/// - TX (PC -> MCU): `A5 5A [payload.count + 3] 00 [cmd] [payload...] [checksum]`
/// - RX (MCU -> PC): `5A A5 [len] 00 [cmd] [payload...] [checksum]` (total length = `len + 3`)
/// - Checksum: low 8 bits of `sum(frame[3 ..< totalLen - 1])`
enum DSPFraming {
    static func encode(command: UInt8, payload: [UInt8]) -> [UInt8] {
        var packet: [UInt8] = [
            0xA5,
            0x5A,
            UInt8(truncatingIfNeeded: payload.count + 3),
            0x00,
            command
        ]
        packet.append(contentsOf: payload)
        var sum: UInt8 = 0
        for b in packet[3...] {
            sum &+= b
        }
        packet.append(sum)
        return packet
    }

    static func encode(_ command: DSPCommand, payload: [UInt8]) -> [UInt8] {
        encode(command: command.rawValue, payload: payload)
    }
}

final class DSPFrameParser {
    private var buffer: [UInt8] = []

    func reset() {
        buffer.removeAll(keepingCapacity: true)
    }

    func feed(_ bytes: [UInt8]) -> [DSPFrame] {
        buffer.append(contentsOf: bytes)
        var frames: [DSPFrame] = []

        while buffer.count >= 6 {
            guard let syncIndex = findSyncIndex() else {
                // Keep a trailing 0x5A in case header splits across reads
                if buffer.last == 0x5A {
                    buffer = [0x5A]
                } else {
                    buffer.removeAll(keepingCapacity: true)
                }
                break
            }

            if syncIndex > 0 {
                buffer.removeFirst(syncIndex)
            }
            if buffer.count < 6 { break }

            let lenField = Int(buffer[2])
            if lenField < 3 {
                buffer.removeFirst(2)
                continue
            }

            let totalLen = lenField + 3
            if buffer.count < totalLen {
                break
            }

            var sum: UInt8 = 0
            for i in 3..<(totalLen - 1) {
                sum &+= buffer[i]
            }

            if sum == buffer[totalLen - 1] {
                let cmd = buffer[4]
                let payload = Array(buffer[5..<(totalLen - 1)])
                frames.append(DSPFrame(command: cmd, payload: payload))
                buffer.removeFirst(totalLen)
            } else {
                // Checksum mismatch; advance past sync header and resync
                buffer.removeFirst(2)
            }
        }

        return frames
    }

    private func findSyncIndex() -> Int? {
        guard buffer.count >= 2 else { return nil }
        for i in 0..<(buffer.count - 1) {
            if buffer[i] == 0x5A && buffer[i + 1] == 0xA5 && (i + 2 < buffer.count && buffer[i + 2] != 0x5A) {
                return i
            }
        }
        return nil
    }
}
