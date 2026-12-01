import Foundation
import CoreGraphics

/// Exact EQ and crossover frequency-response curve math ported from HaokeSet.ChartDrawer.
enum EQMath {
    static let defaultFreqs: [Int] = [
        20, 25, 31, 40, 50, 63, 80, 100, 125, 160,
        200, 250, 315, 400, 500, 630, 800, 1000, 1250, 1600,
        2000, 2500, 3150, 4000, 5000, 6300, 8000, 10000, 12500, 16000,
        20000
    ]

    static let freqLabels: [String] = [
        "20", "25", "31", "40", "50", "63", "80", "100", "125", "160",
        "200", "250", "315", "400", "500", "630", "800", "1k", "1.2k", "1.6k",
        "2k", "2.5k", "3.1k", "4k", "5k", "6.3k", "8k", "10k", "12.5k", "16k",
        "20k"
    ]

    static let yDbLabels: [String] = ["-20dB", "-15dB", "-10dB", "-5dB", "0dB", "5dB", "10dB"]

    static func freqToX(_ freq: Double, width: Double) -> Double {
        let f = max(1.0, freq)
        let logMin = log10(20.0)
        let logSpan = log10(24000.0) - logMin
        return ((log10(f) - logMin) / logSpan) * width
    }

    static func xToFreqDouble(_ x: Double, width: Double) -> Double {
        guard width > 0 else { return 20.0 }
        let logMin = log10(20.0)
        let logSpan = log10(24000.0) - logMin
        let clampedX = min(max(0.0, x), width)
        return pow(10.0, (clampedX / width) * logSpan + logMin)
    }

    static func xToFreq(_ x: Double, width: Double) -> Int {
        let raw = Int(xToFreqDouble(x, width: width).rounded())
        return min(max(20, raw), 20000)
    }

    static func dbToY(_ db: Double, height: Double) -> Double {
        // Range is -20 dB (bottom) to +10 dB (top) = 30 dB total; 0 dB is at 1/3 from top.
        let zeroY = height / 3.0
        let clamped = min(max(-20.0, db), 10.0)
        return zeroY - clamped * (height / 30.0)
    }

    static func yToDb(_ y: Double, height: Double) -> Double {
        guard height > 0 else { return 0 }
        let zeroY = height / 3.0
        let dbPerY = 30.0 / height
        let raw = (zeroY - y) * dbPerY
        let clamped = min(max(-15.0, raw), 10.0)
        return (clamped * 10.0).rounded() / 10.0
    }

    /// Exact N-th order Butterworth high-pass magnitude response in dB.
    /// `slopeIndex` 1..8 corresponds to 6..48 dB/Oct (order N = slopeIndex).
    static func highPassResponseDb(freq: Double, cutoff: Double, slopeIndex: Int) -> Double {
        guard slopeIndex > 0, cutoff >= 20.0, freq > 0.0 else { return 0.0 }
        let n = Double(slopeIndex)
        let ratio = cutoff / freq
        let logTerm = 2.0 * n * log10(ratio)
        if logTerm > 15.0 {
            return -10.0 * logTerm
        }
        return -10.0 * log10(1.0 + pow(10.0, logTerm))
    }

    /// Exact N-th order Butterworth low-pass magnitude response in dB.
    /// `slopeIndex` 1..8 corresponds to 6..48 dB/Oct (order N = slopeIndex).
    static func lowPassResponseDb(freq: Double, cutoff: Double, slopeIndex: Int) -> Double {
        guard slopeIndex > 0, cutoff >= 20.0, freq > 0.0 else { return 0.0 }
        let n = Double(slopeIndex)
        let ratio = freq / cutoff
        let logTerm = 2.0 * n * log10(ratio)
        if logTerm > 15.0 {
            return -10.0 * logTerm
        }
        return -10.0 * log10(1.0 + pow(10.0, logTerm))
    }

    /// Exact constant-Q peaking EQ magnitude response in dB (analog/RBJ biquad prototype).
    static func peakingEQResponseDb(freq: Double, centerFreq: Double, gainDb: Double, q: Double) -> Double {
        guard gainDb != 0.0, centerFreq > 0.0, freq > 0.0 else { return 0.0 }
        let safeQ = max(0.1, q)
        let a = pow(10.0, gainDb / 40.0)
        let w = freq / centerFreq
        let d = 1.0 - w * w
        let d2 = d * d
        let numTerm = (a * w) / safeQ
        let denTerm = w / (a * safeQ)
        let magSq = (d2 + numTerm * numTerm) / max(1e-18, d2 + denTerm * denTerm)
        return 10.0 * log10(max(1e-18, magSq))
    }

    /// Combined cascaded DSP response (HPF + LPF + all active EQ bands) in dB at frequency `freq`.
    static func totalResponseDb(
        at freq: Double,
        freqs: [Int],
        gains: [Double],
        qValues: [Double],
        hiPassFreq: Int,
        hiSlopeIndex: Int,
        lowPassFreq: Int,
        lowSlopeIndex: Int
    ) -> Double {
        var total = highPassResponseDb(freq: freq, cutoff: Double(hiPassFreq), slopeIndex: hiSlopeIndex)
        total += lowPassResponseDb(freq: freq, cutoff: Double(lowPassFreq), slopeIndex: lowSlopeIndex)

        let bandCount = min(31, min(freqs.count, min(gains.count, qValues.count)))
        for b in 0..<bandCount {
            let g = gains[b]
            if g == 0.0 { continue }
            total += peakingEQResponseDb(freq: freq, centerFreq: Double(freqs[b]), gainDb: g, q: qValues[b])
        }
        return total
    }

    static func computeResponseCurve(
        freqs: [Int],
        gains: [Double],
        qValues: [Double],
        hiPassFreq: Int,
        hiSlopeIndex: Int,
        lowPassFreq: Int,
        lowSlopeIndex: Int,
        width: Int,
        height: Double
    ) -> [CGPoint] {
        guard width > 4, height > 4 else { return [] }
        let wDouble = Double(width)

        // Pre-filter active non-zero EQ bands to keep inner pixel loop fast.
        let bandCount = min(31, min(freqs.count, min(gains.count, qValues.count)))
        var activeBands: [(f0: Double, a: Double, q: Double)] = []
        activeBands.reserveCapacity(bandCount)
        for b in 0..<bandCount {
            let g = gains[b]
            if g == 0.0 { continue }
            activeBands.append((
                f0: Double(max(20, freqs[b])),
                a: pow(10.0, g / 40.0),
                q: max(0.1, qValues[b])
            ))
        }

        let hpCutoff = Double(hiPassFreq)
        let lpCutoff = Double(lowPassFreq)

        var points: [CGPoint] = []
        points.reserveCapacity(width)

        for i in 0..<width {
            let f = xToFreqDouble(Double(i), width: wDouble)
            var totalDb = 0.0
            if hiSlopeIndex > 0 && hiPassFreq >= 20 {
                totalDb += highPassResponseDb(freq: f, cutoff: hpCutoff, slopeIndex: hiSlopeIndex)
            }
            if lowSlopeIndex > 0 && lowPassFreq >= 20 {
                totalDb += lowPassResponseDb(freq: f, cutoff: lpCutoff, slopeIndex: lowSlopeIndex)
            }
            for band in activeBands {
                let w = f / band.f0
                let d = 1.0 - w * w
                let d2 = d * d
                let numTerm = (band.a * w) / band.q
                let denTerm = w / (band.a * band.q)
                let magSq = (d2 + numTerm * numTerm) / max(1e-18, d2 + denTerm * denTerm)
                totalDb += 10.0 * log10(max(1e-18, magSq))
            }
            let y = dbToY(totalDb, height: height)
            points.append(CGPoint(x: Double(i), y: y))
        }

        return points
    }
}
