import Foundation
import Security

public protocol APIKeyStore: Sendable {
    func loadGeminiAPIKey() -> String
    func loadGeminiAPIKeys() -> [String]
    func saveGeminiAPIKey(_ key: String) throws
    func saveGeminiAPIKeys(_ keys: [String]) throws
}

public struct KeychainAPIKeyStore: APIKeyStore {
    private let service = "Lingograph"
    private let account = "GeminiAPIKey"

    public init() {}

    public func loadGeminiAPIKey() -> String {
        loadGeminiAPIKeys().first ?? ""
    }

    public func loadGeminiAPIKeys() -> [String] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let stored = String(data: data, encoding: .utf8) else {
            return []
        }

        if let data = stored.data(using: .utf8),
           let keys = try? JSONDecoder().decode([String].self, from: data) {
            return Self.normalizedKeys(keys)
        }

        return Self.normalizedKeys(stored.components(separatedBy: .newlines))
    }

    public func saveGeminiAPIKey(_ key: String) throws {
        try saveGeminiAPIKeys([key])
    }

    public func saveGeminiAPIKeys(_ keys: [String]) throws {
        let normalizedKeys = Self.normalizedKeys(keys)
        let data = try JSONEncoder().encode(normalizedKeys)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        var addQuery = query
        addQuery[kSecValueData as String] = data
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainError(status: addStatus)
        }
    }

    private static func normalizedKeys(_ keys: [String]) -> [String] {
        var seen: Set<String> = []
        return keys
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .filter { seen.insert($0).inserted }
    }
}

public struct KeychainError: LocalizedError, Equatable {
    public var status: OSStatus

    public init(status: OSStatus) {
        self.status = status
    }

    public var errorDescription: String? {
        "Keychain error: \(status)"
    }
}
