import 'package:cloud_firestore/cloud_firestore.dart';

class Memory {
  final String id;
  final String albumId;
  final String title;
  final String location;
  final String date;
  final String description;
  final List<String> photoUrls;
  final List<String> tags;
  final DateTime createdAt;
  final String createdBy;
  final String authorId;
  final String? familyGroupId;
  final bool isPost;
  final List<String> likes;
  final Map<String, String> reactions;
  final int commentsCount;

  Memory({
    required this.id,
    required this.albumId,
    required this.title,
    required this.location,
    required this.date,
    required this.description,
    required this.photoUrls,
    required this.tags,
    required this.createdAt,
    required this.createdBy,
    required this.authorId,
    this.familyGroupId,
    this.isPost = false,
    this.likes = const [],
    this.reactions = const {},
    this.commentsCount = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'albumId': albumId,
      'title': title,
      'location': location,
      'date': date,
      'description': description,
      'photoUrls': photoUrls,
      'tags': tags,
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
      'authorId': authorId,
      'familyGroupId': familyGroupId,
      'likes': likes,
      'reactions': reactions,
      'commentsCount': commentsCount,
    };
  }

  factory Memory.fromMap(String id, Map<String, dynamic> map) {
    // Handle createdAt which might be Timestamp or int or missing
    DateTime createdAtDate;
    final dynamic rawCreatedAt = map['createdAt'];
    if (rawCreatedAt is Timestamp) {
      createdAtDate = rawCreatedAt.toDate();
    } else if (rawCreatedAt is int) {
      createdAtDate = DateTime.fromMillisecondsSinceEpoch(rawCreatedAt);
    } else {
      createdAtDate = DateTime.now();
    }

    // Handle photoUrls which might be under 'images' or 'urls'
    final List<String> photoUrls = List<String>.from(
      map['photoUrls'] ?? map['images'] ?? map['urls'] ?? []
    );

    // Schema Alignment: Web uses 'caption', Mobile uses 'title'.
    // We map 'caption' (web) -> 'title' (mobile)
    final String titleText = map['caption'] ?? map['title'] ?? map['name'] ?? '';

    // Parse reactions map safely
    final Map<String, String> parsedReactions = {};
    final rawReactions = map['reactions'];
    if (rawReactions is Map) {
      rawReactions.forEach((key, value) {
        if (key is String && value is String && value.isNotEmpty) {
          parsedReactions[key] = value;
        }
      });
    }

    return Memory(
      id: map['id'] ?? id,
      albumId: map['albumId'] ?? '',
      title: titleText, 
      location: map['location'] ?? '',
      date: map['date'] ?? '',
      description: map['description'] ?? '',
      photoUrls: photoUrls,
      tags: List<String>.from(map['tags'] ?? map['keywords'] ?? []),
      createdAt: createdAtDate,
      createdBy: map['createdBy'] ?? map['authorId'] ?? map['userId'] ?? '',
      authorId: map['authorId'] ?? map['userId'] ?? map['createdBy'] ?? '',
      familyGroupId: map['familyGroupId'],
      isPost: map['isPost'] ?? false,
      likes: List<String>.from(map['likes'] ?? []),
      reactions: parsedReactions,
      commentsCount: (map['commentsCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// Combines explicit [reactions] with legacy [likes] (mapped to '❤️').
  Map<String, String> get effectiveReactions {
    final combined = Map<String, String>.from(reactions);
    for (final uid in likes) {
      combined.putIfAbsent(uid, () => '❤️');
    }
    return combined;
  }

  String? reactionForUser(String uid) => effectiveReactions[uid];

  int get totalReactionsCount => effectiveReactions.length;
}
