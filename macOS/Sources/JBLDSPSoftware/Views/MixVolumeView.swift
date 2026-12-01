import SwiftUI

struct MixVolumeView: View {
    @ObservedObject var vm: DSPViewModel
    @Environment(\.dismiss) private var dismiss

    private var zh: Bool { vm.language == .zh }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(zh ? "输入混音矩阵 (\(vm.activeInputCount) × \(vm.activeChannelCount) Mixer)" : "Input Mixer Matrix (\(vm.activeInputCount) × \(vm.activeChannelCount))")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    Text(zh ? "配置每个输入声道 (IN 1–\(vm.activeInputCount)) 路由至输出声道 (CH 1–\(vm.activeChannelCount)) 的混合比例 (0–100%)" : "Configure routing level (0–100%) from each Input (IN 1–\(vm.activeInputCount)) to each Output (CH 1–\(vm.activeChannelCount))")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.65))
                }
                Spacer()
                Button(zh ? "完成" : "Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 1.0, green: 0.349, blue: 0.004))
            }

            Divider()

            ScrollView([.horizontal, .vertical]) {
                Grid(alignment: .center, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        Text(zh ? "输出 \\ 输入" : "OUT \\ IN")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(width: 110, alignment: .leading)

                        ForEach(0..<vm.activeInputCount, id: \.self) { inIdx in
                            Text("IN \(inIdx + 1)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(Color(red: 0.20, green: 0.77, blue: 0.92))
                                .frame(width: 96)
                        }

                        Text(zh ? "快捷" : "Quick")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(width: 80)
                    }

                    Divider()

                    ForEach(0..<vm.activeChannelCount, id: \.self) { chIdx in
                        let ch = vm.channels[chIdx]
                        GridRow {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(ch.channelColor)
                                    .frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("CH \(chIdx + 1)")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.white)
                                    Text(ch.speakerOption.label)
                                        .font(.system(size: 9))
                                        .foregroundColor(.white.opacity(0.6))
                                }
                            }
                            .frame(width: 110, alignment: .leading)

                            ForEach(0..<vm.activeInputCount, id: \.self) { inIdx in
                                let val = ch.mixerInputs[inIdx]
                                let barTarget = AdjustableBarTarget.mixer(outputCh: chIdx, inputIdx: inIdx)
                                let isBarActive = (vm.activeBar == barTarget)
                                let tint = val > 0 ? Color(red: 1.0, green: 0.349, blue: 0.004) : .gray
                                VStack(spacing: 2) {
                                    AdjustableHorizontalBar(
                                        value: Binding(
                                            get: { Double(val) },
                                            set: { vm.setMixerValue(outputCh: chIdx, inputIdx: inIdx, value: Int($0.rounded())) }
                                        ),
                                        range: 0...100,
                                        step: 1,
                                        tint: tint,
                                        isActive: isBarActive,
                                        trackHeight: 4,
                                        thumbDiameter: 10,
                                        onActivate: { vm.activateBar(barTarget) }
                                    )

                                    HStack(spacing: 4) {
                                        DirectNumericField(
                                            value: Double(val),
                                            range: 0...100,
                                            step: 1,
                                            coarseStep: 5,
                                            decimals: 0,
                                            suffix: "%",
                                            fontSize: 9.5,
                                            textColor: val > 0 ? .white : .white.opacity(0.55),
                                            accentColor: Color(red: 1.0, green: 0.349, blue: 0.004),
                                            alignment: .center,
                                            isHighlighted: isBarActive,
                                            commitKey: "mixer-\(chIdx)-\(inIdx)",
                                            onBeginEdit: { vm.activateBar(barTarget, resignTextFocus: false) },
                                            onCommit: { vm.setMixerValue(outputCh: chIdx, inputIdx: inIdx, value: Int($0.rounded())) }
                                        )
                                        .frame(width: 44, height: 17)

                                        Button(val > 0 ? "ON" : "OFF") {
                                            vm.setMixerValue(outputCh: chIdx, inputIdx: inIdx, value: val > 0 ? 0 : 100)
                                        }
                                        .font(.system(size: 8, weight: .bold))
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                    }
                                }
                                .frame(width: 96)
                            }

                            Button(zh ? "清零" : "Zero") {
                                for i in 0..<vm.activeInputCount {
                                    vm.setMixerValue(outputCh: chIdx, inputIdx: i, value: 0)
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .frame(width: 80)
                        }
                    }
                }
                .padding(8)
            }
            .background(Color.black.opacity(0.25))
            .cornerRadius(8)
        }
        .padding(16)
        .frame(width: 840, height: 520)
        .background(Color(red: 0.11, green: 0.125, blue: 0.155))
        .preferredColorScheme(.dark)
        .onWindowArrowKeys { dir, shift in
            vm.handleArrowKey(dir, shift: shift, inMixerSheet: true)
        }
    }
}
