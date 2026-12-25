import SwiftUI

/// The clear collector case on the paywall. It keeps its designed size and is
/// scaled as a whole, so it fits small phones without its text reflowing.
struct PaywallSlabStage: View {
    var body: some View {
        GeometryReader { proxy in
            // Leaves room below for the glow the case stands in.
            let scale = min(1.12, (proxy.size.height - 26) / PaywallSlabCard.size.height)
            ZStack {
                Ellipse()
                    .fill(EllipticalGradient(stops: [
                        .init(color: Color(red: 1, green: 0.875, blue: 0.494).opacity(0.50), location: 0),
                        .init(color: Color(red: 0.878, green: 0.659, blue: 0.102).opacity(0.16), location: 0.5),
                        .init(color: Color(red: 0.878, green: 0.659, blue: 0.102).opacity(0), location: 1),
                    ]))
                    .frame(width: 360, height: 48)
                    .offset(y: PaywallSlabCard.size.height / 2 - 2)
                PaywallSlabCard()
            }
            .scaleEffect(max(scale, 0.1))
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2 - 6)
        }
        .allowsHitTesting(false)
    }
}

private struct PaywallSlabCard: View {
    static let size = CGSize(width: 238, height: 370)
    /// The example on the case, not a live quote. That's why it says "Example".
    private static let exampleValue = 8_299.0
    private static let exampleSale = DateComponents(
        calendar: Calendar(identifier: .gregorian), year: 2026, month: 12, day: 12, hour: 12
    ).date!

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var swayed = false
    @State private var shownValue = 0.0

    var body: some View {
        ZStack {
            ForEach([-16.0, -13, -10, -7, -4], id: \.self) { depth in
                RoundedRectangle(cornerRadius: 20)
                    .fill(depth == -16 ? Color(red: 0.078, green: 0.059, blue: 0.020).opacity(0.85) : .clear)
                    .strokeBorder(Color(red: 1, green: 0.941, blue: 0.804).opacity(0.17), lineWidth: 2)
                    .modifier(SlabTilt(sway: swayed ? 1 : 0, depth: depth))
            }
            face
                .modifier(SlabTilt(sway: swayed ? 1 : 0, depth: 0))
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("paywall.slab")
        .task(id: reduceMotion) {
            guard !reduceMotion else {
                withTransaction(Transaction(animation: nil)) {
                    swayed = false
                    shownValue = Self.exampleValue
                }
                return
            }
            withAnimation(.timingCurve(0.215, 0.61, 0.355, 1, duration: 1.1)) { shownValue = Self.exampleValue }
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { swayed = true }
        }
    }

    private var face: some View {
        VStack(spacing: 8) {
            label
            foilWell
            saleStrip
        }
        .padding(12)
        .frame(width: Self.size.width, height: Self.size.height)
        .background { acrylic }
        .overlay { glare }
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "Mr. Gold")
                    .font(.system(size: 16, weight: .heavy))
                Spacer(minLength: 4)
                Text("Series 10, 2013")
                    .font(.system(size: 12, weight: .bold))
            }
            CountingPrice(value: shownValue, finalValue: Self.exampleValue)
                .padding(.vertical, 1)
            Text("Market value, new")
                .font(.system(size: 14, weight: .heavy))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(Color(red: 0.102, green: 0.075, blue: 0.016))
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { proxy in
                PaywallStyle.gradient(104, in: proxy.size, [
                    .init(color: Color(red: 0.969, green: 0.831, blue: 0.388), location: 0),
                    .init(color: Color(red: 1, green: 0.953, blue: 0.749), location: 0.22),
                    .init(color: Color(red: 0.914, green: 0.722, blue: 0.153), location: 0.46),
                    .init(color: Color(red: 1, green: 0.902, blue: 0.565), location: 0.68),
                    .init(color: Color(red: 0.824, green: 0.616, blue: 0.071), location: 1),
                ])
            }
        }
        .overlay { if !reduceMotion { sheen } }
        .modifier(SlabWell())
    }

    private var sheen: some View {
        GeometryReader { proxy in
            PaywallStyle.gradient(112, in: proxy.size, [
                .init(color: .white.opacity(0), location: 0.38),
                .init(color: .white.opacity(0.7), location: 0.5),
                .init(color: .white.opacity(0), location: 0.62),
            ])
            .keyframeAnimator(initialValue: -1.1, repeating: true) { content, offset in
                content.offset(x: offset * proxy.size.width)
            } keyframes: { _ in
                LinearKeyframe(-1.1, duration: 0.9)
                CubicKeyframe(1.1, duration: 1.2)
                LinearKeyframe(1.1, duration: 3.9)
            }
        }
        .accessibilityHidden(true)
    }

    private var foilWell: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .bottom) {
                FoilRays()
                RainbowFoil(shift: swayed ? 0.24 : -0.24, size: size)
                    .blendMode(.colorDodge)
                    .opacity(0.58)
                FoilGlitter(shift: swayed ? 0.24 : -0.24, size: size)
                Ellipse()
                    .fill(EllipticalGradient(colors: [
                        Color(red: 0.031, green: 0.020, blue: 0).opacity(0.85),
                        Color(red: 0.031, green: 0.020, blue: 0).opacity(0),
                    ]))
                    .frame(width: 132, height: 20)
                    .padding(.bottom, 4)
                Image("PaywallMrGold")
                    .resizable()
                    .scaledToFit()
                    .frame(height: size.height - 10)
                    .shadow(color: Color(red: 0.039, green: 0.024, blue: 0).opacity(0.55), radius: 3.5, y: 5)
                    .padding(.bottom, 6)
                Glint(size: 26, delay: 0)
                    .position(x: 117, y: 23)
                Glint(size: 16, delay: 1.5)
                    .position(x: 68, y: size.height * 0.8)
            }
            .frame(width: size.width, height: size.height)
            .compositingGroup()
        }
        .modifier(SlabWell())
        .accessibilityHidden(true)
    }

    private var saleStrip: some View {
        HStack(spacing: 0) {
            Text("Last sold \(Self.exampleSale.formatted(.dateTime.day().month(.abbreviated).year().locale(locale)))")
                .font(.system(size: 12.5, weight: .heavy))
                .foregroundStyle(Color(red: 0.965, green: 0.929, blue: 0.839))
                .layoutPriority(1)
            Spacer(minLength: 6)
            Text("Example")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Color(red: 0.812, green: 0.769, blue: 0.651))
                .fixedSize()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .padding(.horizontal, 9)
        .frame(height: 23)
        .background(Color(red: 0.047, green: 0.035, blue: 0.012).opacity(0.78), in: RoundedRectangle(cornerRadius: 7))
        .padding(.top, -1)
        .padding(.bottom, -5)
    }

    private var acrylic: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(PaywallStyle.gradient(135, in: Self.size, [
                .init(color: Color(red: 1, green: 0.992, blue: 0.965).opacity(0.62), location: 0),
                .init(color: Color(red: 1, green: 0.980, blue: 0.922).opacity(0.20), location: 0.20),
                .init(color: Color(red: 1, green: 0.980, blue: 0.922).opacity(0.12), location: 0.56),
                .init(color: Color(red: 1, green: 0.992, blue: 0.965).opacity(0.46), location: 1),
            ]))
            .overlay {
                ZStack {
                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(.white.opacity(0.35), lineWidth: 3)
                        .blur(radius: 5)
                        .offset(y: 2)
                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(.black.opacity(0.30), lineWidth: 6)
                        .blur(radius: 8)
                        .offset(y: -8)
                        .mask(alignment: .bottom) { Rectangle().frame(height: 40) }
                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(.white.opacity(0.06), lineWidth: 6)
                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(Color(red: 1, green: 0.996, blue: 0.973).opacity(0.72), lineWidth: 1.5)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20))
            }
    }

    private var glare: some View {
        let size = CGSize(width: Self.size.width * 2.2, height: Self.size.height * 1.4)
        return PaywallStyle.gradient(114, in: size, [
            .init(color: .white.opacity(0), location: 0.40),
            .init(color: .white.opacity(0.46), location: 0.455),
            .init(color: .white.opacity(0.12), location: 0.50),
            .init(color: .white.opacity(0), location: 0.504),
            .init(color: .white.opacity(0), location: 0.54),
            .init(color: .white.opacity(0.18), location: 0.544),
            .init(color: .white.opacity(0), location: 0.58),
        ])
        .frame(width: size.width, height: size.height)
        .offset(x: size.width * (swayed ? 0.24 : -0.26))
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityHidden(true)
    }
}

/// Tilts one layer of the case. Each layer sits at its own depth, so the edges
/// separate as the case turns, like real thickness.
private struct SlabTilt: GeometryEffect {
    var sway: Double
    let depth: Double

    var animatableData: Double {
        get { sway }
        set { sway = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let pitch = (6 - 3 * sway) * .pi / 180
        let yaw = (-15 + 30 * sway) * .pi / 180
        var perspective = CATransform3DIdentity
        perspective.m34 = -1 / 1000
        var transform = CATransform3DMakeTranslation(-size.width / 2, -size.height / 2, depth)
        transform = CATransform3DConcat(transform, CATransform3DMakeRotation(yaw, 0, 1, 0))
        transform = CATransform3DConcat(transform, CATransform3DMakeRotation(pitch, 1, 0, 0))
        transform = CATransform3DConcat(transform, perspective)
        transform = CATransform3DConcat(transform, CATransform3DMakeTranslation(size.width / 2, size.height / 2, 0))
        return ProjectionTransform(transform)
    }
}

/// Counts up on screen. VoiceOver always reads the final amount.
private struct CountingPrice: View, Animatable {
    var value: Double
    let finalValue: Double

    nonisolated var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(verbatim: Self.dollars(value))
            .font(.system(size: 55, weight: .heavy))
            .monospacedDigit()
            .tracking(-3)
            .accessibilityLabel(Text(verbatim: Self.dollars(finalValue)))
    }

    private static func dollars(_ value: Double) -> String {
        "$" + value.formatted(.number.precision(.fractionLength(0)).locale(Locale(identifier: "en_US")))
    }
}

private struct SlabWell: ViewModifier {
    func body(content: Content) -> some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10).strokeBorder(.black.opacity(0.6), lineWidth: 1)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(Color(red: 1, green: 0.988, blue: 0.941).opacity(0.38), lineWidth: 1)
                    .padding(-1)
            }
            .background {
                RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.28)).padding(-4)
            }
    }
}

/// Drawn once; only the foil above it moves.
private struct FoilRays: View {
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width * 0.46, y: size.height * 0.38)
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Color(red: 0.580, green: 0.471, blue: 0.235), location: 0),
                        .init(color: Color(red: 0.251, green: 0.216, blue: 0.165), location: 0.34),
                        .init(color: Color(red: 0.098, green: 0.094, blue: 0.110), location: 0.80),
                    ]),
                    center: CGPoint(x: size.width * 0.46, y: size.height * 0.36),
                    startRadius: 0,
                    endRadius: 170
                )
            )
            for ray in 0..<30 {
                let start = Double(ray) * 12 + 1 - 90
                for (from, to, opacity) in [(0.0, 2.7, 0.30), (2.7, 6.3, 0.03), (6.3, 7.9, 0.15)] {
                    var wedge = Path()
                    wedge.move(to: center)
                    wedge.addArc(
                        center: center, radius: 400,
                        startAngle: .degrees(start + from), endAngle: .degrees(start + to), clockwise: false
                    )
                    wedge.closeSubpath()
                    context.fill(wedge, with: .color(Color(red: 1, green: 0.886, blue: 0.588).opacity(opacity)))
                }
            }
        }
    }
}

private struct RainbowFoil: View {
    let shift: Double
    let size: CGSize

    var body: some View {
        let sheet = CGSize(width: size.width * 2.2, height: size.height * 2.2)
        PaywallStyle.gradient(118, in: sheet, [
            .init(color: Color(red: 1, green: 0.588, blue: 0.588).opacity(0), location: 0.20),
            .init(color: Color(red: 1, green: 0.627, blue: 0.549).opacity(0.8), location: 0.33),
            .init(color: Color(red: 1, green: 0.871, blue: 0.549).opacity(0.85), location: 0.43),
            .init(color: Color(red: 0.588, green: 1, blue: 0.863).opacity(0.75), location: 0.53),
            .init(color: Color(red: 0.588, green: 0.765, blue: 1).opacity(0.8), location: 0.63),
            .init(color: Color(red: 1, green: 0.667, blue: 0.882).opacity(0.5), location: 0.72),
            .init(color: Color(red: 1, green: 0.667, blue: 0.882).opacity(0), location: 0.82),
        ])
        .frame(width: sheet.width, height: sheet.height)
        .offset(x: -shift * (sheet.width - size.width), y: -shift * 0.4 * (sheet.height - size.height))
        .frame(width: size.width, height: size.height)
        .mask {
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.42)))
                var lines = Path()
                for x in stride(from: -size.height, to: size.width, by: 4.24) {
                    lines.move(to: CGPoint(x: x, y: size.height))
                    lines.addLine(to: CGPoint(x: x + size.height, y: 0))
                }
                context.stroke(lines, with: .color(.black), lineWidth: 1)
            }
        }
    }
}

/// Tiny specks that only catch the light in a narrow band.
private struct FoilGlitter: View {
    let shift: Double
    let size: CGSize

    var body: some View {
        let sheet = CGSize(width: size.width * 2.2, height: size.height * 2.2)
        Canvas { context, size in
            var white = Path()
            for x in stride(from: 2.4, to: size.width, by: 8) {
                for y in stride(from: 2.4, to: size.height, by: 8) {
                    white.addEllipse(in: CGRect(x: x - 0.75, y: y - 0.75, width: 1.5, height: 1.5))
                }
            }
            var gold = Path()
            for x in stride(from: 7.7, to: size.width, by: 11) {
                for y in stride(from: 5.4, to: size.height, by: 9) {
                    gold.addEllipse(in: CGRect(x: x - 0.75, y: y - 0.75, width: 1.5, height: 1.5))
                }
            }
            context.fill(white, with: .color(.white.opacity(0.9)))
            context.fill(gold, with: .color(Color(red: 1, green: 0.933, blue: 0.733).opacity(0.9)))
        }
        .mask {
            PaywallStyle.gradient(118, in: sheet, [
                .init(color: .black.opacity(0), location: 0.34),
                .init(color: .black, location: 0.5),
                .init(color: .black.opacity(0), location: 0.66),
            ])
            .frame(width: sheet.width, height: sheet.height)
            .offset(x: -shift * (sheet.width - size.width), y: -shift * 0.4 * (sheet.height - size.height))
            .frame(width: size.width, height: size.height)
        }
    }
}

private struct Glint: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var faded = false
    let size: Double
    let delay: Double

    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 13, y: 0))
            path.addCurve(to: CGPoint(x: 26, y: 13), control1: CGPoint(x: 13.8, y: 8.2), control2: CGPoint(x: 17.8, y: 12.2))
            path.addCurve(to: CGPoint(x: 13, y: 26), control1: CGPoint(x: 17.8, y: 13.8), control2: CGPoint(x: 13.8, y: 17.8))
            path.addCurve(to: CGPoint(x: 0, y: 13), control1: CGPoint(x: 12.2, y: 17.8), control2: CGPoint(x: 8.2, y: 13.8))
            path.addCurve(to: CGPoint(x: 13, y: 0), control1: CGPoint(x: 8.2, y: 12.2), control2: CGPoint(x: 12.2, y: 8.2))
        }
        .fill(Color(red: 1, green: 0.992, blue: 0.949))
        .frame(width: 26, height: 26)
        .scaleEffect(size / 26 * (faded ? 0.35 : 1))
        .rotationEffect(.degrees(faded ? 30 : 0))
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true).delay(delay)) { faded = true }
        }
    }
}
