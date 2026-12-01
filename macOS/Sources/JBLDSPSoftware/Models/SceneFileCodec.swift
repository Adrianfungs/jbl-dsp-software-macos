import Foundation

/// Binary `.bin` preset file codec compatible with Windows HaokeSet.Control.ToolSaveScene.
enum SceneFileCodec {
    static func exportScene(channels: [DSPChannelState], curScene: Int, mcuType: UInt8, mcuVersion: UInt8) -> Data {
        var bytes: [UInt8] = []
        bytes.append(mcuType)
        bytes.append(mcuVersion)

        func appendPacket(cmd: UInt8, payload: [UInt8]) {
            var p: [UInt8] = [0x5A, 0xA5, UInt8(payload.count + 3), 0x00, cmd]
            p.append(contentsOf: payload)
            var sum: UInt8 = 0
            for b in p[4...] { sum &+= b }
            p.append(sum)
            bytes.append(contentsOf: p)
        }

        // Start marker (cmd 0x39)
        appendPacket(cmd: 0x39, payload: [UInt8(curScene), 0x00, 0x00])

        let chCount = min(8, channels.count)

        // Bands 21..30 (cmd 0xFE)
        for ch in 0..<chCount {
            for b in 21..<31 {
                let freq = min(max(20, channels[ch].freqs[b]), 20000)
                let gainRaw = min(max(0, Int((channels[ch].gains[b] * 10.0 + 150.0).rounded())), 250)
                let qRaw = UInt8(min(max(1, Int((channels[ch].qValues[b] * 10.0).rounded())), 100))
                appendPacket(cmd: 0xFE, payload: [
                    UInt8(ch),
                    UInt8(b - 21),
                    UInt8((freq >> 8) & 0xFF),
                    UInt8(freq & 0xFF),
                    UInt8((gainRaw >> 8) & 0xFF),
                    UInt8(gainRaw & 0xFF),
                    0x07,
                    qRaw,
                    0x0E
                ])
            }
        }

        // Bands 0..20 (cmd 0xFD)
        for ch in 0..<chCount {
            for b in 0..<21 {
                let freq = min(max(20, channels[ch].freqs[b]), 20000)
                let gainRaw = min(max(0, Int((channels[ch].gains[b] * 10.0 + 150.0).rounded())), 250)
                let qRaw = UInt8(min(max(1, Int((channels[ch].qValues[b] * 10.0).rounded())), 100))
                appendPacket(cmd: 0xFD, payload: [
                    UInt8(ch),
                    UInt8(b),
                    UInt8((freq >> 8) & 0xFF),
                    UInt8(freq & 0xFF),
                    UInt8((gainRaw >> 8) & 0xFF),
                    UInt8(gainRaw & 0xFF),
                    0x07,
                    qRaw,
                    0x0E
                ])
            }
        }

        // Channel levels (cmd 0xFC)
        var levels: [UInt8] = []
        for ch in 0..<chCount {
            let raw = min(max(0, Int(((60.0 + channels[ch].volGain) * 2.0).rounded())), 132)
            levels.append(UInt8(raw))
        }
        appendPacket(cmd: 0xFC, payload: levels)

        // Mute & delay (cmd 0xFB)
        var muteDelay: [UInt8] = [UInt8](repeating: 0, count: chCount)
        for ch in 0..<chCount {
            muteDelay.append(channels[ch].isMuted ? 1 : 0)
        }
        for ch in 0..<chCount {
            let d = channels[ch].delayRaw
            muteDelay.append(UInt8((d >> 8) & 0xFF))
            muteDelay.append(UInt8(d & 0xFF))
        }
        appendPacket(cmd: 0xFB, payload: muteDelay)

        // Crossovers (cmd 0xFA)
        var xover: [UInt8] = []
        for ch in 0..<chCount {
            xover.append(UInt8((channels[ch].hiPassFreq >> 8) & 0xFF))
            xover.append(UInt8(channels[ch].hiPassFreq & 0xFF))
        }
        for ch in 0..<chCount {
            xover.append(UInt8((channels[ch].lowPassFreq >> 8) & 0xFF))
            xover.append(UInt8(channels[ch].lowPassFreq & 0xFF))
        }
        for ch in 0..<chCount { xover.append(UInt8(channels[ch].hiSlopeIndex)) }
        for ch in 0..<chCount { xover.append(UInt8(channels[ch].lowSlopeIndex)) }
        for _ in 0..<chCount { xover.append(3) }
        appendPacket(cmd: 0xFA, payload: xover)

        // Speaker assign & link mask (cmd 0xF9)
        var spk: [UInt8] = []
        for ch in 0..<chCount {
            spk.append(channels[ch].speakerPos)
            spk.append(channels[ch].speakerType)
        }
        var linkMask: UInt8 = 0
        for ch in stride(from: 0, to: chCount, by: 2) {
            if channels[ch].linkedChannel != nil {
                linkMask |= UInt8((1 << ch) | (1 << (ch + 1)))
            }
        }
        spk.append(linkMask)
        spk.append(0)
        spk.append(0)
        appendPacket(cmd: 0xF9, payload: spk)

        // End marker (cmd 0x39)
        appendPacket(cmd: 0x39, payload: [0x01, 0x00, 0xFF])

        return Data(bytes)
    }

    static func importScene(data: Data, into channels: inout [DSPChannelState], expectedMcuType: UInt8) -> Bool {
        let arr = [UInt8](data)
        guard arr.count > 10 else { return false }
        if expectedMcuType != 0 && arr[0] != expectedMcuType && !(arr[0] == 2 && expectedMcuType == 2) {
            // Allow matching JBL types (2 or 3) if compatible
            if arr[0] != 2 && arr[0] != 3 {
                return false
            }
        }

        let chCount = min(8, channels.count)
        let dataOffset = 5
        let ch2 = chCount * 2
        var i = 0
        while i + 5 < arr.count {
            guard arr[i] == 0x5A && arr[i + 1] == 0xA5 else {
                i += 1
                continue
            }
            let lenByte = Int(arr[i + 2])
            let cmd = arr[i + 4]
            guard i + lenByte + 3 <= arr.count else { break }

            switch cmd {
            case 0xF9:
                for ch in 0..<chCount {
                    let pos = arr[i + dataOffset + ch * 2]
                    let typ = arr[i + dataOffset + ch * 2 + 1]
                    channels[ch].setSpeaker(pos: pos, type: typ)
                }
                let linkMask = arr[i + dataOffset + chCount * 2]
                for ch in stride(from: 0, to: chCount, by: 2) {
                    let linked = ((linkMask & UInt8(1 << ch)) != 0) && ((linkMask & UInt8(1 << (ch + 1))) != 0)
                    channels[ch].linkedChannel = linked ? (ch + 1) : nil
                    channels[ch + 1].linkedChannel = linked ? ch : nil
                }
            case 0xFA:
                for ch in 0..<chCount {
                    channels[ch].hiPassFreq = (Int(arr[i + dataOffset + ch * 2]) << 8) | Int(arr[i + dataOffset + ch * 2 + 1])
                    channels[ch].lowPassFreq = (Int(arr[i + dataOffset + ch * 2 + ch2]) << 8) | Int(arr[i + dataOffset + ch * 2 + 1 + ch2])
                    channels[ch].hiSlopeIndex = Int(arr[i + dataOffset + ch + ch2 * 2])
                    channels[ch].lowSlopeIndex = Int(arr[i + dataOffset + ch + ch2 * 2 + chCount])
                }
            case 0xFB:
                for ch in 0..<chCount {
                    channels[ch].isMuted = arr[i + dataOffset + ch + chCount] != 0
                    let h = UInt16(arr[i + dataOffset + ch * 2 + ch2])
                    let l = UInt16(arr[i + dataOffset + ch * 2 + 1 + ch2])
                    channels[ch].delayRaw = (h << 8) | l
                }
            case 0xFC:
                for ch in 0..<chCount {
                    channels[ch].volGain = Double(arr[i + dataOffset + ch]) / 2.0 - 60.0
                }
            case 0xFD:
                let ch = Int(arr[i + dataOffset])
                let band = Int(arr[i + dataOffset + 1])
                if ch < chCount && band < 21 {
                    channels[ch].freqs[band] = (Int(arr[i + dataOffset + 2]) << 8) | Int(arr[i + dataOffset + 3])
                    let gRaw = (Int(arr[i + dataOffset + 4]) << 8) | Int(arr[i + dataOffset + 5])
                    channels[ch].gains[band] = Double(gRaw - 150) / 10.0
                    channels[ch].qValues[band] = Double(arr[i + dataOffset + 7]) / 10.0
                }
            case 0xFE:
                let ch = Int(arr[i + dataOffset])
                let band = Int(arr[i + dataOffset + 1]) + 21
                if ch < chCount && band >= 21 && band < 31 {
                    channels[ch].freqs[band] = (Int(arr[i + dataOffset + 2]) << 8) | Int(arr[i + dataOffset + 3])
                    let gRaw = (Int(arr[i + dataOffset + 4]) << 8) | Int(arr[i + dataOffset + 5])
                    channels[ch].gains[band] = Double(gRaw - 150) / 10.0
                    channels[ch].qValues[band] = Double(arr[i + dataOffset + 7]) / 10.0
                }
            default:
                break
            }
            i += lenByte + 3
        }
        return true
    }
}
