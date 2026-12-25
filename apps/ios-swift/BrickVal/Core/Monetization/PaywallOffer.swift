import Foundation
import RevenueCat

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
    /// Nil unless Apple confirmed this person can still start the free trial.
    let trialDays: Int?
}

struct PaywallOffer: Equatable, Sendable {
    let yearly: PaywallPlan?
    let monthly: PaywallPlan?

    var plans: [PaywallPlan] { [yearly, monthly].compactMap(\.self) }

    /// How much a year on the yearly plan saves against twelve monthly payments.
    /// Store prices differ by country, so this is never a fixed number. Rounded
    /// down so the badge can't overstate it.
    var savingsPercent: Int? {
        guard let yearly, let monthly, monthly.price > 0 else { return nil }
        let twelveMonths = monthly.price * 12
        var saving = (twelveMonths - yearly.price) / twelveMonths * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &saving, 0, .down)
        let percent = NSDecimalNumber(decimal: rounded).intValue
        return percent > 0 ? percent : nil
    }
}

extension PaywallOffer {
    init(yearly: StoreProduct?, monthly: StoreProduct?, trialEligibleProductIDs: Set<String>) {
        func plan(_ product: StoreProduct?, _ period: PaywallPlan.Period) -> PaywallPlan? {
            product.map {
                PaywallPlan(
                    id: $0.productIdentifier,
                    period: period,
                    price: $0.price,
                    localizedPrice: $0.localizedPriceString,
                    trialDays: trialEligibleProductIDs.contains($0.productIdentifier) ? $0.introductoryDiscount?.freeTrialDays : nil
                )
            }
        }
        self.init(yearly: plan(yearly, .yearly), monthly: plan(monthly, .monthly))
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
