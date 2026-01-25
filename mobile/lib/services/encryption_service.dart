import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';

class EncryptionService {
  static const String _fmkKey = 'family_master_key';
  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  final _algorithm = AesGcm.with256bits();
  
  // Cache for derived photo keys to avoid repeating HKDF
  final Map<String, SecretKey> _keyCache = {};

  /// Generates a new 256-bit Family Master Key (FMK).
  Future<Uint8List> generateFMK() async {
    final random = Random.secure();
    final key = Uint8List(32);
    for (int i = 0; i < 32; i++) {
      key[i] = random.nextInt(256);
    }
    return key;
  }

  /// Saves the FMK to secure storage.
  Future<void> saveFMK(Uint8List fmk) async {
    await _storage.write(key: _fmkKey, value: base64Encode(fmk));
  }

  /// Retrieves the FMK from secure storage.
  Future<Uint8List?> getFMK() async {
    final encoded = await _storage.read(key: _fmkKey);
    if (encoded == null) return null;
    return base64Decode(encoded);
  }

  /// Derives a photo-specific key from the FMK and photo UUID using HKDF-SHA256.
  /// CRITICAL: Must use the same salt as the web app ('famoria-photo-v1')
  Future<SecretKey> derivePhotoKey(Uint8List fmk, String photoUuid) async {
    if (_keyCache.containsKey(photoUuid)) {
      return _keyCache[photoUuid]!;
    }

    final hkdf = Hkdf(
      hmac: Hmac.sha256(),
      outputLength: 32,
    );
    
    // CRITICAL: Use the same salt as the web app for cross-platform compatibility
    final salt = utf8.encode('famoria-photo-v1');
    
    final output = await hkdf.deriveKey(
      secretKey: SecretKey(fmk),
      nonce: salt,
      info: utf8.encode(photoUuid),
    );
    
    _keyCache[photoUuid] = output;
    return output;
  }

  /// Encrypts data using AES-GCM 256.
  /// Format: IV (12 bytes) + Ciphertext + Auth Tag (16 bytes)
  Future<Uint8List> encrypt(Uint8List data, SecretKey secretKey) async {
    final secretBox = await _algorithm.encrypt(
      data,
      secretKey: secretKey,
    );
    
    final result = BytesBuilder();
    result.add(secretBox.nonce);
    result.add(secretBox.cipherText);
    result.add(secretBox.mac.bytes);
    
    return result.toBytes();
  }

  /// Decrypts data using AES-GCM 256.
  Future<Uint8List> decrypt(Uint8List encryptedData, SecretKey secretKey) async {
    if (encryptedData.length < 28) { // 12 (IV) + 16 (Tag)
      throw Exception('Invalid encrypted data length');
    }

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
  }

  /// Syncs the FMK to Google Drive AppData.
  Future<void> syncFMKToDrive(GoogleSignIn googleSignIn, Uint8List fmk) async {
    final client = await googleSignIn.authenticatedClient();
    if (client == null) throw Exception('User not authenticated');

    final driveApi = drive.DriveApi(client);
    final fileName = 'fmk.key';

    // Check if file already exists
    final list = await driveApi.files.list(
      spaces: 'appDataFolder',
      q: "name = '$fileName'",
    );

    final media = drive.Media(
      Stream.value(fmk),
      fmk.length,
      contentType: 'application/octet-stream',
    );

    if (list.files != null && list.files!.isNotEmpty) {
      // Update existing file
      final fileId = list.files!.first.id!;
      await driveApi.files.update(
        drive.File(),
        fileId,
        uploadMedia: media,
      );
    } else {
      // Create new file
      final file = drive.File()
        ..name = fileName
        ..parents = ['appDataFolder'];
      await driveApi.files.create(
        file,
        uploadMedia: media,
      );
    }
  }

  /// Fetches the FMK from Google Drive AppData.
  Future<Uint8List?> fetchFMKFromDrive(GoogleSignIn googleSignIn) async {
    final client = await googleSignIn.authenticatedClient();
    if (client == null) return null;

    final driveApi = drive.DriveApi(client);
    final fileName = 'fmk.key';

    final list = await driveApi.files.list(
      spaces: 'appDataFolder',
      q: "name = '$fileName'",
    );

    if (list.files == null || list.files!.isEmpty) return null;

    final fileId = list.files!.first.id!;
    final response = await driveApi.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final chunks = await response.stream.toList();
    final bytes = chunks.expand((i) => i).toList();
    return Uint8List.fromList(bytes);
  }
}
