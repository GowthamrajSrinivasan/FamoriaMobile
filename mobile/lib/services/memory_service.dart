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

    await _firestore.collection('posts').doc(memory.id).set(memory.toMap());
    
    // Also update the album's photoCount and updatedAt
    await _firestore.collection('albums').doc(memory.albumId).update({
      'photoCount': FieldValue.increment(memory.photoUrls.length),
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<String>> uploadPhotos(String memoryId, List<File> photos, {Function(double)? onBatchProgress}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User must be logged in to upload photos');
    }

    final fmk = await _encryptionService.getFMK();
    if (fmk == null) throw Exception('Encryption key missing');

    List<String> allUrls = [];
    int completedCount = 0;
    
    // Process in small batches to balance memory and speed
    const int batchSize = 3;
    
    for (int i = 0; i < photos.length; i += batchSize) {
      final end = (i + batchSize < photos.length) ? i + batchSize : photos.length;
      final batch = photos.sublist(i, end);
      
      List<Future<String>> batchTasks = [];
      
      for (var photo in batch) {
        final photoUuid = _uuid.v4();
        
        // 1. Read bytes
        final photoBytes = await photo.readAsBytes();
        
        // 2. Encrypt (serial within the batch to avoid CPU spikes)
        final encryptedBytes = await compute(_encryptAndDeriveTask, {
          'data': photoBytes,
          'fmk': fmk,
          'photoUuid': photoUuid,
        });

        // 3. Start upload (don't await here, allow batch parallelization)
        final uploadFuture = uploadSingleEncryptedPhoto(user.uid, photoUuid, encryptedBytes).then((url) {
          completedCount++;
          if (onBatchProgress != null) {
            onBatchProgress(completedCount / photos.length);
          }
          return url;
        });
        
        batchTasks.add(uploadFuture);
      }
      
      // Wait for the current batch of uploads to finish before starting next batch
      final batchUrls = await Future.wait(batchTasks);
      allUrls.addAll(batchUrls);
    }
    
    return allUrls;
  }

  Future<String> uploadSingleEncryptedPhoto(String authorId, String photoId, Uint8List data) async {
    final String path = 'photos/$authorId/$photoId.enc';
    final ref = _storage.ref().child(path);
    
    final uploadTask = ref.putData(data, SettableMetadata(contentType: 'application/octet-stream'));
    await uploadTask;
    return await ref.getDownloadURL();
  }

  Future<String> uploadSinglePhoto(String authorId, File photo, [Function(double)? onProgress]) async {
    final String path = 'photos/$authorId/photo_${DateTime.now().millisecondsSinceEpoch}_${photo.path.split('/').last}';
    final ref = _storage.ref().child(path);
    
    final uploadTask = ref.putFile(photo);
    
    if (onProgress != null) {
      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        final progress = snapshot.bytesTransferred / snapshot.totalBytes;
        onProgress(progress);
      });
    }

    await uploadTask;
    return await ref.getDownloadURL();
  }

  Stream<List<Memory>> getMemoriesStream({String? albumId}) {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    Query query;
    if (albumId != null) {
      // Use albumId + createdAt index (lines 35-48 in firestore.indexes.json)
      query = _firestore.collection('posts')
          .where('albumId', isEqualTo: albumId)
          .orderBy('createdAt', descending: true);
    } else {
      // Use authorId + createdAt index (lines 120-131 in firestore.indexes.json)
      // Note: We standardize on authorId for background-created posts
      query = _firestore.collection('posts')
          .where('authorId', isEqualTo: user.uid)
          .orderBy('createdAt', descending: true);
    }

    return query.snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        // Unified Type Discriminator: Memory/Post always true
        data['isPost'] = true;
        return Memory.fromMap(doc.id, data);
      }).toList();
    });
  }

  Future<Memory> getMemory(String memoryId) async {
    // 1. Direct fetch
    var doc = await _firestore.collection('posts').doc(memoryId).get();
    
    // 2. Fallback query if not found (handles ID mismatch/migrations)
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

    final data = doc.data() ?? {};
    data['isPost'] = true;
    return Memory.fromMap(doc.id, data);
  }

  Stream<Memory> getMemoryStream(String memoryId) {
    return _firestore.collection('posts').doc(memoryId).snapshots().map((doc) {
      final data = doc.data() ?? {};
      data['isPost'] = true;
      return Memory.fromMap(doc.id, data);
    });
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
