import SwiftUI

enum OnboardingSample {
    /// The day the BrickLink sold averages in the demo were read: 24 December 2026.
    static let priceDate = Date(timeIntervalSince1970: 1_798_113_600)
}

/// The character from the last screen stands behind the answers.
struct OnboardingPriceMethodView: View {
    let goal: PrimaryGoal
    let selection: PriceMethod?
    let isAdvancing: Bool
    let choose: (PriceMethod) -> Void

    var body: some View {
        OnboardingScreen { _ in
            VStack(spacing: 0) {
                OnboardingTitle(text: "How do you price LEGO today?", subtitle: "No wrong answer.")
                    .modifier(OnboardingEntrance(order: 0))
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 250, minHeight: 110, idealHeight: 110, maxHeight: 250)
                    .onboardingAnchor(.standing)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: goal.figureStandsAside ? .bottomLeading : .bottom)
                    .padding(.horizontal, -24)
                    .environment(\.layoutDirection, .leftToRight)
                    .padding(.top, 12)
                VStack(spacing: 12) {
                    ForEach(PriceMethod.allCases) { row($0) }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    private func row(_ method: PriceMethod) -> some View {
        let isSelected = selection == method
        return Button {
            choose(method)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(method.label).font(.title3.bold())
                    Text(method.detail).font(.subheadline).opacity(0.82)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.system(size: 17, weight: .bold))
            }
            .foregroundStyle(isSelected ? .white : .black)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 80)
            .background(isSelected ? Color.black : OnboardingPalette.fill, in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(isSelected ? .clear : OnboardingPalette.line) }
        }
        .buttonStyle(OnboardingPressStyle())
        .opacity(isAdvancing && !isSelected ? 0.35 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("method.\(method.rawValue)")
    }
}

/// What the answer means for one real figure: the sold average against a hoped-for price.
struct OnboardingPriceAnswerView: View {
    let method: PriceMethod
    let next: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var marked = false

    var body: some View {
        OnboardingScreen { _ in
            VStack(spacing: 14) {
                OnboardingTitle(text: method.answer, subtitle: method.answerDetail)
                    .modifier(OnboardingEntrance(order: 0))
                OnboardingArtwork(size: CGSize(width: 342, height: 300)) { priceScale }
                    .frame(minHeight: 220, maxHeight: .infinity)
                    .accessibilityLabel(method == .guess
                        ? Text("One used figure sold for $27.19 on average. A guess could land well below or far above.")
                        : Text("One used figure sold for $27.19 on average. An example listing asks $45."))
                    .modifier(OnboardingEntrance(order: 1.5))
                Group {
                    if method == .guess {
                        Text("BrickLink average for used sales, \(OnboardingSample.priceDate, format: .dateTime.day().month(.abbreviated).year())")
                    } else {
                        Text("Example listing. Sold average from BrickLink, used, \(OnboardingSample.priceDate, format: .dateTime.day().month(.abbreviated).year()).")
                    }
                }
                .font(.footnote)
                .foregroundStyle(OnboardingPalette.grey)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)
            }
        } footer: {
            OnboardingActionButton(title: "Let me try it", action: next)
                .accessibilityIdentifier("answer.continue")
        }
        .onAppear {
            withAnimation(OnboardingMotion.glide(reduceMotion).delay(reduceMotion ? 0 : 0.45)) { marked = true }
        }
    }

    // $0 to $50 across 342 points.
    private var priceScale: some View {
        ZStack(alignment: .topLeading) {
            Image("OnboardingLantern")
                .resizable()
                .frame(width: 104, height: 203)
                .shadow(color: .black.opacity(0.22), radius: 9, y: 11)
                .position(x: 186, y: 101.5)
            Capsule()
                .fill(Color(onboardingHex: 0xE4E4E9))
                .frame(width: 342, height: 8)
                .position(x: 171, y: 222)
            if method == .guess {
                Capsule()
                    .fill(OnboardingPalette.amber)
                    .frame(width: marked ? 268 : 24, height: 16)
                    .position(x: marked ? 174 : 186, y: 222)
                value(nil, "your guess,\nsomewhere", color: OnboardingPalette.deepAmber)
                    .frame(width: 100, alignment: .topLeading)
                    .multilineTextAlignment(.leading)
                    .offset(x: 0, y: 240)
                    .opacity(marked ? 1 : 0)
            } else {
                Circle()
                    .fill(.white)
                    .strokeBorder(Color(onboardingHex: 0xC98500), lineWidth: 3)
                    .frame(width: 20, height: 20)
                    .position(x: marked ? 306 : 186, y: 222)
                    .opacity(marked ? 1 : 0)
                value("$45", "asking", color: OnboardingPalette.deepAmber)
                    .frame(width: 84)
                    .position(x: 303, y: 265)
                    .opacity(marked ? 1 : 0)
            }
            Circle()
                .fill(OnboardingPalette.green)
                .strokeBorder(.white, lineWidth: 4)
                .frame(width: 24, height: 24)
                .shadow(color: .black.opacity(0.3), radius: 2.5, y: 1)
                .position(x: 186, y: 222)
            value("$27.19", "sold average", color: OnboardingPalette.green)
                .frame(width: 150)
                .position(x: 186, y: 265)
        }
    }

    private func value(_ price: String?, _ label: LocalizedStringKey, color: Color) -> some View {
        VStack(spacing: 1) {
            if let price {
                Text(verbatim: price)
                    .font(.system(size: 26, weight: .heavy))
                    .tracking(-0.8)
            }
            Text(label)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(color)
        .multilineTextAlignment(.center)
    }
}
