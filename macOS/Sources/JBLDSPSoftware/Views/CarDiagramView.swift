import SwiftUI

struct CarDiagramView: View {
    @ObservedObject var vm: DSPViewModel

    private var zh: Bool { vm.language == .zh }

    /// Speaker position groups mapped onto normalized (x, y) coordinates over `car.png`.
    /// Pos codes from `SpeakerOption`:
    /// 1: Center1, 2: FL, 3: FR, 4: RL, 5: RR, 6: Center2, 7: Sub1, 8: Sub2
    private static let posCoordinates: [UInt8: CGPoint] = [
        2: CGPoint(x: 0.25, y: 0.30), // FL
        1: CGPoint(x: 0.50, y: 0.22), // CENTER1
        3: CGPoint(x: 0.75, y: 0.30), // FR
        4: CGPoint(x: 0.24, y: 0.62), // RL
        6: CGPoint(x: 0.50, y: 0.56), // CENTER2
        5: CGPoint(x: 0.76, y: 0.62), // RR
        7: CGPoint(x: 0.37, y: 0.84), // SUB1
        8: CGPoint(x: 0.63, y: 0.84)  // SUB2
    ]

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(zh ? "声场示意 (Car Staging)" : "Car Speaker Map")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                Text(vm.deviceModelName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color(red: 1.0, green: 0.349, blue: 0.004))
            }

            GeometryReader { geo in
                ZStack {
                    ResourceLoader.swiftUIImage(named: "car")
                        .aspectRatio(contentMode: .fit)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .opacity(0.92)

                    // Group active channels by speakerPos so multi-way (TW/MR/WF) stack neatly
                    ForEach(Array(Self.posCoordinates.keys.sorted()), id: \.self) { pos in
                        let group = vm.channels.filter { $0.speakerPos == pos && $0.speakerOption != .notUsed }
                        if !group.isEmpty, let pt = Self.posCoordinates[pos] {
                            speakerNode(channels: group)
                                .position(x: geo.size.width * pt.x, y: geo.size.height * pt.y)
                        }
                    }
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
    }

    private func speakerNode(channels: [DSPChannelState]) -> some View {
        let isSelectedGroup = channels.contains { $0.id == vm.selectedChannelIndex }
        return VStack(spacing: 2) {
            ZStack {
                ResourceLoader.swiftUIImage(named: "light")
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 24, height: 24)
                    .opacity(isSelectedGroup ? 1.0 : 0.45)

                Circle()
                    .stroke(isSelectedGroup ? Color(red: 1.0, green: 0.349, blue: 0.004) : Color.clear, lineWidth: 2)
                    .frame(width: 26, height: 26)
            }

            HStack(spacing: 2) {
                ForEach(channels) { ch in
                    Button {
                        vm.selectedChannelIndex = ch.id
                    } label: {
                        Text("\(ch.id + 1)")
                            .font(.system(size: 9, weight: .bold))
                            .frame(width: 16, height: 15)
                            .background(vm.selectedChannelIndex == ch.id ? ch.channelColor : Color.black.opacity(0.75))
                            .foregroundColor(vm.selectedChannelIndex == ch.id ? .black : (ch.isMuted ? .gray : .white))
                            .cornerRadius(3)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(ch.channelColor.opacity(0.8), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("CH\(ch.id + 1): \(ch.speakerOption.label)")
                }
            }
        }
    }
}
