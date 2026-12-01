import SwiftUI

struct EQChartView: View {
    @ObservedObject var vm: DSPViewModel
    @State private var draggedBand: Int?
    @State private var draggedCrossover: CrossoverHandle?

    enum CrossoverHandle {
        case highPass
        case lowPass
    }

    private var ch: DSPChannelState {
        vm.channels[vm.selectedChannelIndex]
    }

    private var zh: Bool {
        vm.language == .zh
    }

    private var activeReadoutBand: Int? {
        if let draggedBand { return draggedBand }
        if case .eqBand(let b) = vm.activeBar { return b }
        return nil
    }

    var body: some View {
        VStack(spacing: 8) {
            chartHeader
            chartCanvas
                .frame(minHeight: 220, maxHeight: .infinity)
            crossoverControls
            bandControlsTable
        }
        .padding(10)
        .background(Color(red: 0.10, green: 0.115, blue: 0.14))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var chartHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(ch.channelColor)
                    .frame(width: 10, height: 10)
                Text("CH\(ch.id + 1) • \(ch.speakerOption.label)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
            }

            Spacer()

            Picker("", selection: $vm.isParametricEQ) {
                Text(zh ? "图示 EQ (GEQ)" : "Graphic EQ (GEQ)").tag(false)
                Text(zh ? "参量 EQ (PEQ)" : "Parametric EQ (PEQ)").tag(true)
            }
            .pickerStyle(.segmented)
            .frame(width: 250)

            Button(ch.isBypassEQ ? (zh ? "恢复 EQ" : "Restore EQ") : (zh ? "直通 Bypass" : "Bypass EQ")) {
                vm.restoreChannelEQ(ch.id)
            }
            .buttonStyle(.bordered)
            .tint(ch.isBypassEQ ? Color(red: 1.0, green: 0.349, blue: 0.004) : .gray)
            .controlSize(.small)

            Button(zh ? "归零 EQ" : "Reset EQ") {
                vm.resetChannelEQ(ch.id)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private var chartCanvas: some View {
        GeometryReader { geo in
            let leftPad: Double = 42
            let rightPad: Double = 14
            let topPad: Double = 12
            let bottomPad: Double = 24
            let plotW = max(120, geo.size.width - leftPad - rightPad)
            let plotH = max(100, geo.size.height - topPad - bottomPad)

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    drawGrid(context: context, leftPad: leftPad, topPad: topPad, plotW: plotW, plotH: plotH)

                    let plotRect = CGRect(x: leftPad, y: topPad, width: plotW, height: plotH)
                    context.drawLayer { layerCtx in
                        layerCtx.clip(to: Path(plotRect))

                        // Draw overlay curves for other channels when toggled on
                        for other in vm.channels where other.id != ch.id && other.showOverlayLine && other.speakerOption != .notUsed {
                            let pts = EQMath.computeResponseCurve(
                                freqs: other.freqs,
                                gains: other.isBypassEQ ? Array(repeating: 0, count: 31) : other.gains,
                                qValues: other.qValues,
                                hiPassFreq: other.hiPassFreq,
                                hiSlopeIndex: other.hiSlopeIndex,
                                lowPassFreq: other.lowPassFreq,
                                lowSlopeIndex: other.lowSlopeIndex,
                                width: Int(plotW),
                                height: plotH
                            )
                            drawCurve(context: layerCtx, points: pts, offsetX: leftPad, offsetY: topPad, color: other.channelColor.opacity(0.45), lineWidth: 1.5, fill: false, plotH: plotH)
                        }

                        // Active channel curve
                        let activePts = EQMath.computeResponseCurve(
                            freqs: ch.freqs,
                            gains: ch.isBypassEQ ? Array(repeating: 0, count: 31) : ch.gains,
                            qValues: ch.qValues,
                            hiPassFreq: ch.hiPassFreq,
                            hiSlopeIndex: ch.hiSlopeIndex,
                            lowPassFreq: ch.lowPassFreq,
                            lowSlopeIndex: ch.lowSlopeIndex,
                            width: Int(plotW),
                            height: plotH
                        )
                        drawCurve(context: layerCtx, points: activePts, offsetX: leftPad, offsetY: topPad, color: ch.channelColor, lineWidth: 2.2, fill: true, plotH: plotH)
                    }

                    // Crossover handles (H and L markers at 0 dB line)
                    let zeroY = topPad + EQMath.dbToY(0, height: plotH)
                    let hiX = leftPad + EQMath.freqToX(Double(ch.hiPassFreq), width: plotW)
                    let loX = leftPad + EQMath.freqToX(Double(ch.lowPassFreq), width: plotW)

                    drawCrossoverMarker(context: context, x: hiX, y: zeroY, label: "H", active: draggedCrossover == .highPass, enabled: ch.hiSlopeIndex > 0, topPad: topPad, plotH: plotH)
                    drawCrossoverMarker(context: context, x: loX, y: zeroY, label: "L", active: draggedCrossover == .lowPass, enabled: ch.lowSlopeIndex > 0, topPad: topPad, plotH: plotH)

                    // 31-band interactive dots
                    for i in 0..<31 {
                        let bx = leftPad + EQMath.freqToX(Double(ch.freqs[i]), width: plotW)
                        let g = ch.isBypassEQ ? 0.0 : ch.gains[i]
                        let by = topPad + EQMath.dbToY(g, height: plotH)
                        let isDragged = (draggedBand == i)
                        let isActiveBand = (vm.activeBar == .eqBand(i))
                        let isSelectedBand = (vm.selectedEQBand == i)
                        let isTuned = abs(g) >= 0.05
                        if isActiveBand || isDragged {
                            let haloR: Double = isDragged ? 9.5 : 8.0
                            let haloRect = CGRect(x: bx - haloR, y: by - haloR, width: haloR * 2, height: haloR * 2)
                            context.stroke(Path(ellipseIn: haloRect), with: .color(ch.channelColor.opacity(0.75)), lineWidth: 1.4)
                        }
                        let r: Double = isDragged ? 6.0 : (isActiveBand ? 5.2 : (isTuned || isSelectedBand ? 4.4 : 3.2))
                        let rect = CGRect(x: bx - r, y: by - r, width: r * 2, height: r * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(isDragged ? .white : (isTuned || isActiveBand ? ch.channelColor : ch.channelColor.opacity(0.65))))
                        context.stroke(Path(ellipseIn: rect), with: .color(isTuned || isDragged || isActiveBand ? .white.opacity(0.92) : .black.opacity(0.65)), lineWidth: isTuned || isDragged || isActiveBand ? 1.2 : 0.8)
                    }
                }
                .background(Color(red: 0.07, green: 0.08, blue: 0.10))
                .cornerRadius(6)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let lx = value.location.x - leftPad
                            let ly = value.location.y - topPad
                            if draggedBand == nil && draggedCrossover == nil {
                                // Hit-test crossover markers first if near 0 dB
                                let zeroY = EQMath.dbToY(0, height: plotH)
                                let hiX = EQMath.freqToX(Double(ch.hiPassFreq), width: plotW)
                                let loX = EQMath.freqToX(Double(ch.lowPassFreq), width: plotW)
                                if abs(ly - zeroY) < 18 && abs(lx - hiX) < 12 {
                                    draggedCrossover = .highPass
                                } else if abs(ly - zeroY) < 18 && abs(lx - loX) < 12 {
                                    draggedCrossover = .lowPass
                                } else {
                                    // Find nearest EQ band dot
                                    var bestIdx = 0
                                    var bestDist = Double.greatestFiniteMagnitude
                                    for i in 0..<31 {
                                        let bx = EQMath.freqToX(Double(ch.freqs[i]), width: plotW)
                                        let by = EQMath.dbToY(ch.isBypassEQ ? 0.0 : ch.gains[i], height: plotH)
                                        let d = hypot(lx - bx, ly - by)
                                        if d < bestDist {
                                            bestDist = d
                                            bestIdx = i
                                        }
                                    }
                                    if bestDist < 28 {
                                        draggedBand = bestIdx
                                        vm.activateBar(.eqBand(bestIdx))
                                    }
                                }
                            }

                            if let cross = draggedCrossover {
                                let clampedX = min(max(lx, 0), plotW)
                                let newFreq = EQMath.xToFreq(clampedX, width: plotW)
                                if cross == .highPass {
                                    vm.setCrossover(ch: ch.id, hiFreq: min(newFreq, ch.lowPassFreq - 10))
                                } else {
                                    vm.setCrossover(ch: ch.id, loFreq: max(newFreq, ch.hiPassFreq + 10))
                                }
                            } else if let band = draggedBand {
                                let clampedY = min(max(ly, 0), plotH)
                                let newGain = min(max(EQMath.yToDb(clampedY, height: plotH), -15.0), 10.0)
                                let roundedGain = (newGain * 10.0).rounded() / 10.0
                                if vm.isParametricEQ {
                                    let clampedX = min(max(lx, 0), plotW)
                                    let newFreq = EQMath.xToFreq(clampedX, width: plotW)
                                    vm.updateEQBand(ch: ch.id, band: band, freq: newFreq, gain: roundedGain)
                                } else {
                                    vm.updateEQBand(ch: ch.id, band: band, gain: roundedGain)
                                }
                            }
                        }
                        .onEnded { _ in
                            draggedBand = nil
                            draggedCrossover = nil
                        }
                )

                // Overlay channel visibility pills + live drag readout
                HStack(spacing: 4) {
                    ForEach(vm.channels) { item in
                        if item.speakerOption != .notUsed {
                            Button {
                                if item.id == ch.id { return }
                                vm.channels[item.id].showOverlayLine.toggle()
                            } label: {
                                Text("CH\(item.id + 1)")
                                    .font(.system(size: 10, weight: .semibold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(item.id == ch.id ? item.channelColor : (item.showOverlayLine ? item.channelColor.opacity(0.35) : Color.white.opacity(0.08)))
                                    .foregroundColor(item.id == ch.id ? .black : .white.opacity(0.85))
                                    .cornerRadius(4)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer()

                    if let cross = draggedCrossover {
                        let lbl = cross == .highPass
                            ? "HPF • \(ch.hiPassFreq) Hz • \(SlopeOption(rawValue: ch.hiSlopeIndex)?.label ?? "OFF")"
                            : "LPF • \(ch.lowPassFreq) Hz • \(SlopeOption(rawValue: ch.lowSlopeIndex)?.label ?? "OFF")"
                        Text(lbl)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.75))
                            .foregroundColor(Color(red: 1.0, green: 0.45, blue: 0.15))
                            .cornerRadius(4)
                    } else if let b = activeReadoutBand {
                        let displayGain = ch.isBypassEQ ? 0.0 : ch.gains[b]
                        Text(String(format: "B%d • %d Hz • %+.1f dB • Q%.1f", b + 1, ch.freqs[b], displayGain, ch.qValues[b]))
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.75))
                            .foregroundColor(.white)
                            .cornerRadius(4)
                    }
                }
                .padding(.leading, leftPad + 6)
                .padding(.trailing, rightPad + 6)
                .padding(.top, 6)
            }
        }
    }

    private func drawGrid(context: GraphicsContext, leftPad: Double, topPad: Double, plotW: Double, plotH: Double) {
        let dbTicks: [Double] = [10, 5, 0, -5, -10, -15, -20]
        for db in dbTicks {
            let y = topPad + EQMath.dbToY(db, height: plotH)
            var p = Path()
            p.move(to: CGPoint(x: leftPad, y: y))
            p.addLine(to: CGPoint(x: leftPad + plotW, y: y))
            context.stroke(p, with: .color(db == 0 ? Color.white.opacity(0.25) : Color.white.opacity(0.08)), lineWidth: db == 0 ? 1.0 : 0.6)

            let text = Text("\(Int(db))dB").font(.system(size: 9)).foregroundColor(Color.white.opacity(0.55))
            context.draw(text, at: CGPoint(x: leftPad - 20, y: y))
        }

        let labelFreqs = [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000]
        for f in labelFreqs {
            let x = leftPad + EQMath.freqToX(Double(f), width: plotW)
            var p = Path()
            p.move(to: CGPoint(x: x, y: topPad))
            p.addLine(to: CGPoint(x: x, y: topPad + plotH))
            context.stroke(p, with: .color(Color.white.opacity(0.08)), lineWidth: 0.6)

            let lbl = f >= 1000 ? "\(f / 1000)k" : "\(f)"
            context.draw(Text(lbl).font(.system(size: 9)).foregroundColor(Color.white.opacity(0.55)), at: CGPoint(x: x, y: topPad + plotH + 12))
        }
    }

    private func drawCurve(context: GraphicsContext, points: [CGPoint], offsetX: Double, offsetY: Double, color: Color, lineWidth: Double, fill: Bool, plotH: Double) {
        guard let first = points.first, let last = points.last else { return }
        var path = Path()
        path.move(to: CGPoint(x: offsetX + first.x, y: offsetY + first.y))
        for pt in points.dropFirst() {
            path.addLine(to: CGPoint(x: offsetX + pt.x, y: offsetY + pt.y))
        }
        if fill {
            var fillPath = path
            let baseY = offsetY + plotH
            fillPath.addLine(to: CGPoint(x: offsetX + last.x, y: baseY))
            fillPath.addLine(to: CGPoint(x: offsetX + first.x, y: baseY))
            fillPath.closeSubpath()
            context.fill(fillPath, with: .color(color.opacity(0.14)))
        }
        context.stroke(path, with: .color(color), lineWidth: lineWidth)
    }

    private func drawCrossoverMarker(context: GraphicsContext, x: Double, y: Double, label: String, active: Bool, enabled: Bool, topPad: Double, plotH: Double) {
        let accent = Color(red: 1.0, green: 0.349, blue: 0.004)
        var line = Path()
        line.move(to: CGPoint(x: x, y: topPad))
        line.addLine(to: CGPoint(x: x, y: topPad + plotH))
        context.stroke(line, with: .color(enabled ? accent.opacity(0.45) : Color.white.opacity(0.16)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

        let r: Double = active ? 9 : 7.5
        let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
        context.fill(Path(ellipseIn: rect), with: .color(enabled ? accent : Color.white.opacity(0.22)))
        context.stroke(Path(ellipseIn: rect), with: .color(active ? .white : .black.opacity(0.5)), lineWidth: active ? 1.4 : 0.8)
        context.draw(Text(label).font(.system(size: 9, weight: .bold)).foregroundColor(enabled ? .white : .white.opacity(0.65)), at: CGPoint(x: x, y: y))
    }

    private var crossoverControls: some View {
        let selBand = min(max(0, vm.selectedEQBand), 30)
        let selGain = ch.isBypassEQ ? 0.0 : ch.gains[selBand]

        return HStack(spacing: 10) {
            HStack(spacing: 5) {
                Text(zh ? "高通 HPF" : "HPF")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(red: 0.80, green: 0.83, blue: 0.90))

                DirectNumericField(
                    value: Double(ch.hiPassFreq),
                    range: 20...Double(max(20, ch.lowPassFreq - 10)),
                    step: 1,
                    coarseStep: 10,
                    decimals: 0,
                    suffix: " Hz",
                    fontSize: 10.5,
                    textColor: .white,
                    accentColor: ch.channelColor,
                    alignment: .right,
                    commitKey: "hpf-\(ch.id)",
                    onCommit: { vm.setCrossover(ch: ch.id, hiFreq: Int($0.rounded())) }
                )
                .frame(width: 66, height: 20)

                Stepper("", value: Binding(
                    get: { ch.hiPassFreq },
                    set: { vm.setCrossover(ch: ch.id, hiFreq: min(max($0, 20), ch.lowPassFreq - 10)) }
                ), in: 20...19990, step: 10)
                .labelsHidden()
                .controlSize(.small)

                Picker("", selection: Binding(
                    get: { ch.hiSlopeIndex },
                    set: { vm.setCrossover(ch: ch.id, hiSlope: $0) }
                )) {
                    ForEach(SlopeOption.allCases) { s in
                        Text(s.label).tag(s.rawValue)
                    }
                }
                .frame(width: 102)
                .controlSize(.small)
            }

            Divider().frame(height: 18)

            HStack(spacing: 5) {
                Text(zh ? "低通 LPF" : "LPF")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(red: 0.80, green: 0.83, blue: 0.90))

                DirectNumericField(
                    value: Double(ch.lowPassFreq),
                    range: Double(min(20000, ch.hiPassFreq + 10))...20000,
                    step: 1,
                    coarseStep: 10,
                    decimals: 0,
                    suffix: " Hz",
                    fontSize: 10.5,
                    textColor: .white,
                    accentColor: ch.channelColor,
                    alignment: .right,
                    commitKey: "lpf-\(ch.id)",
                    onCommit: { vm.setCrossover(ch: ch.id, loFreq: Int($0.rounded())) }
                )
                .frame(width: 72, height: 20)

                Stepper("", value: Binding(
                    get: { ch.lowPassFreq },
                    set: { vm.setCrossover(ch: ch.id, loFreq: max(min($0, 20000), ch.hiPassFreq + 10)) }
                ), in: 30...20000, step: 100)
                .labelsHidden()
                .controlSize(.small)

                Picker("", selection: Binding(
                    get: { ch.lowSlopeIndex },
                    set: { vm.setCrossover(ch: ch.id, loSlope: $0) }
                )) {
                    ForEach(SlopeOption.allCases) { s in
                        Text(s.label).tag(s.rawValue)
                    }
                }
                .frame(width: 102)
                .controlSize(.small)
            }

            Divider().frame(height: 18)

            // Selected EQ Band direct numeric inspector (type directly or use ↑/↓)
            HStack(spacing: 6) {
                Text("B\(selBand + 1)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(ch.channelColor.opacity(0.22))
                    .foregroundColor(ch.channelColor)
                    .cornerRadius(4)

                if vm.isParametricEQ {
                    DirectNumericField(
                        value: Double(ch.freqs[selBand]),
                        range: 20...20000,
                        step: 1,
                        coarseStep: 10,
                        decimals: 0,
                        suffix: " Hz",
                        fontSize: 10.5,
                        textColor: .white,
                        accentColor: ch.channelColor,
                        alignment: .center,
                        commitKey: "insp-freq-\(ch.id)-\(selBand)",
                        onBeginEdit: { vm.activateBar(.eqBand(selBand), resignTextFocus: false) },
                        onCommit: { vm.updateEQBand(ch: ch.id, band: selBand, freq: Int($0.rounded())) }
                    )
                    .frame(width: 66, height: 20)
                } else {
                    Text("\(ch.freqs[selBand]) Hz")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                        .frame(minWidth: 46, alignment: .trailing)
                }

                Text(zh ? "增益" : "Gain")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))

                DirectNumericField(
                    value: selGain,
                    range: -15.0...10.0,
                    step: 0.1,
                    coarseStep: 1.0,
                    decimals: 1,
                    suffix: " dB",
                    fontSize: 10.5,
                    fontWeight: abs(selGain) >= 0.05 ? .bold : .regular,
                    textColor: abs(selGain) >= 0.05 ? ch.channelColor : .white,
                    accentColor: ch.channelColor,
                    alignment: .center,
                    isHighlighted: vm.activeBar == .eqBand(selBand),
                    commitKey: "insp-gain-\(ch.id)-\(selBand)",
                    onBeginEdit: { vm.activateBar(.eqBand(selBand), resignTextFocus: false) },
                    onCommit: { vm.updateEQBand(ch: ch.id, band: selBand, gain: $0) }
                )
                .frame(width: 62, height: 20)

                Text("Q")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))

                DirectNumericField(
                    value: ch.qValues[selBand],
                    range: 0.1...9.0,
                    step: 0.1,
                    coarseStep: 1.0,
                    decimals: 1,
                    fontSize: 10.5,
                    textColor: .white.opacity(0.9),
                    accentColor: ch.channelColor,
                    alignment: .center,
                    commitKey: "insp-q-\(ch.id)-\(selBand)",
                    onBeginEdit: { vm.activateBar(.eqBand(selBand), resignTextFocus: false) },
                    onCommit: { vm.updateEQBand(ch: ch.id, band: selBand, q: $0) }
                )
                .frame(width: 42, height: 20)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.04))
        .cornerRadius(6)
    }

    private var bandControlsTable: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            HStack(spacing: vm.isParametricEQ ? 4 : 1) {
                ForEach(0..<31, id: \.self) { band in
                    let bandGain = ch.isBypassEQ ? 0.0 : ch.gains[band]
                    let isTuned = abs(bandGain) >= 0.05
                    let isBandActive = (vm.activeBar == .eqBand(band))
                    let isSelected = (vm.selectedEQBand == band)

                    VStack(spacing: 3) {
                        Text(EQMath.freqLabels[band])
                            .font(.system(size: 8.5, weight: (isTuned || isBandActive) ? .bold : .medium))
                            .foregroundColor(isBandActive ? ch.channelColor : (isTuned ? .white : .white.opacity(0.65)))
                            .lineLimit(1)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                vm.activateBar(.eqBand(band))
                            }

                        if vm.isParametricEQ {
                            DirectNumericField(
                                value: Double(ch.freqs[band]),
                                range: 20...20000,
                                step: 1,
                                coarseStep: 10,
                                decimals: 0,
                                fontSize: 9,
                                textColor: .white.opacity(0.92),
                                accentColor: ch.channelColor,
                                alignment: .center,
                                commitKey: "eq-freq-\(ch.id)-\(band)",
                                onBeginEdit: { vm.activateBar(.eqBand(band), resignTextFocus: false) },
                                onCommit: { vm.updateEQBand(ch: ch.id, band: band, freq: Int($0.rounded())) }
                            )
                            .frame(width: 44, height: 18)
                        }

                        AdjustableVerticalBar(
                            value: Binding(
                                get: { ch.isBypassEQ ? 0.0 : ch.gains[band] },
                                set: { vm.updateEQBand(ch: ch.id, band: band, gain: $0) }
                            ),
                            range: -15.0...10.0,
                            step: 0.1,
                            tint: ch.channelColor,
                            isActive: isBandActive,
                            onActivate: { vm.activateBar(.eqBand(band)) },
                            onReset: { vm.updateEQBand(ch: ch.id, band: band, gain: 0.0) }
                        )
                        .frame(width: vm.isParametricEQ ? 30 : 25, height: 68)

                        DirectNumericField(
                            value: bandGain,
                            range: -15.0...10.0,
                            step: 0.1,
                            coarseStep: 1.0,
                            decimals: 1,
                            fontSize: vm.isParametricEQ ? 9 : 8.2,
                            fontWeight: isTuned ? .bold : .regular,
                            textColor: isTuned ? ch.channelColor : .white.opacity(0.88),
                            accentColor: ch.channelColor,
                            alignment: .center,
                            isHighlighted: isBandActive,
                            commitKey: "eq-gain-\(ch.id)-\(band)",
                            onBeginEdit: { vm.activateBar(.eqBand(band), resignTextFocus: false) },
                            onCommit: { vm.updateEQBand(ch: ch.id, band: band, gain: $0) }
                        )
                        .frame(width: vm.isParametricEQ ? 44 : 28, height: vm.isParametricEQ ? 18 : 16)

                        DirectNumericField(
                            value: ch.qValues[band],
                            range: 0.1...9.0,
                            step: 0.1,
                            coarseStep: 1.0,
                            decimals: 1,
                            prefix: vm.isParametricEQ ? "" : "Q",
                            fontSize: vm.isParametricEQ ? 9 : 7.5,
                            textColor: vm.isParametricEQ ? .white.opacity(0.85) : .white.opacity(0.58),
                            accentColor: ch.channelColor,
                            alignment: .center,
                            commitKey: "eq-q-\(ch.id)-\(band)",
                            onBeginEdit: { vm.activateBar(.eqBand(band), resignTextFocus: false) },
                            onCommit: { vm.updateEQBand(ch: ch.id, band: band, q: $0) }
                        )
                        .frame(width: vm.isParametricEQ ? 44 : 28, height: vm.isParametricEQ ? 18 : 14)
                    }
                    .frame(width: vm.isParametricEQ ? 48 : 29)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 1)
                    .background(
                        isBandActive || draggedBand == band
                            ? ch.channelColor.opacity(0.13)
                            : (isSelected ? Color.white.opacity(0.06) : (isTuned ? ch.channelColor.opacity(0.07) : Color.clear))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(isBandActive ? ch.channelColor.opacity(0.45) : Color.clear, lineWidth: 0.8)
                    )
                    .cornerRadius(4)
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(height: vm.isParametricEQ ? 168 : 134)
        .background(Color.black.opacity(0.28))
        .cornerRadius(6)
    }
}
