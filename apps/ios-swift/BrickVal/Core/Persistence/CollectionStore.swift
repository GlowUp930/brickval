import Foundation
import Observation

@Observable
@MainActor
final class CollectionStore {
    private(set) var items: [CollectionItem] = []
    private(set) var isLoading = false
    private var hasLoaded = false
    var loadError: String? { hasLoaded ? nil : errorMessage }
    private var isSaving = false
    private var historyEpoch = 0
    private var clearRevision = 0
    private var accountDeleted = false
    @ObservationIgnored private var waitingWriters: [CheckedContinuation<Void, Never>] = []
    @ObservationIgnored private var historyRetryAfter: Date?
    var errorMessage: String?
    private(set) var isRefreshingHistory = false
    private(set) var historyErrorMessage: String?
    private(set) var preparedHistory = PreparedCollectionHistory()
    private(set) var isPreparingHistory = false
    private(set) var displayItems: [CollectionDisplayItem] = []
    @ObservationIgnored private var preparation: Task<Void, Never>?
    @ObservationIgnored private var preparationRevision = 0
    @ObservationIgnored private var preparedDay: Date?
    @ObservationIgnored private var historyRefreshTask: Task<Void, Never>?
    @ObservationIgnored private var historyPriority: CollectionHistoryRequestItem?

    @ObservationIgnored private let repository: CollectionRepository
    @ObservationIgnored private let defaults: UserDefaults
    private static let cleanupPrefix = "collection.accountDeletionCleanupPending"
    private var deletionKey: String {
        Self.cleanupPrefix + (repository.ownerKey.map { "." + $0 } ?? "")
    }
    private(set) var needsOwnershipChoice = false
    var ownerKey: String? { repository.ownerKey }

    init(repository: CollectionRepository = CollectionRepository(), defaults: UserDefaults = .standard) {
        self.repository = repository
        self.defaults = defaults
    }

    var totalValue: Double { items.reduce(0) { $0 + $1.totalValue } }
    var unpricedQuantity: Int {
        items.reduce(0) { $0 + (($1.marketValueUSD ?? 0) > 0 ? 0 : $1.quantity) }
    }
    var totalQuantity: Int { items.reduce(0) { $0 + $1.quantity } }
    var uniqueItemCount: Int { Set(items.map(\.collectionIdentity)).count }

    func loadIfNeeded() async {
        if !hasLoaded { await load() }
    }

    func load() async {
        guard !isLoading, !isSaving else { return }
        isLoading = true
        defer { isLoading = false; resumeWriters() }
        do {
            // Finish interrupted cleanup even if the deleted user cannot sign
            // back in. A cleanup marker can only target its own local file.
            let prefix = Self.cleanupPrefix + "."
            for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) && key != deletionKey && defaults.bool(forKey: key) {
                try await repository.resumeDeletion(for: String(key.dropFirst(prefix.count)))
                defaults.removeObject(forKey: key)
            }
            if ownerKey != nil, defaults.bool(forKey: Self.cleanupPrefix) {
                try await repository.resumeDeletion(for: nil)
                defaults.removeObject(forKey: Self.cleanupPrefix)
            }
            if defaults.bool(forKey: deletionKey) {
                try await repository.removeAll()
                defaults.removeObject(forKey: deletionKey)
            }
            guard !accountDeleted else { return }
            needsOwnershipChoice = await repository.needsOwnershipChoice()
            install(try await repository.load())
            hasLoaded = true
            errorMessage = nil
        } catch {
            hasLoaded = false
            errorMessage = BrickValLocalization.localized("Your collection could not be loaded. Please try again.")
        }
    }

    func chooseOwnership(importExisting: Bool) async {
        guard needsOwnershipChoice, !isSaving, !isLoading else { return }
        isSaving = true
        do {
            try await repository.chooseOwnership(importExisting: importExisting)
            isSaving = false
            await load()
        } catch {
            isSaving = false
            errorMessage = BrickValLocalization.localized("Your collection could not be loaded. Please try again.")
        }
        resumeWriters()
    }

    func add(_ item: CollectionItem, isPro: Bool, freeLimit: Int = 10) async throws {
        try await add([item], isPro: isPro, freeLimit: freeLimit)
    }

    func add(_ newItems: [CollectionItem], isPro: Bool, freeLimit: Int = 10) async throws {
        try await ensureReadyToWrite()
        guard !newItems.isEmpty else { return }
        let updatedItems = items.adding(newItems)
        let updatedUniqueCount = Set(updatedItems.map(\.collectionIdentity)).count
        guard isPro || updatedUniqueCount <= freeLimit else {
            throw CollectionStoreError.freeLimitReached(limit: freeLimit, used: uniqueItemCount)
        }
        try await persist(updatedItems)
    }

    func recoverPricing(for item: CollectionItem, using api: BrickValAPIClient) async throws {
        guard items.contains(where: { $0.id == item.id && $0.needsPricingRecovery }) else { return }
        let epoch = historyEpoch
        let result = try await api.lookup(item.setNumber, item.itemType, item.colorID)
        try Task.checkCancellation()
        try await ensureReadyToWrite()
        guard epoch == historyEpoch else { return }
        var updated = items
        for index in updated.indices where updated[index].collectionIdentity == item.collectionIdentity {
            guard updated[index].needsPricingRecovery else { continue }
            let condition = updated[index].condition
            let quote = condition == .used ? result.pricing.preferredUsedValue : result.pricing.preferredNewValue
            guard let quote, quote.isFinite, quote > 0 else { continue }
            updated[index].marketHistory = updated[index].recordedHistory
            updated[index].marketValueUSD = quote
            updated[index].dataSource = result.pricing.source(for: condition)
            updated[index].pricingSnapshot = result.pricing
            updated[index].valuationUpdatedAt = result.pricingUpdatedAt ?? ISO8601DateFormatter().string(from: .now)
            updated[index].marketHistoryFetchedAt = nil
        }
        if updated != items { try await persist(updated) }
    }

    func remove(_ item: CollectionItem) async throws {
        try await ensureReadyToWrite()
        try await persist(items.filter { $0.collectionIdentity != item.collectionIdentity })
        historyEpoch += 1
    }

    func refreshMarketHistory(using api: BrickValAPIClient, force: Bool = false, only: CollectionHistoryRequestItem? = nil) async {
        var force = force
        while let running = historyRefreshTask {
            if let only { historyPriority = only }
            await running.value
            // Reuse a completed refresh; only missing/stale rows still need work.
            force = false
        }
        guard !Task.isCancelled else { return }
        let task = Task {
            await self.performHistoryRefresh(using: api, force: force, only: only)
            self.historyRefreshTask = nil
        }
        historyRefreshTask = task
        await task.value
    }

    private func performHistoryRefresh(using api: BrickValAPIClient, force: Bool, only: CollectionHistoryRequestItem?) async {
        if !hasLoaded { await load() }
        guard hasLoaded, historyRetryAfter.map({ $0 <= .now }) ?? true else { return }
        let pending = items.filter { item in
            if let only, CollectionHistoryRequestItem(item) != only { return false }
            let ownSource = item.dataSource ?? item.pricingSnapshot?.source(for: item.condition)
            let alternateCondition: CollectionCondition = item.condition == .used ? .newSealed : .used
            let alternateSource = item.pricingSnapshot?.source(for: alternateCondition)
            let isMissingExpectedSoldRows =
                (ownSource == "sold" && item.marketSales.isEmpty) ||
                (alternateSource == "sold" && item.alternateMarketSales.isEmpty)
            let needsRegionalHistoryRefresh = item.marketHistoryMetadataVersion != CollectionItem.marketHistoryMetadataVersionCurrent
            if needsRegionalHistoryRefresh { return true }
            if isMissingExpectedSoldRows { return true }
            guard !force, let raw = item.marketHistoryFetchedAt,
                  let date = CollectionMarketSale(date: raw, priceUSD: 1, quantity: 1).timestamp else { return true }
            return Date.now.timeIntervalSince(date) >= 86400 || date > .now
        }
        guard !pending.isEmpty else { return }
        isRefreshingHistory = true
        historyErrorMessage = nil
        defer { isRefreshingHistory = false }
        let versions = Dictionary(pending.map { ($0.id, $0.addedAt) }, uniquingKeysWith: { _, latest in latest })
        let epoch = historyEpoch
        var requested: [CollectionHistoryRequestItem] = []
        var seen = Set<CollectionHistoryRequestItem>()
        for item in pending {
            let key = CollectionHistoryRequestItem(item)
            if seen.insert(key).inserted { requested.append(key) }
        }
        var responses: [CollectionHistoryRequestItem: CollectionHistoryResponse.Row] = [:]
        while !requested.isEmpty {
            do {
                if let priority = historyPriority, let index = requested.firstIndex(of: priority) {
                    requested.insert(requested.remove(at: index), at: 0)
                }
                historyPriority = nil
                let batch = Array(requested.prefix(20))
                requested.removeFirst(batch.count)
                let response = try await api.collectionHistory(batch)
                try Task.checkCancellation()
                guard epoch == historyEpoch else { return }
                for key in batch {
                    if let row = response.items.first(where: {
                        $0.identifier == key.identifier && $0.itemType == key.itemType && $0.colorID == key.colorID
                    }) {
                        responses[key] = row
                    } else {
                        historyErrorMessage = BrickValLocalization.localized("Some price history could not be refreshed. Pull down to retry.")
                    }
                }
            } catch is CancellationError { return }
            catch {
                if let failure = error as? APIError, failure.statusCode == 401 {
                    historyErrorMessage = failure.localizedDescription
                    break
                }
                historyErrorMessage = BrickValLocalization.localized("Some price history could not be refreshed. Pull down to retry.")
                if let failure = error as? APIError, failure.statusCode == 429 {
                    historyRetryAfter = .now.addingTimeInterval(60)
                    break
                }
                if error is URLError { break }
            }
        }

        // Merge once into the latest quantities. A refresh cannot resurrect a removed row.
        guard !responses.isEmpty, epoch == historyEpoch else { return }
        do {
            try await ensureReadyToWrite()
            guard epoch == historyEpoch else { return }
            var updated = items
            for index in updated.indices {
                let item = updated[index]
                guard versions[item.id] == item.addedAt,
                      let row = responses[CollectionHistoryRequestItem(item)] else { continue }
                guard (item.condition == .used ? row.usedError : row.newError) == nil else {
                    historyErrorMessage = BrickValLocalization.localized("Some price history could not be refreshed. Pull down to retry.")
                    continue
                }
                updated[index].marketSales = item.condition == .used ? row.usedSales : row.newSales
                if (item.condition == .used ? row.newError : row.usedError) == nil {
                    updated[index].alternateMarketSales = item.condition == .used ? row.newSales : row.usedSales
                }
                updated[index].marketHistoryFetchedAt = row.fetchedAt
                updated[index].marketHistoryMetadataVersion = CollectionItem.marketHistoryMetadataVersionCurrent
                guard let pricing = row.pricing,
                      let quoteDate = CollectionMarketSale(date: row.fetchedAt, priceUSD: 1, quantity: 1).timestamp,
                      quoteDate <= .now else { continue }
                if let last = item.valuationUpdatedAt,
                   let lastDate = CollectionMarketSale(date: last, priceUSD: 1, quantity: 1).timestamp,
                   quoteDate < lastDate { continue }

                // Use provider averages, never infer a quote from a chart's subset of sales.
                var snapshot = item.pricingSnapshot ?? pricing
                for condition in [CollectionCondition.newSealed, .used] {
                    let used = condition == .used
                    guard (used ? row.usedError : row.newError) == nil else { continue }
                    let sold = used ? pricing.usedSoldAverageUSD : pricing.newSoldAverageUSD
                    let ebay = used ? snapshot.ebayUsedAverageUSD : snapshot.ebayNewAverageUSD
                    let asking = used ? pricing.usedStockAverageUSD : pricing.newStockAverageUSD
                    guard sold != nil || ebay == nil,
                          let quote = sold ?? asking, quote.isFinite, quote > 0 else { continue }
                    let source = sold == nil ? "listing" : "sold"
                    if used {
                        snapshot.heroUsedAverageUSD = quote
                        snapshot.usedDataSource = source
                    } else {
                        snapshot.heroNewAverageUSD = quote
                        snapshot.newDataSource = source
                    }
                    if item.condition == condition {
                        updated[index].marketHistory = item.recordedHistory
                        updated[index].marketValueUSD = quote
                        updated[index].dataSource = source
                        updated[index].valuationUpdatedAt = row.fetchedAt
                    }
                    updated[index].pricingSnapshot = snapshot
                }
            }
            if updated != items { try await persist(updated) }
        } catch is CancellationError { return }
        catch {
            historyErrorMessage = BrickValLocalization.localized("Some price history could not be refreshed. Pull down to retry.")
        }
    }

    func setQuantity(_ quantity: Int, for item: CollectionItem, isPro: Bool, freeLimit: Int = 10) async throws {
        try await ensureReadyToWrite()
        let normalizedQuantity = max(0, quantity)
        guard let index = items.firstIndex(where: { $0.id == item.id }) else {
            if normalizedQuantity > 0 {
                var newItem = item
                newItem.quantity = normalizedQuantity
                try await add(newItem, isPro: isPro, freeLimit: freeLimit)
            }
            return
        }

        var updatedItems = items
        if normalizedQuantity == 0 {
            updatedItems.remove(at: index)
        } else {
            updatedItems[index].quantity = normalizedQuantity
        }
        try await persist(updatedItems)
        if normalizedQuantity == 0 { historyEpoch += 1 }
    }

    func clearForAccountDeletion() async throws {
        accountDeleted = true
        defaults.set(true, forKey: deletionKey)
        do {
            try await clear()
        } catch {
            install([])
            hasLoaded = false
            errorMessage = BrickValLocalization.localized("Your collection could not be loaded. Please try again.")
            throw error
        }
    }

    func clear() async throws {
        clearRevision += 1
        historyEpoch += 1
        historyRefreshTask?.cancel()
        while isLoading || isSaving {
            await withCheckedContinuation { waitingWriters.append($0) }
        }
        isSaving = true
        defer { isSaving = false; resumeWriters() }
        try await repository.removeAll()
        // Keep a deliberate "start empty" choice when an unassigned collection
        // still exists. Account deletion must remove the entire account file.
        if ownerKey != nil, !accountDeleted { try await repository.replace(with: []) }
        historyRetryAfter = nil
        defaults.removeObject(forKey: deletionKey)
        install([])
        hasLoaded = true
        errorMessage = nil
    }

    func replaceForMigration(_ migrated: [CollectionItem]) async throws {
        try await ensureReadyToWrite()
        let revision = clearRevision
        guard items.isEmpty, try await repository.isEmpty() else { return }
        try await ensureReadyToWrite()
        guard items.isEmpty, revision == clearRevision else { return }
        try await persist(migrated)
    }

    private func ensureReadyToWrite() async throws {
        let revision = clearRevision
        if !hasLoaded && !isLoading && !isSaving { await load() }
        while isLoading || isSaving {
            await withCheckedContinuation { waitingWriters.append($0) }
        }
        try Task.checkCancellation()
        guard clearRevision == revision else { throw CancellationError() }
        guard hasLoaded, !accountDeleted, !needsOwnershipChoice, !defaults.bool(forKey: deletionKey) else {
            throw NSError(domain: "BrickVal.Collection", code: 1, userInfo: [
                NSLocalizedDescriptionKey: BrickValLocalization.localized("Your collection could not be loaded. Please try again.")
            ])
        }
    }

    private func resumeWriters() {
        let writers = waitingWriters
        waitingWriters.removeAll()
        for writer in writers { writer.resume() }
    }

    private func persist(_ updatedItems: [CollectionItem]) async throws {
        isSaving = true
        defer { isSaving = false; resumeWriters() }
        do {
            try await repository.replace(with: updatedItems)
            install(updatedItems)
            errorMessage = nil
        } catch {
            errorMessage = BrickValLocalization.localized("That change could not be saved.")
            throw error
        }
    }

    private func install(_ updated: [CollectionItem]) {
        let historyChanged = items.count != updated.count || zip(items, updated).contains {
            $0.id != $1.id || $0.quantity != $1.quantity || $0.marketValueUSD != $1.marketValueUSD || $0.marketSales != $1.marketSales || $0.alternateMarketSales != $1.alternateMarketSales
        }
        items = updated
        displayItems = CollectionDisplayItem.make(from: updated)
        // The scanner and subscription gate do not display portfolio charts.
        // Start preparation on the first collection visit, then track edits.
        if preparedDay != nil { prepareHistoryIfNeeded(force: historyChanged) }
    }

    func prepareHistoryIfNeeded(force: Bool = false, now: Date = .now) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.startOfDay(for: now)
        guard force || preparedDay != day else { return }
        preparedDay = day
        preparationRevision += 1
        let revision = preparationRevision
        preparation?.cancel()
        let snapshot = items
        if snapshot.isEmpty {
            preparedHistory = PreparedCollectionHistory()
            isPreparingHistory = false
            return
        }
        isPreparingHistory = true
        preparation = Task { [weak self] in
            let worker = Task.detached(priority: .userInitiated) {
                PortfolioHistoryBuilder.prepare(items: snapshot, now: now)
            }
            let result = await withTaskCancellationHandler {
                await worker.value
            } onCancel: { worker.cancel() }
            guard let self, !Task.isCancelled, revision == self.preparationRevision else { return }
            self.preparedHistory = result
            self.isPreparingHistory = false
        }
    }

    func waitForPreparedHistory() async { await preparation?.value }

    /// The market window uses UTC, which may roll over while the app stays open.
    func refreshHistoryAtDayBoundary() async {
        while !Task.isCancelled {
            prepareHistoryIfNeeded()
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
            let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now))!
            do { try await Task.sleep(for: .seconds(max(1, nextDay.timeIntervalSinceNow))) }
            catch { return }
        }
    }
}

private extension CollectionItem {
    var needsPricingRecovery: Bool {
        guard let pricingSnapshot else { return true }
        let value = condition == .used ? pricingSnapshot.preferredUsedValue : pricingSnapshot.preferredNewValue
        return (marketValueUSD ?? 0) <= 0 || (value ?? 0) <= 0
    }

    var collectionIdentity: String {
        "\(itemType.rawValue)-\(setNumber.lowercased())-\(colorID.map(String.init) ?? "none")"
    }
}

extension [CollectionItem] {
    /// Newly saved items come first. A copy of a saved item raises its quantity instead of adding a row.
    func adding(_ newItems: [CollectionItem]) -> [CollectionItem] {
        var updatedItems = self
        for item in newItems {
            var updated = item
            updated.marketHistory = item.recordedHistory
            if let index = updatedItems.firstIndex(where: { $0.id == item.id }) {
                let combined = updatedItems[index].recordedHistory + updated.marketHistory
                updated.marketHistory = Dictionary(combined.map { ($0.date, $0) }, uniquingKeysWith: { _, latest in latest })
                    .values.sorted { $0.date < $1.date }
                let previous = updatedItems[index]
                if (updated.marketValueUSD ?? 0) <= 0, (previous.marketValueUSD ?? 0) > 0 {
                    updated.marketValueUSD = previous.marketValueUSD
                    updated.dataSource = previous.dataSource
                    updated.valuationUpdatedAt = previous.valuationUpdatedAt ?? previous.addedAt
                    updated.pricingSnapshot = previous.pricingSnapshot
                }
                updated.pricingSnapshot = updated.pricingSnapshot ?? previous.pricingSnapshot
                updated.alternateMarketSales = updatedItems[index].alternateMarketSales
                updated.marketSales = updatedItems[index].marketSales
                updated.marketHistoryFetchedAt = updatedItems[index].marketHistoryFetchedAt
                updated.marketHistoryMetadataVersion = updatedItems[index].marketHistoryMetadataVersion
                updated.quantity += updatedItems[index].quantity
                updatedItems.remove(at: index)
                updatedItems.insert(updated, at: 0)
            } else {
                updatedItems.insert(updated, at: 0)
            }
        }
        return updatedItems
    }
}
