import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
final class PreferencesStore {
    var isReplayingOnboarding = false
    // Keeps the status bar readable during the lot demo's dark reveal. Never persisted.
    var isShowingDarkOnboarding = false
    var shouldReturnToOnboardingAccount = false
    var hasCompletedOnboarding: Bool { didSet { save(hasCompletedOnboarding, for: Keys.onboarding) } }
    var primaryGoal: PrimaryGoal? { didSet { save(primaryGoal?.rawValue, for: Keys.goal) } }
    var scanSoundsEnabled: Bool { didSet { save(scanSoundsEnabled, for: Keys.sounds) } }
    var smartAutoScanEnabled: Bool { didSet { save(smartAutoScanEnabled, for: Keys.smartScan) } }
    var scanImprovementConsent: Bool { didSet { save(scanImprovementConsent, for: Keys.consent) } }
    var theme: ThemePreference { didSet { save(theme.rawValue, for: Keys.theme) } }
    var accent: AccentPreference { didSet { save(accent.rawValue, for: Keys.accent) } }
    var languageOverride: BrickValLanguage? {
        didSet { save(languageOverride?.rawValue, for: BrickValLocalization.languageOverrideKey) }
    }
    var currencyOverride: BrickValCurrency? {
        didSet { save(currencyOverride?.rawValue, for: Keys.currency) }
    }
    var collectionMarketRegion: MarketRegion {
        didSet { save(collectionMarketRegion.rawValue, for: Keys.collectionMarketRegion) }
    }
    var itemMarketRegions: [String: MarketRegion] {
        didSet {
            if let data = try? JSONEncoder().encode(itemMarketRegions) {
                defaults.set(data, forKey: Keys.itemMarketRegions)
            }
        }
    }
    var avatarName: String? { didSet { save(avatarName, for: Keys.avatar) } }
    var avatarBackground: AvatarBackgroundPreference { didSet { save(avatarBackground.rawValue, for: Keys.avatarBackground) } }
    var hasSeenHistoryTip: Bool { didSet { save(hasSeenHistoryTip, for: Keys.historyTip) } }
    var hasSeenCollectionTips: Bool { didSet { save(hasSeenCollectionTips, for: Keys.collectionTips) } }
    var hasSeenScanTips: Bool { didSet { save(hasSeenScanTips, for: Keys.scanTips) } }
    var guestScansUsed: Int { didSet { save(guestScansUsed, for: Keys.guestScans) } }
    var hasRequestedReview: Bool { didSet { save(hasRequestedReview, for: Keys.reviewRequested) } }
    var referralCompletionUserID: String? { didSet { defaults.set(referralCompletionUserID, forKey: "brickvalue_referral_completion_user_id") } }
    var referralOnboardingCompletionPending: Bool { didSet { save(referralOnboardingCompletionPending, for: Keys.referralOnboardingCompletionPending) } }

    var effectiveLanguage: BrickValLanguage {
        BrickValLocalization.effectiveLanguage(for: languageOverride)
    }

    var effectiveCurrency: BrickValCurrency {
        BrickValCurrency.effective(for: currencyOverride)
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasCompletedOnboarding = defaults.bool(forKey: Keys.onboarding)
        primaryGoal = defaults.string(forKey: Keys.goal).flatMap(PrimaryGoal.init(rawValue:))
        scanSoundsEnabled = defaults.object(forKey: Keys.sounds) as? Bool ?? true
        smartAutoScanEnabled = defaults.object(forKey: Keys.smartScan) as? Bool ?? true
        scanImprovementConsent = defaults.bool(forKey: Keys.consent)
        theme = defaults.string(forKey: Keys.theme).flatMap(ThemePreference.init(rawValue:)) ?? .dark
        accent = defaults.string(forKey: Keys.accent).flatMap(AccentPreference.init(rawValue:)) ?? .green
        languageOverride = defaults.string(forKey: BrickValLocalization.languageOverrideKey)
            .flatMap(BrickValLanguage.init(rawValue:))
        currencyOverride = defaults.string(forKey: Keys.currency)
            .flatMap(BrickValCurrency.init(rawValue:))
        collectionMarketRegion = defaults.string(forKey: Keys.collectionMarketRegion)
            .flatMap(MarketRegion.init(rawValue:)) ?? .all
        if let data = defaults.data(forKey: Keys.itemMarketRegions),
           let stored = try? JSONDecoder().decode([String: MarketRegion].self, from: data) {
            itemMarketRegions = stored
        } else {
            itemMarketRegions = [:]
        }
        avatarName = defaults.string(forKey: Keys.avatar)
        avatarBackground = defaults.string(forKey: Keys.avatarBackground).flatMap(AvatarBackgroundPreference.init(rawValue:)) ?? .accent
        hasSeenHistoryTip = defaults.bool(forKey: Keys.historyTip)
        hasSeenCollectionTips = defaults.bool(forKey: Keys.collectionTips)
        hasSeenScanTips = defaults.bool(forKey: Keys.scanTips)
        guestScansUsed = defaults.integer(forKey: Keys.guestScans)
        hasRequestedReview = defaults.bool(forKey: Keys.reviewRequested)
        referralCompletionUserID = defaults.string(forKey: "brickvalue_referral_completion_user_id")
        referralOnboardingCompletionPending = defaults.bool(forKey: Keys.referralOnboardingCompletionPending)
    }

    func applyLegacy(_ values: LegacyPreferenceValues) {
        if values.hasCompletedOnboarding == true { hasCompletedOnboarding = true }
        if let value = values.primaryGoal { primaryGoal = value }
        if let value = values.smartAutoScanEnabled { smartAutoScanEnabled = value }
        if let value = values.scanImprovementConsent { scanImprovementConsent = value }
        if let value = values.theme { theme = value }
        if let value = values.accent { accent = value }
        if let value = values.avatarName { avatarName = value }
        if let value = values.hasSeenHistoryTip { hasSeenHistoryTip = value }
        if let value = values.guestScansUsed { guestScansUsed = value }
    }

    func marketRegion(for item: CollectionItem) -> MarketRegion {
        itemMarketRegions[item.marketRegionPreferenceKey] ?? .all
    }

    func setMarketRegion(_ region: MarketRegion, for item: CollectionItem) {
        if region.isAll {
            itemMarketRegions.removeValue(forKey: item.marketRegionPreferenceKey)
        } else {
            itemMarketRegions[item.marketRegionPreferenceKey] = region
        }
    }

    private func save(_ value: Any?, for key: String) {
        if let value {
            defaults.set(value, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    private enum Keys {
        static let onboarding = "has_completed_onboarding"
        static let goal = "primary_goal"
        static let sounds = "brickval_scan_sounds"
        static let smartScan = "brickval_smart_auto_scan"
        static let consent = "brickval_scan_improvement_consent"
        static let theme = "brickval_theme_preference"
        static let accent = "brickval_accent_preference"
        static let currency = "brickval_currency_override"
        static let collectionMarketRegion = "brickval_collection_market_region"
        static let itemMarketRegions = "brickval_item_market_regions"
        static let avatar = "brickval_account_avatar"
        static let avatarBackground = "brickval_account_avatar_background"
        static let avatarCustomColor = "brickval_account_avatar_custom_color"
        static let historyTip = "brickval_home_history_tip_seen"
        static let collectionTips = "brickval_collection_tips_seen"
        static let scanTips = "brickval_scan_tips_seen"
        static let guestScans = "guest_scan_lookups_used"
        static let reviewRequested = "brickval_review_requested"
        static let referralOnboardingCompletionPending = "brickvalue_referral_onboarding_completion_pending"
    }

    var avatarBackgroundColor: Color {
        get {
            if avatarBackground == .accent {
                return accent.color
            }
            if avatarBackground == .custom,
               let data = defaults.data(forKey: Keys.avatarCustomColor),
               let stored = try? JSONDecoder().decode(StoredAvatarColor.self, from: data) {
                return stored.color
            }
            return avatarBackground.color
        }
        set {
            avatarBackground = .custom
            if let data = try? JSONEncoder().encode(StoredAvatarColor(color: newValue)) {
                defaults.set(data, forKey: Keys.avatarCustomColor)
            }
        }
    }
}
