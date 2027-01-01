import Foundation
import RevenueCat
import Testing
@testable import BrickVal

struct PaywallOfferTests {
    private let yearlyID = "com.brickval.app.pro.yearly"
    private let monthlyID = "com.brickval.app.pro.monthly"
    private let giftID = "gift"

    @Test func savingComesFromTheStorePricesOfEachCountry() {
        #expect(offer(yearly: "49.99", monthly: "5.99").savingsPercent == 30)
        #expect(offer(yearly: "79.99", monthly: "9.99").savingsPercent == 33)
    }

    @Test func savingIsHiddenWhenYearlyIsNotCheaperOrAPlanIsMissing() {
        #expect(offer(yearly: "119.88", monthly: "9.99").savingsPercent == nil)
        #expect(offer(yearly: "150", monthly: "9.99").savingsPercent == nil)
        #expect(offer(yearly: "49.99", monthly: "0").savingsPercent == nil)
        #expect(offer(yearly: "49.99", monthly: nil).savingsPercent == nil)
    }

    @Test func plansKeepTheStorePriceTextWithYearlyFirst() {
        let offer = offer(yearly: "79.99", monthly: "9.99")

        #expect(offer.plans.map(\.id) == [yearlyID, monthlyID])
        #expect(offer.plans.map(\.localizedPrice) == ["$79.99", "$9.99"])
        #expect(offer.plans.map(\.period) == [.yearly, .monthly])
    }

    @Test func trialIsOnlyOfferedToPeopleWhoCanStillHaveIt() {
        func trial(_ status: IntroEligibilityStatus) -> PaywallTrial? {
            offer(yearly: "49.99", monthly: "5.99", status: [yearlyID: status]).yearly?.trial
        }
        #expect(trial(.eligible) == .available(days: 7))
        #expect(trial(.ineligible) == .used(days: 7))
        #expect(trial(.unknown) == nil)
        #expect(offer(yearly: "49.99", monthly: "5.99").yearly?.trial == nil)
        // Monthly has no introductory offer, whatever the status says.
        #expect(offer(yearly: "49.99", monthly: "5.99", status: [monthlyID: .eligible]).monthly?.trial == nil)
    }

    @Test func weekLongTrialIsShownInDaysAndPaidIntroIsNotCalledATrial() {
        let week = TestStoreProductDiscount(
            identifier: "week", price: 0, localizedPriceString: "$0.00", paymentMode: .freeTrial,
            subscriptionPeriod: SubscriptionPeriod(value: 1, unit: .week), numberOfPeriods: 1, type: .introductory
        )
        let paid = TestStoreProductDiscount(
            identifier: "paid", price: 1, localizedPriceString: "$1.00", paymentMode: .payUpFront,
            subscriptionPeriod: SubscriptionPeriod(value: 1, unit: .week), numberOfPeriods: 1, type: .introductory
        )

        #expect(offer(yearly: "49.99", monthly: nil, intro: week, status: [yearlyID: .eligible]).yearly?.trial == .available(days: 7))
        #expect(offer(yearly: "49.99", monthly: nil, intro: paid, status: [yearlyID: .eligible]).yearly?.trial == nil)
    }

    @Test func theGiftIsMeasuredAgainstTwelveMonthlyPayments() throws {
        let gift = try #require(offer(yearly: "49.99", monthly: "9.99", gift: "39.99", status: [giftID: .eligible]).gift)

        #expect(gift.plan.id == giftID)
        #expect(gift.plan.localizedPrice == "$39.99")
        #expect(gift.plan.trial == .available(days: 7))
        #expect(gift.twelveMonthsPrice == "$119.88")
        #expect(gift.savingsPercent == 66)
    }

    @Test func aGiftThatSavesNothingIsNeverShown() {
        #expect(offer(yearly: "49.99", monthly: "9.99").gift == nil)
        #expect(offer(yearly: "49.99", monthly: "9.99", gift: "49.99").gift == nil)
        #expect(offer(yearly: "49.99", monthly: "3.00", gift: "39.99").gift == nil)
        #expect(offer(yearly: "49.99", monthly: nil, gift: "39.99").gift == nil)
    }

    private func offer(
        yearly: String?,
        monthly: String?,
        gift: String? = nil,
        intro: TestStoreProductDiscount? = nil,
        status: [String: IntroEligibilityStatus] = [:]
    ) -> PaywallOffer {
        let sevenDays = TestStoreProductDiscount(
            identifier: "trial", price: 0, localizedPriceString: "$0.00", paymentMode: .freeTrial,
            subscriptionPeriod: SubscriptionPeriod(value: 7, unit: .day), numberOfPeriods: 1, type: .introductory
        )
        return PaywallOffer(
            yearly: yearly.map { product(yearlyID, price: $0, unit: .year, intro: intro ?? sevenDays) },
            monthly: monthly.map { product(monthlyID, price: $0, unit: .month, intro: nil) },
            gift: gift.map { product(giftID, price: $0, unit: .year, intro: sevenDays) },
            trialStatus: status
        )
    }

    private func product(
        _ id: String,
        price: String,
        unit: SubscriptionPeriod.Unit,
        intro: TestStoreProductDiscount?
    ) -> StoreProduct {
        TestStoreProduct(
            localizedTitle: id, price: Decimal(string: price)!, currencyCode: "USD",
            localizedPriceString: "$\(price)", productIdentifier: id, productType: .autoRenewableSubscription,
            localizedDescription: id, subscriptionPeriod: SubscriptionPeriod(value: 1, unit: unit),
            introductoryDiscount: intro, locale: Locale(identifier: "en_US")
        ).toStoreProduct()
    }
}
