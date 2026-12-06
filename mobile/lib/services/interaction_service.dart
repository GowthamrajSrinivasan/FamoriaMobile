import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/comment.dart';
import '../models/reaction_catalog.dart';
import 'notification_service.dart';
import 'encryption_service.dart';
import 'user_service.dart';

class InteractionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final NotificationService _notificationService = NotificationService();
  final EncryptionService _encryptionService = EncryptionService();
  final UserService _userService = UserService();

  Future<String?> _getPostFamilyId(String memoryId) async {
    try {
      final postDoc = await _firestore.collection('posts').doc(memoryId).get();
      return postDoc.data()?['familyGroupId'] as String?;
    } catch (_) {
      return null;
    }
  }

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

  Future<void> setReaction({
    required String memoryId,
    required String postOwnerId,
    required String? reaction,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    final docRef = _firestore.collection('posts').doc(memoryId);

    if (reaction == null || reaction.isEmpty) {
      await docRef.update({
        'reactions.${user.uid}': FieldValue.delete(),
        'likes': FieldValue.arrayRemove([user.uid]),
      });
    } else {
      final updates = <String, dynamic>{
        'reactions.${user.uid}': reaction,
      };
      if (reaction == '❤️') {
        updates['likes'] = FieldValue.arrayUnion([user.uid]);
      } else {
        updates['likes'] = FieldValue.arrayRemove([user.uid]);
      }
      await docRef.update(updates);

      await _notificationService.sendNotification(
        recipientId: postOwnerId,
        type: 'like',
        photoId: memoryId,
        message: 'reacted ${ReactionCatalog.displayLabel(reaction)} to your memory',
      );
    }
  }

  Future<void> addComment({
    required String memoryId,
    required String postOwnerId,
    required String text,
    String? familyId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    final resolvedFamilyId = familyId ?? await _getPostFamilyId(memoryId);
    final fmk = await _encryptionService.getFMK(resolvedFamilyId);
    if (fmk == null) throw Exception('Encryption key missing');

    final postKey = await _encryptionService.derivePostKey(fmk, memoryId);
    final encryptedText = await _encryptionService.encryptString(text, postKey);

    final userProfile = await _userService.getUserProfile(user.uid);
    final userName = (userProfile?.name.isNotEmpty == true)
        ? userProfile!.name
        : (user.displayName?.isNotEmpty == true ? user.displayName! : 'Anonymous');
    final userAvatar = (userProfile?.photoUrl?.isNotEmpty == true)
        ? userProfile!.photoUrl!
        : (user.photoURL ?? '');

    final commentsRef = _firestore.collection('posts').doc(memoryId).collection('comments');
    final parentRef = _firestore.collection('posts').doc(memoryId);

    final newComment = Comment(
      id: '', // Firestore will generate
      photoId: memoryId,
      userId: user.uid,
      userName: userName,
      userAvatar: userAvatar,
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

  Future<void> deleteComment({
    required String memoryId,
    required String commentId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    final commentRef = _firestore
        .collection('posts')
        .doc(memoryId)
        .collection('comments')
        .doc(commentId);
    final parentRef = _firestore.collection('posts').doc(memoryId);

    final batch = _firestore.batch();
    batch.delete(commentRef);
    batch.update(parentRef, {
      'commentsCount': FieldValue.increment(-1),
    });
    await batch.commit();
  }

  Future<void> toggleCommentLike({
    required String memoryId,
    required String commentId,
    required bool isCurrentlyLiked,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    final commentRef = _firestore
        .collection('posts')
        .doc(memoryId)
        .collection('comments')
        .doc(commentId);

    await commentRef.update({
      'likes': isCurrentlyLiked
          ? FieldValue.arrayRemove([user.uid])
          : FieldValue.arrayUnion([user.uid]),
    });
  }

  Stream<List<Comment>> getCommentsStream(String memoryId, {String? familyId}) {
    return _firestore
        .collection('posts')
        .doc(memoryId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
      final resolvedFamilyId = familyId ?? await _getPostFamilyId(memoryId);
      final fmk = await _encryptionService.getFMK(resolvedFamilyId);
      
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
           debugPrint('Error decrypting comment ${doc.id}: $e');
           return Comment.fromMap(doc.id, data);
         }
      });
      
      return Future.wait(futures);
    });
  }
}
