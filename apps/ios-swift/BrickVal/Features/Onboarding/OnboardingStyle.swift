import SwiftUI

/// One curve and one press response for the whole flow.
enum OnboardingMotion {
    static func glide(_ reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.6)
    }

    /// The old screen is nearly gone before the new one arrives, so their words never pile up.
    static var handoff: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: 0.32).delay(0.13)),
            removal: .opacity.animation(.easeOut(duration: 0.18))
        )
    }
}

/// White page, black button. Only the personal screen and the time-saved screen are coloured.
enum OnboardingPalette {
    static let mint = Color(onboardingHex: 0x61FFB5)
    static let coral = Color(onboardingHex: 0xFF9478)
    static let amber = Color(onboardingHex: 0xFFC952)
    static let brickInk = Color(onboardingHex: 0x1A1304)
    static let green = Color(onboardingHex: 0x0B7A4B)
    static let deepAmber = Color(onboardingHex: 0x8A5A00)
    static let grey = Color(onboardingHex: 0x5E5E66)
    static let fill = Color(onboardingHex: 0xF5F5F7)
    static let line = Color(onboardingHex: 0xDEDEE4)
    static let screenInk = Color(onboardingHex: 0x0B120F)
}

extension Color {
    init(onboardingHex hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Parts of a screen settle in one after another while the screen fades in.
struct OnboardingEntrance: ViewModifier {
    let order: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false

    func body(content: Content) -> some View {
        content
            .opacity(settled ? 1 : 0)
            .offset(y: settled || reduceMotion ? 0 : 24)
            .onAppear {
                withAnimation(OnboardingMotion.glide(reduceMotion).delay(reduceMotion ? 0 : order * 0.07)) {
                    settled = true
                }
            }
    }
}

struct OnboardingPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct OnboardingTitle: View {
    let text: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var centered = false
    @ScaledMetric(relativeTo: .largeTitle) private var size = 32.0

    var body: some View {
        VStack(alignment: centered ? .center : .leading, spacing: 8) {
            Text(text)
                .font(.system(size: size, weight: .bold, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .foregroundStyle(OnboardingPalette.grey)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: centered ? 290 : nil)
            }
        }
        .multilineTextAlignment(centered ? .center : .leading)
        .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
    }
}

/// The size is set inside the button, so its whole width takes taps.
struct OnboardingActionButton: View {
    let title: LocalizedStringKey
    var fill = Color.black
    var ink = Color.white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(fill, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(OnboardingPressStyle())
    }
}

/// Keeps the button at the bottom. The rest scrolls only when large text doesn't fit.
struct OnboardingScreen<Content: View, Footer: View>: View {
    @ViewBuilder let content: (CGFloat) -> Content
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { proxy in
                ScrollView {
                    content(proxy.size.height)
                        .padding(.horizontal, 24)
                        .frame(maxWidth: 520, minHeight: proxy.size.height, alignment: .top)
                        .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
            footer()
                .padding(.horizontal, 24)
                .frame(maxWidth: 520)
        }
        .padding(.top, OnboardingHeader.height + 12)
        .padding(.bottom, 12)
    }
}

/// Fixed-size artwork that scales to the space it gets. Its words belong to the
/// picture, so they don't follow the text size; VoiceOver reads one description instead.
struct OnboardingArtwork<Content: View>: View {
    let size: CGSize
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            content()
                .frame(width: size.width, height: size.height)
                .scaleEffect(min(1.12, proxy.size.width / size.width, proxy.size.height / size.height))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .dynamicTypeSize(.large)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
    }
}

/// Back, three bricks that click in as people answer, and Skip.
struct OnboardingHeader: View {
    static let height = 48.0

    let goal: PrimaryGoal?
    let method: PriceMethod?
    let showsTimeSaved: Bool
    let emptyBrick: Color
    let ink: Color
    let progress: (current: Int, total: Int)
    let back: () -> Void
    let skip: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            Button(action: back) {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Back")
            .accessibilityIdentifier("onboarding.back")

            HStack(spacing: 3) {
                brick(goal?.tag, color: OnboardingPalette.coral)
                brick(method?.tag, color: OnboardingPalette.amber)
                brick(showsTimeSaved ? "60x faster" : nil, color: OnboardingPalette.mint)
            }
            .animation(OnboardingMotion.glide(reduceMotion), value: goal)
            .animation(OnboardingMotion.glide(reduceMotion), value: method)
            .animation(OnboardingMotion.glide(reduceMotion), value: showsTimeSaved)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Onboarding progress")
            .accessibilityValue("Step \(progress.current) of \(progress.total)")

            Button(action: { skip?() }) {
                Text("Skip")
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(minWidth: 52, maxWidth: 84, minHeight: 44)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .opacity(skip == nil ? 0 : 1)
            .disabled(skip == nil)
            .accessibilityHidden(skip == nil)
            .accessibilityIdentifier("onboarding.skip")
        }
        .buttonStyle(OnboardingPressStyle())
        .foregroundStyle(ink)
        .padding(.horizontal, 12)
        .clearOfWindowControls()
        .frame(height: Self.height)
        .frame(maxWidth: 520)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func brick(_ label: LocalizedStringKey?, color: Color) -> some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(emptyBrick)
            .frame(height: 26)
            .overlay {
                if let label {
                    Text(label)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(OnboardingPalette.brickInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(color, in: .rect(cornerRadius: 5))
                        .background(alignment: .top) {
                            HStack(spacing: 0) {
                                ForEach(0..<3) { _ in
                                    UnevenRoundedRectangle(topLeadingRadius: 2, topTrailingRadius: 2)
                                        .fill(color)
                                        .frame(width: 14, height: 6)
                                        .frame(maxWidth: .infinity)
                                }
                            }
                            .padding(.horizontal, 4)
                            .offset(y: -5)
                        }
                        .transition(reduceMotion ? .opacity : .offset(y: -16).combined(with: .opacity))
                }
            }
    }
}
