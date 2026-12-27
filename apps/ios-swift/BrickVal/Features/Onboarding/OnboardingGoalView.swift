import SwiftUI

/// One tap answers who someone is and what they came to do.
struct OnboardingGoalView: View {
    let selection: PrimaryGoal?
    let isAdvancing: Bool
    let choose: (PrimaryGoal) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        OnboardingScreen { _ in
            VStack(spacing: 22) {
                OnboardingTitle(
                    text: "What are you mainly here to do?",
                    subtitle: "Pick one. We’ll show you what helps most."
                )
                .modifier(OnboardingEntrance(order: 0))
                if dynamicTypeSize.isAccessibilitySize {
                    ForEach(PrimaryGoal.allCases) { tile($0) }
                } else {
                    VStack(spacing: 12) {
                        row(.catalog, .oldBox, order: 1)
                        row(.dealCheck, .resell, order: 2.5)
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    private func row(_ first: PrimaryGoal, _ second: PrimaryGoal, order: Double) -> some View {
        HStack(spacing: 12) {
            tile(first).modifier(OnboardingEntrance(order: order))
            tile(second).modifier(OnboardingEntrance(order: order + 0.75))
        }
    }

    private func tile(_ goal: PrimaryGoal) -> some View {
        Button {
            choose(goal)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(goal.label).font(.headline.bold())
                    Text(goal.detail).font(.subheadline).opacity(0.86)
                }
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding([.top, .horizontal], 16)
                Spacer(minLength: 6)
                Image(goal.figure)
                    .resizable()
                    .scaledToFit()
                    .onboardingAnchor(.portrait(goal))
                    .frame(maxWidth: .infinity, minHeight: 90, idealHeight: 90, maxHeight: 165, alignment: .bottom)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(goal.color)
            .clipShape(.rect(cornerRadius: 24))
            .onboardingAnchor(.tile(goal))
            .overlay {
                if selection == goal {
                    RoundedRectangle(cornerRadius: 28)
                        .stroke(.black, lineWidth: 3)
                        .padding(-4.5)
                }
            }
        }
        .buttonStyle(OnboardingPressStyle())
        .opacity(isAdvancing && selection != goal ? 0.35 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selection == goal ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("goal.\(goal.rawValue)")
    }
}

/// The same screen for everyone; the colour, character, words and tools follow the answer.
struct OnboardingPersonalView: View {
    let goal: PrimaryGoal
    let next: () -> Void

    var body: some View {
        OnboardingScreen { height in
            let bust = min(216, max(116, height - 390))
            VStack(spacing: 0) {
                // The stage draws the character here.
                Color.clear
                    .frame(width: bust * 206 / 216, height: bust)
                    .onboardingAnchor(.bust)
                VStack(spacing: 8) {
                    Text(goal.headline)
                        .font(.largeTitle.weight(.heavy))
                        .tracking(-0.8)
                        .accessibilityAddTraits(.isHeader)
                    Text(goal.quote).fontWeight(.semibold)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .modifier(OnboardingEntrance(order: 3))
                Spacer(minLength: 18)
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(goal.tools.enumerated()), id: \.element.id) { index, tool in
                        HStack(spacing: 14) {
                            OnboardingToolPicture(tool: tool)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(tool.name).font(.headline.bold())
                                Text(tool.detail).font(.subheadline).opacity(0.9)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .modifier(OnboardingEntrance(order: 6 + Double(index) * 1.3))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 6)
            }
        } footer: {
            OnboardingActionButton(title: "Continue", fill: Color(onboardingHex: 0xF4FBF8), ink: Color(onboardingHex: 0x0E1512), action: next)
                .modifier(OnboardingSheen(delay: 1.25))
                .modifier(OnboardingEntrance(order: 11))
                .accessibilityIdentifier("personal.continue")
        }
        .foregroundStyle(.white)
    }
}

/// A single pass of light over the button once the screen has settled.
private struct OnboardingSheen: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var passed = false

    func body(content: Content) -> some View {
        content.overlay {
            if !reduceMotion {
                GeometryReader { proxy in
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0.32),
                        .init(color: Color(onboardingHex: 0x7EAA98).opacity(0.45), location: 0.5),
                        .init(color: .clear, location: 0.68),
                    ], startPoint: .leading, endPoint: .trailing)
                    .offset(x: passed ? proxy.size.width : -proxy.size.width)
                    .onAppear {
                        withAnimation(.timingCurve(0.45, 0, 0.3, 1, duration: 0.85).delay(delay)) { passed = true }
                    }
                }
                .clipShape(.rect(cornerRadius: 16))
                .allowsHitTesting(false)
            }
        }
    }
}
