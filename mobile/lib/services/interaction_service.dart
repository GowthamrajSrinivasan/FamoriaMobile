import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/comment.dart';
import 'notification_service.dart';

class InteractionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final NotificationService _notificationService = NotificationService();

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

    final commentsRef = _firestore.collection('posts').doc(memoryId).collection('comments');
    final parentRef = _firestore.collection('posts').doc(memoryId);

    final newComment = Comment(
      id: '', // Firestore will generate
      photoId: memoryId,
      userId: user.uid,
      userName: user.displayName ?? 'Anonymous',
      userAvatar: user.photoURL ?? '',
      text: text,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    // Batch write to ensure atomicity
    final batch = _firestore.batch();
    
    final newCommentDoc = commentsRef.doc();
    batch.set(newCommentDoc, newComment.toMap()..['id'] = newCommentDoc.id);
    
    batch.update(parentRef, {
      'commentsCount': FieldValue.increment(1)
    });

    await batch.commit();

    // Send notification
    await _notificationService.sendNotification(
      recipientId: postOwnerId,
      type: 'comment',
      photoId: memoryId,
      message: 'commented: $text',
    );
  }

  Stream<List<Comment>> getCommentsStream(String memoryId) {
    return _firestore
        .collection('posts')
        .doc(memoryId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => Comment.fromMap(doc.id, doc.data())).toList();
    });
  }
}
