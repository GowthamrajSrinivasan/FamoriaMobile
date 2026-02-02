# Encryption Format Analysis & Implementation Plan

## 1. Confirmed Protocols
Based on cross-referencing with the web application codebase, the following protocols are CONFIRMED and must be strictly followed.

### A. Key Derivation (HKDF-SHA256)
- **Algorithm**: HKDF using SHA-256
- **Hash/HMAC**: SHA-256
- **Output Length**: 32 bytes (256 bits)

#### For Photos (Blob Encryption)
- **Salt**: `famoria-photo-v1` (Fixed String, UTF-8 encoded)
- **Info**: `photoId` (The unique UUID of the photo, UTF-8 encoded)
- **Input Key**: Family Master Key (FMK)

#### For Metadata (Posts/Albums)
- **Salt**: `famoria-post-v1` (Fixed String, UTF-8 encoded, Assumed/Standardized)
- **Info**: `postId` (The document ID, UTF-8 encoded)
- **Input Key**: Family Master Key (FMK)

### B. Encryption Format (AES-GCM 256)

#### 1. File Encryption (Photos/Videos)
- **Location**: Firebase Storage (blobs)
- **Structure**: Combined Blob
  ```
  [0-11]  : IV (12 bytes)
  [12-N]  : Ciphertext + Auth Tag
  ```
- **Decryption**:
  - Read first 12 bytes as IV.
  - Read remaining bytes.
  - Split remaining bytes: Last 16 bytes are the Auth Tag.

#### 2. Metadata Encryption (Firestore)
- **Location**: Firestore Documents (`posts` collection)
- **Structure**: Split Fields (JSON Blob)
  - `encryptedMetadata`: Base64 encoded Ciphertext
  - `metadataIv`: Base64 encoded IV (12 bytes)
  - `metadataAuthTag`: Base64 encoded Auth Tag (16 bytes)
- **Payload**: A JSON object containing all sensitive fields:
  ```json
  {
    "title": "...",
    "description": "...",
    "location": "...",
    "tags": ["..."]
  }
  ```

## 2. Implementation Status (Mobile)

### Completed
- [x] **HKDF Logic**: Updated `EncryptionService` and `DecryptionManager` to use correct Salt/Info.
- [x] **File Decryption**: `DecryptionManager` correctly handles the `[IV][Data][Tag]` structure.
- [x] **Metadata Encryption**: `EncryptionService` now supports splitting Ciphertext/IV/Tag.
- [x] **Memory Creation**: `MemoryService.createMemory` now encrypts metadata into the new JSON format.
- [x] **Memory Decryption**: `MemoryService._decryptMemory` now handles the new JSON format (with fallback for legacy data).

### Verified Backend Config
- **Firestore Index**: `posts` collection index for `albumId` (ASC) + `createdAt` (DESC) exists.

## 3. Pending / Watchlist
- **"No Photos" Issue**: Ensure Firestore security rules or data inconsistencies aren't hiding photos. Debug logs added.
