import SuperwallKit
import SwiftUI

enum PaywallStyle {
    static let background = Color(red: 0.043, green: 0.039, blue: 0.047)
    static let text = Color(red: 0.984, green: 0.965, blue: 0.914)
    static let secondaryText = Color(red: 0.788, green: 0.757, blue: 0.690)
    static let gold = Color(red: 0.961, green: 0.773, blue: 0.094)
    static let ink = Color(red: 0.090, green: 0.071, blue: 0.039)

    /// A gradient at a CSS-style angle: 0 points up and 90 points right.
    static func gradient(_ degrees: Double, in size: CGSize, _ stops: [Gradient.Stop]) -> LinearGradient {
        let radians = degrees * .pi / 180
        let length = abs(size.width * sin(radians)) + abs(size.height * cos(radians))
        let dx = sin(radians) * length / 2 / max(size.width, 1)
        let dy = -cos(radians) * length / 2 / max(size.height, 1)
        return LinearGradient(
            stops: stops,
            startPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy),
            endPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy)
        )
    }
}

struct PaywallView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize = 35.0
    @ScaledMetric(relativeTo: .title) private var priceSize = 25.0
    @ScaledMetric(relativeTo: .headline) private var buttonSize = 18.0
    @ScaledMetric(relativeTo: .subheadline) private var bodySize = 14.0
    @ScaledMetric(relativeTo: .footnote) private var smallSize = 13.0
    let model: PaywallModel

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    topBar
                        .padding(.leading, proxy.windowControlsWidth)
                        .zIndex(1)
                    PaywallSlabStage()
                        .frame(minHeight: 236, maxHeight: .infinity)
                        .padding(.top, -8)
                    offer
                        .frame(maxWidth: 480)
                        .padding(.horizontal, 20)
                        // The links may sit just above the home indicator.
                        .padding(.bottom, max(0, proxy.safeAreaInsets.bottom - 16))
                }
                .frame(maxWidth: .infinity, minHeight: proxy.size.height + proxy.safeAreaInsets.bottom)
            }
            .ignoresSafeArea(edges: .bottom)
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .background { PaywallBackdrop().ignoresSafeArea() }
        .foregroundStyle(PaywallStyle.text)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .task { await model.load() }
        // Signing in can bring Pro back just before the paywall appears.
        .onChange(of: model.isPro, initial: true) { model.closeIfUnlocked() }
        .alert(model.notice ?? "", isPresented: noticeBinding) {
            Button("OK", role: .cancel) {}
        }
        .fullScreenCover(item: Binding(get: { model.gift }, set: { _ in })) { GiftView(model: model, gift: $0) }
    }

    /// The gift covers the paywall and shows its own notices.
    private var noticeBinding: Binding<Bool> {
        Binding(get: { model.notice != nil && model.gift == nil }, set: { if !$0 { model.notice = nil } })
    }

    private var topBar: some View {
        HStack {
            Button { model.close() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .frame(width: 34, height: 34)
                    .background(Color(red: 0.141, green: 0.129, blue: 0.153), in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Close")
            .accessibilityIdentifier("paywall.close")

            Spacer()

            Button { Task { await model.restore() } } label: {
                ZStack {
                    Text("Restore").opacity(model.activity == .restoring ? 0 : 1)
                    if model.activity == .restoring { ProgressView().tint(PaywallStyle.text) }
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color(red: 0.914, green: 0.882, blue: 0.812))
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .disabled(model.activity != nil)
            .accessibilityLabel("Restore purchases")
            .accessibilityIdentifier("paywall.restore")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
    }

    private var offer: some View {
        VStack(spacing: 0) {
            Text("Know the rare one, without guessing")
                .font(.system(size: headlineSize, weight: .heavy).leading(.tight))
                .tracking(isLatin ? -1.2 : 0)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text(verbatim: benefits)
                .font(.system(size: bodySize, weight: .medium))
                .lineSpacing(3)
                .foregroundStyle(PaywallStyle.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            plans
                .padding(.top, 16)

            callToAction
                .padding(.top, 12)

            if let plan = model.selectedPlan {
                plan.terms
                    .font(.system(size: smallSize, weight: .semibold))
                    .foregroundStyle(PaywallStyle.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }

            links
        }
        .multilineTextAlignment(.center)
    }

    /// The line break only helps while each half fits on one line.
    private var benefits: String {
        let text = BrickValLocalization.localized("unlimited scans, up to 60 figures in\nbulk-scan, live data from Bricklink.", locale: locale)
        return dynamicTypeSize > .xLarge ? text.replacing("\n", with: " ") : text
    }

    @ViewBuilder
    private var plans: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        switch model.phase {
        case .loading:
            layout {
                planPlaceholder
                planPlaceholder
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Loading prices")
        case .ready(let offer):
            layout {
                ForEach(offer.plans) { plan in
                    planCell(plan, offer: offer)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        case .failed:
            Text("We couldn't load the upgrade options. Please try again.")
                .font(.system(size: bodySize, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 86)
                .accessibilityIdentifier("paywall.loadError")
        }
    }

    private var planPlaceholder: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(Color(red: 0.094, green: 0.086, blue: 0.106))
            .strokeBorder(Color(red: 0.227, green: 0.212, blue: 0.247), lineWidth: 1)
            .frame(height: 86)
    }

    private func planCell(_ plan: PaywallPlan, offer: PaywallOffer) -> some View {
        let isSelected = model.selectedPlan == plan
        return Button { model.select(plan) } label: {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(plan.period == .yearly ? "Yearly" : "Monthly")
                        .font(.system(size: bodySize, weight: .bold))
                    Spacer(minLength: 0)
                    if plan.period == .yearly, let percent = offer.savingsPercent {
                        Text("Save \((Double(percent) / 100).formatted(.percent.precision(.fractionLength(0)).locale(locale)))")
                            .font(.system(size: smallSize - 1, weight: .heavy))
                            .foregroundStyle(PaywallStyle.ink)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(PaywallStyle.gold, in: RoundedRectangle(cornerRadius: 6))
                    }
                }
                .minimumScaleFactor(0.7)

                Text(priceLine(plan))
                    .minimumScaleFactor(0.6)

                if offer.plans.contains(where: { $0.trial != nil }) {
                    Group {
                        switch plan.trial {
                        case .available(let days):
                            Text("\(days)-day free trial")
                                .fontWeight(.bold)
                                .foregroundStyle(PaywallStyle.gold)
                        case .used(let days): Text("\(days)-day trial used")
                        case nil: Text("No free trial")
                        }
                    }
                    .font(.system(size: smallSize, weight: .semibold))
                    .foregroundStyle(PaywallStyle.secondaryText)
                    .minimumScaleFactor(0.7)
                }
            }
            .lineLimit(1)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(
                isSelected ? Color(red: 0.165, green: 0.129, blue: 0.047) : Color(red: 0.094, green: 0.086, blue: 0.106),
                in: RoundedRectangle(cornerRadius: 16)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(
                        isSelected ? PaywallStyle.gold : Color(red: 0.227, green: 0.212, blue: 0.247),
                        lineWidth: isSelected ? 2 : 1
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("paywall.plan.\(plan.period.rawValue)")
    }

    /// The billed amount is the largest text in the cell, in every word order.
    private func priceLine(_ plan: PaywallPlan) -> AttributedString {
        let price = plan.localizedPrice
        var line = AttributedString(
            plan.period == .yearly
                ? BrickValLocalization.localized("\(price) a year", locale: locale)
                : BrickValLocalization.localized("\(price) a month", locale: locale)
        )
        line.font = .system(size: bodySize, weight: .bold)
        if let range = line.range(of: price) {
            line[range].font = .system(size: priceSize, weight: .heavy)
            line[range].tracking = -0.8
        }
        return line
    }

    private var callToAction: some View {
        Button {
            Task {
                if model.phase == .failed {
                    await model.load()
                } else {
                    await model.purchase()
                }
            }
        } label: {
            ZStack {
                if model.phase == .loading || model.activity == .purchasing {
                    ProgressView().tint(PaywallStyle.ink)
                } else {
                    callToActionTitle
                        .font(.system(size: buttonSize, weight: .heavy))
                        .tracking(isLatin ? -0.4 : 0)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 12)
                }
            }
            .foregroundStyle(PaywallStyle.ink)
            .frame(maxWidth: .infinity, minHeight: 58)
        }
        .buttonStyle(PaywallButtonStyle())
        .disabled(model.phase == .loading || model.activity != nil)
        .accessibilityIdentifier("paywall.continue")
    }

    private var callToActionTitle: Text {
        model.selectedPlan?.actionTitle ?? Text("Try again")
    }

    private var links: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 0))
            : AnyLayout(HStackLayout(spacing: 22))
        return layout {
            if model.showsOfferCode {
                Button { model.redeem() } label: { linkLabel("Redeem code") }
                    .disabled(model.activity != nil)
                    .accessibilityIdentifier("paywall.redeem")
            }
            Link(destination: AppLinks.terms) { linkLabel("Terms") }
            Link(destination: AppLinks.privacy) { linkLabel("Privacy") }
        }
        .buttonStyle(.plain)
        .font(.system(size: smallSize, weight: .bold))
        .foregroundStyle(PaywallStyle.secondaryText)
    }

    private func linkLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .underline()
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }

    /// Tight letter spacing breaks joined scripts such as Arabic and Hindi.
    private var isLatin: Bool { locale.language.script == .latin }
}

extension GeometryProxy {
    /// iPadOS draws its window buttons over the top left corner of an iPhone app,
    /// which hid Close. The shared modifier has no effect inside a scroll view.
    var windowControlsWidth: CGFloat {
        guard #available(iOS 26.0, *) else { return 0 }
        return containerCornerInsets.topLeading.width
    }
}

extension PaywallPlan {
    var actionTitle: Text {
        if case .available(let days) = trial { return Text("Start \(days)-day free trial") }
        return period == .yearly
            ? Text("Subscribe for \(localizedPrice) a year")
            : Text("Subscribe for \(localizedPrice) a month")
    }

    /// When the money moves, right under the button that moves it.
    var terms: Text {
        if case .available(let days) = trial {
            return Text("\(days) days free, then \(localizedPrice) a year. Cancel anytime.")
        }
        return Text("Billed today. Cancel anytime.")
    }
}

struct PaywallButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                GeometryReader { proxy in
                    RoundedRectangle(cornerRadius: 16)
                        .fill(PaywallStyle.gradient(104, in: proxy.size, [
                            .init(color: Color(red: 0.949, green: 0.773, blue: 0.173), location: 0),
                            .init(color: Color(red: 1, green: 0.910, blue: 0.580), location: 0.42),
                            .init(color: Color(red: 0.933, green: 0.729, blue: 0.110), location: 0.78),
                            .init(color: Color(red: 0.973, green: 0.831, blue: 0.345), location: 1),
                        ]))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 16))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PaywallBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / 390
            ZStack(alignment: .top) {
                PaywallStyle.background
                EllipticalGradient(
                    stops: [
                        .init(color: PaywallStyle.gold.opacity(0.40), location: 0),
                        .init(color: Color(red: 0.784, green: 0.545, blue: 0.063).opacity(0.15), location: 0.45),
                        .init(color: Color(red: 0.784, green: 0.545, blue: 0.063).opacity(0), location: 1),
                    ],
                    center: .center
                )
                .frame(width: 516 * scale, height: 600)
                .offset(y: -50)

                Path { path in
                    path.move(to: CGPoint(x: 150 * scale, y: -30))
                    path.addLine(to: CGPoint(x: 240 * scale, y: -30))
                    path.addLine(to: CGPoint(x: 360 * scale, y: 450))
                    path.addLine(to: CGPoint(x: 30 * scale, y: 450))
                    path.closeSubpath()
                }
                .fill(LinearGradient(
                    colors: [Color(red: 1, green: 0.914, blue: 0.659).opacity(0.34), Color(red: 1, green: 0.914, blue: 0.659).opacity(0)],
                    startPoint: .top,
                    endPoint: UnitPoint(x: 0.5, y: 450 / max(proxy.size.height, 1))
                ))
                .frame(width: proxy.size.width, height: proxy.size.height)
                .blur(radius: 16)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
/// Opens the paywall with sample prices so every state can be checked without
/// the App Store: `-showPaywallDemo`, plus `-paywallTrialUsed`, `-paywallLoading`,
/// `-paywallError`, or `-paywallCancelled` to see the gift after tapping the button.
struct PaywallDemoView: View {
    @State private var model = PaywallModel(
        placement: .onboardingHardAccess,
        store: PaywallDemoStore(),
        showsOfferCode: true,
        // Fresh each time, so the gift can be seen again.
        defaults: UserDefaults(suiteName: UUID().uuidString)!,
        isPro: { false },
        onClose: { _ in },
        onGiftChange: {},
        onRedeem: {}
    )

    var body: some View { PaywallView(model: model) }
}

private final class PaywallDemoStore: PaywallStore {
    private let arguments = ProcessInfo.processInfo.arguments

    func paywallOffer() async throws -> PaywallOffer {
        if arguments.contains("-paywallLoading") { try await Task.sleep(for: .seconds(3_600)) }
        if arguments.contains("-paywallError") { throw URLError(.notConnectedToInternet) }
        let trial: PaywallTrial = arguments.contains("-paywallTrialUsed") ? .used(days: 7) : .available(days: 7)
        return PaywallOffer(
            yearly: PaywallPlan(id: "yearly", period: .yearly, price: 49.99, localizedPrice: "$49.99", trial: trial),
            monthly: PaywallPlan(id: "monthly", period: .monthly, price: 5.99, localizedPrice: "$5.99", trial: nil),
            gift: GiftOffer(
                plan: PaywallPlan(id: "gift", period: .yearly, price: 39.99, localizedPrice: "$39.99", trial: trial),
                twelveMonthsPrice: "$71.88",
                savingsPercent: 44
            )
        )
    }

    func purchase(productID: String) async -> PurchaseResult {
        arguments.contains("-paywallCancelled") ? .cancelled : .pending
    }

    func restorePurchases() async -> RestorationResult { .restored }
}

#Preview { PaywallDemoView() }
#endif
