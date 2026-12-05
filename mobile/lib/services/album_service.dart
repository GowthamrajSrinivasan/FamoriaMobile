import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../models/album.dart';
import 'encryption_service.dart';

class AlbumService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  final EncryptionService _encryptionService = EncryptionService();

  Future<void> createAlbum(Album album) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User must be logged in to create an album');
    }

    // We use the ID provided by the model or generate one if empty
    final String albumId = album.id.isEmpty 
        ? _firestore.collection('albums').doc().id 
        : album.id;
        
    final fmk = await _encryptionService.getFMK(album.familyGroupId);
    
    // Default to unencrypted if no FMK (or handle error appropriately)
    if (fmk == null) {
       await _firestore.collection('albums').doc(albumId).set(album.toMap());
       return;
    }

    // 1. Prepare metadata
    final metadata = {
      'name': album.name,
      'description': album.description,
      'category': album.category,
    };
    
    // 2. Derive key & Encrypt
    final albumKey = await _encryptionService.deriveItemKey(fmk, albumId);
    final encryptedData = await _encryptionService.encryptMetadata(metadata, albumKey);
    
    // 3. Construct payload (remove plaintext)
    final data = album.toMap();
    data.remove('name');
    data.remove('description');
    data.addAll(encryptedData);
    data['isEncrypted'] = true;

    await _firestore.collection('albums').doc(albumId).set(data);
  }

  Future<void> updateAlbum(Album album) async {
    final fmk = await _encryptionService.getFMK(album.familyGroupId);
    if (fmk != null) {
       final albumKey = await _encryptionService.deriveItemKey(fmk, album.id);
       final metadata = {
          'name': album.name,
          'description': album.description,
          'category': album.category,
       };
       final encryptedData = await _encryptionService.encryptMetadata(metadata, albumKey);
       
       final data = album.toMap();
       data.remove('name');
       data.remove('description');
       data.addAll(encryptedData);
       data['isEncrypted'] = true;
       
       await _firestore.collection('albums').doc(album.id).update(data);
    } else {
       await _firestore.collection('albums').doc(album.id).update(album.toMap());
    }
  }

  Future<Album> _decryptAlbum(DocumentSnapshot doc, Uint8List? fallbackFmk) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final String? albumFamilyId = data['familyGroupId'] as String?;
    final Uint8List? fmk = albumFamilyId != null
        ? (await _encryptionService.getFMK(albumFamilyId)) ?? fallbackFmk
        : fallbackFmk;

    if (fmk == null || data['isEncrypted'] != true) {
      return Album.fromMap(doc.id, data);
    }
    
    try {
      final albumKey = await _encryptionService.deriveItemKey(fmk, doc.id);
      
      if (data.containsKey('encryptedMetadata') && 
          data.containsKey('metadataIv')) {
            
        final decryptedMap = await _encryptionService.decryptMetadata(
          data['encryptedMetadata'],
          data['metadataIv'],
          data['metadataAuthTag'] ?? '', // Tag might be appended or separate
          albumKey,
        );
        
        data.addAll(decryptedMap);
        // Map back to model fields if needed (e.g. if JSON used different keys)
        if (decryptedMap.containsKey('name')) data['name'] = decryptedMap['name'];
        if (decryptedMap.containsKey('description')) data['description'] = decryptedMap['description'];
      }
      
      return Album.fromMap(doc.id, data);
    } catch (e) {
      debugPrint('Error decrypting album ${doc.id}: $e');
      // Return un-decrypted (likely empty/untitled) rather than crashing
      return Album.fromMap(doc.id, data);
    }
  }

  Future<Album> getAlbum(String albumId) async {
    // 1. Direct fetch
    var doc = await _firestore.collection('albums').doc(albumId).get();
    
    // 2. Fallback query if not found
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

    final fmk = await _encryptionService.getFMK();
    return _decryptAlbum(doc, fmk);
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
        .snapshots()
        .asyncMap((snapshot) async {
          final fmk = await _encryptionService.getFMK();
          final futures = snapshot.docs.map((doc) => _decryptAlbum(doc, fmk));
          return Future.wait(futures);
    });
  }
}
