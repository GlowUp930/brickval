import SwiftUI

enum OnboardingStep: Int, CaseIterable, Identifiable {
    case video
    case goal
    case personal
    case method
    case answer
    case lot
    case timeSaved
    case marketData
    case personalScan
    case account
    case referral

    var id: Self { self }

    /// The two coloured screens need light text, a light status bar and darker empty bricks.
    var isColoured: Bool { self == .personal || self == .timeSaved }

    var showsHeader: Bool {
        switch self {
        case .video, .account, .referral: false
        default: true
        }
    }

    var progressIndex: Int? {
        switch self {
        case .account: 0
        case .referral: 1
        default: nil
        }
    }

    var analyticsName: String {
        switch self {
        case .video: "video"
        case .goal: "goal"
        case .personal: "personal_plan"
        case .method: "price_method"
        case .answer: "price_answer"
        case .lot: "guess_lot"
        case .timeSaved: "time_saved"
        case .marketData: "market_data"
        case .personalScan: "personal_scan"
        case .account: "account"
        case .referral: "referral"
        }
    }
}

/// How someone prices LEGO before BrickValue.
enum PriceMethod: String, CaseIterable, Identifiable {
    case guess
    case listings
    case sold

    var id: Self { self }

    var label: LocalizedStringKey {
        switch self {
        case .guess: "I guess"
        case .listings: "I check listings"
        case .sold: "I look up sold prices"
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .guess: "Gut feeling"
        case .listings: "Whatever others are asking"
        case .sold: "One figure at a time"
        }
    }

    var tag: LocalizedStringKey {
        switch self {
        case .guess: "Guessing"
        case .listings: "Listings"
        case .sold: "Sold"
        }
    }

    var answer: LocalizedStringKey {
        switch self {
        case .guess: "A guess can miss both ways"
        case .listings: "Listings are hopes, not sales"
        case .sold: "You’re right. It’s just slow."
        }
    }

    var answerDetail: LocalizedStringKey {
        switch self {
        case .guess: "Too low and you give it away. Too high and it sits. Here’s what one figure really sold for."
        case .listings: "Anyone can ask $45 for this figure. On average, buyers paid $27.19."
        case .sold: "Sold prices are the ones to trust. We look them up for every figure in the photo at once."
        }
    }
}

/// What each answer changes: the tag, the colour, the character, the words and the three tools.
extension PrimaryGoal {
    var label: LocalizedStringKey {
        switch self {
        case .catalog: "Track my collection"
        case .oldBox: "Price an old box"
        case .dealCheck: "Spot hidden gems"
        case .resell: "Buy and sell LEGO"
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .catalog: "I’m a collector"
        case .oldBox: "I found some old LEGO"
        case .dealCheck: "I’m a deal hunter"
        case .resell: "I’m a reseller"
        }
    }

    var tag: LocalizedStringKey {
        switch self {
        case .catalog: "Collector"
        case .oldBox: "Old box"
        case .dealCheck: "Deal hunter"
        case .resell: "Reseller"
        }
    }

    var headline: LocalizedStringKey {
        switch self {
        case .catalog: "See what it all adds up to"
        case .oldBox: "Let’s see what’s in there"
        case .dealCheck: "Find the good one before anyone else"
        case .resell: "Know the price before you deal"
        }
    }

    var quote: LocalizedStringKey {
        switch self {
        case .catalog: "“I want to track my collection.”"
        case .oldBox: "“I want to price an old box.”"
        case .dealCheck: "“I want to spot hidden gems.”"
        case .resell: "“I want to buy and sell LEGO.”"
        }
    }

    /// What their guess at the lot value means for someone with this goal.
    func lotReply(guessedRight: Bool) -> LocalizedStringKey {
        switch self {
        case .catalog: guessedRight ? "Good eye. Now picture your whole collection." : "Your own collection could surprise you too."
        case .oldBox: guessedRight ? "Good eye. You’d never give this box away." : "Always check before you let a box go."
        case .dealCheck: guessedRight ? "Good eye. You’d have spotted this deal." : "That gap is where the good deals hide."
        case .resell: guessedRight ? "Good eye. You’d have priced this lot right." : "Sell on a guess and you give that away."
        }
    }

    var timeSavedHeadline: LocalizedStringKey {
        switch self {
        case .catalog: "You do the collecting.\nWe’ll check the prices."
        case .oldBox: "You do the digging.\nWe’ll check the prices."
        case .dealCheck: "You do the hunting.\nWe’ll check the prices."
        case .resell: "You do the selling.\nWe’ll check the prices."
        }
    }

    var tools: [OnboardingTool] {
        switch self {
        case .catalog: [.shelf, .total, .trend]
        case .oldBox: [.pile, .names, .setNumber]
        case .dealCheck: [.handsFree, .topFind, .lotValue]
        case .resell: [.wholeLot, .sold, .lastSold]
        }
    }

    var color: Color {
        switch self {
        case .catalog: Color(onboardingHex: 0x7E2B22)
        case .oldBox: Color(onboardingHex: 0x2B4A86)
        case .dealCheck: Color(onboardingHex: 0x8A4B12)
        case .resell: Color(onboardingHex: 0x3F5157)
        }
    }

    var tint: Color {
        switch self {
        case .catalog: Color(onboardingHex: 0xA44A3C)
        case .oldBox: Color(onboardingHex: 0x4668AB)
        case .dealCheck: Color(onboardingHex: 0xB06A28)
        case .resell: Color(onboardingHex: 0x5E747B)
        }
    }

    var figure: String {
        switch self {
        case .catalog: "AvatarClassicSpace"
        case .oldBox: "AvatarKnight"
        case .dealCheck: "AvatarCity"
        case .resell: "AvatarShark"
        }
    }

    /// The shark comes in from the side; the other characters stand in the middle.
    var figureStandsAside: Bool { self == .resell }
}

enum OnboardingTool: Identifiable {
    case shelf, total, trend
    case pile, names, setNumber
    case handsFree, topFind, lotValue
    case wholeLot, sold, lastSold

    var id: Self { self }

    var name: LocalizedStringKey {
        switch self {
        case .shelf: "Scan a whole shelf"
        case .total: "One running total"
        case .trend: "Watch it change"
        case .pile: "Tip it out, scan it all"
        case .names: "No names needed"
        case .setNumber: "Sets count too"
        case .handsFree: "Hands-free scan"
        case .topFind: "Top find, marked"
        case .lotValue: "The whole lot’s value"
        case .wholeLot: "Price a whole lot"
        case .sold: "Sold, not asking"
        case .lastSold: "When it last sold"
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .shelf, .pile, .wholeLot: "Up to 60 figures in one photo"
        case .total: "New or used, in your currency"
        case .trend: "Over 1, 3 or 6 months"
        case .names: "We work out who’s who"
        case .setNumber: "Type the number from the box"
        case .handsFree: "Hold steady, it takes the photo"
        case .topFind: "The most valuable one stands out"
        case .lotValue: "Check it against the asking price"
        case .sold: "Average BrickLink sale prices"
        case .lastSold: "See if it’s moving before you list"
        }
    }
}

/// A small cut of the real app for one tool. Decorative: the words beside it say the same.
struct OnboardingToolPicture: View {
    let tool: OnboardingTool

    var body: some View {
        ZStack {
            OnboardingPalette.screenInk
            picture
        }
        .frame(width: 92, height: 64)
        .clipShape(.rect(cornerRadius: 14))
        .dynamicTypeSize(.large)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var picture: some View {
        switch tool {
        case .shelf, .wholeLot:
            photo("OnboardingToolShelf", outlines: [
                CGRect(x: 23.9, y: 0.7, width: 17.0, height: 27.2), CGRect(x: 45.1, y: 2.2, width: 17.0, height: 26.1),
                CGRect(x: 63.7, y: 1.4, width: 17.4, height: 25.7), CGRect(x: 22.5, y: 35.5, width: 16.8, height: 26.4),
                CGRect(x: 46.0, y: 32.2, width: 17.4, height: 29.0), CGRect(x: 64.3, y: 29.3, width: 26.3, height: 31.9),
            ])
        case .pile:
            photo("OnboardingToolPile", outlines: [
                CGRect(x: 1.1, y: 0.7, width: 15.5, height: 24.7), CGRect(x: 23.0, y: 2.6, width: 16.6, height: 23.9),
                CGRect(x: 41.6, y: 2.6, width: 16.9, height: 23.6), CGRect(x: 61.3, y: 1.5, width: 16.4, height: 25.4),
                CGRect(x: 2.6, y: 28.0, width: 13.6, height: 23.9), CGRect(x: 23.6, y: 29.1, width: 16.2, height: 24.3),
                CGRect(x: 44.9, y: 28.3, width: 16.9, height: 26.9), CGRect(x: 64.0, y: 29.1, width: 16.9, height: 26.9),
            ])
        case .names:
            photo("OnboardingToolWho", outlines: [CGRect(x: 29.6, y: 2.5, width: 61.6, height: 59)])
            label(Text(verbatim: "Batman"), color: OnboardingPalette.mint)
        case .topFind:
            photo("OnboardingToolBest", outlines: [
                CGRect(x: 1.8, y: 16.9, width: 21.0, height: 31.0), CGRect(x: 26.0, y: 16.4, width: 20.5, height: 33.7),
            ], best: CGRect(x: 49.2, y: 4.1, width: 34.6, height: 51.0))
            label(Text("Top find"), color: OnboardingPalette.amber)
        case .handsFree:
            photo("OnboardingToolHold", outlines: [])
            OnboardingViewfinder(corner: 11, lineWidth: 2.5)
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
        case .total:
            figures(small: Text("Total"), large: Text(verbatim: "$1,284"), color: OnboardingPalette.mint)
        case .setNumber:
            figures(small: Text("Set number"), large: Text(verbatim: "75192"), color: .white)
        case .sold:
            figures(small: Text("$45 asking").strikethrough(), large: Text(verbatim: "$27.19"), color: OnboardingPalette.mint)
        case .lastSold:
            figures(small: Text("Last sold"), large: Text(Self.sampleSale, format: .dateTime.day().month(.abbreviated)), color: .white)
        case .lotValue:
            VStack(alignment: .leading, spacing: 4) {
                bar(Text("Worth"), width: 74, color: OnboardingPalette.mint)
                bar(Text("Asking"), width: 54, color: OnboardingPalette.amber)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 9)
        case .trend:
            OnboardingTrendLine()
                .stroke(OnboardingPalette.mint, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            Circle()
                .fill(OnboardingPalette.mint)
                .frame(width: 9, height: 9)
                .position(x: 80, y: 17)
        }
    }

    // 12 December 2026, noon UTC.
    private static let sampleSale = Date(timeIntervalSince1970: 1_797_076_800)

    private func photo(_ name: String, outlines: [CGRect], best: CGRect? = nil) -> some View {
        ZStack {
            Image(name).resizable()
            ForEach(outlines.indices, id: \.self) { index in
                outline(outlines[index], color: OnboardingPalette.mint, width: 1.5)
            }
            if let best { outline(best, color: OnboardingPalette.amber, width: 2) }
        }
    }

    private func outline(_ rect: CGRect, color: Color, width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .strokeBorder(color, lineWidth: width)
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
    }

    private func label(_ text: Text, color: Color) -> some View {
        text
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(OnboardingPalette.brickInk)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 7)
            .frame(maxWidth: 82, minHeight: 19)
            .fixedSize()
            .background(color, in: .capsule)
            .padding(5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    private func figures(small: Text, large: Text, color: Color) -> some View {
        VStack(spacing: 0) {
            small
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(onboardingHex: 0xA9BBB3))
            large
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(color)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 6)
    }

    private func bar(_ text: Text, width: CGFloat, color: Color) -> some View {
        text
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(OnboardingPalette.brickInk)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 7)
            .frame(width: width, height: 20, alignment: .leading)
            .background(color, in: .rect(cornerRadius: 4))
    }
}

private struct OnboardingTrendLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 10, y: 48))
        path.addCurve(to: CGPoint(x: 30, y: 41), control1: CGPoint(x: 18, y: 46), control2: CGPoint(x: 22, y: 40))
        path.addCurve(to: CGPoint(x: 52, y: 33), control1: CGPoint(x: 38, y: 42), control2: CGPoint(x: 44, y: 34))
        path.addCurve(to: CGPoint(x: 80, y: 17), control1: CGPoint(x: 60, y: 32), control2: CGPoint(x: 64, y: 24))
        return path
    }
}

/// Four camera corners.
struct OnboardingViewfinder: View {
    let corner: CGFloat
    let lineWidth: CGFloat
    var color = OnboardingPalette.mint

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                let size = proxy.size
                for (x, y, dx, dy) in [
                    (0, 0, 1, 1), (size.width, 0, -1, 1),
                    (0, size.height, 1, -1), (size.width, size.height, -1, -1),
                ] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                    path.move(to: CGPoint(x: x, y: y + dy * corner))
                    path.addLine(to: CGPoint(x: x, y: y))
                    path.addLine(to: CGPoint(x: x + dx * corner, y: y))
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}
