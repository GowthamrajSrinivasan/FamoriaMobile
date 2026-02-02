import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart';
class EncryptionService {
  static final EncryptionService _instance = EncryptionService._internal();
  factory EncryptionService() => _instance;
  EncryptionService._internal();
  static const String _fmkKeyPrefix = 'family_master_key_'; // Changed to prefix for multi-family support
  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
  final _algorithm = AesGcm.with256bits();
  
  // Cache for derived item keys
  final Map<String, SecretKey> _keyCache = {};
  final Map<String, Uint8List> _cachedFMKs = {}; // Cache per family
  /// Generates a new 256-bit Family Master Key (FMK).
  Future<Uint8List> generateFMK() async {
    final random = Random.secure();
    final key = Uint8List(32);
    for (int i = 0; i < 32; i++) {
      key[i] = random.nextInt(256);
    }
    return key;
  }
  /// Saves the FMK to secure storage for a specific family.
  Future<void> saveFMK(String familyId, Uint8List fmk) async {
    await _storage.write(key: '$_fmkKeyPrefix$familyId', value: base64Encode(fmk));
    _cachedFMKs[familyId] = fmk;
  }
  /// Retrieves the FMK from secure storage for a specific family.
  /// If no familyId is provided, tries to fetch the legacy 'family_master_key' or the first available key.
  Future<Uint8List?> getFMK([String? familyId]) async {
    if (familyId != null) {
      if (_cachedFMKs.containsKey(familyId)) return _cachedFMKs[familyId];
      final encoded = await _storage.read(key: '$_fmkKeyPrefix$familyId');
      if (encoded != null) {
        final key = base64Decode(encoded);
        _cachedFMKs[familyId] = key;
        return key;
      }
    }
    
    // Fallback: Check for legacy key or return the first cached/stored key
    // This maintains backward compatibility for calls like _encryptionService.getFMK()
    if (_cachedFMKs.isNotEmpty) return _cachedFMKs.values.first;
    
    // Check legacy key
    final legacyEncoded = await _storage.read(key: 'family_master_key');
    if (legacyEncoded != null) {
      return base64Decode(legacyEncoded);
    }
    
    return null; 
  }

  /// Checks if FMK exists for family
  Future<bool> hasFMK([String? familyId]) async {
    final fmk = await getFMK(familyId);
    return fmk != null && fmk.length == 32;
  }

  /// Gets a hash of the current FMK for debugging purposes
  Future<String> getFMKHash([String? familyId]) async {
    final fmk = await getFMK(familyId);
    if (fmk == null) return 'NULL_FMK';
    final hash = await Sha256().hash(fmk);
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).take(8).join();
  }

  /// Helper to derive key with specific salt
  Future<SecretKey> _deriveKeyWithSalt(Uint8List fmk, String infoString, String saltString) async {
    // Unique cache key to prevent collisions between different salts for same ID
    final cacheKey = '$saltString:$infoString';
    
    if (_keyCache.containsKey(cacheKey)) {
      return _keyCache[cacheKey]!;
    }

    final hkdf = Hkdf(
      hmac: Hmac.sha256(),
      outputLength: 32,
    );
    
    final output = await hkdf.deriveKey(
      secretKey: SecretKey(fmk),
      nonce: utf8.encode(saltString),
      info: utf8.encode(infoString),
    );
    
    _keyCache[cacheKey] = output;
    return output;
  }

  /// Derives a Post-specific key (Salt: famoria-photo-v1) - UNIFIED
  /// Used for Memories/Posts metadata.
  Future<SecretKey> derivePostKey(Uint8List fmk, String postId) async {
    return _deriveKeyWithSalt(fmk, postId, 'famoria-photo-v1');
  }

  /// Derives a Photo-specific key (Salt: famoria-photo-v1)
  /// Used for Photo blobs and Album metadata.
  Future<SecretKey> derivePhotoKey(Uint8List fmk, String photoUuid) async {
    return _deriveKeyWithSalt(fmk, photoUuid, 'famoria-photo-v1');
  }
  
  /// Derives an Album-specific key (Salt: famoria-photo-v1)
  Future<SecretKey> deriveAlbumKey(Uint8List fmk, String albumId) async {
    return _deriveKeyWithSalt(fmk, albumId, 'famoria-photo-v1');
  }

  /// Generic/Legacy alias: Defaults to Photo/Album salt (famoria-photo-v1)
  /// Used by AlbumService.
  Future<SecretKey> deriveItemKey(Uint8List fmk, String itemId) async {
    return derivePhotoKey(fmk, itemId);
  }

  // ===========================================================================
  // METADATA ENCRYPTION (Detached format for Firestore)
  // ===========================================================================
  Future<Map<String, String>> encryptMetadata(Map<String, dynamic> metadata, SecretKey secretKey) async {
    final jsonString = jsonEncode(metadata);
    final data = utf8.encode(jsonString);
    
    final secretBox = await _algorithm.encrypt(
      data,
      secretKey: secretKey,
    );
    
    // Web App Compatibility: 
    // Web Crypto 'subtle.decrypt' often expects [Ciphertext + Tag].
    // We combine them here to ensure the Web App can decrypt 'encryptedMetadata' directly.
    final combinedCiphertext = Uint8List.fromList([
      ...secretBox.cipherText, 
      ...secretBox.mac.bytes
    ]);

    return {
      'encryptedMetadata': base64Encode(combinedCiphertext),
      'metadataIv': base64Encode(secretBox.nonce),
      'metadataAuthTag': base64Encode(secretBox.mac.bytes),
    };
  }

  Future<Map<String, dynamic>> decryptMetadata(
    String encryptedMetadataB64, 
    String ivB64, 
    String tagB64, 
    SecretKey secretKey,
  ) async {
    try {
      var cipherTextBytes = base64Decode(encryptedMetadataB64);
      final nonce = base64Decode(ivB64);
      final macBytes = base64Decode(tagB64);

      // Handle [Ciphertext + Tag] format (Web Compatibility)
      // If the stored ciphertext includes the tag at the end, we must strip it
      // so we don't treat the tag as part of the data.
      // We assume if length > 16 and specific tag logic matches, it's combined.
      // Simple heuristic: If we have an explicit tag (macBytes), and ciphertext ends with it?
      // Or just simply: 'cryptography' library expects PURE ciphertext.
      // If we saved it as Combined, we MUST slice it.
      
      if (cipherTextBytes.length > 16) {
         // Check if the last 16 bytes match the macBytes
         final potentialTag = cipherTextBytes.sublist(cipherTextBytes.length - 16);
         if (listEquals(potentialTag, macBytes)) {
           // It's combined! Strip the tag.
           cipherTextBytes = cipherTextBytes.sublist(0, cipherTextBytes.length - 16);
         }
      }

      final secretBox = SecretBox(
        cipherTextBytes,
        nonce: nonce,
        mac: Mac(macBytes),
      );

      final decryptedBytes = await _algorithm.decrypt(
        secretBox,
        secretKey: secretKey,
      );

      final jsonString = utf8.decode(decryptedBytes);
      return jsonDecode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('❌ Metadata decryption failed: $e');
      throw Exception('Failed to decrypt metadata');
    }
  }
  /// Encrypts a string (e.g. caption) and returns base64 encoded ciphertext
  Future<String> encryptString(String text, SecretKey secretKey) async {
    final data = utf8.encode(text);
    final encryptedBytes = await encrypt(Uint8List.fromList(data), secretKey);
    return base64Encode(encryptedBytes);
  }

  /// Decrypts a base64 encoded ciphertext string
  Future<String> decryptString(String? encryptedBase64, SecretKey secretKey, {String? contextId}) async {
    if (encryptedBase64 == null || encryptedBase64.isEmpty) return '';
    
    try {
      final encryptedBytes = base64Decode(encryptedBase64);
      final decryptedBytes = await decrypt(encryptedBytes, secretKey, photoId: contextId);
      return utf8.decode(decryptedBytes);
    } catch (e) {
      // Fallback: return the original string if it wasn't actually encrypted (backward compatibility)
      return encryptedBase64;
    }
  }

  /// Encrypts file data (Blob format: IV + Ciphertext + Tag)
  Future<Uint8List> encrypt(Uint8List data, SecretKey secretKey) async {
    final secretBox = await _algorithm.encrypt(
      data,
      secretKey: secretKey,
    );
    
    final result = BytesBuilder();
    result.add(secretBox.nonce); // 12 bytes
    result.add(secretBox.cipherText);
    result.add(secretBox.mac.bytes); // 16 bytes
    
    return result.toBytes();
  }

  /// Decrypts file data (Blob format: IV + Ciphertext + Tag)
  Future<Uint8List> decrypt(Uint8List encryptedData, SecretKey secretKey, {String? photoId}) async {
    if (encryptedData.length < 28) {
      throw Exception('Invalid encrypted data length');
    }
    try {
      final nonce = encryptedData.sublist(0, 12);
      final dataWithMac = encryptedData.sublist(12);
      final cipherText = dataWithMac.sublist(0, dataWithMac.length - 16);
      final macBytes = dataWithMac.sublist(dataWithMac.length - 16);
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
      debugPrint('❌ Decryption failed for $photoId: $e');
      rethrow;
    }
  }

  // ===========================================================================
  // DRIVE SYNC (Fixed to match Web App JSON format)
  // ===========================================================================
  /// Syncs the FMK to Google Drive AppData in Web App compatible JSON format.
  /// Filename: family_key_{familyId}.json
  Future<void> syncFMKToDrive(GoogleSignIn googleSignIn, String familyId, Uint8List fmk) async {
    final client = await googleSignIn.authenticatedClient();
    if (client == null) throw Exception('User not authenticated');
    final driveApi = drive.DriveApi(client);
    final fileName = 'family_key_$familyId.json'; // MATCHES WEB APP
    // Create JSON content
    final jsonContent = jsonEncode({
      'version': 1,
      'familyId': familyId,
      'key': base64Encode(fmk), // Store as Base64 string
      'createdAt': DateTime.now().toIso8601String(),
      'platform': 'mobile_backup'
    });
    
    final contentBytes = utf8.encode(jsonContent);
    // Check if file exists
    final list = await driveApi.files.list(
      spaces: 'appDataFolder',
      q: "name = '$fileName' and trashed = false",
    );
    final media = drive.Media(
      Stream.value(contentBytes),
      contentBytes.length,
      contentType: 'application/json',
    );
    if (list.files != null && list.files!.isNotEmpty) {
      // Update existing
      final fileId = list.files!.first.id!;
      await driveApi.files.update(
        drive.File(),
        fileId,
        uploadMedia: media,
      );
    } else {
      // Create new
      final file = drive.File()
        ..name = fileName
        ..parents = ['appDataFolder'];
      await driveApi.files.create(
        file,
        uploadMedia: media,
      );
    }
    debugPrint('✅ Synced FMK to Drive: $fileName');
  }

  /// Fetches the FMK from Google Drive AppData (Parses JSON)
  Future<Uint8List?> fetchFMKFromDrive(GoogleSignIn googleSignIn, String familyId) async {
    final client = await googleSignIn.authenticatedClient();
    if (client == null) return null;
    final driveApi = drive.DriveApi(client);
    final fileName = 'family_key_$familyId.json'; // MATCHES WEB APP
    final list = await driveApi.files.list(
      spaces: 'appDataFolder',
      q: "name = '$fileName' and trashed = false",
    );
    if (list.files == null || list.files!.isEmpty) {
       debugPrint('⚠️ No FMK found in Drive for $fileName');
       return null;
    }
    final fileId = list.files!.first.id!;
    final response = await driveApi.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final chunks = await response.stream.toList();
    final bytes = chunks.expand((i) => i).toList();
    final jsonString = utf8.decode(bytes);
    
    try {
      final jsonMap = jsonDecode(jsonString);
      if (jsonMap is Map && jsonMap.containsKey('key')) {
        final keyBase64 = jsonMap['key'] as String;
        debugPrint('✅ Restored FMK from Drive JSON for $familyId');
        return base64Decode(keyBase64);
      }
    } catch (e) {
      debugPrint('❌ Failed to parse FMK JSON from Drive: $e');
    }
    return null;
  }
}
