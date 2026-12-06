import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<UserProfile>> getUsersStream() {
    return _firestore.collection('users').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => UserProfile.fromMap(doc.data())).toList();
    });
  }

  Stream<List<UserProfile>> getUsersInFamiliesStream(List<String> familyIds) {
    if (familyIds.isEmpty) return Stream.value([]);
    
    // Limit to 10 for array-contains-any limitation
    // In a real app we might need to merge multiple queries, but for now we take the first 10
    final limitedIds = familyIds.length > 10 ? familyIds.sublist(0, 10) : familyIds;

    return _firestore
        .collection('users')
        .where('families', arrayContainsAny: limitedIds)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => UserProfile.fromMap(doc.data())).toList();
    }).handleError((e) {
      debugPrint('Error in getUsersInFamiliesStream: $e');
      return <UserProfile>[]; // Return empty list on error
    });
  }

  Stream<List<UserProfile>> getUsersInGroupsStream(List<String> groupIds) {
    if (groupIds.isEmpty) return Stream.value([]);

    final limitedIds = groupIds.length > 10 ? groupIds.sublist(0, 10) : groupIds;

    return _firestore
        .collection('users')
        .where('groups', arrayContainsAny: limitedIds)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => UserProfile.fromMap(doc.data())).toList();
    }).handleError((e) {
      debugPrint('Error in getUsersInGroupsStream: $e');
      return <UserProfile>[];
    });
  }

  Future<UserProfile?> getUserProfile(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (doc.exists && doc.data() != null) {
      return UserProfile.fromMap(doc.data()!);
    }
    return null;
  }

  Future<void> updateUserProfile(UserProfile profile) async {
    await _firestore.collection('users').doc(profile.uid).set(profile.toMap(), SetOptions(merge: true));
  }
}
