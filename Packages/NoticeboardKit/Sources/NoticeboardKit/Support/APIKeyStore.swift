import Foundation
import Security

/// Somewhere to keep the user's Claude API key.
public protocol APIKeyStoring: Sendable {
    func readKey() throws -> String?
    func saveKey(_ key: String) throws
    func deleteKey() throws
}

public enum APIKeyStoreError: Error, Equatable {
    case unexpectedStatus(OSStatus)
    case emptyKey
}

/// Stores the key in the Keychain, readable only while the device is unlocked and never synced.
///
/// Pass an `accessGroup` to share the key with the share extension. The app group identifier
/// works as a Keychain access group on iOS, so no team prefixed group is needed.
public struct KeychainAPIKeyStore: APIKeyStoring {
    private let service: String
    private let account: String
    private let accessGroup: String?

    public init(
        service: String = "com.brasslanternstudios.noticeboard",
        account: String = "anthropic-api-key",
        accessGroup: String? = nil
    ) {
        self.service = service
        self.account = account
        self.accessGroup = accessGroup
    }

    /// The store both the app and the share extension read.
    public static var shared: KeychainAPIKeyStore {
        KeychainAPIKeyStore(accessGroup: BoardStore.appGroupIdentifier)
    }

    /// The shared store, after moving a key saved by an earlier version into it. Falls back to the
    /// app's own Keychain group when the shared group is not available (an unsigned build).
    public static func resolveShared() -> KeychainAPIKeyStore {
        let shared = KeychainAPIKeyStore.shared
        do {
            try APIKeyMigration.moveKeyIfNeeded(from: KeychainAPIKeyStore(), to: shared)
            return shared
        } catch {
            return KeychainAPIKeyStore()
        }
    }

    private var baseQuery: [CFString: Any] {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        if let accessGroup { query[kSecAttrAccessGroup] = accessGroup }
        return query
    }

    public func readKey() throws -> String? {
        var query = baseQuery
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        switch status {
        case errSecSuccess:
            guard let data = item as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        case errSecItemNotFound:
            return nil
        default:
            throw APIKeyStoreError.unexpectedStatus(status)
        }
    }

    public func saveKey(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw APIKeyStoreError.emptyKey }
        let data = Data(trimmed.utf8)

        let update: [CFString: Any] = [kSecValueData: data]
        let status = SecItemUpdate(baseQuery as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var add = baseQuery
            add[kSecValueData] = data
            add[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            let addStatus = SecItemAdd(add as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw APIKeyStoreError.unexpectedStatus(addStatus) }
        } else if status != errSecSuccess {
            throw APIKeyStoreError.unexpectedStatus(status)
        }
    }

    public func deleteKey() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw APIKeyStoreError.unexpectedStatus(status)
        }
    }
}

/// Moves a key saved before the share extension existed into the shared Keychain group.
public enum APIKeyMigration {
    /// Copies the key from `legacy` into `shared` when only the legacy store has one.
    ///
    /// The legacy item is deleted before the shared one is added: a Keychain query without an
    /// access group matches items in every group, so deleting afterwards would remove the new copy
    /// too. The key is held in memory, and put back in the legacy store if saving it fails.
    /// Returns whether a key was moved.
    @discardableResult
    public static func moveKeyIfNeeded(from legacy: any APIKeyStoring, to shared: any APIKeyStoring) throws -> Bool {
        if let existing = try shared.readKey(), !existing.isEmpty { return false }
        guard let key = try legacy.readKey(), !key.isEmpty else { return false }
        try legacy.deleteKey()
        do {
            try shared.saveKey(key)
        } catch {
            try? legacy.saveKey(key)
            throw error
        }
        return true
    }
}

/// An in-memory store for previews and tests.
public final class InMemoryAPIKeyStore: APIKeyStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var key: String?

    public init(key: String? = nil) {
        self.key = key
    }

    public func readKey() throws -> String? {
        lock.withLock { key }
    }

    public func saveKey(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw APIKeyStoreError.emptyKey }
        lock.withLock { self.key = trimmed }
    }

    public func deleteKey() throws {
        lock.withLock { key = nil }
    }
}
