# Famoria: Comprehensive Cross-Platform Encryption Implementation Plan

**Created:** 2026-01-25  
**Status:** 🚧 In Progress  
**Goal:** Achieve seamless, secure End-to-End Encryption (E2EE) across Web and Mobile apps

---

## 🎯 Executive Summary

### Current Issues
1. ❌ **Network Connectivity:** Firestore DNS resolution failing on Android
2. ❌ **Decryption Failures:** MAC verification errors on 100% of encrypted photos
3. ⚠️ **Cross-Platform Risk:** No validation that web/mobile encryption are compatible
4. ⚠️ **Key Management:** FMK persistence and sync not verified
5. ⚠️ **Legacy Data:** Existing photos may be unencrypted or encrypted with old keys

### Immediate Impact
- Users cannot view encrypted photos on mobile
- Firestore offline mode not working
- No confidence in data security model

---

## 📋 Implementation Plan Overview

### Phase 1: Emergency Fixes (TODAY - 2 hours)
- [x] Fix Android network connectivity (network security config)
- [x] Add comprehensive error logging
- [ ] Diagnose FMK key consistency
- [ ] Test fresh upload/download cycle
- [ ] Hot reload app with fixes

### Phase 2: Compatibility Validation (Day 1-2)
- [ ] Audit web encryption implementation
- [ ] Create cross-platform test suite
- [ ] Validate encryption format compatibility
- [ ] Fix any discrepancies found

### Phase 3: Data Migration & Recovery (Day 2-3)
- [ ] Handle legacy unencrypted data
- [ ] Re-encrypt photos if needed
- [ ] Implement graceful degradation
- [ ] User communication plan

### Phase 4: Robust Key Management (Day 3-4)
- [ ] FMKSync verification (Google Drive)
- [ ] Multi-device key sync testing
- [ ] Invitation flow validation
- [ ] Session persistence guarantee

### Phase 5: Production Hardening (Day 4-5)
- [ ] Comprehensive error handling
- [ ] Performance optimization
- [ ] Security audit
- [ ] User-facing error messages

---

## 🔥 Phase 1: Emergency Fixes (In Progress)

### Fix 1.1: Android Network Connectivity ✅ DONE

**Problem:** `Unable to resolve host firestore.googleapis.com`

**Root Cause:** Android network security configuration blocking Firebase domains

**Solution Implemented:**
- ✅ Created `network_security_config.xml` with Firebase domain allowlist
- ✅ Updated `AndroidManifest.xml` to reference config
- ✅ Explicitly allowed all Firebase/Google domains with SSL/TLS

**Files Modified:**
- `android/app/src/main/AndroidManifest.xml`
- `android/app/src/main/res/xml/network_security_config.xml` (new)

**Testing Required:**
```bash
# After hot reload, check logs
adb logcat | grep -i firestore
# Should see successful Firestore connections
```

---

### Fix 1.2: Enhanced Error Logging ✅ DONE

**Problem:** Cryptic "MAC failed" errors with no context

**Solution Implemented:**
- ✅ Added `getFMKHash()` to track which key is being used
- ✅ Enhanced `decrypt()` with detailed error messages
- ✅ Added emoji-based logging for easy scanning
- ✅ Photo ID tracking throughout decryption pipeline

**Files Modified:**
- `lib/services/encryption_service.dart`
- `lib/services/decryption_manager.dart`
- `lib/services/memory_service.dart`

**Expected Log Output:**
```
📤 Uploading photos with FMK hash: a1b2c3d4e5f6g7h8
🔓 Decrypting photo-uuid: 12345 bytes (IV: 12, CT: 12317, MAC: 16)
✅ Decryption successful: 12000 bytes
```

**OR (on error):**
```
❌ MAC verification failed for photo-uuid
   Current FMK hash: a1b2c3d4e5f6g7h8
   This means either:
   1. Photo was encrypted with a DIFFERENT FMK
   2. Photo UUID mismatch (key derivation used wrong ID)
   3. Data corruption during upload/download
   4. File is not actually encrypted (legacy data)
```

---

### Fix 1.3: FMK Key Consistency Diagnosis 🔄 NEXT

**Action Items:**
1. **Check FMK exists in secure storage**
   ```dart
   // Add to main.dart or splash screen
   final hasFMK = await _encryptionService.hasFMK();
   final fmkHash = await _encryptionService.getFMKHash();
   debugPrint('App Start - FMK: ${hasFMK ? "EXISTS" : "MISSING"}, Hash: $fmkHash');
   ```

2. **Verify FMK persistence across app restarts**
   - Record FMK hash on first launch
   - Force quit app
   - Relaunch and verify same hash

3. **Upload test photo and verify hash matches download**
   - Upload single photo → note FMK hash
   - Clear cache
   - Download same photo → verify same FMK hash
   - **If hashes differ:** FMK is changing (critical bug)
   - **If hashes match but MAC fails:** Photo UUID or format issue

---

### Fix 1.4: Fresh Upload/Download Test 🔄 NEXT

**Purpose:** Isolate whether issue is with NEW encryption or only OLD data

**Test Protocol:**
1. Create NEW test album
2. Upload SINGLE new photo (< 1MB for speed)
3. Monitor logs for:
   - Upload FMK hash
   - Encryption success
   - Firebase Storage upload success
4. Clear app cache (not secure storage)
5. Navigate to album and view photo
6. Monitor logs for:
   - Download FMK hash (must match upload)
   - Decryption attempt
   - Success or specific error

**Expected Outcomes:**
- ✅ **SUCCESS:** Issue is with legacy data only → proceed to Phase 3
- ❌ **MAC FAILURE:** Current encryption is broken → proceed to Phase 2
- ❌ **NETWORK ERROR:** Network fix didn't work → retry Phase 1.1

---

## 🔍 Phase 2: Cross-Platform Compatibility Validation

### Task 2.1: Audit Web Encryption Implementation

**Objective:** Document EXACTLY how web app encrypts photos

**Required Information:**
1. **Web crypto library:** Which package? (crypto.subtle? WebCrypto API?)
2. **Encryption algorithm parameters:**
   - Algorithm: AES-GCM (confirmed)
   - Key size: 256 bits (confirmed)
   - IV/Nonce size: ? bytes
   - Tag/MAC size: ? bytes
3. **Key derivation:**
   - Function: HKDF-SHA256 (confirmed)
   - Salt: 'famoria-photo-v1' (confirmed)
   - Info: photoUuid (confirmed)
4. **Output format:**
   - Byte order: IV + Ciphertext + MAC vs other ordering?
   - IV position/length
   - MAC position/length

**Action:**
```bash
# Search web codebase for encryption implementation
cd "/Users/gowthamrajsrinivasan/Documents/Projects/FamoriaMobile/Reference web version"
# Find encryption service files
```

**Deliverable:**
- Document exact web crypto implementation
- Compare with mobile implementation byte-by-byte
- Create compatibility matrix

---

### Task 2.2: Create Cross-Platform Test Suite

**Test Cases:**

#### Test 2.2.1: Encrypt on Web, Decrypt on Mobile
1. Web: Generate test FMK (32 random bytes)
2. Web: Encrypt test image with known UUID
3. Web: Export encrypted bytes + FMK + UUID
4. Mobile: Import FMK, encrypted bytes, UUID
5. Mobile: Decrypt
6. **Verify:** Decrypted bytes match original

#### Test 2.2.2: Encrypt on Mobile, Decrypt on Web
1. Mobile: Use same test FMK from 2.2.1
2. Mobile: Encrypt same test image, same UUID
3. Mobile: Export encrypted bytes
4. Web: Decrypt with same FMK + UUID
5. **Verify:** Decrypted bytes match original

#### Test 2.2.3: Same FMK, Different Devices
1. Device A (mobile): Save FMK to Google Drive
2. Device B (mobile): Fetch FMK from Google Drive
3. **Verify:** FMK hash identical
4. Device A: Encrypt photo
5. Device B: Decrypt same photo
6. **Verify:** Success

**Implementation:**
```dart
// Create test_encryption_compatibility.dart
// Run via: flutter test test/test_encryption_compatibility.dart
```

---

### Task 2.3: Fix Discrepancies

**Possible Issues:**

#### Issue A: Byte Order Mismatch
**Web:** `MAC + Ciphertext + IV`  
**Mobile:** `IV + Ciphertext + MAC` ❌

**Solution:** Standardize on `IV + Ciphertext + MAC` (current mobile format)

#### Issue B: IV/Nonce Length Mismatch
**Web:** 16 bytes  
**Mobile:** 12 bytes (AES-GCM standard) ❌

**Solution:** Both must use 12 bytes for AES-GCM

#### Issue C: Key Derivation Salt Mismatch
**Web:** `'famoria-photo-v1'` ✅  
**Mobile:** `'famoria-photo-v1'` ✅

#### Issue D: Photo UUID Extraction
**Web URL:** `photos/{userId}/{photoId}.enc`  
**Mobile regex:** `(?:photos|albums)/.+/([^/.]+)(?:\\.enc)?`

**Potential Issue:** URL encoding (%2F) vs actual slashes
**Verify:** UUID extraction returns IDENTICAL string on both platforms

---

## 🔄 Phase 3: Data Migration & Recovery

### Task 3.1: Identify Legacy Data

**Strategy:**
1. Query Firestore for all photos with `*.enc` extension
2. For each photo:
   - Attempt download
   - Check file size < 28 bytes (definitely not encrypted)
   - Try decryption with current FMK
   - If MAC fails, mark as "legacy/corrupted"
3. Generate migration report:
   ```
   Total Encrypted Photos: 150
   Successfully Decryptable: 0
   Legacy/Corrupted: 150
   Unencrypted (no .enc): 50
   ```

---

### Task 3.2: Re-encryption Strategy

**Option A: Automatic Re-encryption (Risky)**
- Download
- Decrypt with old FMK (if available)
- Re-encrypt with current FMK
- Re-upload

**Option B: Fresh Start (Recommended)**
- Mark old encrypted photos as "unavailable"
- Keep original files in separate legacy path
- All NEW uploads use proper encryption
- User can manually re-upload important photos

**Option C: Fallback to Unencrypted Display**
- If MAC fails, assume it's actually a JPEG/PNG with .enc extension
- Display warning: "This photo was uploaded without encryption"
- Offer to re-encrypt

**Recommendation:** Start with Option B, add Option C for user experience

---

### Task 3.3: Implement Graceful Degradation

**Update DecryptionManager:**
```dart
Future<Uint8List> getDecryptedImage(String imageUrl, {bool forceDecrypt = false}) async {
  // ... existing code ...
  
  try {
    final decrypted = await _decryptInWorker(encryptedBytes, fmk, photoId);
    return decrypted;
  } on MacVerificationException catch (e) {
    // Log the failure
    await _logDecryptionFailure(photoId, fmkHash, e);
    
    // Check if it's legacy unencrypted data
    if (_looksLikeImageHeader(encryptedBytes)) {
      debugPrint('⚠️ Photo $photoId appears to be unencrypted JPEG/PNG despite .enc extension');
      return encryptedBytes; // Return as-is
    }
    
    // Otherwise, it's truly broken
    throw Exception('Cannot decrypt photo $photoId - may need re-upload');
  }
}

bool _looksLikeImageHeader(Uint8List bytes) {
  if (bytes.length < 4) return false;
  // JPEG magic number: FF D8 FF
  if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
  // PNG magic number: 89 50 4E 47
  if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return true;
  return false;
}
```

---

## 🔐 Phase 4: Robust Key Management

### Task 4.1: FMK Sync Verification

**Current Implementation Review:**
- ✅ `saveFMK()`: Saves to flutter_secure_storage
- ✅ `getFMK()`: Retrieves from flutter_secure_storage
- ✅ `syncFMKToDrive()`: Uploads to Google Drive AppData
- ✅ `fetchFMKFromDrive()`: Downloads from Google Drive AppData

**Missing Pieces:**
1. **No automatic sync on first launch**
2. **No conflict resolution** (what if Drive FMK ≠ Local FMK?)
3. **No sync verification** after save

**Solution:**

```dart
// Add to EncryptionService
Future<void> ensureFMKSynced(GoogleSignIn googleSignIn) async {
  final localFMK = await getFMK();
  final driveFMK = await fetchFMKFromDrive(googleSignIn);
  
  if (localFMK == null && driveFMK == null) {
    // New user - generate fresh FMK
    final newFMK = await generateFMK();
    await saveFMK(newFMK);
    await syncFMKToDrive(googleSignIn, newFMK);
    debugPrint('✅ Generated new FMK');
  } else if (localFMK != null && driveFMK == null) {
    // Local exists, sync to Drive
    await syncFMKToDrive(googleSignIn, localFMK);
    debugPrint('✅ Synced local FMK to Drive');
  } else if (localFMK == null && driveFMK != null) {
    // Drive exists, save locally
    await saveFMK(driveFMK);
    debugPrint('✅ Fetched FMK from Drive');
  } else if (localFMK != null && driveFMK != null) {
    // Both exist - verify they match
    if (!_fmkMatches(localFMK, driveFMK)) {
      throw Exception('CRITICAL: Local and Drive FMK mismatch! Manual intervention required.');
    }
    debugPrint('✅ FMK verified (local matches Drive)');
  }
}

bool _fmkMatches(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
```

**Call on App Start:**
```dart
// In main.dart or auth flow
await _encryptionService.ensureFMKSynced(googleSignIn);
```

---

### Task 4.2: Multi-Device Testing

**Test Scenario:**
1. **Device A:** Login, generate FMK, upload photo
2. **Device B:** Login same account, fetch FMK from Drive
3. **Device B:** View photo uploaded by Device A
4. **Expected:** Decryption succeeds
5. **Device B:** Upload new photo
6. **Device A:** View photo uploaded by Device B
7. **Expected:** Decryption succeeds

**Validation:**
- FMK hash identical on both devices
- Both can decrypt each other's photos
- No sync conflicts

---

### Task 4.3: Invitation Flow Validation

**Current Spec:**
- Family creator generates FMK
- FMK embedded in invitation URL
- Recipient extracts FMK from URL
- Recipient saves FMK locally + syncs to Drive

**Missing Implementation:**
- [ ] URL encoding/decoding of FMK
- [ ] Invitation link generation on mobile
- [ ] Invitation link parsing on mobile
- [ ] Security: Ensure invitation links expire/are one-time use

**To Implement:**
```dart
// Generate invitation link
String generateInvitationLink(String familyId, Uint8List fmk) {
  final encodedFMK = base64UrlEncode(fmk);
  return 'https://famoria.app/invite?family=$familyId&key=$encodedFMK';
}

// Parse invitation link
Future<void> acceptInvitation(String inviteUrl) async {
  final uri = Uri.parse(inviteUrl);
  final encodedFMK = uri.queryParameters['key'];
  if (encodedFMK == null) throw Exception('Invalid invitation link');
  
  final fmk = base64Url.decode(encodedFMK);
  await _encryptionService.saveFMK(fmk);
  await _encryptionService.syncFMKToDrive(googleSignIn, fmk);
}
```

---

## 🛡️ Phase 5: Production Hardening

### Task 5.1: Comprehensive Error Handling

**User-Facing Error Messages:**

| Error | Technical Cause | User Message |
|-------|----------------|--------------|
| MAC Verification Failed | Wrong FMK or corrupted data | "This photo cannot be displayed. It may have been uploaded from a different account." |
| FMK Missing | User logged out or key deleted | "Secure key missing. Please log in again." |
| Network Error | No internet | "Cannot load photo. Check your internet connection." |
| Data Too Short | Corrupted upload | "Photo file is damaged and cannot be displayed." |
| Unknown Error | Any other | "An unexpected error occurred. Please try again." |

**Implementation:**
```dart
class DecryptionException {
  final String userMessage;
  final String technicalError;
  final String? photoId;
  
  DecryptionException(this.userMessage, this.technicalError, [this.photoId]);
}

// Throw instead of generic Exception
throw DecryptionException(
  'This photo cannot be displayed',
  'MAC verification failed for $photoId',
  photoId,
);
```

---

### Task 5.2: Performance Optimization

**Current Performance:**
- ✅ Isolate workers (3) for parallel decryption
- ✅ L1 cache (memory, 50 items)
- ✅ L2 cache (disk, 50 items)
- ⚠️ No batch pre-decryption for album views

**Optimization Opportunities:**

1. **Pre-decrypt Visible Photos**
   ```dart
   // When album opens, pre-decrypt first 10 photos
   final urls = album.photoUrls.take(10);
   _decryptionManager.preDecrypt(urls);
   ```

2. **Progressive Loading**
   - Show thumbnail (low res, fast decrypt)
   - Decrypt full-res in background
   - Swap when ready

3. **Network Optimization**
   - Use HTTP/2 multiplexing
   - Batch download requests
   - Compress before encrypt (currently encrypts raw JPEG)

---

### Task 5.3: Security Audit

**Checklist:**

- [ ] FMK never logged (only hash logged)
- [ ] FMK never sent to Firebase (only to Google Drive AppData)
- [ ] FMK stored in hardware-backed keystore (flutter_secure_storage)
- [ ] Photo UUIDs use crypto-secure random (UUID v4)
- [ ] HKDF salt is constant ('famoria-photo-v1')
- [ ] No weak fallbacks (e.g., if encryption fails, don't upload unencrypted)
- [ ] Invitation links are HTTPS only
- [ ] Invitation links expire after use
- [ ] Photo keys are never reused across photos
- [ ] MAC is always verified (no skip option)

**Known Risks:**
- 🔴 **CRITICAL:** Invitation links contain FMK in URL (can leak in browser history/logs)
  - **Mitigation:** Use invitation codes instead, FMK retrieved via authenticated API
- 🟡 **HIGH:** No key rotation mechanism
  - **Mitigation:** Document that FMK change requires re-encryption of all data
- 🟡 **MEDIUM:** No multi-factor unlock for FMK
  - **Mitigation:** Consider biometric unlock before allowing FMK access

---

## 📊 Success Metrics

### Technical Metrics
- ✅ 0% MAC verification failures on fresh uploads
- ✅ 100% FMK sync success rate across devices
- ✅ < 2s average decryption time per photo
- ✅ < 100ms memory cache hit time
- ✅ 0 crashes related to encryption/decryption

### User Experience Metrics
- ✅ Users can view own photos immediately after upload
- ✅ Family members can view shared photos within 5 seconds
- ✅ New device login restores access to all photos
- ✅ Clear, actionable error messages (no "MAC failed")

---

## 🚀 Deployment Plan

### Step 1: Staging Environment Test (Day 1)
- Deploy fixes to test device
- Upload 10 test photos
- Verify all decrypt successfully
- Test app restart persistence
- Test offline mode

### Step 2: Limited Rollout (Day 2-3)
- Deploy to 5 beta testers
- Monitor error logs via Firebase Crashlytics
- Collect user feedback
- Fix any critical issues

### Step 3: Full Production (Day 4-5)
- Deploy to all users
- Monitor error rates
- Have rollback plan ready
- Communicate to users about legacy photo issues

### Step 4: Legacy Data Cleanup (Week 2)
- Identify all legacy encrypted photos
- Contact affected users
- Offer guided re-upload flow
- Archive old broken files

---

## 📝 Next Steps (Immediate)

1. **Hot Reload Current Fixes**
   ```bash
   # Stop current flutter run
   # Rebuild with new Android config
   flutter run -d RZCW80WSE6L
   ```

2. **Verify Network Fix**
   - Check Firestore connects
   - Look for successful sync logs
   - No more "Unable to resolve host" errors

3. **Test Fresh Upload/Download**
   - Create new album
   - Upload 1 photo
   - View photo
   - Check logs for FMK hash consistency

4. **Report Findings**
   - If fresh upload works: Issue is legacy data → proceed to Phase 3
   - If fresh upload fails: Issue is current crypto → proceed to Phase 2
   - If network still fails: Debug Android emulator network config

---

## 📞 Support & Escalation

**If Issues Persist:**
1. Export full logcat: `adb logcat > famoria_debug.log`
2. Share FMK hash (safe to share, not the key itself)
3. Share specific photo UUID that fails
4. Share encrypted file size vs expected size
5. Document exact steps to reproduce

**Emergency Rollback:**
- Disable encryption temporarily (allow unencrypted uploads)
- Focus on user access to photos
- Fix encryption in background
- Re-enable once validated

---

**Document Version:** 1.0  
**Last Updated:** 2026-01-25 07:35 IST  
**Owner:** Development Team
