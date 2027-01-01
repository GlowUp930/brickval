import Foundation
import RevenueCat

enum PaywallTrial: Equatable, Sendable {
    /// Apple confirmed this person can still start the free trial.
    case available(days: Int)
    /// This person has already had it. Apple gives one per subscription group.
    case used(days: Int)
}

struct PaywallPlan: Equatable, Identifiable, Sendable {
    enum Period: String, Sendable {
        case yearly
        case monthly
    }

    /// The App Store product identifier.
    let id: String
    let period: Period
    let price: Decimal
    let localizedPrice: String
    /// Nil when the plan has no free trial, or Apple couldn't say whether it was used.
    let trial: PaywallTrial?
}

/// A cheaper yearly plan, for someone who closed Apple's payment sheet.
struct GiftOffer: Equatable, Identifiable, Sendable {
    var id: String { plan.id }
    let plan: PaywallPlan
    /// A year on the monthly plan, which the saving is measured against.
    let twelveMonthsPrice: String
    let savingsPercent: Int
}

struct PaywallOffer: Equatable, Sendable {
    let yearly: PaywallPlan?
    let monthly: PaywallPlan?
    var gift: GiftOffer?

    var plans: [PaywallPlan] { [yearly, monthly].compactMap(\.self) }

    var savingsPercent: Int? {
        guard let yearly, let monthly else { return nil }
        return Self.savingsPercent(yearly: yearly.price, monthly: monthly.price)
    }

    /// How much a yearly price saves against twelve monthly payments.
    /// Store prices differ by country, so this is never a fixed number. Rounded
    /// down so the badge can't overstate it.
    private static func savingsPercent(yearly: Decimal, monthly: Decimal) -> Int? {
        guard monthly > 0 else { return nil }
        let twelveMonths = monthly * 12
        var saving = (twelveMonths - yearly) / twelveMonths * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &saving, 0, .down)
        let percent = NSDecimalNumber(decimal: rounded).intValue
        return percent > 0 ? percent : nil
    }
}

extension PaywallOffer {
    init(yearly: StoreProduct?, monthly: StoreProduct?, gift: StoreProduct?, trialStatus: [String: IntroEligibilityStatus]) {
        func trial(_ product: StoreProduct) -> PaywallTrial? {
            guard let days = product.introductoryDiscount?.freeTrialDays else { return nil }
            switch trialStatus[product.productIdentifier] {
            case .eligible: return .available(days: days)
            case .ineligible: return .used(days: days)
            default: return nil
            }
        }
        func plan(_ product: StoreProduct?, _ period: PaywallPlan.Period) -> PaywallPlan? {
            product.map {
                PaywallPlan(
                    id: $0.productIdentifier,
                    period: period,
                    price: $0.price,
                    localizedPrice: $0.localizedPriceString,
                    trial: trial($0)
                )
            }
        }
        self.init(yearly: plan(yearly, .yearly), monthly: plan(monthly, .monthly))
        if let giftPlan = plan(gift, .yearly), let yearly, let monthly, giftPlan.price < yearly.price,
           let percent = Self.savingsPercent(yearly: giftPlan.price, monthly: monthly.price),
           let twelveMonths = monthly.priceFormatter?.string(from: monthly.price * 12 as NSDecimalNumber) {
            self.gift = GiftOffer(plan: giftPlan, twelveMonthsPrice: twelveMonths, savingsPercent: percent)
        }
    }
}

private extension StoreProductDiscount {
    var freeTrialDays: Int? {
        guard paymentMode == .freeTrial else { return nil }
        switch subscriptionPeriod.unit {
        case .day: return subscriptionPeriod.value
        case .week: return subscriptionPeriod.value * 7
        case .month, .year: return nil
        @unknown default: return nil
        }
    }
}
