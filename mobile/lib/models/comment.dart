import 'package:cloud_firestore/cloud_firestore.dart';

class Comment {
  final String id;
  final String photoId; // Parent document ID (Post/Photo/Video)
  final String userId;
  final String userName;
  final String userAvatar;
  final String text;
  final int createdAt;
  final int? updatedAt;
  final List<String> likes;

  Comment({
    required this.id,
    required this.photoId,
    required this.userId,
    required this.userName,
    required this.userAvatar,
    required this.text,
    required this.createdAt,
    this.updatedAt,
    this.likes = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'photoId': photoId,
      'userId': userId,
      'userName': userName,
      'userAvatar': userAvatar,
      'text': text,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'likes': likes,
    };
  }

  factory Comment.fromMap(String id, Map<String, dynamic> map) {
    return Comment(
      id: id,
      photoId: map['photoId'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? 'Anonymous',
      userAvatar: map['userAvatar'] ?? '',
      text: map['text'] ?? '',
      createdAt: map['createdAt'] ?? DateTime.now().millisecondsSinceEpoch,
      updatedAt: map['updatedAt'],
      likes: List<String>.from(map['likes'] ?? []),
    );
  }
}
