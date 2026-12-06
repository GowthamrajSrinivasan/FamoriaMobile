import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../models/memory.dart';
import 'encryption_service.dart';
import 'package:uuid/uuid.dart';

class MemoryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final EncryptionService _encryptionService = EncryptionService();
  final _uuid = const Uuid();

  String generateId(String collection) {
    return _firestore.collection(collection).doc().id;
  }

  Future<void> createMemory(Memory memory) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User must be logged in to create a memory');
    }

    final fmk = await _encryptionService.getFMK(memory.familyGroupId);
    if (fmk == null) throw Exception('Encryption key missing');

    // Encrypt metadata
    final postKey = await _encryptionService.derivePostKey(fmk, memory.id);
    
    // Prepare metadata for encryption
    final metadataMap = {
      'title': memory.title,
      'description': memory.description,
      'location': memory.location,
      'tags': memory.tags,
    };

    // Encrypt using the new separate-fields approach
    final encryptedData = await _encryptionService.encryptMetadata(metadataMap, postKey);

    final Map<String, dynamic> data = memory.toMap();
    
    // Remove plaintext fields from top level to ensure privacy
    data.remove('title');
    data.remove('description');
    data.remove('location');
    data.remove('tags');
    
    // Add encrypted fields
    data.addAll(encryptedData);
    data['isEncrypted'] = true; 

    final batch = _firestore.batch();
    batch.set(_firestore.collection('posts').doc(memory.id), data);
    batch.update(_firestore.collection('albums').doc(memory.albumId), {
      'photoCount': FieldValue.increment(memory.photoUrls.length),
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
    await batch.commit();
  }

  Future<Memory> _decryptMemory(DocumentSnapshot doc, Uint8List? fallbackFmk) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    data['isPost'] = true;

    final String? memoryFamilyId = data['familyGroupId'] as String?;
    final Uint8List? fmk = memoryFamilyId != null
        ? (await _encryptionService.getFMK(memoryFamilyId)) ?? fallbackFmk
        : fallbackFmk;

    // If not encrypted or no key, return as is (legacy support)
    if (data['isEncrypted'] != true || fmk == null) {
      return Memory.fromMap(doc.id, data);
    }
    
    try {
      final postKey = await _encryptionService.derivePostKey(fmk, doc.id);
      
      // Check for new metadata format
      if (data.containsKey('encryptedMetadata') && 
          data.containsKey('metadataIv') && 
          data.containsKey('metadataAuthTag')) {
            
        final decryptedMap = await _encryptionService.decryptMetadata(
          data['encryptedMetadata'],
          data['metadataIv'],
          data['metadataAuthTag'],
          postKey,
        );
        
        // Merge decrypted fields back into data
        data.addAll(decryptedMap);
        
      } else {
        // Fallback to legacy individual field decryption
        final decryptedTitle = await _encryptionService.decryptString(data['title'], postKey, contextId: doc.id);
        final decryptedDescription = await _encryptionService.decryptString(data['description'], postKey, contextId: doc.id);
        final decryptedLocation = await _encryptionService.decryptString(data['location'], postKey, contextId: doc.id);
        
        List<String> decryptedTags = [];
        if (data['tags'] is List) {
          for (final tag in data['tags']) {
            decryptedTags.add(await _encryptionService.decryptString(tag, postKey, contextId: doc.id));
          }
        }
        
        data['title'] = decryptedTitle;
        data['description'] = decryptedDescription;
        data['location'] = decryptedLocation;
        data['tags'] = decryptedTags;
      }
      
      return Memory.fromMap(doc.id, data);
    } catch (e) {
      debugPrint('Failed to decrypt memory ${doc.id}: $e');
      // Return with raw (encrypted) data if decryption fails, so app doesn't crash
      return Memory.fromMap(doc.id, data);
    }
  }

  Stream<List<Memory>> getMemoriesStream({String? albumId, String? familyId}) {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    if (albumId != null) {
      final query = _firestore
          .collection('posts')
          .where('albumId', isEqualTo: albumId)
          .orderBy('createdAt', descending: true);
      return _decryptQuerySnapshots(query, familyId);
    }

    if (familyId == null || familyId.isEmpty) {
      final query = _firestore
          .collection('posts')
          .where('authorId', isEqualTo: user.uid)
          .orderBy('createdAt', descending: true);
      return _decryptQuerySnapshots(query, null);
    }

    // When a family is active, include both memories tagged with that family
    // and personal/legacy memories authored by the user without a familyGroupId.
    final familyQuery = _firestore
        .collection('posts')
        .where('familyGroupId', isEqualTo: familyId)
        .orderBy('createdAt', descending: true);
    final authorQuery = _firestore
        .collection('posts')
        .where('authorId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true);

    late StreamController<List<Memory>> controller;
    StreamSubscription<List<Memory>>? familySub;
    StreamSubscription<List<Memory>>? authorSub;
    List<Memory> familyMemories = const [];
    List<Memory> authorMemories = const [];
    bool familyReady = false;
    bool authorReady = false;

    void emitCombined() {
      if (!familyReady && !authorReady) return;
      final merged = <String, Memory>{};
      for (final m in familyMemories) {
        merged[m.id] = m;
      }
      for (final m in authorMemories) {
        if (m.familyGroupId == null ||
            m.familyGroupId!.isEmpty ||
            m.familyGroupId == familyId) {
          merged.putIfAbsent(m.id, () => m);
        }
      }
      final list = merged.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (!controller.isClosed) {
        controller.add(list);
      }
    }

    controller = StreamController<List<Memory>>(
      onListen: () {
        familySub = _decryptQuerySnapshots(familyQuery, familyId).listen(
          (items) {
            familyMemories = items;
            familyReady = true;
            emitCombined();
          },
          onError: (e) {
            debugPrint('Family memories stream error: $e');
            familyReady = true;
            emitCombined();
          },
        );
        authorSub = _decryptQuerySnapshots(authorQuery, familyId).listen(
          (items) {
            authorMemories = items;
            authorReady = true;
            emitCombined();
          },
          onError: (e) {
            debugPrint('Author memories stream error: $e');
            authorReady = true;
            emitCombined();
          },
        );
      },
      onCancel: () async {
        await familySub?.cancel();
        await authorSub?.cancel();
      },
    );

    return controller.stream;
  }

  Stream<List<Memory>> _decryptQuerySnapshots(Query query, String? familyId) {
    return query.snapshots().asyncMap((snapshot) async {
      final fmk = await _encryptionService.getFMK(familyId);
      final futures = snapshot.docs.map((doc) => _decryptMemory(doc, fmk));
      return Future.wait(futures);
    });
  }

  Future<Memory> getMemory(String memoryId) async {
    // 1. Direct fetch
    var doc = await _firestore.collection('posts').doc(memoryId).get();
    
    // 2. Fallback query if not found
    if (!doc.exists || doc.data() == null) {
      final query = await _firestore.collection('posts')
          .where('id', isEqualTo: memoryId)
          .limit(1)
          .get();
      
      if (query.docs.isEmpty) {
        throw Exception('Memory not found: $memoryId');
      }
      doc = query.docs.first;
    }

    final fmk = await _encryptionService.getFMK();
    return _decryptMemory(doc, fmk);
  }

  Stream<Memory> getMemoryStream(String memoryId) {
    return _firestore.collection('posts').doc(memoryId).snapshots().asyncMap((doc) async {
      final fmk = await _encryptionService.getFMK();
      return _decryptMemory(doc, fmk);
    });
  }

  Future<List<String>> uploadPhotos(
    String albumId,
    List<File> photos, {
    String? familyId,
    Function(double)? onBatchProgress,
  }) async {
    final fmk = await _encryptionService.getFMK(familyId);
    if (fmk == null) throw Exception('Encryption key missing');

    final List<String> urls = [];
    final int totalBytes = photos.fold(0, (sum, f) => sum + f.lengthSync());
    int uploadedBytes = 0;

    for (var i = 0; i < photos.length; i++) {
      final file = photos[i];
      final photoId = _uuid.v4(); // Generate unique photo ID
      final path = 'albums/$albumId/photos/$photoId.enc';
      
      final fileBytes = await file.readAsBytes();

      // Encrypt
      final photoKey = await _encryptionService.derivePhotoKey(fmk, photoId);
      final encryptedBytes = await _encryptionService.encrypt(fileBytes, photoKey);

      // Upload
      final ref = _storage.ref().child(path);
      final metadata = SettableMetadata(
        contentType: 'application/octet-stream',
        customMetadata: {'originalName': file.path.split('/').last},
      );
      
      final task = ref.putData(encryptedBytes, metadata);
      
      // Monitor task progress if needed, for now just await completion
      await task;
      
      final url = await ref.getDownloadURL();
      urls.add(url);

      uploadedBytes += fileBytes.length;
      if (onBatchProgress != null && totalBytes > 0) {
        onBatchProgress(uploadedBytes / totalBytes);
      }
    }

    return urls;
  }
}

// Top-level function for compute - handles both derivation and encryption
Future<Uint8List> _encryptAndDeriveTask(Map<String, dynamic> params) async {
  final data = params['data'] as Uint8List;
  final fmk = params['fmk'] as Uint8List;
  final photoUuid = params['photoUuid'] as String;
  
  final encryptionService = EncryptionService();
  
  // 1. Derive key in background
  final photoKey = await encryptionService.derivePhotoKey(fmk, photoUuid);
  
  // 2. Encrypt in background
  return await encryptionService.encrypt(data, photoKey);
}
