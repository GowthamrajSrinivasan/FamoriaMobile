# Famoria Encryption - Diagnostic Report

**Date:** 2026-01-25 08:16 IST  
**Status:** ⚠️ Decryption Failing - Root Cause Identified

---

## ✅ Issues RESOLVED

### 1. Firestore Network Connectivity - FIXED
- **Previous Error:** `Unable to resolve host firestore.googleapis.com`
- **Root Cause:** Android DNS resolution issue (Java layer vs shell layer mismatch)
- **Solution Applied:**
  - Network security configuration added
  - Firestore offline persistence enabled
  - Private DNS disabled on device
- **Current Status:** ✅ **WORKING** - Photos downloading successfully

### 2. Isolate Worker Error - FIXED  
- **Previous Error:** `BackgroundIsolateBinaryMessenger.instance value is invalid`
- **Root Cause:** EncryptionService using Flutter services in background isolate
- **Solution Applied:** Pure Dart encryption/decryption functions in isolate
- **Current Status:** ✅ **WORKING** - Isolates processing without errors

---

## ❌ Current Issue: MAC Verification Failure

### Error Message
```
Decryption error: Exception: Decryption failed in worker: 
SecretBoxAuthenticationError: SecretBox has wrong message authentication code (MAC)
```

### Diagnostic Data
```
📥 Decrypting 89263127-26ff-4ff8-b6a8-146b53fca6a9 with FMK hash: 7ef015cccdf61a7b (171415 bytes)
📥 Decrypting 82ba2767-f3c7-4191-b7b9-842a1171640e with FMK hash: 7ef015cccdf61a7b (597257 bytes)
```

**Observations:**
- ✅ FMK hash is CONSISTENT across all decrypt attempts: `7ef015cccdf61a7b`
- ✅ Photos are downloading (network works)
- ✅ File sizes look correct (171KB, 597KB - reasonable for images)
- ✅ Encryption format correct (IV: 12 bytes, MAC: 16 bytes)
- ❌ MAC verification FAILS on 100% of photos tested

---

## 🔍 Root Cause Analysis

### Hypothesis 1: Photos Encrypted with DIFFERENT FMK ⭐ **MOST LIKELY**
**Evidence:**
- Current FMK hash: `7ef015cccdf61a7b`
- All decrypt attempts with this FMK fail MAC verification
- MAC failure means the decryption key doesn't match encryption key

**Possible Scenarios:**
1. Photos were uploaded from **web app** with a different FMK
2. FMK was **regenerated** at some point, orphaning old photos
3. User switched **Google accounts** (different FMK per account)
4. Photos were uploaded **before** encryption was fully implemented

**Verification Steps:**
- [ ] Check when these photos were uploaded (createdAt timestamp)
- [ ] Check if user has multiple Google accounts
- [ ] Check if FMK exists in Google Drive AppData
- [ ] Try uploading a FRESH photo and see if it decrypts

---

### Hypothesis 2: Photo UUID Mismatch
**Evidence:**
- UUID extraction regex: `(?:photos|albums)/.+/([^/.]+)(?:\\.enc)?`
- URLs have structure: `photos/{authorId}/{photoUuid}.enc`

**Test:**
Upload URL path: `photos/TWOUGOCyc9RI7ONIFeUxCoH7TqF3/89263127-26ff-4ff8-b6a8-146b53fca6a9.enc`  
Download URL: `...googleapis.com/.../photos%2FTWOUGOCyc9RI7ONIFeUxCoH7TqF3%2F89263127-26ff-4ff8-b6a8-146b53fca6a9.enc?...`

Extracted UUID at upload: `89263127-26ff-4ff8-b6a8-146b53fca6a9`  
Extracted UUID at download: `89263127-26ff-4ff8-b6a8-146b53fca6a9`

✅ **UUIDs match** - Not the issue

---

### Hypothesis 3: Web vs Mobile Encryption Format Mismatch
**Mobile Format:**
```
[IV: 12 bytes] + [Ciphertext] + [MAC: 16 bytes]
```

**Need to verify web format:**
- [ ] Check web encryption implementation
- [ ] Confirm byte order
- [ ] Confirm IV/MAC sizes
- [ ] Test cross-platform encryption

---

## 🎯 Recommended Actions

### **IMMEDIATE: Test Fresh Upload/Download**

**Objective:** Determine if NEW photos encrypt/decrypt correctly

**Steps:**
1. Create a NEW test album
2. Upload ONE small photo (< 500KB)
3. Monitor logs for upload FMK hash
4. Navigate away and back
5. Monitor logs for download FMK hash
6. Check if decryption succeeds

**Expected Outcomes:**
- ✅ **If SUCCESS:** Current encryption works, issue is with LEGACY data → proceed to Data Migration
- ❌ **If FAIL with same FMK hash:** Encryption implementation has a bug → proceed to Debug Encryption
- ❌ **If FAIL with different FMK hash:** FMK not persisting → proceed to Fix FMK Persistence

---

### **PHASE 2: Validate Web Compatibility**

**Objective:** Ensure mobile can decrypt web-encrypted photos and vice versa

**Steps:**
1. Find/create web encryption service code
2. Encrypt test image on web with known FMK
3. Export encrypted bytes + FMK + UUID
4. Import to mobile, attempt decrypt
5. Reverse: encrypt on mobile, decrypt on web

**Deliverable:** Cross-platform compatibility confirmed or fixes identified

---

### **PHASE 3: Data Migration Strategy**

**If legacy photos are truly unrecoverable:**

#### Option A: Re-upload Workflow
```
1. Mark all existing .enc photos as "legacy/unreadable"
2. Provide UI: "This photo needs to be re-uploaded for security"
3. User downloads original from backup
4. User re-uploads with current encryption
```

#### Option B: Dual-Key Support (Complex)
```
1. Store OLD FMK alongside NEW FMK
2. Try NEW FMK first, fallback to OLD FMK
3. Background job: re-encrypt old photos with NEW FMK
4. Remove OLD FMK after migration complete
```

#### Option C: Accept Loss (If no backups)
```
1. Mark legacy photos as "corrupted"
2. Hide from UI
3. Focus on ensuring NEW uploads work
```

---

## 📊 Current System Health

| Component | Status | Notes |
|-----------|--------|-------|
| Firebase Auth | ✅ Working | User logged in |
| Firestore Connectivity | ✅ Working | No more DNS errors |
| Firebase Storage | ✅ Working | Photos downloading |
| FMK Persistence | ✅ Working | Consistent hash |
| Encryption Format | ✅ Working | Correct structure |
| Isolate Workers | ✅ Working | No messenger errors |
| Decryption Logic | ⚠️ Failing | MAC verification |
| Cross-platform Compat | ❓ Unknown | Needs testing |

---

## 🔧 Next Developer Actions

### Before proceeding, answer these questions:

1. **Were these photos uploaded from the web app or mobile?**
   - If web: We need to validate web encryption format
   - If mobile: Check if encryption was working when they were uploaded

2. **When were these photos uploaded?**
   - Check Firestore `createdAt` timestamps
   - Compare to when encryption was implemented

3. **Does the user have access to original unencrypted photos?**
   - If yes: Can re-upload
   - If no: Data may be lost

4. **Does FMK exist in Google Drive App Data?**
   - Check user's Google Drive → App Data folder
   - If `fmk.key` exists: Verify it matches current FMK
   - If missing: FMK may have been regenerated

---

## 🚀 Immediate Test Protocol

**Run this test NOW to diagnose:**

```
1. Open app
2. Navigate to an album
3. Tap "Add Photos"
4. Select ONE small test image
5. Upload it
6. Watch logs for: "📤 Uploading photos with FMK hash: XXXXXXXX"
7. Note the hash
8. Wait for upload to complete
9. Scroll to see the new photo
10. Tap to view full screen
11. Watch logs for: "📥 Decrypting... with FMK hash: XXXXXXXX"
12. Check if hash MATCHES step 6
13. Check if "✅ Decryption successful" appears
```

**Report back:**
- Upload FMK hash: `________________`
- Download FMK hash: `________________`
- Match? ☐ Yes ☐ No
- Decryption result: ☐ Success ☐ MAC Failure ☐ Other error

---

**Created by:** Automated Diagnostic System  
**For:** Issue #ENCRYPTION-001  
**Priority:** 🔴 HIGH
