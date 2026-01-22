# Famoria: Flutter Encryption & Processing Architecture Guide

This document defines the implementation details for End-to-End Encryption (E2EE) and parallel processing in the Famoria Flutter app. It ensures cross-platform compatibility with the web version.

## 1. Key Hierarchy & Security Model

Famoria uses a hierarchical key model. The primary security anchor is the Family Master Key (FMK).

### A. Family Master Key (FMK)
- **What**: A random 256-bit (32-byte) key generated once per family.
- **Generation**: Use a cryptographically secure random number generator (e.g., `Random.secure()`).
- **Storage**: 
    - **Local (Persistent Cache)**: Stored using [**`flutter_secure_storage`**](https://pub.dev/packages/flutter_secure_storage). This ensures the key is kept in the iOS Keychain or Android Keystore (hardware-encrypted enclave).
    - **Cloud Sync/Backup**: Stored in the user's **Google Drive AppData storage**.
- **Acquisition Logic**:
    - **Account Creator**: Generate a new FMK and save it to Google Drive AppData.
    - **Invitation Recipient**: Extract the FMK from the invitation URL and save it to Google Drive AppData.
- **Persistence Rules**: 
    - **No Inactivity Timer**: The key remains accessible as long as the user is logged in. The key is never deleted from `flutter_secure_storage`.
    - **Instant Re-entry**: On app launch, the key is automatically pulled from `flutter_secure_storage`. If missing, the app must fetch it from Google Drive AppData after OAuth 2.0 login.
    - **Seamless Experience**: Redirect users directly to the Dashboard if the key is available.

### B. Derived Keys
- **Photo-Specific Keys**: Every media item has a unique key derived from the **FMK** and its **UUID** using **HKDF-SHA256**.
- **Post Keys**: Used for metadata encryption, derived from the **FMK**.

---

## 2. Encryption Standards & Compatibility

To maintain seamless interoperability with the web app, the Flutter implementation must follow these standards.

### Data Format
All encrypted outputs must concatenate components in the following order:
`IV (12 bytes) + Ciphertext + Auth Tag (16 bytes)`

### Cryptography Library
Use the [**`cryptography`**](https://pub.dev/packages/cryptography) package:
- **Algorithm**: `AesGcm` (AES with 256-bit key).
- **Benefits**: Uses Web Cryptography API on Web and highly optimized native/SIMD code on Android/iOS.
- **Compatibility**: 100% compatible with `crypto.subtle` used in the web version.

---

## 3. Implementation Workflow

### Phase 1: Metadata & Thumbnails (Foreground)
1. **Metadata Encryption**: 
   - **Album Metadata**: Names/descriptions encrypted as a JSON blob using the `familyKey`.
   - **Post Metadata**: Captions, tags, and locations encrypted using unique `postKeys` derived from the `familyKey`.
2. **Thumbnails**: Create a small preview, encrypt using the derived photo key, and upload to Firestore/Storage.
3. **UI Updates**:
   - `AlbumGrid`, `AlbumView`, `PhotoCard`, and `PhotoLightbox` must handle client-side decryption within real-time subscription callbacks.

### Phase 2: Full-Resolution Media (Background)
1. **Background Reliability**: Use [**`workmanager`**](https://pub.dev/packages/workmanager) for Flutter.
2. **Process**:
   - Encrypt the original large file using the derived photo key.
   - Continue the upload even if the app is put in the background.
   - Update Firestore records once the upload completes.

## 4. Key Retrieval Flow (OAuth 2.0)

1. **User Logs In**: Standard OAuth 2.0 flow via Google.
2. **Check Drive**: Request access to `drive.appdata` scope.
3. **Fetch FMK**: If the file exists in AppData, download and store it in `flutter_secure_storage`.
4. **Local Cache**: Always prefer `flutter_secure_storage` for instant access; sync to Drive only when necessary (initial setup/invitation).

> [!IMPORTANT]
> Never store the Family Master Key in `SharedPreferences` or any non-encrypted storage. Hardware-backed security via `flutter_secure_storage` is mandatory.

---

## 5. Parallel & Batch Processing

To handle large media libraries without freezing the UI, follow these concurrency and batching patterns.

### A. Concurrency with Flutter Isolates
Encryption is CPU-intensive. Running it on the main thread will cause UI stuttering ("jank").
- **Implementation**: Use Flutter's `Isolate` system.
- **Helper**: Use the `compute()` function for one-off encryption tasks (e.g., a single small image).
- **Persistent Workers**: For batch uploads (5+ files), use a long-lived `Isolate` or a pool of isolates to avoid the overhead of spawning new isolates for every file.

### B. Batching Strategy
When a user submits multiple images (e.g., 50+ photos):
1. **Queueing**: Add all items to a local processing queue.
2. **Parallel Encryption**: Process up to 3-4 files in parallel using isolates.
3. **Sequential/Concurrent Upload**: Upload the encrypted blobs to Firebase Storage. Monitor network saturation; usually, 2-3 concurrent uploads are optimal on mobile.

### C. Non-Blocking UI & Progress Management
Users should not be forced to wait on a loading screen during large uploads.
- **Background Submission**: Immediately close the photo picker/selection UI and return the user to the album or dashboard.
- **Global Progress Bar**: 
    - Implement a persistent "Upload Manager" (using `Provider` or `Riverpod`).
    - Display a non-intrusive progress bar at the top or bottom of the screen (e.g., `LinearProgressIndicator`).
    - **Detail**: Show "Uploading 5 of 20 images..." with a percentage representing the total batch progress.
- **Toast Notifications**: Use local notifications or snackbars to alert the user when the entire batch is successfully processed or if an error occurred.

### D. Code Pattern Example
```dart
// Example of offloading encryption to an isolate
Future<Uint8List> encryptInBackground(Uint8List data, SecretKey key) async {
  return await compute(_encryptTask, {'data': data, 'key': key});
}

// Background task function (must be a top-level or static function)
Future<Uint8List> _encryptTask(Map<String, dynamic> params) async {
  final algorithm = AesGcm.with256bits();
  // ... encryption logic ...
  return encryptedData;
}
```

> [!TIP]
> Use [**`fpdart`**](https://pub.dev/packages/fpdart) or simple `Future.wait` with limited concurrency to manage the processing queue effectively.
