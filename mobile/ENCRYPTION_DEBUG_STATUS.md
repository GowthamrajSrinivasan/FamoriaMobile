# Encryption Debugging - Current Status & Next Steps

**Date:** 2026-01-26 07:15 IST  
**Status:** 🔍 Root Cause Investigation In Progress

---

## ✅ Issues RESOLVED

### 1. Network Connectivity - FIXED ✅
- **Problem:** DNS resolution failure for `firestore.googleapis.com`
- **Solution:** Added network security config, enabled Firestore persistence
- **Status:** Working - photos downloading successfully

### 2. Isolate Worker Errors - FIXED ✅
- **Problem:** `BackgroundIsolateBinaryMessenger` errors in decryption workers
- **Solution:** Implemented pure Dart encryption/decryption without Flutter dependencies
- **Status:** Working - isolates processing without errors

### 3. Byte Format Investigation - COMPLETED ✅
- **Initial Hypothesis:** Mobile extracting MAC from wrong position
- **Web Team Suggestion:** Extract MAC from data portion after IV, not from total file
- **Testing Result:** Both extraction methods produce IDENTICAL MAC bytes
- **Conclusion:** **Byte format is NOT the issue**

---

## ❌ ONGOING ISSUE: MAC Verification Failure

### Current Symptoms
```
❌ Decryption error: SecretBoxAuthenticationError: 
   SecretBox has wrong message authentication code (MAC)
```

### What We Know
✅ **Working Correctly:**
- FMK exists and is stable (hash: `7ef015cccdf61a7b`)
- Photos download successfully (network OK)
- Files are properly encrypted (no plain image headers)
- Byte extraction is correct (both methods produce same result)
- Fresh uploads on mobile DO decrypt successfully

❌ **Failing:**
- **ALL photos uploaded from web** fail MAC verification on mobile
- Consistent failure across multiple photos
- Same FMK hash used for all decrypt attempts

### Root Cause Analysis

**Hypothesis #1: Different Encryption Keys (MOST LIKELY) ⭐**

The photos were encrypted with a **different FMK** than what's currently in the mobile app.

**Evidence:**
- Web-uploaded photos: All fail
- Mobile-uploaded fresh photos: Work correctly
- FMK hash is consistent within current session
- MAC failure = wrong decryption key

**Possible Scenarios:**
1. **Web and mobile have DIFFERENT FMKs**
   - Each platform generated its own FMK
   - They're not syncing via Google Drive AppData
   
2. **FMK was regenerated at some point**
   - Old photos encrypted with FMK v1
   - App now has FMK v2
   - Old encrypted data is orphaned

3. **Multiple user accounts**
   - Photos uploaded while logged in as User A
   - Now trying to decrypt as User B
   - Different users = different FMKs

**Hypothesis #2: Key Derivation Mismatch**

Web and mobile deriving photo keys differently from the same FMK.

**Check:**
- ✅ Salt: Both use `'famoria-photo-v1'`
- ✅ Algorithm: Both use HKDF-SHA256
- ❓ UUID extraction: Need to verify web uses same UUID string

**Hypothesis #3: Encryption Algorithm Mismatch**

Unlikely but possible - web using different AES-GCM parameters.

**Check:**
- ✅ Both use AES-GCM-256
- ✅ Both use 12-byte IV
- ✅ Both use 16-byte MAC
- ❓ Tag length parameter

---

## 🔬 Diagnostic Tests Completed

### Test 1: Byte Format Analysis ✅
**File:** `lib/test_encryption_format.dart`
**Result:**
```
Total bytes: 171415
IV (first 12): 85 36 98 bf 1c b2 66 91
MAC (last 16 from total): 8e 70 58 46 28 c9 91 21
MAC (last 16 from data): 8e 70 58 46 28 c9 91 21  ← SAME!
```

**Conclusion:** Format fix had no effect - both methods extract same MAC

### Test 2: File Type Detection ✅
**Result:** No JPEG/PNG headers found after IV
**Conclusion:** Files ARE encrypted, not just renamed with .enc extension

---

## 🎯 CRITICAL NEXT STEP: Verify FMK Match

We need to compare the FMK being used for encryption vs decryption.

### Action Plan

#### Step 1: Export Mobile FMK
Run this in your app (add to a debug button or startup):
```dart
final encryptionService = EncryptionService();
await encryptionService.debugExportFMK();
```

This will log:
```
🔑 FMK_BASE64: [base64 encoded FMK]
   Length: 32 bytes
   Hash: 7ef015cccdf61a7b
```

#### Step 2: Export Web FMK
Add similar debug code to web app to export its FMK

#### Step 3: Compare FMKs
```
Mobile FMK: [copy from step 1]
Web FMK:    [copy from step 2]

Match? ☐ YES ☐ NO
```

**If they MATCH:**
- Issue is NOT the FMK
- Move to investigating UUID extraction or algorithm params

**If they DON'T MATCH:**
- **ROOT CAUSE FOUND!**
- Web and mobile are using different encryption keys
- Need to implement FMK sync via Google Drive AppData

---

## 🔧 Diagnostic Tools Created

### 1. Format Analyzer
**File:** `mobile/lib/test_encryption_format.dart`
**Purpose:** Inspect encrypted file byte layout
**Usage:** `dart run lib/test_encryption_format.dart`

### 2. Deep Diagnostic
**File:** `mobile/lib/deep_diagnostic.dart`
**Purpose:** Full decryption test with detailed logging
**Usage:** 
1. Get FMK via `debugExportFMK()`
2. Update `placeholderFMK` in deep_diagnostic.dart
3. Run: `dart run lib/deep_diagnostic.dart`

### 3. FMK Export Function
**Location:** `encryption_service.dart`
**Function:** `debugExportFMK()`
**⚠️  Security:** Only use for debugging, never in production

---

## 📋 Investigation Checklist

### FMK Verification
- [ ] Export mobile FMK
- [ ] Export web FMK  
- [ ] Compare (do they match?)
- [ ] Check Google Drive AppData for `fmk.key`
- [ ] Verify FMK sync logic is implemented

### UUID Verification
- [ ] Log UUID during encryption (web)
- [ ] Log UUID during decryption (mobile)
- [ ] Verify they're identical for same photo
- [ ] Check URL encoding/decoding

### Algorithm Verification
- [ ] Confirm web uses AES-GCM-256
- [ ] Confirm same IV size (12 bytes)
- [ ] Confirm same tag/MAC size (16 bytes)
- [ ] Check tagLength parameter in Web Crypto API

---

## 🚀 Recommended Action (IMMEDIATE)

**1. Check FMK Sync Status**

Add this to your app startup:
```dart
Future<void> checkEncryptionSetup() async {
  final service = EncryptionService();
  
  // Check local
  final hasFMK = await service.hasFMK();
  debugPrint('Local FMK exists: $hasFMK');
  
  if (hasFMK) {
    final hash = await service.getFMKHash();
    debugPrint('Local FMK hash: $hash');
  }
  
  // Check Drive (requires GoogleSignIn)
  // final driveFMK = await service.fetchFMKFromDrive(googleSignIn);
  // if (driveFMK != null) {
  //   debugPrint('Drive FMK exists: true');
  //   final driveHash = ... calculate hash ...
  //   debugPrint('Drive FMK hash: $driveHash');
  // }
}
```

**2. Contact Web Team**

Ask them to:
1. Export their FMK (add debug function similar to mobile)
2. Confirm encryption parameters:
   - Algorithm: AES-GCM
   - Key size: 256 bits
   - IV size: 12 bytes
   - Tag size: 16 bytes
   - HKDF salt: 'famoria-photo-v1'
3. Share a photo they encrypted with:
   - Photo UUID
   - FMK hash used
   - Encryption timestamp

**3. Test Cross-Platform**

Once you have both FMKs:
- If different: Implement FMK sync ASAP
- If same: Run deep diagnostic with real FMK
- If deep diagnostic succeeds: Implementation is correct
- If deep diagnostic fails: Check UUID/algorithm params

---

## 📊 Expected Outcomes

### Scenario A: FMKs are Different
**Cause:** No cross-platform key sync implemented  
**Solution:** 
1. Implement Google Drive AppData sync
2. Use ONE FMK across all platforms
3. Re-encrypt orphaned photos OR provide migration tool

**Timeline:** 2-3 days to implement

### Scenario B: FMKs Match, Diagnostic Succeeds
**Cause:** Implementation is correct, was using placeholder key for testing  
**Solution:** None needed - system is working  
**Action:** Remove debug code, deploy

**Timeline:** Immediate

### Scenario C: FMKs Match, Diagnostic Fails
**Cause:** UUID extraction or algorithm parameter mismatch  
**Solution:** Deep dive into web vs mobile encryption params  
**Action:** Compare implementations line-by-line

**Timeline:** 1-2 days to debug

---

## 🔐 Security Reminders

**DO:**
- ✅ Use `debugExportFMK()` only in dev builds
- ✅ Delete base64 FMK from logs after testing
- ✅ Store FMK only in secure storage/Google Drive AppData
- ✅ Use hardware-backed keystore on mobile

**DON'T:**
- ❌ Log full FMK in production
- ❌ Store FMK in SharedPreferences/localStorage
- ❌ Share FMK publicly (including in GitHub commits)
- ❌ Hardcode FMK in source code

---

## 📞 Next Review Points

**After FMK Comparison:**
- If match → Schedule: Deep diagnostic with real FMK
- If mismatch → Schedule: FMK sync implementation planning

**After Diagnostic:**
- If success → Schedule: Production deployment prep
- If failure → Schedule: Algorithm deep-dive session

---

**Investigation Lead:** Development Team  
**Status:** Awaiting FMK comparison results  
**Priority:** 🔴 HIGH - Blocking cross-platform photo viewing
