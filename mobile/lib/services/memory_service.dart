import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/memory.dart';

class MemoryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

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

  Future<List<String>> uploadPhotos(String memoryId, List<File> photos) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User must be logged in to upload photos');
    }

    List<String> urls = [];
    for (int i = 0; i < photos.length; i++) {
      final url = await uploadSinglePhoto(user.uid, photos[i]);
      urls.add(url);
    }
    return urls;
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

    Query query = _firestore.collection('posts')
        .where('authorId', isEqualTo: user.uid);
    
    if (albumId != null) {
      query = query.where('albumId', isEqualTo: albumId);
    }

    return query.snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Memory.fromMap(doc.id, doc.data() as Map<String, dynamic>);
      }).toList();
    });
  }
}
