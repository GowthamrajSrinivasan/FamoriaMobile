import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

/// Test tool to inspect encrypted file format
/// Run: dart run lib/test_encryption_format.dart
void main() async {
  // Test with one of the failing photos
  const testUrl = 'https://firebasestorage.googleapis.com/v0/b/famoria-app.firebasestorage.app/o/photos%2FTWOUGOCyc9RI7ONIFeUxCoH7TqF3%2F89263127-26ff-4ff8-b6a8-146b53fca6a9.enc?alt=media&token=8bc3934b-5083-4c09-acbf-5bb419d661d2';
  
  print('Downloading encrypted file...');
  final response = await http.get(Uri.parse(testUrl));
  
  if (response.statusCode != 200) {
    print('❌ Failed to download: ${response.statusCode}');
    return;
  }
  
 final bytes = response.bodyBytes;
  
  print('\n📊 File Analysis:');
  print('Total bytes: ${bytes.length}');
  print('');
  
  if (bytes.length < 28) {
    print('❌ File too short (< 28 bytes)');
    return;
  }
  
  // Extract components (CURRENT mobile logic - WRONG)
  final ivWrong = bytes.sublist(0, 12);
  final macWrong = bytes.sublist(bytes.length - 16);
  final cipherWrong = bytes.sublist(12, bytes.length - 16);
  
  print('❌ CURRENT (WRONG) Extraction:');
  print('   IV (first 12): ${_hexString(ivWrong)}');
  print('   MAC (last 16 from total): ${_hexString(macWrong)}');
  print('   Ciphertext length: ${cipherWrong.length}');
  print('');
  
  // Extract components (CORRECTED logic)
  final iv = bytes.sublist(0, 12);
  final dataWithMac = bytes.sublist(12);
  final cipher = dataWithMac.sublist(0, dataWithMac.length - 16);
  final mac = dataWithMac.sublist(dataWithMac.length - 16);
  
  print('✅ CORRECTED Extraction:');
  print('   IV (first 12): ${_hexString(iv)}');
  print('   Data + MAC length: ${dataWithMac.length}');
  print('   Ciphertext length: ${cipher.length}');
  print('   MAC (last 16 from data): ${_hexString(mac)}');
  print('');
  
  print('🔍 Comparison:');
  print('   IVs match: ${_arrayEquals(ivWrong, iv)}');
  print('   MACs match: ${_arrayEquals(macWrong, mac)}');
  print('   MAC difference: ${(macWrong[0] ^ mac[0])} (first byte XOR)');
  print('');
  
  // Check if the formats are actually different
  if (!_arrayEquals(macWrong, mac)) {
    print('⚠️  MAC bytes are DIFFERENT between old and new extraction methods!');
    print('   This confirms the format fix was needed.');
  } else {
    print('🤔 MAC bytes are the SAME - the issue might be elsewhere');
  }
  
  // Look for JPEG/PNG headers (in case file is not actually encrypted)
  print('');
  print('🔍 File Type Detection:');
  if (bytes.length > 4) {
    if (bytes[12] == 0xFF && bytes[13] == 0xD8 && bytes[14] == 0xFF) {
      print('   ⚠️  Looks like JPEG after IV (FF D8 FF...)');
      print('   File might NOT be encrypted, just has .enc extension');
    } else if (bytes[12] == 0x89 && bytes[13] == 0x50 && bytes[14] == 0x4E && bytes[15] == 0x47) {
      print('   ⚠️  Looks like PNG after IV (89 50 4E 47...)');
      print('   File might NOT be encrypted, just has .enc extension');
    } else {
      print('   ✅ No recognizable image headers - appears to be encrypted');
    }
  }
}

String _hexString(Uint8List bytes) {
  return bytes.take(8).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
}

bool _arrayEquals(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
