import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/notification_item.dart';

class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> sendNotification({
    required String recipientId,
    required String type,
    required String photoId,
    required String message,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    // Do not notify yourself
    if (recipientId == currentUser.uid) return;

    final notification = NotificationItem(
      userId: recipientId,
      type: type,
      actorId: currentUser.uid,
      actorName: currentUser.displayName ?? 'Someone',
      actorAvatar: currentUser.photoURL ?? '',
      message: message,
      photoId: photoId,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    await _firestore.collection('notifications').add(notification.toMap());
  }
}
