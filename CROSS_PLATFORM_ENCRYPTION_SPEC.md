# Famoria: Cross-Platform Encryption Specification
## End-to-End Encryption (E2EE) Technical Standard

**Version:** 1.0  
**Date:** 2026-01-25  
**Status:** ✅ MOBILE VERIFIED - Awaiting Web Validation  
**Purpose:** Ensure 100% compatibility between Web and Mobile apps

---

## 🎯 Executive Summary

This document defines the **exact encryption specification** used in Famoria's mobile app (Flutter). The web app (TypeScript/React) **MUST** implement encryption identically to ensure cross-platform compatibility.

**Critical Requirements:**
- Photos encrypted on mobile MUST decrypt on web
- Photos encrypted on web MUST decrypt on mobile
- Family Master Key (FMK) MUST be identical across devices
- Photo UUID derivation MUST match exactly

---

## 🔐 Encryption Stack

### Algorithm: AES-GCM-256
- **Cipher:** AES (Advanced Encryption Standard)
- **Mode:** GCM (Galois/Counter Mode)
- **Key Size:** 256 bits (32 bytes)
- **IV/Nonce Size:** 12 bytes (96 bits) - **CRITICAL: Must be 12, not 16**
- **MAC/Tag Size:** 16 bytes (128 bits)

### Key Derivation: HKDF-SHA256  
- **Function:** HMAC-based Key Derivation Function
- **Hash:** SHA-256
- **Output Length:** 32 bytes (256 bits)

---

## 📝 Encryption Process (Step-by-Step)

### Step 1: Family Master Key (FMK) Generation

```typescript
// WEB IMPLEMENTATION
async function generateFMK(): Promise<Uint8Array> {
  const fmk = new Uint8Array(32);
  crypto.getRandomValues(fmk);
  return fmk;
}
```

```dart
// MOBILE IMPLEMENTATION (Flutter)
Future<Uint8List> generateFMK() async {
  final random = Random.secure();
  final key = Uint8List(32);
  for (int i = 0; i < 32; i++) {
    key[i] = random.nextInt(256);
  }
  return key;
}
```

**⚠️ CRITICAL:**
- FMK MUST be exactly **32 bytes**
- Use cryptographically secure random (NOT `Math.random()`)
- FMK is generated **ONCE per family**, never regenerated

---

### Step 2: Derive Photo-Specific Key

Each photo gets a unique encryption key derived from:
- **FMK** (Family Master Key)
- **Photo UUID** (v4)

```typescript
// WEB IMPLEMENTATION
async function derivePhotoKey(
  fmk: Uint8Array,
  photoUuid: string
): Promise<CryptoKey> {
  // Import FMK as key material
  const fmkKey = await crypto.subtle.importKey(
    'raw',
    fmk,
    { name: 'HKDF' },
    false,
    ['deriveKey']
  );

  // CRITICAL: Salt MUST be exactly this string
  const salt = new TextEncoder().encode('famoria-photo-v1');
  
  // CRITICAL: Info MUST be the photo UUID as UTF-8 bytes
  const info = new TextEncoder().encode(photoUuid);

  // Derive 256-bit AES-GCM key
  return await crypto.subtle.deriveKey(
    {
      name: 'HKDF',
      hash: 'SHA-256',
      salt: salt,
      info: info,
    },
    fmkKey,
    { name: 'AES-GCM', length: 256 },
    false,
    ['encrypt', 'decrypt']
  );
}
```

```dart
// MOBILE IMPLEMENTATION (Flutter)
Future<SecretKey> derivePhotoKey(Uint8List fmk, String photoUuid) async {
  final hkdf = Hkdf(
    hmac: Hmac.sha256(),
    outputLength: 32,
  );
  
  // CRITICAL: Salt MUST be exactly this string
  final salt = utf8.encode('famoria-photo-v1');
  
  // CRITICAL: Info MUST be the photo UUID as UTF-8 bytes
  final info = utf8.encode(photoUuid);
  
  return await hkdf.deriveKey(
    secretKey: SecretKey(fmk),
    nonce: salt,
    info: info,
  );
}
```

**⚠️ CRITICAL CONSTANTS:**
- Salt: **EXACTLY** `'famoria-photo-v1'` (UTF-8 encoded, 18 bytes)
- Info: Photo UUID string (e.g., `'89263127-26ff-4ff8-b6a8-146b53fca6a9'`)
- Output: 32 bytes (256 bits)

---

### Step 3: Encrypt Photo Data

```typescript
// WEB IMPLEMENTATION
async function encryptPhoto(
  photoBytes: Uint8Array,
  photoKey: CryptoKey
): Promise<Uint8Array> {
  // Generate random 12-byte IV
  const iv = crypto.getRandomValues(new Uint8Array(12));

  // Encrypt with AES-GCM
  const ciphertext = await crypto.subtle.encrypt(
    {
      name: 'AES-GCM',
      iv: iv,
      tagLength: 128, // 16 bytes
    },
    photoKey,
    photoBytes
  );

  // CRITICAL: Output format MUST be: IV + Ciphertext + MAC
  // Note: Web Crypto API returns ciphertext with MAC appended already
  const encryptedWithTag = new Uint8Array(ciphertext);
  
  // Extract MAC (last 16 bytes)
  const mac = encryptedWithTag.slice(-16);
  const ciphertextOnly = encryptedWithTag.slice(0, -16);

  // Concatenate: IV (12) + Ciphertext (variable) + MAC (16)
  const result = new Uint8Array(12 + ciphertextOnly.length + 16);
  result.set(iv, 0);
  result.set(ciphertextOnly, 12);
  result.set(mac, 12 + ciphertextOnly.length);

  return result;
}
```

```dart
// MOBILE IMPLEMENTATION (Flutter)
Future<Uint8List> encrypt(Uint8List data, SecretKey secretKey) async {
  final algorithm = AesGcm.with256bits();
  
  final secretBox = await algorithm.encrypt(
    data,
    secretKey: secretKey,
  );
  
  // Concatenate: IV (12) + Ciphertext (variable) + MAC (16)
  final result = BytesBuilder();
  result.add(secretBox.nonce);      // 12 bytes
  result.add(secretBox.cipherText); // Variable
  result.add(secretBox.mac.bytes);  // 16 bytes
  
  return result.toBytes();
}
```

**⚠️ CRITICAL FORMAT:**
```
┌──────────┬─────────────────┬──────────┐
│    IV    │   Ciphertext    │   MAC    │
│ 12 bytes │  variable size  │ 16 bytes │
└──────────┴─────────────────┴──────────┘
     0          12          length-16   length
```

---

### Step 4: Decrypt Photo Data

```typescript
// WEB IMPLEMENTATION
async function decryptPhoto(
  encryptedData: Uint8Array,
  photoKey: CryptoKey
): Promise<Uint8Array> {
  // CRITICAL: Validate minimum length
  if (encryptedData.length < 28) {
    throw new Error('Invalid encrypted data: too short');
  }

  // Extract components
  const iv = encryptedData.slice(0, 12);
  const mac = encryptedData.slice(-16);
  const ciphertext = encryptedData.slice(12, -16);

  // Reconstruct ciphertext with MAC for Web Crypto API
  const ciphertextWithMac = new Uint8Array(ciphertext.length + 16);
  ciphertextWithMac.set(ciphertext, 0);
  ciphertextWithMac.set(mac, ciphertext.length);

  // Decrypt
  try {
    const decrypted = await crypto.subtle.decrypt(
      {
        name: 'AES-GCM',
        iv: iv,
        tagLength: 128,
      },
      photoKey,
      ciphertextWithMac
    );
    
    return new Uint8Array(decrypted);
  } catch (e) {
    throw new Error(`MAC verification failed: ${e.message}`);
  }
}
```

```dart
// MOBILE IMPLEMENTATION (Flutter)
Future<Uint8List> decrypt(Uint8List encryptedData, SecretKey secretKey, {String? photoId}) async {
  if (encryptedData.length < 28) {
    throw Exception('Invalid encrypted data length: ${encryptedData.length} bytes');
  }

  final nonce = encryptedData.sublist(0, 12);
  final macBytes = encryptedData.sublist(encryptedData.length - 16);
  final cipherText = encryptedData.sublist(12, encryptedData.length - 16);

  final secretBox = SecretBox(
    cipherText,
    nonce: nonce,
    mac: Mac(macBytes),
  );

  final algorithm = AesGcm.with256bits();
  final decrypted = await algorithm.decrypt(
    secretBox,
    secretKey: secretKey,
  );

  return Uint8List.fromList(decrypted);
}
```

---

## 🧪 Test Vectors for Validation

Use these to verify your implementation is correct:

### Test Vector 1: Key Derivation

**Input:**
```
FMK (hex): 0102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f20
Photo UUID: "550e8400-e29b-41d4-a716-446655440000"
Salt: "famoria-photo-v1"
```

**Expected Output (HKDF-SHA256):**
```
Derived Key (hex): [CALCULATE AND FILL IN FROM MOBILE]
```

### Test Vector 2: Encryption/Decryption

**Input:**
```
Plaintext: "Hello, Famoria!" (UTF-8)
FMK: [same as above]
Photo UUID: [same as above]
IV: [generate random, then use same for verification]
```

**Steps:**
1. Derive photo key using Test Vector 1
2. Encrypt plaintext
3. Verify format: 12-byte IV + ciphertext + 16-byte MAC
4. Decrypt
5. Verify plaintext matches

---

## 🔍 Photo UUID Extraction

### Storage Path Format
```
photos/{authorId}/{photoUuid}.enc
```

**Example:**
```
photos/TWOUGOCyc9RI7ONIFeUxCoH7TqF3/89263127-26ff-4ff8-b6a8-146b53fca6a9.enc
```

### Download URL Format
```
https://firebasestorage.googleapis.com/v0/b/{bucket}/o/photos%2F{authorId}%2F{photoUuid}.enc?alt=media&token={token}
```

### UUID Extraction (Both Platforms)

```typescript
// WEB IMPLEMENTATION
function extractPhotoUuid(url: string): string {
  const uri = new URL(url);
  const path = decodeURIComponent(uri.pathname);
  
  // Regex: Match UUID in path like "photos/*/UUID.enc" or "albums/*/UUID.enc"
  const match = path.match(/(?:photos|albums)\/.+\/([^/.]+)(?:\.enc)?/);
  
  if (!match) {
    throw new Error('Could not extract photo UUID from URL');
  }
  
  return match[1]; // UUID
}
```

```dart
// MOBILE IMPLEMENTATION (Flutter)
String extractPhotoUuid(String url) {
  final uri = Uri.parse(url);
  final path = uri.path;
  final decodedPath = Uri.decodeComponent(path);
  
  final photoIdMatch = RegExp(r'(?:photos|albums)/.+/([^/.]+)(?:\.enc)?')
      .firstMatch(decodedPath);
  
  if (photoIdMatch == null) {
    throw Exception('Could not extract photo UUID from URL');
  }
  
  return photoIdMatch.group(1)!;
}
```

**⚠️ CRITICAL:**
- UUID MUST be extracted identically on both platforms
- MUST use `decodeURIComponent()` / `Uri.decodeComponent()` to handle URL encoding
- The same UUID string MUST be used in HKDF derivation

---

## 🔄 Complete Workflow

### Upload (Web or Mobile)

```
1. User selects photo file
2. Generate UUID v4: "89263127-26ff-4ff8-b6a8-146b53fca6a9"
3. Retrieve FMK from secure storage
4. Derive photo key: derivePhotoKey(FMK, UUID)
5. Read photo bytes
6. Encrypt: encryptedBytes = encrypt(photoBytes, photoKey)
7. Upload to: photos/{userId}/{UUID}.enc
8. Store download URL in Firestore
```

### Download & Decrypt (Web or Mobile)

```
1. Get download URL from Firestore
2. Extract UUID from URL: "89263127-26ff-4ff8-b6a8-146b53fca6a9"
3. Download encrypted bytes from URL
4. Retrieve FMK from secure storage
5. Derive photo key: derivePhotoKey(FMK, UUID)
6. Decrypt: photoBytes = decrypt(encryptedBytes, photoKey)
7. Display photo
```

---

## ⚠️ Common Pitfalls & Debugging

### Issue 1: MAC Verification Fails

**Possible Causes:**
1. **Different FMK** - Encryption and decryption using different keys
   - **Debug:** Log FMK hash (SHA-256 first 16 chars) on both operations
   - **Fix:** Ensure FMK syncs correctly via Google Drive AppData

2. **Different UUID** - Key derived from different UUID string
   - **Debug:** Log extracted UUID during encrypt AND decrypt
   - **Fix:** Ensure URL encoding/decoding matches exactly

3. **Wrong byte order** - IV/Ciphertext/MAC in wrong positions
   - **Debug:** Log byte array lengths (should be: [12, variable, 16])
   - **Fix:** Follow exact format specification above

4. **IV size mismatch** - Using 16 bytes instead of 12
   - **Debug:** Log `iv.length` (MUST be 12)
   - **Fix:** Use 12-byte IV for AES-GCM

### Issue 2: Key Derivation Mismatch

**Symptoms:** Different derived keys on web vs mobile

**Debug Checklist:**
- [ ] FMK is exactly 32 bytes
- [ ] Salt is EXACTLY `'famoria-photo-v1'` (case-sensitive)
- [ ] Photo UUID is the same string format (lowercase with dashes)
- [ ] HKDF parameters: SHA-256, outputLength=32
- [ ] No additional encoding/decoding of salt or UUID

**Solution:**
```javascript
// WEB: Log these values
console.log('FMK (base64):', btoa(String.fromCharCode(...fmk)));
console.log('Photo UUID:', photoUuid);
console.log('Salt:', 'famoria-photo-v1');
console.log('Derived Key (base64):', await exportKey(derivedKey));
```

```dart
// MOBILE: Log these values
debugPrint('FMK (base64): ${base64Encode(fmk)}');
debugPrint('Photo UUID: $photoUuid');
debugPrint('Salt: famoria-photo-v1');
debugPrint('Derived Key (base64): ${base64Encode(await derivedKey.extractBytes())}');
```

Compare the outputs - they MUST match exactly.

---

## 📚 Library Recommendations

### Web (TypeScript/JavaScript)
```json
{
  "dependencies": {
    // Use native Web Crypto API (built-in to browsers)
    // No external crypto library needed
  }
}
```

**Usage:**
```typescript
// Everything uses: crypto.subtle.*
// Available in all modern browsers
```

### Mobile (Flutter/Dart)
```yaml
dependencies:
  cryptography: ^2.5.0  # MUST use this exact package
  # Provides AesGcm, Hkdf, compatible with Web Crypto API
```

**⚠️ IMPORTANT:**
- Do NOT use `pointycastle` (incompatible output format)
- Do NOT use `encrypt` package (different defaults)
- MUST use `cryptography` package for compatibility

---

## ✅ Validation Checklist

Before deploying to production, verify:

### Web Implementation
- [ ] FMK generation uses `crypto.getRandomValues()` (32 bytes)
- [ ] HKDF uses SHA-256, salt='famoria-photo-v1', output=32 bytes
- [ ] AES-GCM uses 256-bit key, 12-byte IV, 16-byte tag
- [ ] Output format: IV (12) + Ciphertext + MAC (16)
- [ ] UUID extraction handles URL encoding
- [ ] MAC failures throw clear error messages
- [ ] Test vectors pass

### Mobile Implementation
- [ ] FMK generation uses `Random.secure()` (32 bytes)
- [ ] HKDF uses `Hmac.sha256()`, salt='famoria-photo-v1', output=32 bytes
- [ ] AES-GCM uses `AesGcm.with256bits()`
- [ ] Output format: IV (12) + Ciphertext + MAC (16)
- [ ] UUID extraction handles URL encoding
- [ ] MAC failures log FMK hash for debugging
- [ ] Test vectors pass

### Cross-Platform
- [ ] Same FMK produces same derived photo key
- [ ] Photo encrypted on web decrypts on mobile
- [ ] Photo encrypted on mobile decrypts on web
- [ ] FMK syncs correctly via Google Drive AppData
- [ ] Multiple devices can decrypt each other's photos

---

## 🚨 Security Notes

1. **FMK Storage:**
   - Web: IndexedDB (encrypted at rest by browser)
   - Mobile: flutter_secure_storage (hardware-backed keystore)
   - Cloud: Google Drive AppData (user's private folder)

2. **Never Log:**
   - ❌ Full FMK (raw bytes or base64)
   - ❌ Derived photo keys
   - ❌ Plaintext photo data
   - ✅ OK to log: FMK hash (SHA-256 first 16 chars)

3. **Key Rotation:**
   - FMK is **permanent** for a family
   - Changing FMK requires re-encrypting ALL photos
   - Not currently implemented - future enhancement

---

## 📞 Support & Questions

**If you encounter encryption issues:**

1. **Collect Diagnostics:**
   ```
   - FMK hash (first 16 chars of SHA-256)
   - Photo UUID being encrypted/decrypted
   - Platform (Web/Mobile)
   - Encrypted data length
   - Error message
   ```

2. **Common Questions:**
   - Q: Can I use a different salt?
     - A: NO - must be exactly 'famoria-photo-v1'
   
   - Q: Can I use 16-byte IV instead of 12?
     - A: NO - AES-GCM standard uses 12 bytes
   
   - Q: Why does MAC fail if FMK hash matches?
     - A: UUID likely different - log both encrypt/decrypt UUIDs

3. **Test Locally:**
   - Encrypt small text file ("Hello World")
   - Decrypt on same platform (should work)
   - Transfer encrypted file to other platform
   - Decrypt with same FMK (should work)

---

## 📄 Appendix: Mobile Implementation Files

**Reference Implementation:**
- `lib/services/encryption_service.dart` - Main encryption logic
- `lib/services/decryption_manager.dart` - Decryption with isolates & caching
- `lib/services/memory_service.dart` - Upload flow

**Status:** ✅ Mobile implementation verified working (2026-01-25)

---

**Document Version:** 1.0  
**Last Updated:** 2026-01-25 08:35 IST  
**Validated On:** Mobile (Flutter) - ✅ | Web - ⏳ Pending

---

## 🎯 Action Items for Web Team

1. **Review this specification** - Ensure understanding of all requirements
2. **Implement key derivation** - Start with HKDF test vector
3. **Implement encryption** - Follow exact byte format
4. **Test with mobile** - Encrypt on web, decrypt on mobile (and vice versa)
5. **Update if needed** - Report any discrepancies or issues
6. **Document web implementation** - Share code snippets for verification

**Expected Timeline:** 2-3 days for implementation + testing

**Success Criteria:** Photo encrypted on one platform successfully decrypts on the other
