import Flutter
import UIKit
import Security

public class FlutterSecureHttpCachePlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "flutter_secure_http_cache", binaryMessenger: registrar.messenger())
    let instance = FlutterSecureHttpCachePlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    let alias = args?["alias"] as? String ?? "default_alias"

    switch call.method {
    case "getPlatformVersion":
      result("iOS " + UIDevice.current.systemVersion)
    case "isDeviceCompromised":
      result(JailbreakDetector.isJailbroken())
    case "generateKey", "rotateKey":
      do {
        try KeychainHelper.saveKey(alias: alias)
        result(true)
      } catch {
        result(FlutterError(code: "KEYCHAIN_ERROR", message: error.localizedDescription, details: nil))
      }
    case "getKey":
      if KeychainHelper.keyExists(alias: alias) {
        result(["alias": alias])
      } else {
        result(nil)
      }
    case "deleteKey":
      KeychainHelper.delete(alias: alias)
      result(true)
    case "saveCredential":
      let value = args?["value"] as? String ?? ""
      do {
        try KeychainHelper.saveCredential(alias: alias, value: value)
        result(true)
      } catch {
        result(FlutterError(code: "KEYCHAIN_ERROR", message: error.localizedDescription, details: nil))
      }
    case "getCredential":
      let value = KeychainHelper.getCredential(alias: alias)
      result(value)
    case "deleteCredential":
      KeychainHelper.delete(alias: alias)
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

class JailbreakDetector {
  static func isJailbroken() -> Bool {
    #if targetEnvironment(simulator)
    return false
    #else
    let paths = [
      "/Applications/Cydia.app",
      "/Library/MobileSubstrate/MobileSubstrate.dylib",
      "/bin/bash",
      "/usr/sbin/sshd",
      "/etc/apt",
      "/private/var/lib/apt",
      "/Applications/Sileo.app"
    ]
    for path in paths {
      if FileManager.default.fileExists(atPath: path) {
        return true
      }
    }

    let testString = "JailbreakTest"
    do {
      try testString.write(toFile: "/private/jailbreak_test.txt", atomically: true, encoding: .utf8)
      try FileManager.default.removeItem(atPath: "/private/jailbreak_test.txt")
      return true
    } catch {
      return false
    }
    #endif
  }
}

class KeychainHelper {
  static func saveKey(alias: String) throws {
    var keyData = Data(count: 32)
    let status = keyData.withUnsafeMutableBytes {
      SecRandomCopyBytes(kSecRandomDefault, 32, $0.baseAddress!)
    }
    guard status == errSecSuccess else {
      throw NSError(domain: "KeychainError", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Failed to generate random bytes"])
    }

    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrAccount as String: alias + "_key",
      kSecValueData as String: keyData,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    ]

    SecItemDelete(query as CFDictionary)
    let addStatus = SecItemAdd(query as CFDictionary, nil)
    guard addStatus == errSecSuccess else {
      throw NSError(domain: "KeychainError", code: Int(addStatus), userInfo: [NSLocalizedDescriptionKey: "Failed to save key to Keychain"])
    }
  }

  static func keyExists(alias: String) -> Bool {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrAccount as String: alias + "_key",
      kSecReturnData as String: false
    ]
    let status = SecItemCopyMatching(query as CFDictionary, nil)
    return status == errSecSuccess
  }

  static func saveCredential(alias: String, value: String) throws {
    guard let data = value.data(using: .utf8) else { return }
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrAccount as String: alias,
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    ]

    SecItemDelete(query as CFDictionary)
    let status = SecItemAdd(query as CFDictionary, nil)
    guard status == errSecSuccess else {
      throw NSError(domain: "KeychainError", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Failed to save credential to Keychain"])
    }
  }

  static func getCredential(alias: String) -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrAccount as String: alias,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne
    ]

    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    guard status == errSecSuccess, let data = item as? Data else {
      return nil
    }
    return String(data: data, encoding: .utf8)
  }

  static func delete(alias: String) {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrAccount as String: alias
    ]
    SecItemDelete(query as CFDictionary)

    let keyQuery: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrAccount as String: alias + "_key"
    ]
    SecItemDelete(keyQuery as CFDictionary)
  }
}
