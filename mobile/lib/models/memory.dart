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
    };
  }

  factory Memory.fromMap(String id, Map<String, dynamic> map) {
    return Memory(
      id: map['id'] ?? id,
      albumId: map['albumId'] ?? '',
      title: map['title'] ?? '',
      location: map['location'] ?? '',
      date: map['date'] ?? '',
      description: map['description'] ?? '',
      photoUrls: List<String>.from(map['photoUrls'] ?? []),
      tags: List<String>.from(map['tags'] ?? []),
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      createdBy: map['createdBy'] ?? '',
      authorId: map['authorId'] ?? map['userId'] ?? '',
    );
  }
}
