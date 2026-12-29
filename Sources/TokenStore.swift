import Foundation
import Security

struct KeychainError: Error {
    let status: OSStatus
}

protocol TokenStore: Sendable {
    func read() throws -> String?
    func save(_ token: String) throws
    func delete() throws
}

struct KeychainTokenStore: TokenStore {
    private var query: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "com.eteindre.todobar",
            kSecAttrAccount: "todoist-api-token",
        ]
    }

    func read() throws -> String? {
        var result: CFTypeRef?
        let request = query.merging([kSecReturnData: true]) { $1 }
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw KeychainError(status: status) }
        return String(data: data, encoding: .utf8)
    }

    func save(_ token: String) throws {
        try delete()
        let item = query.merging([kSecValueData: Data(token.utf8)]) { $1 }
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
    }
}
