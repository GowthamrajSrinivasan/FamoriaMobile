import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/album.dart';

class AlbumService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<void> createAlbum(Album album) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User must be logged in to create an album');
    }

    // We use the ID provided by the model or generate one if empty
    final String albumId = album.id.isEmpty 
        ? _firestore.collection('albums').doc().id 
        : album.id;

    await _firestore.collection('albums').doc(albumId).set(album.toMap());
  }

  Future<void> updateAlbum(Album album) async {
    await _firestore.collection('albums').doc(album.id).update(album.toMap());
  }

  Future<Album> getAlbum(String albumId) async {
    // 1. Direct fetch
    var doc = await _firestore.collection('albums').doc(albumId).get();
    
    // 2. Fallback query if not found (handles ID mismatch/migrations)
    if (!doc.exists || doc.data() == null) {
      final query = await _firestore.collection('albums')
          .where('id', isEqualTo: albumId)
          .limit(1)
          .get();
      
      if (query.docs.isEmpty) {
        throw Exception('Album not found: $albumId');
      }
      doc = query.docs.first;
    }

    return Album.fromMap(doc.id, doc.data()!);
  }

  Future<void> updateAlbumCover(String albumId, String imageUrl) async {
    await _firestore.collection('albums').doc(albumId).update({
      'coverPhoto': imageUrl,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<String> uploadAlbumCover(String albumId, File imageFile) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User must be logged in to upload a cover');
    }

    final String path = 'albums/$albumId/cover_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = _storage.ref().child(path);
    
    await ref.putFile(imageFile);
    return await ref.getDownloadURL();
  }

  Stream<List<Album>> getAlbumsStream() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection('albums')
        .where('members', arrayContains: user.uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Album.fromMap(doc.id, doc.data());
      }).toList();
    });
  }
}
