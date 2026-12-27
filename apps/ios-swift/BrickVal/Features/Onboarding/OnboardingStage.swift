import SwiftUI

enum OnboardingAnchor: Hashable {
    case tile(PrimaryGoal)
    case portrait(PrimaryGoal)
    case bust
    case standing
}

/// Screens report where the tile and the character belong; the stage behind them moves both.
struct OnboardingAnchorKey: PreferenceKey {
    static var defaultValue: [OnboardingAnchor: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [OnboardingAnchor: Anchor<CGRect>], nextValue: () -> [OnboardingAnchor: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    func onboardingAnchor(_ anchor: OnboardingAnchor) -> some View {
        // Transform, not set: a tile must not replace the anchor of the character inside it.
        transformAnchorPreference(key: OnboardingAnchorKey.self, value: .bounds) { $0[anchor] = $1 }
    }
}

/// The backdrop for every step. The tapped tile opens into the whole page, and its
/// character walks on to the next screen. It sits behind the screens, not in their
/// stack: SwiftUI draws a leaving screen under its siblings, which would hide its fade.
struct OnboardingStage: View {
    let step: OnboardingStep
    let goal: PrimaryGoal?
    let anchors: [OnboardingAnchor: Anchor<CGRect>]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.white
                if let goal {
                    tile(goal, in: proxy).id(goal)
                    if step == .personal, let bust = anchors[.bust].map({ proxy[$0] }) {
                        Circle()
                            .fill(goal.tint)
                            .frame(width: bust.width, height: bust.width)
                            .position(x: bust.midX, y: bust.maxY - bust.width / 2)
                            .transition(.asymmetric(
                                insertion: reduceMotion ? .opacity : .scale(scale: 0.6, anchor: UnitPoint(x: bust.midX / proxy.size.width, y: bust.midY / proxy.size.height)).combined(with: .opacity),
                                removal: .opacity.animation(.easeOut(duration: 0.2))
                            ))
                    }
                    if let rect = figureRect(goal, in: proxy) {
                        figure(goal, rect: rect)
                            .id(reduceMotion ? step : .goal)
                            .transition(.opacity.animation(.easeOut(duration: 0.2)))
                    }
                }
                if step == .timeSaved {
                    OnboardingBlueBackdrop().transition(.opacity)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func tile(_ goal: PrimaryGoal, in proxy: GeometryProxy) -> some View {
        // A little past the edges, so no white line is left while the opening slows down.
        let page = CGRect(origin: .zero, size: proxy.size).insetBy(dx: -8, dy: -8)
        let closed = step == .goal && !reduceMotion
        let rect = closed ? anchors[.tile(goal)].map { proxy[$0] } ?? page : page
        return goal.color
            .animation(coverAnimation) { $0.opacity(step == .personal ? 1 : 0) }
            .frame(width: rect.width, height: rect.height)
            .clipShape(.rect(cornerRadius: closed ? 24 : 0))
            .position(x: rect.midX, y: rect.midY)
    }

    private func figure(_ goal: PrimaryGoal, rect: CGRect) -> some View {
        let isBust = step == .personal
        let side = isBust ? rect.width * 226 / 206 : rect.width
        let radius = isBust ? rect.width / 2 : step == .goal ? 24 : 0
        return Image(goal.figure)
            .resizable()
            .animation(coverAnimation) { $0.opacity(step == .goal ? 0 : 1) }
            .frame(width: side, height: side)
            .frame(width: rect.width, height: rect.height, alignment: .top)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: isBust && goal.figureStandsAside ? radius : 0,
                bottomLeadingRadius: radius,
                bottomTrailingRadius: radius
            ))
            .position(x: rect.midX, y: rect.midY)
    }

    private func figureRect(_ goal: PrimaryGoal, in proxy: GeometryProxy) -> CGRect? {
        let anchor: OnboardingAnchor? = switch step {
        case .goal: .portrait(goal)
        case .personal: .bust
        case .method: .standing
        default: nil
        }
        return anchor.flatMap { anchors[$0] }.map { proxy[$0] }
    }

    /// The tile on the goal screen has an exact copy underneath, so the copy can take
    /// over at once when it opens, and hand back only when it has closed again.
    private var coverAnimation: Animation? {
        if reduceMotion { return .easeOut(duration: 0.2) }
        return switch step {
        case .personal: nil
        case .goal: .easeOut(duration: 0.15).delay(0.5)
        default: .easeInOut(duration: 0.45)
        }
    }
}

struct OnboardingBlueBackdrop: View {
    var body: some View {
        LinearGradient(stops: [
            .init(color: Color(onboardingHex: 0x0B2C6E), location: 0.14),
            .init(color: Color(onboardingHex: 0x1B4E9E), location: 0.46),
            .init(color: Color(onboardingHex: 0x2A66B8), location: 0.76),
            .init(color: Color(onboardingHex: 0x2F6FC2), location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .overlay { Image("OnboardingGrain").resizable(resizingMode: .tile) }
    }
}
