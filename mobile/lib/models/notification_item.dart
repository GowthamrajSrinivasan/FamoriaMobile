class NotificationItem {
  final String? id;
  final String userId; // Recipient (Owner of the post)
  final String type; // 'like' or 'comment'
  final String actorId; // Who performed the action
  final String actorName;
  final String actorAvatar;
  final String message;
  final String photoId;
  final int createdAt;
  final bool isRead;

  NotificationItem({
    this.id,
    required this.userId,
    required this.type,
    required this.actorId,
    required this.actorName,
    required this.actorAvatar,
    required this.message,
    required this.photoId,
    required this.createdAt,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'type': type,
      'actorId': actorId,
      'actorName': actorName,
      'actorAvatar': actorAvatar,
      'message': message,
      'photoId': photoId,
      'createdAt': createdAt,
      'isRead': isRead,
    };
  }

  factory NotificationItem.fromMap(String id, Map<String, dynamic> map) {
    return NotificationItem(
      id: id,
      userId: map['userId'] ?? '',
      type: map['type'] ?? '',
      actorId: map['actorId'] ?? '',
      actorName: map['actorName'] ?? '',
      actorAvatar: map['actorAvatar'] ?? '',
      message: map['message'] ?? '',
      photoId: map['photoId'] ?? '',
      createdAt: map['createdAt'] ?? DateTime.now().millisecondsSinceEpoch,
      isRead: map['isRead'] ?? false,
    );
  }
}
