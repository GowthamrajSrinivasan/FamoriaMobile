import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/family.dart';

class FamilyService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<List<Family>> getFamiliesStream() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    // Since we are using a Map for members, 'arrayContains' won't work simply.
    // However, Firestore allows querying map keys or using a separate array for querying.
    // OPTION A: Keep a separate 'memberIds' array for querying (Best Practice).
    // OPTION B: Rely on 'members.<uid>' != null (Requires index per user, bad).
    // OPTION C: Fetch all? No.
    // FIX: We should maintain a 'memberIds' array field in the document for querying, 
    // even if we store roles in a Map. 
    // BUT the Web Plan defined 'families' collection without 'memberIds' explicitly mentioned, 
    // usually in Firestore 'members' as a Map requires a workaround for "Get my families".
    // 
    // Let's assume for now we use the 'members' map keys. 
    // "where('members.$uid', isNotEqualTo: null)" 
    // This is possible but requires composite indexes potentially.
    //
    // ALTERNATIVE: The Web Plan might imply standard querying. 
    // A robust way: `where('memberIds', arrayContains: user.uid)`.
    // I will add `memberIds` to the Family model save logic but querying 
    // might fail if not present.
    // 
    // Let's stick to what we had: `where('members', arrayContains: user.uid)` is what we *did* have.
    // If 'members' is now a Map, that query fails.
    //
    // Code adaptation: I will assume the document ALSO has a 'memberIds' array or 
    // we query keys. Actually, querying keys is hard.
    // Let's assume the Web Plan meant `members` as an object, and we should just add 
    // a `memberIds` array for easy querying.
    
    return _firestore
        .collection('families')
        .where('memberIds', arrayContains: user.uid) 
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => Family.fromMap(doc.id, doc.data())).toList();
    });
  }

  Future<void> createFamily(Family family) async {
    final data = family.toMap();
    // Add memberIds for querying
    data['memberIds'] = family.members.keys.toList();
    data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();
    
    await _firestore.collection('families').doc(family.id).set(data);
  }

  Future<void> updateFamily(Family family) async {
     final data = family.toMap();
     data['memberIds'] = family.members.keys.toList();
     data['updatedAt'] = FieldValue.serverTimestamp();
     await _firestore.collection('families').doc(family.id).update(data);
  }

  Future<void> deleteFamily(String familyId) async {
    await _firestore.collection('families').doc(familyId).delete();
  }
}
