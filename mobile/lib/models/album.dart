import 'package:cloud_firestore/cloud_firestore.dart';

class Album {
  final String id;
  final String name;
  final String? coverPhoto;
  final String description;
  final String createdBy;
  final String userId;
  final String masterKeyId;
  final List<String> members;
  final int photoCount;
  final String privacy;
  final String category;
  final DateTime createdAt;
  final int updatedAt; // Timestamp in milliseconds
  final String? familyGroupId;

  Album({
    required this.id,
    required this.name,
    this.coverPhoto,
    this.description = '',
    required this.createdBy,
    required this.userId,
    this.masterKeyId = 'FAMILY_MASTER_KEY',
    required this.members,
    this.photoCount = 0,
    this.privacy = 'family',
    this.category = 'General',
    required this.createdAt,
    required this.updatedAt,
    this.familyGroupId,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'coverPhoto': coverPhoto,
      'description': description,
      'createdBy': createdBy,
      'userId': userId,
      'masterKeyId': masterKeyId,
      'members': members,
      'photoCount': photoCount,
      'privacy': privacy,
      'category': category,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt,
      'familyGroupId': familyGroupId,
    };
  }

  factory Album.fromMap(String id, Map<String, dynamic> map) {
    // Handle variants of author/id fields
    final String createdBy = map['createdBy'] ?? map['userId'] ?? map['authorId'] ?? '';
    final String userId = map['userId'] ?? map['createdBy'] ?? '';
    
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

    // Handle updatedAt which might be int or Timestamp or missing
    int updatedAtMs;
    final dynamic rawUpdatedAt = map['updatedAt'];
    if (rawUpdatedAt is int) {
      updatedAtMs = rawUpdatedAt;
    } else if (rawUpdatedAt is Timestamp) {
      updatedAtMs = rawUpdatedAt.millisecondsSinceEpoch;
    } else {
      updatedAtMs = createdAtDate.millisecondsSinceEpoch;
    }

    return Album(
      id: map['id'] ?? id,
      name: map['name'] ?? map['title'] ?? 'Untitled Album',
      coverPhoto: map['coverPhoto'] ?? map['imageUrl'],
      description: map['description'] ?? '',
      createdBy: createdBy,
      userId: userId,
      masterKeyId: map['masterKeyId'] ?? 'FAMILY_MASTER_KEY',
      members: List<String>.from(map['members'] ?? []),
      photoCount: (map['photoCount'] as num?)?.toInt() ?? 0,
      privacy: map['privacy'] ?? 'family',
      category: map['category'] ?? 'General',
      createdAt: createdAtDate,
      updatedAt: updatedAtMs,
      familyGroupId: map['familyGroupId'],
    );
  }
}
