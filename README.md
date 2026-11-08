# Flutter Secure HTTP Cache

An enterprise-grade, architecture-driven, encrypted HTTP caching library for Flutter and Dart applications. It seamlessly combines hardware-backed key vaults (**Android Keystore** and **iOS Keychain**), **AES-256-GCM AEAD encryption**, dynamic **Cache Policies**, and **SQLite persistence** with OWASP-compliant security defaults.

---

## Features

- **Hardware-Backed Key Vaults**: Uses native Android Keystore and iOS Keychain Services to generate and store cryptographic keys safely.
- **AES-256-GCM AEAD Encryption**: Automatically encrypts sensitive cache payloads in transit and at rest with random nonces and metadata binding (Associated Authenticated Data).
- **SHA-256 Obfuscated Cache Keys**: Endpoint URLs and query parameters are hashed to prevent exposure of sensitive query strings and user identifiers in local databases.
- **Flexible Cache Policies**: Configurable Cache-Control strategies (`cacheFirst`, `networkFirstFallbackCache`, `networkOnly`, `cacheOnly`) and policy resolution strategies (`httpHeadersFirst`, `httpHeadersOnly`, `configuration`).
- **SQLite Local Persistence**: Embedded database engine (`sqflite`) for fast, local cache storage and automatic expiration management.
- **Root & Jailbreak Detection**: Comprehensive device integrity verification helpers (`AndroidRootDetector` and `IosJailbreakDetector`).
- **Certificate Pinning & OWASP Compliance**: Configurable SSL/TLS pinning with built-in request timeouts to protect against Man-in-the-Middle (MitM) attacks.

---

## Platform Setup & Permissions

### Android Setup

Add the following permissions and `<queries>` declarations to your `android/app/src/main/AndroidManifest.xml`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- Required for network requests -->
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>

    <!-- Required on Android 11+ (API 30+) for root management package detection -->
    <queries>
        <package android:name="com.topjohnwu.magisk" />
        <package android:name="eu.chainfire.supersu" />
        <package android:name="com.noshufou.android.su" />
        <package android:name="com.koushikdutta.superuser" />
    </queries>

    <application ...>
        ...
    </application>
</manifest>
```

#### Android Storage & Security Notes:
- **Internet (`android.permission.INTERNET`)**: Required for HTTP API calls.
- **Network State (`android.permission.ACCESS_NETWORK_STATE`)**: Recommended to check connectivity.
- **Root Detection**: Inspects `su` binaries, environment `PATH`, build tags (`test-keys`), build types (`userdebug`/`eng`), and root packages.
- **SQLite Database**: Saved securely in the app's sandboxed directory (`/data/data/<package>/databases/`). No extra permissions required.
- **Android Keystore**: Uses native Android Keystore API for hardware-backed encryption key management.

---

### iOS Setup

Add URL schemes to `ios/Runner/Info.plist` for jailbreak detection query support:

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
    <string>cydia</string>
    <string>sileo</string>
    <string>zbra</string>
</array>
```

If making HTTP (non-HTTPS) requests in local development, configure App Transport Security in `ios/Runner/Info.plist`:

```xml
<key>NSAppTransportSecurity</key>
<dict>
    <key>NSAllowsArbitraryLoads</key>
    <true/>
</dict>
```

#### iOS Storage & Security Notes:
- **Keychain Services**: Uses iOS Keychain Services with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` for encrypted key storage.
- **SQLite Database**: Saved in the app's private sandboxed `Library/Databases/` folder.
- **Jailbreak Detection**: Inspects restricted system paths (`/Applications/Cydia.app`, `/Library/MobileSubstrate`), sandbox write access outside container, environment `PATH`, and custom URL schemes.

---

## Installation

Add `flutter_secure_http_cache` to your `pubspec.yaml`:

```yaml
dependencies:
  flutter_secure_http_cache: ^0.0.1
```

Then run:

```bash
flutter pub get
```

---

## Getting Started

### 1. Basic Initialization

Initialize `FlutterSecureHttpCache` using the default configuration or custom options:

```dart
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';

void main() {
  final cacheFacade = FlutterSecureHttpCache(
    defaultConfig: const CacheDefaultConfig(
      ttlDuration: Duration(minutes: 15),
      maxStorageDuration: Duration(days: 7),
      cacheStrategy: CacheStrategy.networkFirstFallbackCache,
      policyStrategy: CachePolicyStrategy.httpHeadersFirst,
    ),
  );
}
```

---

## Usage Guide

### Making Secure HTTP GET Requests

Perform HTTP GET requests through `FlutterSecureHttpCache`. Data is fetched from the network, evaluated against cache policies, encrypted if sensitive, and stored in SQLite:

```dart
final result = await cacheFacade.get(
  endpoint: 'https://api.example.com/v1/user/profile',
  queryParams: {'userId': '12345'},
  options: const Options(
    cache: CacheOptions(
      strategy: CacheStrategy.networkFirstFallbackCache,
      ttlOverride: Duration(minutes: 30),
      hasSensitiveData: true, // Triggers AES-256-GCM encryption
    ),
  ),
);

print('Status Code: ${result.statusCode}');
print('Body: ${result.body}');
print('Cache Origin: ${result.cacheOrigin}'); // network, cacheLocal, or cacheFallback
```

### Performing HTTP Mutations (POST, PUT, DELETE, PATCH)

Execute standard HTTP methods directly via the facade:

```dart
// POST Request
final postResult = await cacheFacade.post(
  endpoint: 'https://api.example.com/v1/user/update',
  body: {'name': 'Jane Doe'},
);

// PUT Request
final putResult = await cacheFacade.put(
  endpoint: 'https://api.example.com/v1/user/settings',
  body: {'theme': 'dark'},
);

// DELETE Request
final deleteResult = await cacheFacade.delete(
  endpoint: 'https://api.example.com/v1/user/session',
);
```

### SSL/TLS Certificate Pinning

Configure certificate pinning with SHA-256 or Base64 hashes of expected server certificates:

```dart
await cacheFacade.configurePinning([
  'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
]);
```

### Vault Credentials Management

Store and retrieve encrypted credentials securely in Android Keystore or iOS Keychain:

```dart
// Save credential
await cacheFacade.saveCredential(
  alias: 'auth_token',
  value: 'bearer_token_xyz_123',
);

// Retrieve credential
final token = await cacheFacade.getCredential('auth_token');
```

### Device Integrity & Compromise Check

Detect if the device is rooted (Android) or jailbroken (iOS):

```dart
final isCompromised = await cacheFacade.isDeviceCompromised();
if (isCompromised) {
  print('Warning: Running on a compromised or rooted device.');
}
```

### Clearing Local Cache

Flush all stored cache entries from the local database:

```dart
await cacheFacade.deleteAllCache();
```

---

## Architecture

`flutter_secure_http_cache` follows a clean modular architecture:

- **CacheFacade**: Public entry point providing high-level operations.
- **CacheOrchestrator**: Coordinates network calls, policy evaluation, serialization, encryption, and storage fallback.
- **CachePolicyEngine**: Evaluates HTTP response headers (`Cache-Control`) and local overrides to determine caching rules.
- **CryptographyEngine**: Handles AES-256-GCM encryption and SHA-256 endpoint hashing.
- **KeyManager**: Interfaces with platform-native Keystore / Keychain services via MethodChannels.
- **CacheRepository**: SQLite database layer managing persistent `CacheEntry` objects.
- **RootIntegrityValidator**: Platform-specific root and jailbreak detection.

---

## License

MIT License.
