import SwiftUI

/// Two towers in two steps: the three apps pile up first, then BrickValue lands as one
/// brick and says how many times faster it is.
struct OnboardingTimeSavedView: View {
    /// Kept from the first moment: the brick lands in the header while this screen still plays.
    @State var isReturning: Bool
    let goal: PrimaryGoal?
    let landed: () -> Void
    let next: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBuilt = false
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize = 32.0

    // Seconds: before the first brick, between bricks, and the extra pause after each app.
    private static let start = 0.3
    private static let gap = 0.17
    private static let pause = 0.24
    private static let answerAt = arrival(8) + 0.71
    private static func arrival(_ brick: Int) -> Double { start + Double(brick) * gap + Double(brick / 3) * pause }

    private var isStill: Bool { reduceMotion || isReturning }

    var body: some View {
        OnboardingScreen { _ in
            VStack(alignment: .leading, spacing: 8) {
                Text(goal?.timeSavedHeadline ?? "You do the collecting.\nWe’ll check the prices.")
                    .font(.system(size: headlineSize, weight: .heavy))
                    .tracking(-1)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                OnboardingArtwork(size: Self.scene) { towers }
                    .padding(.horizontal, -24)
                    .frame(minHeight: 260, maxHeight: .infinity)
                    .accessibilityLabel("Pricing in three apps, Brickognize, BrickLink and eBay, is a tall stack of bricks. BrickValue is one brick, about 60 times faster.")
                Text("Our estimate, at 60 figures per photo. Not to scale.")
                    .font(.footnote)
                    .foregroundStyle(Color(onboardingHex: 0xF6F9FF))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
        } footer: {
            OnboardingActionButton(title: "Continue", fill: OnboardingPalette.mint, ink: Color(onboardingHex: 0x04130C), action: next)
                .accessibilityIdentifier("timeSaved.continue")
        }
        .foregroundStyle(.white)
        .task {
            isBuilt = true
            if !isStill {
                do { try await Task.sleep(for: .seconds(Self.answerAt + 1.15)) } catch { return }
            }
            landed()
        }
    }

    // MARK: Picture, drawn 390 points wide with the floor at y 348

    private static let scene = CGSize(width: 390, height: 410)
    private static let floor = 348.0
    private static let brick = CGSize(width: 133, height: 66.5)
    private static let brickPitch = 35.4
    private static let apps = [("Brickognize", "OnboardingBrickLow"), ("BrickLink", "OnboardingBrickMid"), ("eBay", "OnboardingBrickTop")]

    private var towers: some View {
        ZStack {
            floorPiece("OnboardingFloor")
            floorPiece("OnboardingFloorLeft").modifier(fade(at: Self.arrival(0) + 0.26, duration: 0.6))
            floorPiece("OnboardingFloorRight").modifier(fade(at: Self.answerAt + 0.26, duration: 0.6))
            ForEach(0..<9) { index in
                let app = Self.apps[index / 3]
                brickView(app.1, name: index % 3 == 1 ? app.0 : nil, ink: Color(onboardingHex: 0x4A1C04))
                    .position(x: 103.8, y: Self.floor - Double(index) * Self.brickPitch - 19.2)
                    .modifier(drop(at: Self.arrival(index)))
            }
            brickView("OnboardingBrickMint", name: "BrickValue", ink: Color(onboardingHex: 0x04381F))
                .position(x: 286.2, y: Self.floor - 19.2)
                .modifier(drop(at: Self.answerAt))
            caption("Three apps").position(x: 103.8, y: Self.floor + 42)
            caption("One app").position(x: 286.2, y: Self.floor + 42)
                .modifier(fade(at: Self.answerAt + 0.2, duration: 0.32))
            VStack(spacing: 2) {
                HStack(alignment: .bottom, spacing: 0) {
                    counter
                    Text("x")
                        .font(.system(size: 90, weight: .heavy))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .frame(height: 86)
                }
                Text("faster")
                    .font(.system(size: 32, weight: .heavy))
                    .tracking(-1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .foregroundStyle(OnboardingPalette.mint)
            .frame(width: 184)
            .position(x: 286.2, y: Self.floor - 156)
            .modifier(fade(at: Self.answerAt + 0.33, duration: 0.32))
        }
    }

    /// 1, 10, 20 … 60 on one strip, seen through a window one line tall.
    private var counter: some View {
        let line = 86.0
        return VStack(alignment: .trailing, spacing: 0) {
            ForEach([1, 10, 20, 30, 40, 50, 60], id: \.self) { number in
                Text(verbatim: "\(number)")
                    .font(.system(size: 90, weight: .heavy))
                    .tracking(-5)
                    .fixedSize()
                    .frame(height: line)
            }
        }
        .offset(y: isBuilt ? -line * 6 : 0)
        .animation(isStill ? nil : .timingCurve(0.3, 0.35, 0.2, 1, duration: 1.1).delay(Self.answerAt + 0.33), value: isBuilt)
        .frame(height: line, alignment: .top)
        .clipped()
    }

    private func brickView(_ image: String, name: String?, ink: Color) -> some View {
        Image(image)
            .resizable()
            .frame(width: Self.brick.width, height: Self.brick.height)
            .overlay {
                if let name {
                    Text(verbatim: name)
                        .font(.system(size: 18, weight: .heavy))
                        .tracking(-0.4)
                        .foregroundStyle(ink)
                        .offset(y: 8.7)
                }
            }
    }

    private func floorPiece(_ image: String) -> some View {
        Image(image)
            .resizable()
            .frame(width: 511.5, height: 95)
            .position(x: 195, y: Self.floor - 0.7)
    }

    private func caption(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 19, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: 160)
    }

    private func drop(at delay: Double) -> OnboardingCue {
        OnboardingCue(isOn: isBuilt, rise: -52, delay: isStill ? nil : delay, duration: 0.62, fade: 0.14)
    }

    private func fade(at delay: Double, duration: Double) -> OnboardingCue {
        OnboardingCue(isOn: isBuilt, rise: 0, delay: isStill ? nil : delay, duration: duration, fade: duration)
    }
}

/// One part of a drawn scene: it moves into place and appears at its own moment.
/// Without a delay it is simply there.
struct OnboardingCue: ViewModifier {
    let isOn: Bool
    let rise: CGFloat
    let delay: Double?
    let duration: Double
    let fade: Double

    func body(content: Content) -> some View {
        content
            .opacity(isOn ? 1 : 0)
            .animation(delay.map { .easeOut(duration: fade).delay($0) }, value: isOn)
            .offset(y: isOn ? 0 : rise)
            .animation(delay.map { .timingCurve(0.22, 1, 0.36, 1, duration: duration).delay($0) }, value: isOn)
    }
}
