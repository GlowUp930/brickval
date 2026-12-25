import Foundation
import Testing
@testable import BrickVal

@MainActor
struct CollectionHistoryRefreshTests {
    @Test func refreshRevaluesOnlyTheOwnedConditionAndPreservesConcurrentEdits() async throws {
        let repo = CollectionRepository(fileURL: URL.temporaryDirectory.appending(path: UUID().uuidString))
        let store = CollectionStore(repository: repo)
        var item = CollectionItem(setNumber: "sh0001", itemType: .minifig, name: "Test", theme: "LEGO", condition: .used)
        item.pricingSnapshot = try JSONDecoder().decode(LookupPricing.self, from: Data("{}".utf8))
        try await store.add(item, isPro: true)
        let gate = AsyncStream<Void>.makeStream()
        var api = BrickValAPIClient.live()
        api.collectionHistory = { _ in
            for await _ in gate.stream { break }
            return try JSONDecoder().decode(CollectionHistoryResponse.self, from: Data(#"""
            {"items":[{"identifier":"sh0001","item_type":"minifig","new_sales":[],"used_sales":[],
              "fetched_at":"2026-01-02T00:00:00Z","pricing":{"new_sold_avg_usd":100,"used_stock_avg_usd":7.5}}]}
            """#.utf8))
        }
        let task = Task { await store.refreshMarketHistory(using: api) }
        while !store.isRefreshingHistory { await Task.yield() }
        try await store.setQuantity(4, for: item, isPro: true)
        gate.continuation.finish()
        await task.value
        let reopened = CollectionStore(repository: repo)
        await reopened.load()
        let saved = try #require(reopened.items.first)
        #expect(saved.quantity == 4 && saved.condition == .used)
        #expect(reopened.totalValue == 30 && reopened.unpricedQuantity == 0)
        #expect(saved.valuationUpdatedAt == "2026-01-02T00:00:00Z")
        #expect(saved.dataSource == "listing")
        #expect(saved.pricingSnapshot?.preferredNewValue == 100)
        #expect(saved.pricingSnapshot?.preferredUsedValue == 7.5)
        #expect(saved.recordedHistory.isEmpty)
    }

    @Test func rateLimitStopsSubsequentBatchesAndImmediateRetries() async throws {
        let store = CollectionStore(repository: CollectionRepository(fileURL: URL.temporaryDirectory.appending(path: UUID().uuidString)))
        let batch = (0..<45).map { CollectionItem(setNumber: String(10000 + $0), itemType: .set, name: "Test", theme: "LEGO") }
        try await store.add(batch, isPro: true)
        var api = BrickValAPIClient.live()
        let calls = AsyncStream<Int>.makeStream()
        api.collectionHistory = { requests in
            calls.continuation.yield(requests.count)
            throw APIError(endpoint: "history", statusCode: 429, code: "rate_limited", serverMessage: nil)
        }
        await store.refreshMarketHistory(using: api)
        await store.refreshMarketHistory(using: api, force: true)
        calls.continuation.finish()
        var sizes = [Int]()
        for await size in calls.stream { sizes.append(size) }
        #expect(sizes == [20])
        #expect(store.historyErrorMessage != nil)
        #expect(!store.isRefreshingHistory && store.items.count == 45)
    }

    @Test func freshButMissingSoldRowsAreRefetched() async throws {
        let repository = CollectionRepository(fileURL: URL.temporaryDirectory.appending(path: UUID().uuidString))
        let store = CollectionStore(repository: repository)
        var item = CollectionItem(
            setNumber: "75192-1",
            itemType: .set,
            name: "Millennium Falcon",
            theme: "Star Wars",
            marketValueUSD: 520.82,
            dataSource: "sold",
            condition: .used
        )
        item.marketHistoryFetchedAt = ISO8601DateFormatter().string(from: .now)
        try await store.add(item, isPro: true)
        var api = BrickValAPIClient.live()
        api.collectionHistory = { _ in
            CollectionHistoryResponse(items: [.init(
                identifier: "75192",
                itemType: .set,
                colorID: nil,
                newSales: CollectionHistoryDemo.rocket,
                usedSales: CollectionHistoryDemo.joker,
                fetchedAt: ISO8601DateFormatter().string(from: .now),
                newError: nil,
                usedError: nil
            )])
        }

        await store.refreshMarketHistory(using: api, only: CollectionHistoryRequestItem(item))

        #expect(store.items.first?.marketSales == CollectionHistoryDemo.joker)
    }

    @Test func usedHoldingKeepsUsedSoldHistoryAfterRefreshAndRestart() async throws {
        let repository = CollectionRepository(fileURL: URL.temporaryDirectory.appending(path: UUID().uuidString))
        let store = CollectionStore(repository: repository)
        let item = CollectionItem(
            setNumber: "75192-1",
            itemType: .set,
            name: "Millennium Falcon",
            theme: "Star Wars",
            marketValueUSD: 520.82,
            condition: .used
        )
        try await store.add(item, isPro: true)
        var api = BrickValAPIClient.live()
        api.collectionHistory = { _ in
            CollectionHistoryResponse(items: [.init(
                identifier: "75192",
                itemType: .set,
                colorID: nil,
                newSales: CollectionHistoryDemo.rocket,
                usedSales: CollectionHistoryDemo.joker,
                fetchedAt: ISO8601DateFormatter().string(from: .now),
                newError: nil,
                usedError: nil
            )])
        }

        await store.refreshMarketHistory(using: api)
        let reopened = CollectionStore(repository: repository)
        await reopened.load()
        // The fixture sales end in September 2026. Keep the rolling quarter
        // anchored to that market window, regardless of the test host date.
        reopened.prepareHistoryIfNeeded(now: CollectionHistoryDemo.referenceDate)
        await reopened.waitForPreparedHistory()

        let saved = try #require(reopened.items.first)
        #expect(saved.condition == .used)
        #expect(saved.marketSales == CollectionHistoryDemo.joker)
        #expect(saved.alternateMarketSales == CollectionHistoryDemo.rocket)
        #expect((reopened.preparedHistory.items[saved.id]?[.all]?[.quarter]?.count ?? 0) > 1)
        #expect((reopened.preparedHistory.snapshots[saved.id]?[.all]?[.quarter]?.timesSold ?? 0) > 0)
    }

    @Test func unownedUsedHistorySurvivesRestartWithoutAddingHoldings() async throws {
        let repository = CollectionRepository(fileURL: URL.temporaryDirectory.appending(path: UUID().uuidString))
        let store = CollectionStore(repository: repository)
        let item = CollectionItem(setNumber: "75192-1", itemType: .set, name: "Falcon", theme: "Star Wars", marketValueUSD: 682.58)
        try await store.add(item, isPro: true)
        var api = BrickValAPIClient.live()
        api.collectionHistory = { _ in
            CollectionHistoryResponse(items: [.init(identifier: "75192", itemType: .set, colorID: nil,
                newSales: CollectionHistoryDemo.rocket, usedSales: CollectionHistoryDemo.joker,
                fetchedAt: ISO8601DateFormatter().string(from: .now), newError: nil, usedError: nil)])
        }
        await store.refreshMarketHistory(using: api)
        let reopened = CollectionStore(repository: repository)
        await reopened.load()
        let saved = try #require(reopened.items.first)
        let used = DetailConditionOption.used.collectionItem(from: saved)
        #expect(used.marketSales == CollectionHistoryDemo.joker)
        let prepared = PortfolioHistoryBuilder.prepare(items: reopened.items, now: CollectionHistoryDemo.referenceDate)
        #expect((prepared.items[used.id]?[.all]?[.month]?.count ?? 0) > 1)
        #expect(reopened.items.count == 1 && reopened.totalQuantity == 1)
    }

    @Test func existingCollectionLoadsHistoryWithoutRescanningAndSurvivesRestart() async throws {
        let repository = CollectionRepository(fileURL: URL.temporaryDirectory.appending(path: "history-test-\(UUID().uuidString).json"))
        let original = CollectionItem(setNumber: "21367-1", itemType: .set, name: "Rocket", theme: "Ideas", marketValueUSD: 150, quantity: 3)
        let store = CollectionStore(repository: repository)
        try await store.add(original, isPro: true)
        let testNow = Date()
        var api = BrickValAPIClient.live()
        api.collectionHistory = { CollectionHistoryDemo.response($0, now: testNow) }
        await store.refreshMarketHistory(using: api)
        #expect(store.items[0].marketSales.count == 22)
        #expect(store.items[0].marketSales.first?.sellerCountryCode == "US")
        #expect(store.items[0].quantity == 3 && store.items[0].id == original.id)
        #expect(PortfolioHistoryBuilder.marketHistory(items: store.items, horizon: .month, now: testNow).points.count > 1)
        let restarted = CollectionStore(repository: repository)
        await restarted.load()
        #expect(restarted.items[0].marketSales == store.items[0].marketSales)
        #expect(restarted.items[0].marketSales.first?.sellerCountryCode == "US")
        api.collectionHistory = { _ in throw URLError(.notConnectedToInternet) }
        await restarted.refreshMarketHistory(using: api)
        #expect(restarted.historyErrorMessage == nil) // Fresh data needs no request.
        await restarted.refreshMarketHistory(using: api, force: true)
        #expect(restarted.historyErrorMessage != nil)
        #expect(restarted.items[0].marketSales.count == 22)
    }

    @Test func conditionFailureRetainsOldHistoryAndSuccessUsesCorrectCondition() async throws {
        let store = CollectionStore(repository: CollectionRepository(fileURL: URL.temporaryDirectory.appending(path: UUID().uuidString)))
        var new = CollectionItem(setNumber: "21367", itemType: .set, name: "Rocket", theme: "Ideas")
        new.marketSales = CollectionHistoryDemo.rocket
        let used = CollectionItem(setNumber: "21367", itemType: .set, name: "Rocket", theme: "Ideas", condition: .used)
        try await store.add([new, used], isPro: true)
        var api = BrickValAPIClient.live()
        api.collectionHistory = { _ in
            CollectionHistoryResponse(items: [.init(identifier: "21367", itemType: .set, colorID: nil,
                newSales: [], usedSales: CollectionHistoryDemo.joker, fetchedAt: ISO8601DateFormatter().string(from: .now),
                newError: "upstream_unavailable", usedError: nil)])
        }
        await store.refreshMarketHistory(using: api)
        #expect(store.items.first { $0.condition == .newSealed }?.marketSales == CollectionHistoryDemo.rocket)
        #expect(store.items.first { $0.condition == .used }?.marketSales == CollectionHistoryDemo.joker)
        #expect(store.historyErrorMessage != nil)
    }

    @Test func removalAndReadditionDuringFetchCannotReceiveOldResponse() async throws {
        let store = CollectionStore(repository: CollectionRepository(fileURL: URL.temporaryDirectory.appending(path: UUID().uuidString)))
        let item = CollectionItem(setNumber: "21367", itemType: .set, name: "Rocket", theme: "Ideas")
        try await store.add(item, isPro: true)
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        var api = BrickValAPIClient.live()
        api.collectionHistory = { items in
            for await _ in stream { break }
            return CollectionHistoryDemo.response(items)
        }
        let task = Task { await store.refreshMarketHistory(using: api) }
        while !store.isRefreshingHistory { await Task.yield() }
        try await store.remove(item)
        try await store.add(item, isPro: true)
        continuation.yield(())
        continuation.finish()
        await task.value
        #expect(store.items[0].marketSales.isEmpty)
    }
}
