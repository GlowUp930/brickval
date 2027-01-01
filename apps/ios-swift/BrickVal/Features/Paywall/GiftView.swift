import SwiftUI

/// Appears once over the paywall, after someone closes Apple's payment sheet.
/// The box opens to a cheaper yearly plan. Closing it returns to the paywall.
struct GiftView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 31.0
    @ScaledMetric(relativeTo: .title) private var priceSize = 26.0
    @ScaledMetric(relativeTo: .headline) private var buttonSize = 18.0
    @ScaledMetric(relativeTo: .body) private var bodySize = 17.0
    @ScaledMetric(relativeTo: .footnote) private var smallSize = 14.0
    @State private var isOpen = false
    let model: PaywallModel
    let gift: GiftOffer

    private static let ink = Color(onboardingHex: 0x17141C)
    private static let secondaryInk = Color(onboardingHex: 0x66616D)

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                page(proxy) { closedGift }
                    .offset(x: isOpen && !reduceMotion ? (layoutDirection == .rightToLeft ? 120 : -120) : 0)
                    .accessibilityHidden(isOpen)

                if isOpen {
                    page(proxy) { openedGift }
                        .background {
                            Color.white
                                .shadow(color: Self.ink.opacity(0.14), radius: 25)
                                .ignoresSafeArea()
                        }
                        .overlay {
                            if !reduceMotion { BrickConfetti().ignoresSafeArea() }
                        }
                        .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                }

                closeButton
                    .padding(.leading, 14 + proxy.windowControlsWidth)
                    .padding(.top, 3)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .foregroundStyle(Self.ink)
        .preferredColorScheme(.light)
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .alert(model.notice ?? "", isPresented: Binding(get: { model.notice != nil }, set: { if !$0 { model.notice = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func page(_ proxy: GeometryProxy, @ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            VStack(spacing: 0, content: content)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
                .padding(.horizontal, 20)
                .padding(.top, 47)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height + proxy.safeAreaInsets.bottom)
        }
        .ignoresSafeArea(edges: .bottom)
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }

    private var closeButton: some View {
        Button { model.closeGift() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .bold))
                .frame(width: 44, height: 44)
                .background(Color(onboardingHex: 0xF1EFF3), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
        .accessibilityIdentifier("gift.close")
    }

    @ViewBuilder
    private var closedGift: some View {
        Text("We have a gift for you")
            .font(.system(size: titleSize, weight: .heavy))
            .tracking(isLatin ? -0.8 : 0)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 22)
        Text("Open it to see what’s inside.")
            .font(.system(size: bodySize, weight: .medium))
            .foregroundStyle(Self.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
        Spacer().frame(maxHeight: 48)
        GiftBox(isOpen: isOpen)
        Spacer(minLength: 24)
        Button {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .giftSlide(0.52).delay(0.26)) { isOpen = true }
            AccessibilityNotification.ScreenChanged().post()
        } label: {
            Text("Open now").modifier(GiftButtonLabel(size: buttonSize))
        }
        .buttonStyle(GiftButtonStyle())
        .accessibilityIdentifier("gift.open")
        .padding(.bottom, 46)
    }

    @ViewBuilder
    private var openedGift: some View {
        Spacer(minLength: 24).frame(maxHeight: 132)
        GiftCard(percent: percent)
        Text(priceLine)
            .fixedSize(horizontal: false, vertical: true)
            // The line below says what the crossed-out price means.
            .accessibilityLabel(Text("\(gift.plan.localizedPrice) a year"))
            .padding(.top, 42)
        Text("\(percent) less than paying monthly")
            .font(.system(size: bodySize, weight: .medium))
            .foregroundStyle(Self.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
        Spacer(minLength: 24)
        Button { Task { await model.purchase() } } label: {
            ZStack {
                gift.plan.actionTitle.opacity(model.activity == .purchasing ? 0 : 1)
                if model.activity == .purchasing { ProgressView().tint(.white) }
            }
            .modifier(GiftButtonLabel(size: buttonSize))
        }
        .buttonStyle(GiftButtonStyle())
        .disabled(model.activity != nil)
        .accessibilityIdentifier("gift.continue")
        gift.plan.terms
            .font(.system(size: smallSize, weight: .semibold))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
        links
            .padding(.bottom, 24)
    }

    private var links: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 0))
            : AnyLayout(HStackLayout(spacing: 28))
        return layout {
            Link(destination: AppLinks.terms) { linkLabel("Terms") }
            Link(destination: AppLinks.privacy) { linkLabel("Privacy") }
            Button { Task { await model.restore() } } label: {
                ZStack {
                    linkLabel("Restore").opacity(model.activity == .restoring ? 0 : 1)
                    if model.activity == .restoring { ProgressView() }
                }
            }
            .disabled(model.activity != nil)
            .accessibilityLabel("Restore purchases")
            .accessibilityIdentifier("gift.restore")
        }
        .buttonStyle(.plain)
        .font(.system(size: smallSize, weight: .medium))
        .foregroundStyle(Self.secondaryInk)
        .lineLimit(1)
    }

    private func linkLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .underline()
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }

    private var percent: String {
        (Double(gift.savingsPercent) / 100).formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    private var priceLine: AttributedString {
        var before = AttributedString(gift.twelveMonthsPrice)
        before.swiftUI.font = .system(size: priceSize)
        before.swiftUI.strikethroughStyle = .single
        before.swiftUI.foregroundColor = Self.secondaryInk
        var now = AttributedString(BrickValLocalization.localized("\(gift.plan.localizedPrice) a year", locale: locale))
        now.swiftUI.font = .system(size: priceSize, weight: .heavy)
        return before + AttributedString(" ") + now
    }

    /// Tight letter spacing breaks joined scripts such as Arabic and Hindi.
    private var isLatin: Bool { locale.language.script == .latin }
}

private extension Animation {
    static func giftSlide(_ duration: Double) -> Animation { .timingCurve(0.22, 1, 0.36, 1, duration: duration) }
}

private struct GiftButtonLabel: ViewModifier {
    let size: Double

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: .bold))
            .minimumScaleFactor(0.7)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Color(onboardingHex: 0x17141C), in: RoundedRectangle(cornerRadius: 29))
            .contentShape(RoundedRectangle(cornerRadius: 29))
    }
}

private struct GiftButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A yellow box with brick studs and a black bow. It hops until it is opened, then the lid pops.
private struct GiftBox: View {
    private struct Hop {
        var wide = 1.0
        var tall = 1.0
        var height = 0.0
        var tilt = 0.0
        var lidHeight = 0.0
        var lidTilt = 0.0
        var shadow = 1.0
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isOpen: Bool

    var body: some View {
        Group {
            if reduceMotion {
                box(Hop())
            } else {
                KeyframeAnimator(initialValue: Hop(), repeating: true, content: box) { _ in
                    KeyframeTrack(\.wide) {
                        LinearKeyframe(1, duration: 1.62)
                        LinearKeyframe(1.03, duration: 0.17, timingCurve: .easeInOut)
                        LinearKeyframe(1, duration: 0.31, timingCurve: .easeOut)
                        LinearKeyframe(1, duration: 0.31)
                        LinearKeyframe(1.03, duration: 0.11, timingCurve: .easeOut)
                        LinearKeyframe(1, duration: 0.14, timingCurve: .easeInOut)
                        LinearKeyframe(1, duration: 0.14)
                    }
                    KeyframeTrack(\.tall) {
                        LinearKeyframe(1, duration: 1.62)
                        LinearKeyframe(0.95, duration: 0.17, timingCurve: .easeInOut)
                        LinearKeyframe(1, duration: 0.31, timingCurve: .easeOut)
                        LinearKeyframe(1, duration: 0.31)
                        LinearKeyframe(0.96, duration: 0.11, timingCurve: .easeOut)
                        LinearKeyframe(1, duration: 0.14, timingCurve: .easeInOut)
                        LinearKeyframe(1, duration: 0.14)
                    }
                    KeyframeTrack(\.height) {
                        LinearKeyframe(0, duration: 1.79)
                        LinearKeyframe(-46, duration: 0.31, timingCurve: .easeOut)
                        LinearKeyframe(0, duration: 0.31, timingCurve: .easeIn)
                        LinearKeyframe(0, duration: 0.39)
                    }
                    KeyframeTrack(\.tilt) {
                        LinearKeyframe(0, duration: 1.79)
                        LinearKeyframe(4, duration: 0.31, timingCurve: .easeOut)
                        LinearKeyframe(0, duration: 0.31, timingCurve: .easeIn)
                        LinearKeyframe(0, duration: 0.39)
                    }
                    KeyframeTrack(\.lidHeight) {
                        LinearKeyframe(0, duration: 1.79)
                        LinearKeyframe(-20, duration: 0.31, timingCurve: .easeOut)
                        LinearKeyframe(0, duration: 0.34, timingCurve: .easeIn)
                        LinearKeyframe(0, duration: 0.36)
                    }
                    KeyframeTrack(\.lidTilt) {
                        LinearKeyframe(0, duration: 1.79)
                        LinearKeyframe(-6, duration: 0.31, timingCurve: .easeOut)
                        LinearKeyframe(0, duration: 0.34, timingCurve: .easeIn)
                        LinearKeyframe(0, duration: 0.36)
                    }
                    KeyframeTrack(\.shadow) {
                        LinearKeyframe(1, duration: 1.79)
                        LinearKeyframe(0.8, duration: 0.31, timingCurve: .easeOut)
                        LinearKeyframe(1, duration: 0.31, timingCurve: .easeIn)
                        LinearKeyframe(1, duration: 0.39)
                    }
                }
            }
        }
        .frame(width: GiftArt.size.width, height: GiftArt.size.height)
        .accessibilityHidden(true)
    }

    private func box(_ hop: Hop) -> some View {
        ZStack {
            Ellipse()
                .fill(Color(onboardingHex: 0xE4E1E8))
                .frame(width: 256, height: 26)
                .scaleEffect(hop.shadow)
                .opacity(1 - (1 - hop.shadow) * 2.25)
                .position(x: 150, y: 304)
            ZStack {
                GiftBoxBase()
                GiftBoxLid()
                    .rotationEffect(.degrees(hop.lidTilt), anchor: GiftArt.lidHinge)
                    .offset(y: hop.lidHeight)
                    .rotationEffect(.degrees(isOpen && !reduceMotion ? 14 : 0), anchor: GiftArt.lidHinge)
                    .offset(x: isOpen && !reduceMotion ? -20 : 0, y: isOpen && !reduceMotion ? -65 : 0)
                    .animation(.giftSlide(0.42), value: isOpen)
            }
            .scaleEffect(x: hop.wide, y: hop.tall, anchor: GiftArt.floor)
            .rotationEffect(.degrees(hop.tilt), anchor: GiftArt.floor)
            .offset(y: hop.height)
        }
    }
}

private enum GiftArt {
    static let size = CGSize(width: 300, height: 330)
    static let floor = UnitPoint(x: 0.5, y: 302 / 330)
    static let lidHinge = UnitPoint(x: 0.5, y: 174 / 330)

    static func across(_ left: Double, _ right: Double, _ stops: [(UInt32, Double)]) -> GraphicsContext.Shading {
        .linearGradient(
            Gradient(stops: stops.map { .init(color: Color(onboardingHex: $0.0), location: $0.1) }),
            startPoint: CGPoint(x: left, y: 0),
            endPoint: CGPoint(x: right, y: 0)
        )
    }

    static func ribbon(_ left: Double, _ right: Double) -> GraphicsContext.Shading {
        across(left, right, [(0x17141C, 0), (0x37313F, 0.45), (0x17141C, 1)])
    }
}

private struct GiftBoxBase: View {
    var body: some View {
        Canvas { context, _ in
            let box = UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22)
                .path(in: CGRect(x: 46, y: 168, width: 208, height: 134))
            context.fill(box, with: GiftArt.across(46, 254, [(0xFFD21F, 0), (0xFFCE00, 0.6), (0xEDB400, 1)]))
            context.fill(Path(CGRect(x: 46, y: 172, width: 208, height: 10)), with: .color(Color(onboardingHex: 0x7A5600).opacity(0.18)))
            context.fill(Path(CGRect(x: 124, y: 168, width: 52, height: 134)), with: GiftArt.ribbon(124, 176))
        }
    }
}

private struct GiftBoxLid: View {
    var body: some View {
        Canvas { context, _ in
            for x in [42.0, 84, 182, 224] {
                context.fill(Path(CGRect(x: x, y: 99, width: 34, height: 13)), with: .color(Color(onboardingHex: 0xEDB700)))
                context.fill(Path(ellipseIn: CGRect(x: x, y: 93.5, width: 34, height: 11)), with: .color(Color(onboardingHex: 0xFFE15A)))
            }
            context.fill(
                Path(roundedRect: CGRect(x: 30, y: 110, width: 240, height: 64), cornerRadius: 12),
                with: GiftArt.across(30, 270, [(0xFFDC4A, 0), (0xFFD316, 0.6), (0xF4BE00, 1)])
            )
            context.fill(Path(CGRect(x: 120, y: 110, width: 60, height: 64)), with: GiftArt.ribbon(120, 180))
            for side in [-1.0, 1] {
                func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: 150 + side * x, y: y) }
                var loop = Path()
                loop.move(to: point(0, 102))
                loop.addCurve(to: point(68, 50), control1: point(20, 46), control2: point(62, 18))
                loop.addCurve(to: point(0, 102), control1: point(72, 78), control2: point(28, 98))
                loop.closeSubpath()
                context.stroke(loop, with: .color(Color(onboardingHex: 0x17141C)), style: StrokeStyle(lineWidth: 13, lineJoin: .round))
            }
            context.fill(Path(roundedRect: CGRect(x: 134, y: 88, width: 32, height: 26), cornerRadius: 9), with: .color(Color(onboardingHex: 0x2B2633)))
        }
    }
}

private struct GiftCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let percent: String

    var body: some View {
        Text("\(percent) OFF")
            .font(.system(size: 46, weight: .heavy))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(.horizontal, 18)
            .frame(width: 244, height: 150)
            .background {
                LinearGradient(
                    stops: [.init(color: Color(onboardingHex: 0x45414C), location: 0), .init(color: Color(onboardingHex: 0x17141C), location: 0.78)],
                    startPoint: UnitPoint(x: 0, y: 0.35), endPoint: UnitPoint(x: 1, y: 0.65)
                )
            }
            .overlay(alignment: .leading) { if !reduceMotion { sheen } }
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .shadow(color: Color(onboardingHex: 0x17141C).opacity(0.28), radius: 17, y: 14)
            .overlay {
                ForEach(Array([(-138.0, -80.0, 30.0), (-152, -30, 18), (147, 41, 24), (131, 81, 16)].enumerated()), id: \.offset) { _, star in
                    GiftStar()
                        .fill(Color(onboardingHex: 0xFFCE00))
                        .frame(width: star.2, height: star.2)
                        .offset(x: star.0, y: star.1)
                }
            }
            .accessibilityAddTraits(.isHeader)
    }

    private var sheen: some View {
        LinearGradient(colors: [.white.opacity(0), .white.opacity(0.28), .white.opacity(0)], startPoint: .leading, endPoint: .trailing)
            .frame(width: 60, height: 220)
            .rotationEffect(.degrees(18))
            .keyframeAnimator(initialValue: -140.0, repeating: true) { content, x in
                content.offset(x: x)
            } keyframes: { _ in
                LinearKeyframe(-140, duration: 1.62)
                LinearKeyframe(320, duration: 1.26, timingCurve: .easeInOut)
                LinearKeyframe(320, duration: 0.72)
            }
    }
}

private struct GiftStar: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + x / 24 * rect.width, y: rect.minY + y / 24 * rect.height)
        }
        var path = Path()
        path.move(to: point(12, 0))
        path.addCurve(to: point(24, 12), control1: point(12.9, 8), control2: point(16, 11.1))
        path.addCurve(to: point(12, 24), control1: point(16, 12.9), control2: point(12.9, 16))
        path.addCurve(to: point(0, 12), control1: point(11.1, 16), control2: point(8, 12.9))
        path.addCurve(to: point(12, 0), control1: point(8, 11.1), control2: point(11.1, 8))
        return path
    }
}

/// Small bricks that fall once as the offer arrives.
private struct BrickConfetti: View {
    private static let colors = [0xFFCE00, 0xC70000, 0x0056CD, 0x17141C].map { Color(onboardingHex: $0) }
    private static let fall = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.3, y: 0.2), endControlPoint: UnitPoint(x: 0.6, y: 1))

    @State private var start = Date.now
    @State private var isFinished = false

    var body: some View {
        TimelineView(.animation(paused: isFinished)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                guard !isFinished else { return }
                for index in 0..<26 {
                    let delay = 0.42 + Double((index * 41) % 420) / 1_000
                    let progress = (elapsed - delay) / (1.7 + Double((index * 137) % 900) / 1_000)
                    guard progress > 0, progress < 1 else { continue }
                    let fallen = Self.fall.value(at: progress)
                    let distance = 450 + Double((index * 53) % 260)
                    let turn = Double(220 + (index * 71) % 400) * (index.isMultiple(of: 2) ? -1 : 1)

                    var brick = context
                    brick.opacity = min(1, (1 - progress) / 0.2)
                    brick.translateBy(x: (22 + Double((index * 97) % 350)) / 390 * size.width, y: fallen * distance - 24)
                    brick.rotate(by: .degrees(turn * fallen))
                    var shape = Path(roundedRect: CGRect(x: -8, y: -3.5, width: 16, height: 10), cornerRadius: 1.5)
                    shape.addRect(CGRect(x: -5, y: -6.5, width: 4, height: 4))
                    shape.addRect(CGRect(x: 1, y: -6.5, width: 4, height: 4))
                    brick.fill(shape, with: .color(Self.colors[index % Self.colors.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            try? await Task.sleep(for: .seconds(3.6))
            isFinished = true
        }
    }
}
