import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/group.dart';

class GroupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<List<Group>> getGroupsStream() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection('groups')
        .where('createdBy', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => Group.fromMap(doc.id, doc.data())).toList();
    });
  }

  Future<void> createGroup(String name, List<String> memberIds) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final newGroupRef = _firestore.collection('groups').doc();
    
    final group = Group(
      id: newGroupRef.id,
      name: name,
      members: memberIds,
      createdBy: user.uid,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    await newGroupRef.set(group.toMap());
  }
}
