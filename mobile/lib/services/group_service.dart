import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/group.dart';
import 'encryption_service.dart';
import 'family_service.dart';

class GroupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final EncryptionService _encryptionService = EncryptionService();

  /// Streams all groups the current user belongs to (as creator or member).
  Stream<List<Group>> getGroupsStream({String? familyId}) {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    Query<Map<String, dynamic>> query = _firestore
        .collection('groups')
        .where('members', arrayContains: user.uid);

    if (familyId != null && familyId.isNotEmpty) {
      query = query.where('familyId', isEqualTo: familyId);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => Group.fromMap(doc.id, doc.data()))
          .toList();
    });
  }

  Future<String> createGroup(
    String name,
    List<String> memberIds, {
    String? familyId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    final resolvedFamilyId = (familyId != null && familyId.isNotEmpty)
        ? familyId
        : await FamilyService().ensureDefaultFamily();

    final newGroupRef = _firestore.collection('groups').doc();
    final uniqueMembers = <String>{user.uid, ...memberIds}.toList();

    final group = Group(
      id: newGroupRef.id,
      name: name.trim(),
      familyId: resolvedFamilyId,
      members: uniqueMembers,
      admins: [user.uid],
      createdBy: user.uid,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    await newGroupRef.set(group.toMap());

    // Generate & store a Group Master Key scoped to this group ID
    final gmk = await _encryptionService.generateFMK();
    await _encryptionService.saveFMK(newGroupRef.id, gmk);

    return newGroupRef.id;
  }

  Future<void> renameGroup(String groupId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    await _firestore.collection('groups').doc(groupId).update({
      'name': trimmed,
    });
  }

  Future<void> deleteGroup(String groupId) async {
    await _firestore.collection('groups').doc(groupId).delete();
  }
}
