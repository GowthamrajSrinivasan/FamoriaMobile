import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:cryptography/cryptography.dart';

/// Deep diagnostic of decryption failure
/// This will help us understand WHERE the mismatch is
void main() async {
  print('🔍 DEEP ENCRYPTION DIAGNOSTIC\n');
  
  // Test photo that's failing
  const photoUuid = '89263127-26ff-4ff8-b6a8-146b53fca6a9';
  const testUrl = 'https://firebasestorage.googleapis.com/v0/b/famoria-app.firebasestorage.app/o/photos%2FTWOUGOCyc9RI7ONIFeUxCoH7TqF3%2F$photoUuid.enc?alt=media&token=8bc3934b-5083-4c09-acbf-5bb419d661d2';
  
  // The current FMK hash from logs: 7ef015cccdf61a7b
  // We need the actual FMK bytes - this is a placeholder
  // YOU NEED TO GET THE REAL FMK from secure storage
  print('⚠️  WARNING: Using placeholder FMK for testing');
  print('   You need to export the REAL FMK from the app for this test\n');
  
  final placeholderFMK = Uint8List(32); // All zeros - REPLACE THIS
  
  print('Step 1: Download encrypted file');
  final response = await http.get(Uri.parse(testUrl));
  if (response.statusCode != 200) {
    print('❌ Download failed: ${response.statusCode}');
    return;
  }
  final encryptedBytes = response.bodyBytes;
  print('✅ Downloaded ${encryptedBytes.length} bytes\n');
  
  print('Step 2: Extract components');
  final iv = encryptedBytes.sublist(0, 12);
  final dataWithMac = encryptedBytes.sublist(12);
  final ciphertext = dataWithMac.sublist(0, dataWithMac.length - 16);
  final mac = dataWithMac.sublist(dataWithMac.length - 16);
  
  print('   IV: ${_hex(iv)}');
  print('   Ciphertext: ${ciphertext.length} bytes');
  print('   MAC: ${_hex(mac)}\n');
  
  print('Step 3: Derive photo key');
  final photoKey = await _deriveKey(placeholderFMK, photoUuid);
  final keyBytes = await photoKey.extractBytes();
  print('   Photo UUID: $photoUuid');
  print('   Derived key: ${_hex(Uint8List.fromList(keyBytes))}\n');
  
  print('Step 4: Attempt decryption');
  try {
    final algorithm = AesGcm.with256bits();
    final secretBox = SecretBox(
      ciphertext,
      nonce: iv,
      mac: Mac(mac),
    );
    
    final decrypted = await algorithm.decrypt(
      secretBox,
      secretKey: photoKey,
    );
    
    print('✅ DECRYPTION SUCCESSFUL!');
    print('   Decrypted ${decrypted.length} bytes');
    
    // Check if it's a valid image
    final bytes = Uint8List.fromList(decrypted);
    if (bytes.length > 4) {
      if (bytes[0] == 0xFF && bytes[1] == 0xD8) {
        print('   File type: JPEG ✅');
      } else if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
        print('   File type: PNG ✅');
      } else {
        print('   File type: Unknown (first bytes: ${_hex(bytes.sublist(0, 4))})');
      }
    }
  } on SecretBoxAuthenticationError catch (e) {
    print('❌ MAC VERIFICATION FAILED');
    print('   Error: $e\n');
    
    print('🔍 Possible Causes:');
    print('   1. FMK is different (photo encrypted with different key)');
    print('      → Check if you have multiple FMKs or if FMK was regenerated');
    print('');
    print('   2. Photo UUID mismatch');
    print('      → Verify UUID extraction is correct');
    print('      → Current UUID: $photoUuid');
    print('');
    print('   3. Key derivation parameters mismatch');
    print('      → Salt: Should be "famoria-photo-v1"');
    print('      → HKDF: Should use SHA-256');
    print('');
    print('   4. File was encrypted on web with different settings');
    print('      → Check web encryption implementation');
  } catch (e) {
    print('❌ DECRYPTION ERROR: $e');
  }
  
  print('\n' + '=' * 70);
  print('NEXT STEPS:');
  print('=' * 70);
  print('1. Export the REAL FMK from the app');
  print('   - Add this to encryption_service.dart:');
  print('');
  print('   Future<void> debugExportFMK() async {');
  print('     final fmk = await getFMK();');
  print('     if (fmk != null) {');
  print('       debugPrint("FMK_BASE64: \${base64Encode(fmk)}");');
  print('     }');
  print('   }');
  print('');
  print('2. Call it once in the app and copy the FMK_BASE64 output');
  print('');
  print('3. Update this test with the real FMK:');
  print('   final realFMK = base64Decode("PASTE_HERE");');
  print('');
  print('4. Run this test again');
  print('');
  print('If decryption SUCCEEDS with real FMK:');
  print('  → The implementation is correct, just using placeholder key');
  print('');
  print('If decryption FAILS with real FMK:');
  print('  → Photo was encrypted with a DIFFERENT key');
  print('  → Need to check when/how this photo was uploaded');
}

Future<SecretKey> _deriveKey(Uint8List fmk, String photoUuid) async {
  final hkdf = Hkdf(
    hmac: Hmac.sha256(),
    outputLength: 32,
  );
  
  final salt = utf8.encode('famoria-photo-v1');
  final info = utf8.encode(photoUuid);
  
  return await hkdf.deriveKey(
    secretKey: SecretKey(fmk),
    nonce: salt,
    info: info,
  );
}

String _hex(Uint8List bytes) {
  return bytes.take(16).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
}
