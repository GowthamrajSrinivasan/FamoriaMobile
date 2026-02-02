import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:cryptography/cryptography.dart';
import 'encryption_service.dart';
import 'dart:isolate';

class DecryptJob {
  final Uint8List bytes;
  final Uint8List fmk;
  final String photoId;
  final SendPort replyPort;

  DecryptJob({
    required this.bytes,
    required this.fmk,
    required this.photoId,
    required this.replyPort,
  });
}

class DecryptionManager {
  static final DecryptionManager _instance = DecryptionManager._internal();
  factory DecryptionManager() => _instance;

  final EncryptionService _encryptionService = EncryptionService();
  
  // L1 Cache: Memory (Raw Bytes)
  final Map<String, Uint8List> _memoryCache = {};
  final List<String> _lruList = [];
  static const int _maxMemoryItems = 50;

  // Isolate Pool
  static const int _numWorkers = 3;
  final List<SendPort> _workers = [];
  int _nextWorker = 0;
  bool _initialized = false;

  DecryptionManager._internal();

  Future<void> init() async {
    if (_initialized) return;
    
    for (int i = 0; i < _numWorkers; i++) {
      final receivePort = ReceivePort();
      await Isolate.spawn(_workerEntryPoint, receivePort.sendPort);
      _workers.add(await receivePort.first as SendPort);
    }
    
    await _cleanupDiskCache();
    
    _initialized = true;
    debugPrint('DecryptionManager initialized with $_numWorkers workers');
  }

  Future<void> _cleanupDiskCache() async {
    try {
      final cacheDir = await getTemporaryDirectory();
      final files = cacheDir.listSync()
        .whereType<File>()
        .where((f) => f.path.contains('/decrypted_'))
        .toList();
      
      if (files.length > 50) { 
        // Simple LRU based on last modified time
        files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
        final toDelete = files.take(files.length - 30); // Keep 30
        for (var f in toDelete) {
          try {
            await f.delete();
          } catch (e) {
            debugPrint('Failed to delete cache file: ${f.path}');
          }
        }
      }
    } catch (e) {
      debugPrint('Disk cleanup failed: $e');
    }
  }

  Future<Uint8List> getDecryptedImage(String imageUrl, {bool forceDecrypt = false}) async {
    if (!_initialized) await init();

    final uri = Uri.parse(imageUrl);
    final path = uri.path;
    final decodedPath = Uri.decodeComponent(path);
    
    // Extract photoId - handles nested paths like albums/{id}/photos/{photoId}.enc
    final photoIdMatch = RegExp(r'(?:photos|albums)/.+/([^/.]+)(?:\.enc)?').firstMatch(decodedPath);
    
    if (photoIdMatch == null) {
      if (forceDecrypt) {
        throw Exception('Could not extract photoId from URL for mandatory decryption: $imageUrl');
      }
      return _fetchNormal(uri);
    }
    
    final photoId = photoIdMatch.group(1)!;
    final isEncryptedPath = decodedPath.endsWith('.enc');
    final isAlbumPath = decodedPath.contains('albums/');

    // Safety: Album covers in albums/ are typically unencrypted .jpg files.
    // If it's an album path but not an .enc file, skip decryption even if forceDecrypt is true.
    if (isAlbumPath && !isEncryptedPath) {
      return _fetchNormal(uri);
    }

    if (!isEncryptedPath && !forceDecrypt) {
      // Not an encrypted path and not forced, just fetch normally
      return _fetchNormal(uri);
    }

    // 1. Check L1 Memory Cache
    if (_memoryCache.containsKey(photoId)) {
      _updateLRU(photoId);
      return _memoryCache[photoId]!;
    }

    // 2. Check L2 Disk Cache
    final diskFile = await _getCacheFile(photoId);
    if (await diskFile.exists()) {
      final bytes = await diskFile.readAsBytes();
      _addToMemoryCache(photoId, bytes);
      return bytes;
    }

    // 3. Fetch, Decrypt, and Cache
    final response = await http.get(uri);
    if (response.statusCode != 200) throw Exception('Failed to fetch image');
    final encryptedBytes = response.bodyBytes;

    final fmk = await _encryptionService.getFMK();
    if (fmk == null) throw Exception('FMK missing');
    
    final fmkHash = await _encryptionService.getFMKHash();
    debugPrint('📥 Decrypting $photoId with FMK hash: $fmkHash (${encryptedBytes.length} bytes)');

    final decrypted = await _decryptInWorker(encryptedBytes, fmk, photoId);
    
    // Cache results
    _addToMemoryCache(photoId, decrypted);
    await diskFile.writeAsBytes(decrypted);
    
    return decrypted;
  }

  Future<Uint8List> _fetchNormal(Uri uri) async {
    final response = await http.get(uri);
    if (response.statusCode == 200) return response.bodyBytes;
    throw Exception('Failed to load image');
  }

  Future<Uint8List> _decryptInWorker(Uint8List bytes, Uint8List fmk, String photoId) async {
    final replyPort = ReceivePort();
    final worker = _workers[_nextWorker];
    _nextWorker = (_nextWorker + 1) % _numWorkers;

    worker.send(DecryptJob(
      bytes: bytes,
      fmk: fmk,
      photoId: photoId,
      replyPort: replyPort.sendPort,
    ));

    final result = await replyPort.first;
    if (result is Uint8List) return result;
    throw Exception('Decryption failed in worker: $result');
  }

  void _addToMemoryCache(String photoId, Uint8List bytes) {
    if (_memoryCache.length >= _maxMemoryItems) {
      final oldest = _lruList.removeAt(0);
      _memoryCache.remove(oldest);
    }
    _memoryCache[photoId] = bytes;
    _lruList.add(photoId);
  }

  void _updateLRU(String photoId) {
    _lruList.remove(photoId);
    _lruList.add(photoId);
  }

  Future<File> _getCacheFile(String photoId) async {
    final cacheDir = await getTemporaryDirectory();
    return File('${cacheDir.path}/decrypted_$photoId.bin');
  }

  Future<void> preDecrypt(List<String> urls) async {
    if (!_initialized) await init();
    for (final url in urls) {
      // getDecryptedImage will handle caching if not already cached
      getDecryptedImage(url).catchError((e) {
        debugPrint('Pre-decrypt failed: $url - $e');
        return Uint8List(0);
      });
    }
  }

  static void _workerEntryPoint(SendPort mainSendPort) {
    final receivePort = ReceivePort();
    mainSendPort.send(receivePort.sendPort);

    receivePort.listen((message) async {
      if (message is DecryptJob) {
        try {
          // Perform encryption directly in isolate without using EncryptionService
          // (which may have dependencies on Flutter services)
          final photoKey = await _deriveKeyInIsolate(message.fmk, message.photoId);
          final decrypted = await _decryptInIsolate(message.bytes, photoKey, message.photoId);
          message.replyPort.send(decrypted);
        } catch (e) {
          message.replyPort.send(e.toString());
        }
      }
    });
  }

  // Pure Dart key derivation (no Flutter dependencies)
  static Future<SecretKey> _deriveKeyInIsolate(Uint8List fmk, String photoUuid) async {
    final hkdf = Hkdf(
      hmac: Hmac.sha256(),
      outputLength: 32,
    );
    
    final salt = utf8.encode('famoria-photo-v1');
    
    return await hkdf.deriveKey(
      secretKey: SecretKey(fmk),
      nonce: salt,
      info: utf8.encode(photoUuid),
    );
  }

  // Pure Dart decryption (no Flutter dependencies)
  // FIXED: Compatible with Web Crypto API format
  static Future<Uint8List> _decryptInIsolate(Uint8List encryptedData, SecretKey secretKey, String photoId) async {
    if (encryptedData.length < 28) {
      throw Exception('Invalid encrypted data length: ${encryptedData.length} bytes');
    }

    final algorithm = AesGcm.with256bits();
    
    // Extract IV (first 12 bytes)
    final nonce = encryptedData.sublist(0, 12);
    
    // Web format: IV (12) + [Ciphertext + Auth Tag combined]
    // We need to extract MAC from the DATA portion, not total file
    final dataWithMac = encryptedData.sublist(12);
    
    // Last 16 bytes of DATA are the MAC/Auth Tag
    final cipherText = dataWithMac.sublist(0, dataWithMac.length - 16);
    final macBytes = dataWithMac.sublist(dataWithMac.length - 16);

    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );

    final decrypted = await algorithm.decrypt(
      secretBox,
      secretKey: secretKey,
    );

    return Uint8List.fromList(decrypted);
  }
}
