import CryptoKit
import Foundation

actor CollectionRepository {
    private let fileURL: URL
    private let unassignedURL: URL
    nonisolated let ownerKey: String?
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    private struct CachedSales: Codable, Equatable {
        let addedAt: String
        let fetchedAt: String?
        let sales: [CollectionMarketSale]
        let alternate: [CollectionMarketSale]
    }
    private var cachedSales: [String: CachedSales]?
    private var historyURL: URL { fileURL.appendingPathExtension("history") }
    private var importURL: URL { fileURL.appendingPathExtension("importing") }

    init(fileURL: URL? = nil, accountID: String? = nil) {
        let original = fileURL ?? URL.applicationSupportDirectory
            .appending(path: "BrickVal", directoryHint: .isDirectory)
            .appending(path: "collection.json")
        unassignedURL = original
        ownerKey = accountID.map(Self.key)
        self.fileURL = ownerKey.map { original.appendingPathExtension($0) } ?? original
    }

    nonisolated static func key(_ accountID: String) -> String {
        SHA256.hash(data: Data(accountID.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private init(unassigned: URL, owner: String?) {
        ownerKey = owner
        unassignedURL = unassigned
        fileURL = owner.map { unassigned.appendingPathExtension($0) } ?? unassigned
    }

    func needsOwnershipChoice() -> Bool {
        guard ownerKey != nil, let savedSignedOut = modificationDate(of: unassignedURL) else { return false }
        // An account with a collection here is asked only about items saved since, while signed out.
        if let savedToAccount = modificationDate(of: fileURL), savedToAccount >= savedSignedOut { return false }
        // Don't silently discard a damaged legacy file. Claiming it will run
        // normal backup recovery in the account's own store.
        return (try? decoder.decode([CollectionItem].self, from: Data(contentsOf: unassignedURL)).isEmpty) != true
    }

    private func modificationDate(of url: URL) -> Date? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return attributes?[.modificationDate] as? Date
    }

    func chooseOwnership(importExisting: Bool) async throws {
        guard needsOwnershipChoice() else { return }
        if FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) {
            guard importExisting else {
                // The date records the choice. The account's collection stays as it is.
                try FileManager.default.setAttributes([.modificationDate: Date.now], ofItemAtPath: fileURL.path(percentEncoded: false))
                return
            }
            try await addItems(from: CollectionRepository(unassigned: unassignedURL, owner: nil))
            return
        }
        guard importExisting else {
            // A separate empty file records the choice for this account only.
            try replace(with: [])
            return
        }
        // Reserve the collection for exactly one account. An interrupted
        // import can only be resumed by the account that claimed it.
        try FileManager.default.moveItem(at: unassignedURL, to: importURL)
        try finishImportIfNeeded()
    }

    /// Only for two accounts the server says belong to the same person.
    func moveItems(fromAccount accountID: String) async throws {
        let other = CollectionRepository(unassigned: unassignedURL, owner: Self.key(accountID))
        guard try await !other.isEmpty() else { return }
        try await addItems(from: other)
    }

    private func addItems(from other: CollectionRepository) async throws {
        // Save before removing, so an interruption can't lose anything.
        try await replace(with: load().adding(other.load().reversed()))
        try await other.removeAll()
    }

    private func finishImportIfNeeded() throws {
        let files = FileManager.default
        guard ownerKey != nil, files.fileExists(atPath: importURL.path(percentEncoded: false)) else { return }
        let directory = unassignedURL.deletingLastPathComponent()
        let legacy = unassignedURL.lastPathComponent
        for file in try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            let name = file.lastPathComponent
            guard name == legacy + ".backup" || name == legacy + ".history" ||
                    name.hasPrefix(legacy + ".unreadable-") else { continue }
            try files.moveItem(at: file, to: fileURL.appendingPathExtension(String(name.dropFirst(legacy.count + 1))))
        }
        try files.moveItem(at: importURL, to: fileURL)
    }

    func resumeDeletion(for key: String?) async throws {
        if let key {
            guard key.utf8.count == 64, key.allSatisfy(\.isHexDigit) else { return }
        }
        let pending = CollectionRepository(unassigned: unassignedURL, owner: key)
        try await pending.removeAll()
    }

    func load() throws -> [CollectionItem] {
        try finishImportIfNeeded()
        guard FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) else { return [] }
        do {
            return restoringSales(try decoder.decode([CollectionItem].self, from: Data(contentsOf: fileURL)))
        } catch {
            let backup = fileURL.appendingPathExtension("backup")
            guard let data = try? Data(contentsOf: backup),
                  let recovered = try? decoder.decode([CollectionItem].self, from: data)
            else { throw error }
            // Preserve the unreadable original before allowing any new write.
            let quarantine = fileURL.appendingPathExtension("unreadable-\(UUID().uuidString)")
            try FileManager.default.copyItem(at: fileURL, to: quarantine)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return restoringSales(recovered)
        }
    }

    private func restoringSales(_ holdings: [CollectionItem]) -> [CollectionItem] {
        let cache = (try? decoder.decode([String: CachedSales].self, from: Data(contentsOf: historyURL))) ?? [:]
        cachedSales = cache
        return holdings.map { row in
            // Legacy collections still contain their own sales until the next save.
            guard row.marketSales.isEmpty, row.alternateMarketSales.isEmpty else { return row }
            var result = row
            if let history = cache[row.id], history.addedAt == row.addedAt, history.fetchedAt == row.marketHistoryFetchedAt {
                result.marketSales = history.sales
                result.alternateMarketSales = history.alternate
            } else {
                result.marketHistoryFetchedAt = nil
                result.marketHistoryMetadataVersion = nil
            }
            return result
        }
    }

    func replace(with items: [CollectionItem]) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var holdings = items
        var history: [String: CachedSales] = [:]
        for index in holdings.indices {
            let row = items[index]
            guard row.marketHistoryFetchedAt != nil || !row.marketSales.isEmpty || !row.alternateMarketSales.isEmpty else { continue }
            history[row.id] = CachedSales(addedAt: row.addedAt, fetchedAt: row.marketHistoryFetchedAt,
                                         sales: row.marketSales, alternate: row.alternateMarketSales)
            holdings[index].marketSales = []
            holdings[index].alternateMarketSales = []
        }
        let data = try encoder.encode(holdings)
        if FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) {
            let previous = try Data(contentsOf: fileURL)
            _ = try decoder.decode([CollectionItem].self, from: previous)
            try previous.write(to: fileURL.appendingPathExtension("backup"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        let validated = try decoder.decode([CollectionItem].self, from: Data(contentsOf: fileURL))
        guard validated == holdings else {
            throw CocoaError(.fileWriteUnknown)
        }
        // A lost cache can be fetched again. Never make a confirmed quantity
        // edit fail just because optional history could not be written.
        guard cachedSales != history else { return }
        do {
            if history.isEmpty {
                if FileManager.default.fileExists(atPath: historyURL.path) { try FileManager.default.removeItem(at: historyURL) }
            } else {
                try encoder.encode(history).write(to: historyURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
            cachedSales = history
        } catch {
            cachedSales = nil
        }
    }

    // Used only for explicit collection/account deletion, including recovery copies.
    func removeAll() throws {
        try finishImportIfNeeded()
        cachedSales = nil
        let directory = fileURL.deletingLastPathComponent()
        guard FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)) else { return }
        for file in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            if file == fileURL || file == historyURL || file.lastPathComponent == fileURL.lastPathComponent + ".backup" ||
                file.lastPathComponent.hasPrefix(fileURL.lastPathComponent + ".unreadable-") {
                try FileManager.default.removeItem(at: file)
            }
        }
    }

    func isEmpty() throws -> Bool { try load().isEmpty }
}
