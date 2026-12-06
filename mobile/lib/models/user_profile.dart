import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String email;
  final String name;
  final String? photoUrl;
  final DateTime? updatedAt;
  final String? familyGroupId;
  final String? currentFamilyId;

  UserProfile({
    required this.uid,
    required this.email,
    required this.name,
    this.photoUrl,
    this.updatedAt,
    this.familyGroupId,
    this.currentFamilyId,
    this.familyIds = const [],
    this.groupIds = const [],
  });

  final List<String> familyIds;
  final List<String> groupIds;

  /// Returns the active family ID, preferring `currentFamilyId`, then
  /// `familyGroupId`, then the first entry in `familyIds`.
  String? get activeFamilyId {
    if (currentFamilyId != null && currentFamilyId!.isNotEmpty) {
      return currentFamilyId;
    }
    if (familyGroupId != null && familyGroupId!.isNotEmpty) {
      return familyGroupId;
    }
    if (familyIds.isNotEmpty) {
      return familyIds.first;
    }
    return null;
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'photoUrl': photoUrl,
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : FieldValue.serverTimestamp(),
      'familyGroupId': familyGroupId,
      'currentFamilyId': currentFamilyId,
      'families': familyIds, // Web alignment: Field is named 'families'
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    // Handle both 'families' (Web/Standard) and 'familyIds' (Legacy Mobile)
    // Handle both 'families' (Web/Standard) and 'familyIds' (Legacy Mobile)
    // Merge them to ensure no data loss if split across fields
    final Set<String> allFamilies = {};
    if (map['families'] != null) {
      allFamilies.addAll(List<String>.from(map['families']));
    }
    if (map['familyIds'] != null) {
      allFamilies.addAll(List<String>.from(map['familyIds']));
    }
    
    final List<String> families = allFamilies.toList();

    return UserProfile(
      uid: map['uid'] ?? '',
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      photoUrl: map['photoUrl'],
      updatedAt: map['updatedAt'] is Timestamp 
          ? (map['updatedAt'] as Timestamp).toDate() 
          : (map['updatedAt'] is String 
              ? DateTime.tryParse(map['updatedAt']) 
              : null),
      familyGroupId: map['familyGroupId'],
      currentFamilyId: map['currentFamilyId'],
      familyIds: families,
      groupIds: map['groups'] != null ? List<String>.from(map['groups']) : const [],
    );
  }
}
