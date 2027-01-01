import ClerkKit
import Foundation
import Testing
@testable import BrickVal

@MainActor
struct CollectionStoreTests {
    @Test func legacyFalconRecoversBothQuotesWithoutChangingOwnership() async throws {
        let repository = CollectionRepository(fileURL: temporaryURL())
        let store = CollectionStore(repository: repository)
        let item = CollectionItem(setNumber: "75192-1", itemType: .set, name: "Falcon", theme: "Star Wars", marketValueUSD: 682.58, quantity: 2)
        try await store.add(item, isPro: true)
        var api = BrickValAPIClient.live()
        api.lookup = { _, _, _ in
            let pricing = try JSONDecoder().decode(LookupPricing.self, from: Data(#"{"hero_new_avg_usd":682.58,"hero_used_avg_usd":520.82,"used_data_source":"sold"}"#.utf8))
            return LookupResult(identifier: "75192-1", itemType: .set, name: "Falcon", theme: "Star Wars", pieces: nil, yearReleased: nil, isObsolete: nil, imageURL: nil, pricing: pricing, marketHistory: [], colorID: nil, colorName: nil)
        }
        try await store.recoverPricing(for: item, using: api)
        let reopened = CollectionStore(repository: repository)
        await reopened.load()
        let saved = try #require(reopened.items.first)
        #expect(DetailConditionOption.used.value(from: saved) == 520.82)
        #expect(saved.quantity == 2 && saved.id == item.id)
        #expect(reopened.totalValue == 1365.16)
        api.lookup = { _, _, _ in throw URLError(.notConnectedToInternet) }
        try await reopened.recoverPricing(for: saved, using: api)
    }

    @Test func falconUsedPriceSurvivesReopeningNewHolding() async throws {
        let pricing = try JSONDecoder().decode(LookupPricing.self, from: Data(#"{"hero_new_avg_usd":682.58,"hero_used_avg_usd":520.82,"new_data_source":"sold","used_data_source":"sold"}"#.utf8))
        let result = LookupResult(identifier: "75192-1", itemType: .set, name: "Millennium Falcon", theme: "Star Wars", pieces: nil, yearReleased: 2017, isObsolete: nil, imageURL: nil, pricing: pricing, marketHistory: [], colorID: nil, colorName: nil)
        let repository = CollectionRepository(fileURL: temporaryURL())
        let store = CollectionStore(repository: repository)
        try await store.add(result.collectionItem(quantity: 1, condition: .newSealed), isPro: true)
        let reopened = CollectionStore(repository: repository)
        await reopened.load()
        let saved = try #require(reopened.items.first)
        #expect(DetailConditionOption.used.value(from: saved) == 520.82)
        #expect(DetailConditionOption.used.collectionItem(from: saved).marketValueUSD == 520.82)
        #expect(reopened.items.count == 1)
        #expect(saved.condition == .newSealed)
    }

    @Test func rescanningRetainsRecordedPricesAfterRestart() async throws {
        let repository = CollectionRepository(fileURL: temporaryURL())
        let store = CollectionStore(repository: repository)
        let first = CollectionItem(setNumber: "test", itemType: .minifig, name: "Test", theme: "LEGO",
                                   marketValueUSD: 10, condition: .used, addedAt: "2026-09-01T00:00:00Z")
        let second = CollectionItem(setNumber: "test", itemType: .minifig, name: "Test", theme: "LEGO",
                                    marketValueUSD: 15, condition: .used, addedAt: "2026-09-08T00:00:00Z")
        try await store.add(first, isPro: true)
        try await store.add(second, isPro: true)
        let restarted = CollectionStore(repository: repository)
        await restarted.load()
        #expect(restarted.items.first?.marketHistory.map(\.priceUSD) == [10, 15])
        #expect(restarted.items.first?.quantity == 2)
    }

    @Test func firstAccountMayDeclineAndSecondMayClaimWithoutMixingItems() async throws {
        let url = temporaryURL()
        let directory = url.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: directory) }
        let previous = CollectionRepository(fileURL: url)
        try await previous.replace(with: [fixture(quantity: 2)])
        try await previous.replace(with: [fixture(quantity: 4)])
        let firstRepo = CollectionRepository(fileURL: url, accountID: "first-collector")
        let first = CollectionStore(repository: firstRepo)
        await first.load()
        #expect(first.needsOwnershipChoice && first.items.isEmpty)
        await #expect(throws: (any Error).self) { try await first.add(fixture(quantity: 3), isPro: true) }
        await first.chooseOwnership(importExisting: false)
        try await first.clear()
        await first.load()
        #expect(!first.needsOwnershipChoice && first.items.isEmpty)
        try await first.add(fixture(quantity: 1, number: "99"), isPro: true)
        #expect(try await previous.load().first?.quantity == 4)
        let secondRepo = CollectionRepository(fileURL: url, accountID: "second-collector")
        let second = CollectionStore(repository: secondRepo)
        await second.load()
        #expect(second.needsOwnershipChoice && second.items.isEmpty)
        await second.chooseOwnership(importExisting: true)
        #expect(!second.needsOwnershipChoice && second.totalQuantity == 4)
        #expect(try await previous.load().isEmpty)
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        #expect(files.contains("collection.json." + CollectionRepository.key("second-collector") + ".backup"))
        #expect(!files.contains { $0.contains("collector") })
        let third = CollectionStore(repository: CollectionRepository(fileURL: url, accountID: "third-collector"))
        await third.load()
        #expect(third.items.isEmpty && !third.needsOwnershipChoice)
        try await second.clearForAccountDeletion()
        await #expect(throws: (any Error).self) { try await second.add(fixture(quantity: 1), isPro: true) }
        #expect(try await secondRepo.load().isEmpty)
        #expect(try await firstRepo.load().map(\.setNumber) == ["99"])
    }

    /// Someone signs out, saves figures, then signs back in. Without a question, those figures vanish.
    @Test func itemsSavedWhileSignedOutJoinTheAccountsCollection() async throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let account = CollectionStore(repository: CollectionRepository(fileURL: url, accountID: "collector"))
        try await account.add([fixture(quantity: 2, number: "shared"), fixture(quantity: 5, number: "account")], isPro: true)
        try await Task.sleep(for: .milliseconds(20))
        let signedOut = CollectionStore(repository: CollectionRepository(fileURL: url))
        try await signedOut.add([fixture(quantity: 1, number: "shared"), fixture(quantity: 3, number: "new")], isPro: true)

        let back = CollectionStore(repository: CollectionRepository(fileURL: url, accountID: "collector"))
        await back.load()
        #expect(back.needsOwnershipChoice && back.totalQuantity == 7)
        await back.chooseOwnership(importExisting: true)

        #expect(!back.needsOwnershipChoice)
        #expect(back.items.first?.setNumber == "new")
        #expect(back.items.map { "\($0.setNumber) \($0.quantity)" }.sorted() == ["account 5", "new 3", "shared 3"])
        #expect(try await CollectionRepository(fileURL: url).load().isEmpty)
    }

    @Test func leavingSignedOutItemsKeepsBothCollectionsAndIsNotAskedAgain() async throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let account = CollectionStore(repository: CollectionRepository(fileURL: url, accountID: "collector"))
        try await account.add(fixture(quantity: 5, number: "account"), isPro: true)
        try await Task.sleep(for: .milliseconds(20))
        let signedOut = CollectionStore(repository: CollectionRepository(fileURL: url))
        try await signedOut.add(fixture(quantity: 3, number: "new"), isPro: true)

        let back = CollectionStore(repository: CollectionRepository(fileURL: url, accountID: "collector"))
        await back.load()
        await back.chooseOwnership(importExisting: false)
        #expect(!back.needsOwnershipChoice && back.items.map(\.setNumber) == ["account"])

        let reopened = CollectionStore(repository: CollectionRepository(fileURL: url, accountID: "collector"))
        await reopened.load()
        #expect(!reopened.needsOwnershipChoice && reopened.totalQuantity == 5)
        #expect(try await CollectionRepository(fileURL: url).load().map(\.setNumber) == ["new"])
    }

    @Test func incompleteClaimResumesForOnlyItsOriginalAccount() async throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let unassigned = CollectionRepository(fileURL: url)
        try await unassigned.replace(with: [fixture(quantity: 2)])
        try await unassigned.replace(with: [fixture(quantity: 4)])
        let target = url.appendingPathExtension(CollectionRepository.key("claimant"))
        try FileManager.default.moveItem(at: url, to: target.appendingPathExtension("importing"))
        let other = CollectionRepository(fileURL: url, accountID: "another-account")
        #expect(try await other.load().isEmpty)
        #expect(await !other.needsOwnershipChoice())
        let claimant = CollectionRepository(fileURL: url, accountID: "claimant")
        #expect(try await claimant.load().first?.quantity == 4)
        #expect(FileManager.default.fileExists(atPath: target.appendingPathExtension("backup").path))
        #expect(!FileManager.default.fileExists(atPath: target.appendingPathExtension("importing").path))
    }

    @Test func losingCachedSalesPreservesOwnershipQuotesAndRecordedValues() async throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let repository = CollectionRepository(fileURL: url)
        var original = fixture(quantity: 5)
        original.marketHistory = original.recordedHistory
        original.marketHistoryFetchedAt = "2026-09-04T01:00:00Z"
        original.marketHistoryMetadataVersion = CollectionItem.marketHistoryMetadataVersionCurrent
        original.marketSales = [.init(date: "2026-09-01T01:23:00Z", priceUSD: 21, quantity: 1)]
        original.alternateMarketSales = [.init(date: "2026-09-02T01:23:00Z", priceUSD: 12, quantity: 2)]
        try await repository.replace(with: [original])
        let durable = try JSONDecoder().decode([CollectionItem].self, from: Data(contentsOf: url))
        #expect(durable[0].marketSales.isEmpty && durable[0].alternateMarketSales.isEmpty)
        #expect(try await repository.load() == [original])
        let sidecar = url.appendingPathExtension("history")
        try Data("malformed".utf8).write(to: sidecar)
        let restarted = CollectionRepository(fileURL: url)
        let restored = try await restarted.load()
        #expect(restored.first?.quantity == 5)
        #expect(restored.first?.marketValueUSD == 10)
        #expect(restored.first?.marketHistory == original.marketHistory)
        #expect(restored.first?.marketSales.isEmpty == true)
        #expect(restored.first?.marketHistoryFetchedAt == nil)
        try await restarted.removeAll()
        #expect(!FileManager.default.fileExists(atPath: sidecar.path))
    }

    @Test func signedOutLaunchFinishesOnlyTheDeletedAccountsCleanup() async throws {
        let suite = "cleanup-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        let url = temporaryURL()
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
        let unassigned = CollectionRepository(fileURL: url)
        let kept = CollectionRepository(fileURL: url, accountID: "kept")
        let deleted = CollectionRepository(fileURL: url, accountID: "deleted")
        try await unassigned.replace(with: [fixture(quantity: 7)])
        try await kept.replace(with: [fixture(quantity: 5)])
        try await deleted.replace(with: [fixture(quantity: 2)])
        let key = "collection.accountDeletionCleanupPending." + CollectionRepository.key("deleted")
        defaults.set(true, forKey: key)
        let signedOut = CollectionStore(repository: unassigned, defaults: defaults)
        await signedOut.loadIfNeeded()
        #expect(signedOut.totalQuantity == 7 && !defaults.bool(forKey: key))
        #expect(try await deleted.load().isEmpty)
        #expect(try await kept.load().first?.quantity == 5)
        #expect(try await unassigned.load().first?.quantity == 7)
    }

    @Test func accountDeletedAfterSignOutStillRemovesThatAccountsCollection() async throws {
        let suite = "clerk-deletion-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        let url = temporaryURL()
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
        let unassigned = CollectionRepository(fileURL: url)
        let deleted = CollectionRepository(fileURL: url, accountID: "deleted")
        try await unassigned.replace(with: [fixture(quantity: 7)])
        try await deleted.replace(with: [fixture(quantity: 2)])

        // Clerk clears the user, which installs the signed-out collection, before it sends the event.
        let cleanup = AccountDeletionCleanup()
        cleanup.track(CollectionStore(repository: deleted, defaults: defaults))
        cleanup.track(CollectionStore(repository: unassigned, defaults: defaults))
        let events = AsyncStream<AuthEvent>.makeStream()
        events.continuation.yield(.accountDeleted)
        events.continuation.finish()
        await cleanup.run(events.stream)

        #expect(try await deleted.load().isEmpty)
        #expect(try await unassigned.load().first?.quantity == 7)
    }

    @Test func removeAllCopiesCoversBothConditionsAndKeepsOtherProducts() async throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let repository = CollectionRepository(fileURL: url)
        let store = CollectionStore(repository: repository)
        let new = fixture(quantity: 2)
        let other = fixture(quantity: 3, number: "other")
        try await store.add([new, fixture(quantity: 1, condition: .used), other], isPro: true)
        try await store.remove(new)
        #expect(store.totalQuantity == 3)
        #expect(try await repository.load().map(\.setNumber) == ["other"])
    }

    @Test func accountDeletionCleanupResumesAfterRestart() async throws {
        let suite = "deletion-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let repository = CollectionRepository(fileURL: temporaryURL())
        let initial = CollectionStore(repository: repository, defaults: defaults)
        try await initial.add(fixture(quantity: 1), isPro: true)
        defaults.set(true, forKey: "collection.accountDeletionCleanupPending")
        let restarted = CollectionStore(repository: repository, defaults: defaults)
        await restarted.load()
        #expect(restarted.items.isEmpty)
        #expect(!defaults.bool(forKey: "collection.accountDeletionCleanupPending"))
        #expect(try await repository.load().isEmpty)
    }

    @Test func upsertsMatchingSlotsWithoutConsumingAnotherUniqueSlot() async throws {
        let repository = CollectionRepository(fileURL: temporaryURL())
        let store = CollectionStore(repository: repository)
        let item = fixture(quantity: 2)
        try await store.add(item, isPro: false)
        try await store.add(item, isPro: false)
        #expect(store.items.count == 1)
        #expect(store.items.first?.quantity == 4)
        #expect(store.totalValue == 40)
        #expect(store.uniqueItemCount == 1)
    }

    @Test func persistsAndReloadsCollection() async throws {
        let url = temporaryURL()
        let repository = CollectionRepository(fileURL: url)
        let first = CollectionStore(repository: repository)
        try await first.add(fixture(quantity: 3), isPro: true)

        let second = CollectionStore(repository: repository)
        await second.load()
        #expect(second.items.first?.quantity == 3)
        #expect(second.totalValue == 30)
    }

    @Test func bulkAddAggregatesDuplicatesAndPersistsOnce() async throws {
        let url = temporaryURL()
        let store = CollectionStore(repository: CollectionRepository(fileURL: url))

        try await store.add([
            fixture(quantity: 1, number: "fig-1", condition: .used),
            fixture(quantity: 1, number: "fig-1", condition: .used),
            fixture(quantity: 1, number: "fig-2", condition: .newSealed),
        ], isPro: true)

        #expect(store.items.count == 2)
        #expect(store.items.first { $0.setNumber == "fig-1" }?.quantity == 2)
        #expect(store.totalQuantity == 3)

        let reloaded = CollectionStore(repository: CollectionRepository(fileURL: url))
        await reloaded.load()
        #expect(reloaded.totalQuantity == 3)
    }

    @Test func rejectedBulkAddDoesNotPartiallyChangeCollection() async throws {
        let store = CollectionStore(repository: CollectionRepository(fileURL: temporaryURL()))
        for index in 0..<10 {
            try await store.add(fixture(quantity: 1, number: "\(index)"), isPro: false)
        }

        await #expect(throws: CollectionStoreError.self) {
            try await store.add([
                fixture(quantity: 2, number: "0"),
                fixture(quantity: 1, number: "11"),
            ], isPro: false)
        }

        #expect(store.uniqueItemCount == 10)
        #expect(store.items.first { $0.setNumber == "0" }?.quantity == 1)
        #expect(store.items.contains { $0.setNumber == "11" } == false)
    }

    @Test func freeCollectionAllowsTenUniqueItemsAndRejectsTheEleventh() async throws {
        let store = CollectionStore(repository: CollectionRepository(fileURL: temporaryURL()))
        for index in 0..<10 {
            try await store.add(fixture(quantity: 1, number: "\(index)"), isPro: false)
        }

        #expect(store.uniqueItemCount == 10)
        await #expect(throws: CollectionStoreError.self) {
            try await store.add(fixture(quantity: 1, number: "10"), isPro: false)
        }
    }

    @Test func conditionsForTheSameProductUseOneUniqueSlot() async throws {
        let store = CollectionStore(repository: CollectionRepository(fileURL: temporaryURL()))
        try await store.add(fixture(quantity: 1, number: "same", condition: .newSealed), isPro: false)
        try await store.add(fixture(quantity: 2, number: "same", condition: .used), isPro: false)

        #expect(store.items.count == 2)
        #expect(store.uniqueItemCount == 1)
        #expect(store.totalQuantity == 3)
    }

    @Test func existingOverLimitCollectionCanChangeQuantityButCannotAddUniqueItem() async throws {
        let store = CollectionStore(repository: CollectionRepository(fileURL: temporaryURL()))
        for index in 0..<11 {
            try await store.add(fixture(quantity: 1, number: "\(index)"), isPro: true)
        }
        let existing = try #require(store.items.first { $0.setNumber == "0" })

        try await store.setQuantity(4, for: existing, isPro: false)
        #expect(store.items.first { $0.setNumber == "0" }?.quantity == 4)

        await #expect(throws: CollectionStoreError.self) {
            try await store.add(fixture(quantity: 1, number: "new"), isPro: false)
        }
    }

    @Test func setQuantityUpdatesCreatesAndRemovesConditionSlots() async throws {
        let repository = CollectionRepository(fileURL: temporaryURL())
        let store = CollectionStore(repository: repository)
        let newItem = fixture(quantity: 1)
        let usedItem = fixture(quantity: 1, condition: .used)

        try await store.add(newItem, isPro: true)
        try await store.setQuantity(3, for: newItem, isPro: true)
        try await store.setQuantity(2, for: usedItem, isPro: true)

        #expect(store.items.first { $0.condition == .newSealed }?.quantity == 3)
        #expect(store.items.first { $0.condition == .used }?.quantity == 2)
        #expect(store.totalQuantity == 5)

        try await store.setQuantity(0, for: usedItem, isPro: true)

        #expect(store.items.contains { $0.condition == .used } == false)
        #expect(store.totalQuantity == 3)
    }

    @Test func collectionGridCombinesConditionSlotsForSameSet() {
        let newItem = fixture(quantity: 1, number: "77260-1", condition: .newSealed)
        let usedItem = fixture(quantity: 1, number: "77260-1", condition: .used)

        let cards = CollectionDisplayItem.make(from: [usedItem, newItem])

        #expect(cards.count == 1)
        #expect(cards.first?.setNumber == "77260-1")
        #expect(cards.first?.quantity == 2)
        #expect(cards.first?.totalValue == 20)
    }

    @Test func portfolioHistoryUsesAddedItemMarketHistory() {
        var item = CollectionItem(
            setNumber: "75379",
            itemType: .set,
            name: "R2-D2",
            theme: "Star Wars",
            marketValueUSD: 120,
            quantity: 2,
            marketHistory: [
                MarketHistoryPoint(date: "2026-08-11", priceUSD: 82, source: nil),
                MarketHistoryPoint(date: "2026-08-18", priceUSD: 96, source: nil),
                MarketHistoryPoint(date: "2026-08-25", priceUSD: 108, source: nil),
                MarketHistoryPoint(date: "2026-09-08", priceUSD: 120, source: nil),
            ]
        )
        item.marketSales = item.marketHistory.map {
            CollectionMarketSale(date: $0.date + "T00:00:00Z", priceUSD: $0.priceUSD, quantity: 1)
        }

        // A local "today" date can be tomorrow in UTC near midnight in Melbourne.
        let points = PortfolioHistoryBuilder.marketHistory(items: [item], horizon: .month, now: CollectionHistoryDemo.referenceDate).points
        let values = points.map(\.value)

        #expect(values.count > 1)
        #expect(Set(values).count > 1)
        #expect(values.last == 240)
    }

    @Test func portfolioHistoryDoesNotInventMovementWithoutObservations() {
        let item = CollectionItem(
            setNumber: "10305",
            itemType: .set,
            name: "Lion Knights' Castle",
            theme: "Icons",
            marketValueUSD: 400,
            quantity: 1,
            marketHistory: []
        )

        let points = PortfolioHistoryBuilder.build(items: [item], horizon: .month)
        let values = points.map(\.value)

        #expect(values.isEmpty)
    }

    @Test func reloadsCollectionFromDirectoryContainingSpaces() async throws {
        let url = URL.temporaryDirectory
            .appending(path: UUID().uuidString)
            .appending(path: "Application Support", directoryHint: .isDirectory)
            .appending(path: "collection.json")
        let repository = CollectionRepository(fileURL: url)
        let first = CollectionStore(repository: repository)
        try await first.add(fixture(quantity: 2), isPro: true)

        let second = CollectionStore(repository: repository)
        await second.load()

        #expect(second.items.first?.quantity == 2)
        #expect(second.errorMessage == nil)
    }

    @Test func failedLoadNeverOverwritesOriginal() async throws {
        let url = temporaryURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let original = Data("{broken but recoverable".utf8)
        try original.write(to: url)
        let store = CollectionStore(repository: CollectionRepository(fileURL: url))
        await store.load()
        #expect(store.loadError != nil)
        await #expect(throws: (any Error).self) { try await store.add(fixture(quantity: 1), isPro: true) }
        #expect(try Data(contentsOf: url) == original)
        #expect(store.items.isEmpty)
    }

    @Test func unreadableCollectionRecoversBackupAndPreservesOriginal() async throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let repository = CollectionRepository(fileURL: url)
        try await repository.replace(with: [fixture(quantity: 1)])
        try await repository.replace(with: [fixture(quantity: 2)])
        let corrupt = Data("broken".utf8)
        try corrupt.write(to: url)
        let store = CollectionStore(repository: repository)
        await store.load()
        #expect(store.totalQuantity == 1)
        try await store.add(fixture(quantity: 1), isPro: true)
        #expect(store.totalQuantity == 2)
        let files = try FileManager.default.contentsOfDirectory(at: url.deletingLastPathComponent(), includingPropertiesForKeys: nil)
        let preserved = try #require(files.first { $0.lastPathComponent.contains("unreadable-") })
        #expect(try Data(contentsOf: preserved) == corrupt)
    }

    @Test func explicitDeletionRemovesRecoveryCopies() async throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let repository = CollectionRepository(fileURL: url)
        try await repository.replace(with: [fixture(quantity: 1)])
        try await repository.replace(with: [fixture(quantity: 2)])
        try Data("corrupt".utf8).write(to: url)
        let store = CollectionStore(repository: repository)
        await store.load()
        try await store.clear()
        let files = try FileManager.default.contentsOfDirectory(at: url.deletingLastPathComponent(), includingPropertiesForKeys: nil)
        #expect(files.isEmpty)
        #expect(store.items.isEmpty)
    }

    @Test func pricingKeepsConditionsAndFallbackSourcesSeparate() throws {
        let data = Data(#"{"ebay_new_avg_usd":100,"ebay_used_avg_usd":80,"new_data_source":"listing","used_data_source":"sold"}"#.utf8)
        let price = try JSONDecoder().decode(LookupPricing.self, from: data)
        #expect(price.preferredNewValue == 100)
        #expect(price.preferredUsedValue == 80)
        #expect(price.source(for: .used) == "sold")
        let newOnly = try JSONDecoder().decode(LookupPricing.self, from: Data(#"{"hero_new_avg_usd":100}"#.utf8))
        #expect(newOnly.preferredUsedValue == nil)
    }

    @Test func pendingInviteSurvivesRestartAndClear() {
        let suite = "referral-test-\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        AppRouter(defaults: defaults).handle(url: URL(string: "https://brickvalue.live/r/ABCD2345")!)
        let restarted = AppRouter(defaults: defaults)
        #expect(restarted.pendingReferralCode == "ABCD2345")
        restarted.clearPendingReferral()
        #expect(AppRouter(defaults: defaults).pendingReferralCode == nil)
    }

    private func fixture(quantity: Int, number: String = "1", condition: CollectionCondition = .newSealed) -> CollectionItem {
        CollectionItem(
            setNumber: number,
            itemType: .set,
            name: "Test Set",
            theme: "Test",
            marketValueUSD: 10,
            quantity: quantity,
            condition: condition
        )
    }

    private func temporaryURL() -> URL {
        URL.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "collection.json")
    }

}
