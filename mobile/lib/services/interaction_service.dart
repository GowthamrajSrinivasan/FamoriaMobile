import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/comment.dart';
import 'notification_service.dart';
import 'encryption_service.dart';

class InteractionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final NotificationService _notificationService = NotificationService();
  final EncryptionService _encryptionService = EncryptionService();

  Future<void> toggleLike({
    required String memoryId,
    required String postOwnerId,
    required bool isCurrentlyLiked,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    final docRef = _firestore.collection('posts').doc(memoryId);

    if (isCurrentlyLiked) {
      // Unlike
      await docRef.update({
        'likes': FieldValue.arrayRemove([user.uid])
      });
    } else {
      // Like
      await docRef.update({
        'likes': FieldValue.arrayUnion([user.uid])
      });

      // Send notification
      await _notificationService.sendNotification(
        recipientId: postOwnerId,
        type: 'like',
        photoId: memoryId,
        message: 'liked your memory',
      );
    }
  }

  Future<void> addComment({
    required String memoryId,
    required String postOwnerId,
    required String text,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    final fmk = await _encryptionService.getFMK();
    if (fmk == null) throw Exception('Encryption key missing');

    final postKey = await _encryptionService.derivePostKey(fmk, memoryId);
    final encryptedText = await _encryptionService.encryptString(text, postKey);

    final commentsRef = _firestore.collection('posts').doc(memoryId).collection('comments');
    final parentRef = _firestore.collection('posts').doc(memoryId);

    final newComment = Comment(
      id: '', // Firestore will generate
      photoId: memoryId,
      userId: user.uid,
      userName: user.displayName ?? 'Anonymous',
      userAvatar: user.photoURL ?? '',
      text: encryptedText, // Store encrypted text
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    // Batch write to ensure atomicity
    final batch = _firestore.batch();
    
    final newCommentDoc = commentsRef.doc();
    final commentData = newComment.toMap()..['id'] = newCommentDoc.id;
    commentData['isEncrypted'] = true;

    batch.set(newCommentDoc, commentData);
    
    batch.update(parentRef, {
      'commentsCount': FieldValue.increment(1)
    });

    await batch.commit();

    // Send notification
    await _notificationService.sendNotification(
      recipientId: postOwnerId,
      type: 'comment',
      photoId: memoryId,
      message: 'commented on your memory', // Don't include raw text in notification if it's sensitive? Or keep it plain text here?
      // Usually notifications are pushed via cloud functions which might not have keys.
      // For now, I'll keep generic message to be safe.
    );
  }

  Stream<List<Comment>> getCommentsStream(String memoryId) {
    return _firestore
        .collection('posts')
        .doc(memoryId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
      final fmk = await _encryptionService.getFMK();
      
      // Decrypt all comments in parallel
      final futures = snapshot.docs.map((doc) async {
         final data = doc.data();
         
         if (data['isEncrypted'] != true || fmk == null) {
           return Comment.fromMap(doc.id, data);
         }
         
         try {
           final postKey = await _encryptionService.derivePostKey(fmk, memoryId);
           final decryptedText = await _encryptionService.decryptString(data['text'], postKey, contextId: doc.id);
           
           data['text'] = decryptedText;
           return Comment.fromMap(doc.id, data);
         } catch (e) {
           print('Error decrypting comment ${doc.id}: $e');
           return Comment.fromMap(doc.id, data);
         }
      });
      
      return Future.wait(futures);
    });
  }
}
