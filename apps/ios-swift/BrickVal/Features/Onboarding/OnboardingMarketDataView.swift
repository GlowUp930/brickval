import SwiftUI

/// Three slides about the data behind every price. The title, dots and button stay put.
struct OnboardingMarketDataView: View {
    static let slideCount = 3
    private static let artSize = CGSize(width: 342, height: 318)

    @Binding var slide: Int
    let next: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    static func turn(_ reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.32, 0.72, 0, 1, duration: 0.46)
    }

    var body: some View {
        OnboardingScreen { _ in
            VStack(spacing: 14) {
                OnboardingTitle(text: "Real market data", subtitle: "All in one place.")
                    .modifier(OnboardingEntrance(order: 0))
                ScrollViewReader { pager in
                    ScrollView(.horizontal) {
                        HStack(spacing: 0) {
                            page(0, title: "What LEGO really sold for", text: "Sold prices from BrickLink, retail prices from Brickset.") { sources }
                            page(1, title: "See sales by region", text: "Pick a seller country and look back up to 6 months.") { regions }
                            page(2, title: "Look up a LEGO set", text: "Type the number on the box to see its value.") { OnboardingSetResult(isShowing: slide == 2) }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: Binding(get: { slide }, set: { if let page = $0 { slide = page } }))
                    .scrollIndicators(.hidden)
                    .scrollClipDisabled()
                    .padding(.horizontal, -24)
                    .frame(maxHeight: .infinity)
                    // The binding doesn't place a new scroll view, so Back would open on slide 1.
                    .onAppear { pager.scrollTo(slide) }
                }
                .modifier(OnboardingEntrance(order: 1.5))
                HStack(spacing: 8) {
                    ForEach(0..<Self.slideCount, id: \.self) { index in
                        Circle()
                            .fill(index == slide ? Color.black : Color(onboardingHex: 0xC9C9D0))
                            .frame(width: 8, height: 8)
                    }
                }
                .animation(.easeOut(duration: 0.25), value: slide)
                .padding(.vertical, 8)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Slide \(slide + 1) of \(Self.slideCount)")
                .accessibilityIdentifier("marketData.dots")
            }
        } footer: {
            OnboardingActionButton(title: slide < Self.slideCount - 1 ? "Next" : "Continue") {
                if slide < Self.slideCount - 1 {
                    withAnimation(Self.turn(reduceMotion)) { slide += 1 }
                } else {
                    next()
                }
            }
            .accessibilityIdentifier("marketData.continue")
        }
        .sensoryFeedback(.selection, trigger: slide)
    }

    private func page(
        _ index: Int,
        title: LocalizedStringKey,
        text: LocalizedStringKey,
        @ViewBuilder art: () -> some View
    ) -> some View {
        VStack(spacing: 0) {
            art()
                .padding(.horizontal, 20)
                .frame(minHeight: 236, maxHeight: 380)
            VStack(spacing: 6) {
                Text(title)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(text)
                    .foregroundStyle(OnboardingPalette.grey)
                    .frame(maxWidth: 284)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 20)
            .padding(.horizontal, 24)
        }
        .frame(maxHeight: .infinity)
        .containerRelativeFrame(.horizontal)
        .id(index)
        .accessibilityHidden(index != slide)
    }

    // MARK: Slide 1, the two sources

    private var sources: some View {
        OnboardingArtwork(size: Self.artSize) {
            OnboardingSlide(isShowing: slide == 0) { isOn, still in
                Image(systemName: "checkmark.shield.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(OnboardingPalette.mint, .black)
                    .font(.system(size: 98, weight: .semibold))
                    .position(x: 171, y: 159)
                    .modifier(OnboardingCue(isOn: isOn, rise: 16, delay: still ? nil : 0.1, duration: 0.56, fade: 0.3))
                source("OnboardingBrickLink", width: 146, "Sold prices")
                    .position(x: 95, y: 56)
                    .modifier(OnboardingCue(isOn: isOn, rise: 16, delay: still ? nil : 0.24, duration: 0.56, fade: 0.3))
                source("OnboardingBrickset", width: 150, "Retail prices")
                    .position(x: 247, y: 262)
                    .modifier(OnboardingCue(isOn: isOn, rise: 16, delay: still ? nil : 0.38, duration: 0.56, fade: 0.3))
            }
        }
        .accessibilityLabel("Sold prices from BrickLink and retail prices from Brickset")
    }

    private func source(_ logo: String, width: CGFloat, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 11) {
            Image(logo).resizable().scaledToFit().frame(width: width, height: 28)
            Text(label)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(width: 190, height: 104)
        .modifier(OnboardingCard(radius: 22))
    }

    // MARK: Slide 2, seller country and time range

    private var regions: some View {
        OnboardingArtwork(size: Self.artSize) {
            OnboardingSlide(isShowing: slide == 1) { isOn, still in
                VStack(alignment: .leading, spacing: 0) {
                    Text("Seller country")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(OnboardingPalette.grey)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)
                    country(.all, isSelected: false)
                    country(MarketRegion(countryCode: "AU"), isSelected: true)
                    country(MarketRegion(countryCode: "US"), isSelected: false)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(EdgeInsets(top: 12, leading: 10, bottom: 10, trailing: 10))
                .frame(width: 196)
                .modifier(OnboardingCard(radius: 20))
                .position(x: 98, y: 73)

                history(isOn: isOn, still: still)
                    .frame(width: 236, height: 168)
                    .modifier(OnboardingCard(radius: 20))
                    .position(x: 224, y: 230)
            }
        }
        .accessibilityLabel("Australia chosen as the seller country, with a price history set to six months")
    }

    private func country(_ region: MarketRegion, isSelected: Bool) -> some View {
        HStack {
            Text(verbatim: region.displayName(locale: locale))
            Spacer(minLength: 4)
            if isSelected { Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)) }
        }
        .font(.system(size: 15, weight: isSelected ? .bold : .medium))
        .foregroundStyle(isSelected ? .white : .black)
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(isSelected ? Color.black : .clear, in: .rect(cornerRadius: 10))
    }

    private func history(isOn: Bool, still: Bool) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("Sold price").fontWeight(.semibold)
                Spacer(minLength: 8)
                Text("Example").foregroundStyle(OnboardingPalette.grey)
            }
            .font(.system(size: 13))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            ZStack {
                OnboardingHistoryLine(isArea: true).fill(Color(onboardingHex: 0xE3F6EC))
                OnboardingHistoryLine(isArea: false)
                    .stroke(OnboardingPalette.green, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            .mask(alignment: .leading) {
                Rectangle()
                    .frame(width: isOn ? 210 : 0)
                    .animation(still ? nil : .timingCurve(0.45, 0, 0.3, 1, duration: 0.95).delay(0.3), value: isOn)
            }
            .overlay {
                Circle()
                    .fill(OnboardingPalette.green)
                    .strokeBorder(.white, lineWidth: 2)
                    .frame(width: 12, height: 12)
                    .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
                    .position(x: 196, y: 12)
                    .modifier(OnboardingCue(isOn: isOn, rise: 0, delay: still ? nil : 1.15, duration: 0.25, fade: 0.25))
            }
            .frame(width: 206, height: 76)
            .padding(.top, 6)
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                ForEach(PortfolioHorizon.allCases) { horizon in
                    let isSelected = horizon == .half
                    Text(verbatim: horizon.displayName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(isSelected ? .white : .black)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .background(isSelected ? Color.black : .clear, in: .rect(cornerRadius: 9))
                }
            }
            .padding(3)
            .background(Color(onboardingHex: 0xF0F0F3), in: .rect(cornerRadius: 12))
        }
        .padding(EdgeInsets(top: 13, leading: 14, bottom: 12, trailing: 14))
    }
}

/// The shared slide canvas: a pale disc, and parts that move in the first time it is shown.
struct OnboardingSlide<Parts: View>: View {
    let isShowing: Bool
    @ViewBuilder let parts: (_ isOn: Bool, _ still: Bool) -> Parts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasPlayed = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(onboardingHex: 0xEEF7F2))
                .frame(width: 270, height: 270)
                .position(x: 171, y: 159)
            parts(hasPlayed || reduceMotion, reduceMotion)
        }
        .foregroundStyle(.black)
        .onChange(of: isShowing, initial: true) { _, showing in
            if showing { hasPlayed = true }
        }
    }
}

struct OnboardingCard: ViewModifier {
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(.white, in: .rect(cornerRadius: radius))
            .overlay { RoundedRectangle(cornerRadius: radius).strokeBorder(Color(onboardingHex: 0xE8E8ED)) }
            .shadow(color: Color(onboardingHex: 0x141828).opacity(0.14), radius: 14, y: 10)
    }
}

private struct OnboardingHistoryLine: Shape {
    let isArea: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 2, y: 60))
        for (x, y, x1, y1, x2, y2) in [
            (44, 52, 20, 58, 28, 50), (86, 44, 60, 54, 70, 42), (126, 36, 102, 46, 112, 34),
            (168, 25, 140, 38, 154, 22), (196, 12, 182, 28, 188, 15),
        ] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
            path.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
        }
        if isArea {
            path.addLine(to: CGPoint(x: 196, y: rect.maxY))
            path.addLine(to: CGPoint(x: 2, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

// MARK: Slide 3, the app's own set result

/// The real Market Snapshot screen with sample data, in a phone. Its price card lifts
/// off the screen so the number can be read.
private struct OnboardingSetResult: View {
    let isShowing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasPlayed = false

    private static let size = CGSize(width: 342, height: 372)
    private static let screenWidth = 390.0
    private static let scale = 0.5
    private static let cardScale = 0.78

    var body: some View {
        OnboardingArtwork(size: Self.size) {
            ZStack(alignment: .top) {
                Circle()
                    .fill(Color(onboardingHex: 0xEEF7F2))
                    .frame(width: 300, height: 300)
                    .offset(y: 30)
                phone
                if hasPlayed || reduceMotion {
                    ScanResultView(sample: .prices)
                        .frame(width: Self.screenWidth - 40)
                        .shadow(color: .black.opacity(0.35), radius: 22, y: 14)
                        .scaleEffect(Self.cardScale, anchor: .bottom)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .transition(reduceMotion ? .identity : .scale(scale: 0.72, anchor: .bottom).combined(with: .opacity))
                }
            }
        }
        .accessibilityLabel("Example result for LEGO set 10307, the Eiffel Tower, with average sold prices for used and new")
        .onChange(of: isShowing, initial: true) { _, showing in
            guard showing, !hasPlayed else { return }
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.6).delay(0.32)) { hasPlayed = true }
        }
    }

    private var phone: some View {
        ScanResultView(sample: .screen)
            .frame(width: Self.screenWidth, height: 660, alignment: .top)
            .clipped()
            .scaleEffect(Self.scale, anchor: .top)
            .frame(width: Self.screenWidth * Self.scale, height: 326, alignment: .top)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28))
            .padding([.top, .horizontal], 6)
            .background(.black, in: UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34))
    }
}

extension LookupResult {
    /// Sample set for the onboarding and the result demo. Its prices are examples.
    static let sampleSet = LookupResult(
        identifier: "10307-1",
        itemType: .set,
        name: "Eiffel Tower",
        theme: "LEGO Icons",
        pieces: 10_001,
        yearReleased: 2022,
        isObsolete: false,
        imageURL: URL(string: "https://images.brickset.com/sets/images/10307-1.jpg"),
        pricing: LookupPricing(
            heroNewAverageUSD: 714.32,
            rrpUSD: 629.99,
            gainPercent: 13.39,
            dataSource: "sold",
            newSoldAverageUSD: 714.32,
            usedSoldAverageUSD: 548.75,
            newStockAverageUSD: 739.00,
            usedStockAverageUSD: 579.00,
            brickLinkNewAverageUSD: 708.40,
            brickLinkUsedAverageUSD: 552.10
        ),
        marketHistory: [
            .init(date: "Jan", priceUSD: 612, source: "sold"),
            .init(date: "Feb", priceUSD: 640, source: "sold"),
            .init(date: "Mar", priceUSD: 625, source: "sold"),
            .init(date: "Apr", priceUSD: 681, source: "sold"),
            .init(date: "May", priceUSD: 668, source: "sold"),
            .init(date: "Jun", priceUSD: 704, source: "sold"),
            .init(date: "Jul", priceUSD: 714, source: "sold"),
        ],
        colorID: nil,
        colorName: nil
    )
}
