import Foundation
import Security

/// Keeps the Parsec session ID in the login keychain.
enum SessionKeychain {
	private static let service = "com.spencer.ParsecBar"
	private static let account = "parsec-session"

	static func load() -> String? {
		var query = baseQuery
		query[kSecReturnData as String] = true
		query[kSecMatchLimit as String] = kSecMatchLimitOne
		var result: AnyObject?
		guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
			  let data = result as? Data else { return nil }
		return String(data: data, encoding: .utf8)
	}

	static func save(_ sessionID: String) {
		delete()
		var item = baseQuery
		item[kSecValueData as String] = Data(sessionID.utf8)
		item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
		SecItemAdd(item as CFDictionary, nil)
	}

	static func delete() {
		SecItemDelete(baseQuery as CFDictionary)
	}

	private static var baseQuery: [String: Any] {
		[
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: service,
			kSecAttrAccount as String: account
		]
	}
}
