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
  final DateTime createdAt;
  final int updatedAt; // Timestamp in milliseconds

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
    required this.createdAt,
    required this.updatedAt,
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
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt,
    };
  }

  factory Album.fromMap(String id, Map<String, dynamic> map) {
    return Album(
      id: map['id'] ?? id,
      name: map['name'] ?? '',
      coverPhoto: map['coverPhoto'],
      description: map['description'] ?? '',
      createdBy: map['createdBy'] ?? '',
      userId: map['userId'] ?? '',
      masterKeyId: map['masterKeyId'] ?? 'FAMILY_MASTER_KEY',
      members: List<String>.from(map['members'] ?? []),
      photoCount: (map['photoCount'] as num?)?.toInt() ?? 0,
      privacy: map['privacy'] ?? 'family',
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
