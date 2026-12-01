import SwiftUI

struct ChannelStripView: View {
    @ObservedObject var vm: DSPViewModel
    @State private var linkPromptPairIndex: Int?

    private var zh: Bool { vm.language == .zh }

    var body: some View {
        VStack(spacing: 6) {
            headerBar

            let pairCount = vm.activeChannelCount / 2
            HStack(spacing: 6) {
                ForEach(0..<pairCount, id: \.self) { pairIdx in
                    let leftCh = pairIdx * 2
                    let rightCh = pairIdx * 2 + 1
                    HStack(spacing: 4) {
                        channelCard(chIndex: leftCh)
                        linkButton(pairIdx: pairIdx)
                        channelCard(chIndex: rightCh)
                    }
                    .padding(5)
                    .background(Color.white.opacity(0.03))
                    .cornerRadius(8)
                }
            }
        }
        .padding(10)
        .background(Color(red: 0.10, green: 0.115, blue: 0.14))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .confirmationDialog(
            zh ? "声道联调 (L & R Link)" : "Channel Linking (L & R)",
            isPresented: Binding(
                get: { linkPromptPairIndex != nil },
                set: { if !$0 { linkPromptPairIndex = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let p = linkPromptPairIndex {
                Button(zh ? "左 -> 右 复制并联调 (CH\(p * 2 + 1) -> CH\(p * 2 + 2))" : "Copy Left -> Right & Link (CH\(p * 2 + 1) -> CH\(p * 2 + 2))") {
                    vm.linkPair(pairIndex: p, copyLeftToRight: true)
                    linkPromptPairIndex = nil
                }
                Button(zh ? "右 -> 左 复制并联调 (CH\(p * 2 + 2) -> CH\(p * 2 + 1))" : "Copy Right -> Left & Link (CH\(p * 2 + 2) -> CH\(p * 2 + 1))") {
                    vm.linkPair(pairIndex: p, copyLeftToRight: false)
                    linkPromptPairIndex = nil
                }
                Button(zh ? "取消" : "Cancel", role: .cancel) {
                    linkPromptPairIndex = nil
                }
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            Text(zh ? "输出声道 (1–\(vm.activeChannelCount) CH)" : "Output Channels (1–\(vm.activeChannelCount) CH)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.9))

            Picker(zh ? "延时单位" : "Delay Unit", selection: $vm.delayUnit) {
                ForEach(DelayUnit.allCases) { unit in
                    Text(unit.label).tag(unit)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 210)
            .controlSize(.small)

            Text(vm.delayUnit == .ms ? "0–10 ms" : (vm.delayUnit == .cm ? "0–\(Int(DSPViewModel.maxDelayCm)) cm" : "0–\(Int(DSPViewModel.maxDelayInch)) in"))
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.white.opacity(0.5))

            Spacer()

            Button(zh ? "默认喇叭布局" : "Default Layout") {
                vm.applyDefaultSpeakerLayout(empty: false)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button(zh ? "清空喇叭设置" : "Clear Outputs") {
                vm.applyDefaultSpeakerLayout(empty: true)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private func linkButton(pairIdx: Int) -> some View {
        let leftCh = pairIdx * 2
        let isLinked = vm.channels[leftCh].linkedChannel != nil
        return Button {
            if isLinked {
                vm.unlinkPair(pairIndex: pairIdx)
            } else {
                linkPromptPairIndex = pairIdx
            }
        } label: {
            Image(systemName: isLinked ? "link" : "link.badge.plus")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(isLinked ? Color(red: 1.0, green: 0.349, blue: 0.004) : .white.opacity(0.45))
                .frame(width: 20, height: 28)
                .background(Color.white.opacity(isLinked ? 0.14 : 0.05))
                .cornerRadius(5)
        }
        .buttonStyle(.plain)
        .help(isLinked ? (zh ? "取消联调" : "Unlink Pair") : (zh ? "联调左右声道" : "Link L/R Pair"))
    }

    private func channelCard(chIndex: Int) -> some View {
        let ch = vm.channels[chIndex]
        let isSelected = (vm.selectedChannelIndex == chIndex)
        let isActiveModel = chIndex < vm.activeChannelCount

        return VStack(spacing: 5) {
            // Top badge & Clip indicator
            HStack(spacing: 4) {
                Circle()
                    .fill(ch.channelColor)
                    .frame(width: 8, height: 8)
                Text("CH\(chIndex + 1)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                ResourceLoader.swiftUIImage(named: ch.isClipped ? "clip_p" : "clip_n")
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 14, height: 14)
                    .help(ch.isClipped ? "CLIP" : "Normal")
            }

            // Speaker Type Picker
            Picker("", selection: Binding(
                get: { ch.speakerOption },
                set: { vm.setChannelSpeaker(chIndex, option: $0) }
            )) {
                ForEach(SpeakerOption.allCases) { opt in
                    Text(opt.label).tag(opt)
                }
            }
            .labelsHidden()
            .controlSize(.mini)

            // Gain bar & direct editable dB readout
            let isGainActive = (vm.activeBar == .channelGain(chIndex))
            VStack(spacing: 2) {
                AdjustableHorizontalBar(
                    value: Binding(
                        get: { ch.volGain },
                        set: { vm.setChannelGain(chIndex, db: ($0 * 2).rounded() / 2) }
                    ),
                    range: -60.0...6.0,
                    step: 0.5,
                    tint: ch.channelColor,
                    isActive: isGainActive,
                    trackHeight: 4,
                    thumbDiameter: 10,
                    onActivate: { vm.activateBar(.channelGain(chIndex)) }
                )

                DirectNumericField(
                    value: ch.volGain,
                    range: -60.0...6.0,
                    step: 0.5,
                    coarseStep: 2.0,
                    decimals: 1,
                    suffix: " dB",
                    fontSize: 10,
                    textColor: Color(red: 0.85, green: 0.88, blue: 0.94),
                    accentColor: ch.channelColor,
                    alignment: .center,
                    isHighlighted: isGainActive,
                    commitKey: "ch-gain-\(chIndex)",
                    onBeginEdit: { vm.activateBar(.channelGain(chIndex), resignTextFocus: false) },
                    onCommit: { vm.setChannelGain(chIndex, db: $0) }
                )
                .frame(width: 66, height: 17)
            }

            // Mute & 180 Phase row
            HStack(spacing: 4) {
                Button {
                    vm.toggleChannelMute(chIndex)
                } label: {
                    Text(ch.isMuted ? "MUTE" : "ON")
                        .font(.system(size: 9, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                        .background(ch.isMuted ? Color.red.opacity(0.85) : Color.green.opacity(0.28))
                        .foregroundColor(.white)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)

                Button {
                    vm.toggleChannelPhase(chIndex)
                } label: {
                    HStack(spacing: 2) {
                        ResourceLoader.swiftUIImage(named: ch.phase180 ? "phse_p" : "phse_n")
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 11, height: 11)
                        Text(ch.phase180 ? "180°" : "0°")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                    .background(ch.phase180 ? Color(red: 1.0, green: 0.349, blue: 0.004).opacity(0.8) : Color.white.opacity(0.1))
                    .foregroundColor(.white)
                    .cornerRadius(4)
                }
                .buttonStyle(.plain)
            }

            // Delay bar & direct editable reading (0–10.00 ms / 0–346 cm / 0–136 in)
            let maxDelay = vm.maxDelayDisplay
            let delayValue = vm.delayDisplayValue(for: ch.delayRaw)
            let isDelayActive = (vm.activeBar == .channelDelay(chIndex))
            VStack(spacing: 2) {
                AdjustableHorizontalBar(
                    value: Binding(
                        get: { delayValue },
                        set: { vm.setChannelDelay(chIndex, displayValue: $0) }
                    ),
                    range: 0...maxDelay,
                    step: vm.delayStep,
                    tint: Color(red: 0.78, green: 0.84, blue: 0.94),
                    isActive: isDelayActive,
                    trackHeight: 4,
                    thumbDiameter: 10,
                    onActivate: { vm.activateBar(.channelDelay(chIndex)) }
                )

                DirectNumericField(
                    value: delayValue,
                    range: 0...maxDelay,
                    step: vm.delayStep,
                    coarseStep: vm.delayCoarseStep,
                    decimals: vm.delayUnit == .ms ? 2 : 0,
                    suffix: vm.delayUnitSuffix,
                    fontSize: 9.5,
                    textColor: .white.opacity(0.85),
                    accentColor: ch.channelColor,
                    alignment: .center,
                    isHighlighted: isDelayActive,
                    commitKey: "ch-delay-\(chIndex)-\(vm.delayUnit.rawValue)",
                    onBeginEdit: { vm.activateBar(.channelDelay(chIndex), resignTextFocus: false) },
                    onCommit: { vm.setChannelDelay(chIndex, displayValue: $0) }
                )
                .frame(width: 66, height: 17)
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(isSelected ? Color(red: 0.18, green: 0.21, blue: 0.27) : Color(red: 0.13, green: 0.15, blue: 0.19))
        .cornerRadius(6)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? ch.channelColor : Color.white.opacity(0.08), lineWidth: isSelected ? 1.8 : 0.8)
        )
        .opacity(isActiveModel ? 1.0 : 0.45)
        .contentShape(Rectangle())
        .onTapGesture {
            vm.selectedChannelIndex = chIndex
        }
    }
}
