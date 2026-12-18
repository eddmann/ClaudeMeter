//
//  KeychainRepository.swift
//  ClaudeMeter
//
//  Created by Edd on 2025-11-14.
//

import Foundation
import Security

/// Actor-isolated repository for secure Keychain operations
actor KeychainRepository: KeychainRepositoryProtocol {
    private let serviceName = "com.claudemeter.sessionkey"

    /// Save session key to Keychain with security attributes.
    /// Uses the app's default Keychain access group (no custom agrp).
    /// The previous `$(AppIdentifierPrefix)com.claudemeter` literal never expanded
    /// in Swift source and broke saves for ad-hoc / unsigned local builds.
    func save(sessionKey: String, account: String) async throws {
        guard let data = sessionKey.data(using: .utf8) else {
            throw KeychainError.saveFailed(OSStatus: errSecParam)
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecAttrService as String: serviceName,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
        ]

        let status = SecItemAdd(query as CFDictionary, nil)

        if status == errSecDuplicateItem {
            // Item already exists, update it instead
            try await update(sessionKey: sessionKey, account: account)
        } else if status != errSecSuccess {
            throw KeychainError.saveFailed(OSStatus: status)
        }
    }

    /// Retrieve session key from Keychain
    func retrieve(account: String) async throws -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecAttrService as String: serviceName,
            kSecReturnData as String: kCFBooleanTrue as Any,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        guard status == errSecSuccess,
              let data = item as? Data,
              let sessionKey = String(data: data, encoding: .utf8) else {
            throw KeychainError.notFound
        }

        return sessionKey
    }

    /// Update existing session key in Keychain
    func update(sessionKey: String, account: String) async throws {
        guard let data = sessionKey.data(using: .utf8) else {
            throw KeychainError.updateFailed(OSStatus: errSecParam)
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecAttrService as String: serviceName,
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data,
        ]

        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)

        guard status == errSecSuccess else {
            throw KeychainError.updateFailed(OSStatus: status)
        }
    }

    /// Delete session key from Keychain
    func delete(account: String) async throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecAttrService as String: serviceName,
        ]

        let status = SecItemDelete(query as CFDictionary)

        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.deleteFailed(OSStatus: status)
        }
    }

    /// Check if session key exists for account
    func exists(account: String) async -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecAttrService as String: serviceName,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess
    }
}
