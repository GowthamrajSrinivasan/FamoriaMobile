# Famoria Mobile - Troubleshooting Guide

## Critical Issues Identified (2026-01-25)

### Issue 1: Firestore Network Connectivity ❌

**Error:**
```
W/Firestore: Stream closed with status: Status{code=UNAVAILABLE, description=Unable to resolve host firestore.googleapis.com
Caused by: java.net.UnknownHostException: Unable to resolve host "firestore.googleapis.com"
```

**Root Causes:**
1. **Network connectivity problem** on the Android device/emulator
2. DNS resolution failing
3. Possible emulator network configuration issues
4. Android network security configuration may be blocking requests

**Solutions:**

#### Solution 1A: Check Device/Emulator Network Connection
```bash
# For physical device:
# - Verify WiFi/mobile data is enabled
# - Try opening a browser and visiting google.com
# - Toggle airplane mode off/on

# For Android emulator:
# - Restart the emulator
# - Check that the emulator has network access
adb shell ping -c 3 google.com
adb shell ping -c 3 firestore.googleapis.com
```

#### Solution 1B: Add Network Security Configuration
Some Android versions require explicit network security configuration for Firebase.

**Create: `android/app/src/main/res/xml/network_security_config.xml`:**
```xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <base-config cleartextTrafficPermitted="false">
        <trust-anchors>
            <certificates src="system" />
            <certificates src="user" />
        </trust-anchors>
    </base-config>
    
    <!-- Allow all Firebase domains -->
    <domain-config cleartextTrafficPermitted="false">
        <domain includeSubdomains="true">firestore.googleapis.com</domain>
        <domain includeSubdomains="true">firebasestorage.googleapis.com</domain>
        <domain includeSubdomains="true">firebase.googleapis.com</domain>
        <domain includeSubdomains="true">googleapis.com</domain>
    </domain-config>
</network-security-config>
```

Then update `AndroidManifest.xml` to reference it (see Fix 1 below).

#### Solution 1C: Verify DNS Resolution
```bash
# Test if DNS works on the device
adb shell "getprop | grep dns"
adb shell nslookup firestore.googleapis.com

# Try using Google's DNS
adb shell "settings put global private_dns_mode hostname"
adb shell "settings put global private_dns_hostname dns.google"
```

#### Solution 1D: Check Firebase Initialization
Ensure Firebase is properly initialized before any Firestore calls.

---

### Issue 2: Decryption Failures 🔐

**Error:**
```
I/flutter: Decryption error: Exception: Decryption failed in worker: SecretBoxAuthenticationError: 
SecretBox has wrong message authentication code (MAC)
```

**Root Causes:**
1. **Data was encrypted with a DIFFERENT FMK** than what's currently stored
2. **Photos were uploaded BEFORE encryption was implemented** (legacy unencrypted data with .enc extension)
3. **FMK is not persisting correctly** across app sessions
4. **Encryption format mismatch** between upload and download
5. **Data corruption** during upload/download

**Solutions:**

#### Solution 2A: Verify FMK Consistency
The FMK must be identical during encryption (upload) and decryption (download).

**Add FMK debugging:**
```dart
// Add to encryption_service.dart
Future<String> getFMKHash() async {
  final fmk = await getFMK();
  if (fmk == null) return 'NULL';
  final hash = sha256.convert(fmk);
  return hash.toString().substring(0, 16); // First 16 chars
}
```

Then log the hash during:
- Upload: `debugPrint('Upload FMK hash: ${await _encryptionService.getFMKHash()}');`
- Download: `debugPrint('Download FMK hash: ${await _encryptionService.getFMKHash()}');`

If hashes differ, the FMK changed between operations.

#### Solution 2B: Check Photo ID Extraction
The photo UUID used in `derivePhotoKey()` must match exactly.

**Current regex:** `r'(?:photos|albums)/.+/([^/.]+)(?:\\.enc)?'`
- Upload path: `photos/authorId/photoUuid.enc`
- Download URL: `https://...googleapis.com/.../photos%2FauthorId%2FphotoUuid.enc?alt=media&token=...`

The URL-encoded path needs proper decoding, which is already done via `Uri.decodeComponent(path)`. ✅

#### Solution 2C: Verify Encryption Format
**Expected format:**
```
[Nonce/IV: 12 bytes] + [Ciphertext: variable] + [MAC: 16 bytes]
```

**Encryption (upload):**
```dart
final result = BytesBuilder();
result.add(secretBox.nonce);        // 12 bytes
result.add(secretBox.cipherText);   // Variable
result.add(secretBox.mac.bytes);    // 16 bytes
```

**Decryption (download):**
```dart
final nonce = encryptedData.sublist(0, 12);
final macBytes = encryptedData.sublist(encryptedData.length - 16);
final cipherText = encryptedData.sublist(12, encryptedData.length - 16);
```

This looks correct. ✅

#### Solution 2D: Test with Fresh Upload
The existing `.enc` files might be corrupted or encrypted with old keys.

1. Create a NEW album
2. Upload a SINGLE new photo
3. Verify it decrypts successfully
4. If successful, the issue is with OLD encrypted data

#### Solution 2E: Graceful Fallback for Legacy Data
If photos were uploaded before encryption was properly implemented, they might be unencrypted despite the `.enc` extension.

**Enhanced decryption with fallback:**
```dart
Future<Uint8List> decrypt(Uint8List encryptedData, SecretKey secretKey) async {
  if (encryptedData.length < 28) {
    throw Exception('Invalid encrypted data length');
  }

  try {
    // Normal decryption flow
    final nonce = encryptedData.sublist(0, 12);
    final macBytes = encryptedData.sublist(encryptedData.length - 16);
    final cipherText = encryptedData.sublist(12, encryptedData.length - 16);

    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );

    final decrypted = await _algorithm.decrypt(
      secretBox,
      secretKey: secretKey,
    );

    return Uint8List.fromList(decrypted);
  } catch (e) {
    if (e.toString().contains('MAC')) {
      debugPrint('⚠️ MAC verification failed - possible legacy unencrypted data');
      // FALLBACK: Return as-is (assuming it's actually unencrypted JPEG/PNG)
      // This is risky - only use if you know you have legacy data
      // throw Exception('Decryption failed: ${e.toString()}');
    }
    rethrow;
  }
}
```

---

## Diagnostic Commands

### Check Network Connectivity
```bash
# Restart ADB
adb kill-server && adb start-server

# Check device connectivity
adb devices

# Ping Firebase
adb shell ping -c 5 firestore.googleapis.com

# Check DNS
adb shell getprop net.dns1
adb shell getprop net.dns2
```

### Clear App Data & Restart
```bash
# Stop app
adb shell am force-stop com.example.famoria

# Clear app cache
adb shell pm clear com.example.famoria

# Restart app
flutter run -d RZCW80WSE6L
```

### Check Logcat in Real-time
```bash
# Filter for Firestore and encryption errors
adb logcat | grep -E "(Firestore|flutter|Decrypt)"
```

---

## Recommended Action Plan

### 🔴 **Immediate Actions (Critical)**

1. **Fix Network Issue:**
   - Restart the Android device/emulator
   - Verify internet connectivity: `adb shell ping google.com`
   - Apply Fix 1 (network security config)

2. **Diagnose Encryption:**
   - Add FMK hash logging (Solution 2A)
   - Test with a fresh photo upload (Solution 2D)
   - Check if the issue is with all photos or only old ones

### 🟡 **Short-term Actions (Important)**

3. **Verify FMK Persistence:**
   - Check that FMK is being saved correctly after login
   - Verify FMK is retrieved on app restart
   - Ensure FMK sync to Google Drive is working

4. **Add Better Error Handling:**
   - Implement graceful degradation for decryption failures
   - Show user-friendly error messages
   - Add retry logic for network failures

### 🟢 **Long-term Actions (Recommended)**

5. **Data Migration:**
   - If legacy unencrypted data exists, re-encrypt it properly
   - Or maintain separate paths for encrypted vs unencrypted photos

6. **Enhanced Monitoring:**
   - Add Crashlytics/Sentry for production error tracking
   - Log encryption/decryption success rates
   - Monitor FMK sync failures

---

## Testing Checklist

- [ ] Device has internet connectivity (ping test passes)
- [ ] Firebase is initialized before Firestore access
- [ ] FMK exists in secure storage
- [ ] FMK hash is consistent across sessions
- [ ] Photo UUID extraction is correct
- [ ] Fresh photo upload → download → decrypt works
- [ ] Network security config is applied
- [ ] App has INTERNET permission in manifest

---

## Additional Resources

- **Flutter Secure Storage:** https://pub.dev/packages/flutter_secure_storage
- **Cryptography Package:** https://pub.dev/packages/cryptography
- **Firebase Android Setup:** https://firebase.google.com/docs/android/setup
- **Network Security:** https://developer.android.com/training/articles/security-config
