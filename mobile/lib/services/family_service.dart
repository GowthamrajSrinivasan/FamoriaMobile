import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/family.dart';
import 'encryption_service.dart';

class FamilyService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Deduplicates concurrent [ensureDefaultFamily] calls per user so rapid
  /// double-taps or parallel callers never create duplicate default families.
  static final Map<String, Future<String>> _inFlightDefaultFamily = {};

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

  Future<void> renameFamily(String familyId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    await _firestore.collection('families').doc(familyId).update({
      'name': trimmed,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Returns `true` if [uid] has already created a family (`createdBy == uid`).
  Future<bool> hasOwnedFamily(String uid) async {
    final owned = await _firestore
        .collection('families')
        .where('createdBy', isEqualTo: uid)
        .limit(1)
        .get();
    return owned.docs.isNotEmpty;
  }

  /// Ensures the signed-in user has an active family with an FMK, creating a
  /// default family automatically only if they don't own or belong to any yet.
  Future<String> ensureDefaultFamily() {
    final user = _auth.currentUser;
    if (user == null) {
      return Future.error(Exception('User must be logged in'));
    }

    final existingFuture = _inFlightDefaultFamily[user.uid];
    if (existingFuture != null) {
      return existingFuture;
    }

    final future = _ensureDefaultFamilyInternal(user).whenComplete(() {
      _inFlightDefaultFamily.remove(user.uid);
    });
    _inFlightDefaultFamily[user.uid] = future;
    return future;
  }

  Future<String> _ensureDefaultFamilyInternal(User user) async {
    final userRef = _firestore.collection('users').doc(user.uid);
    final userDoc = await userRef.get();
    final userData = userDoc.data() ?? {};

    final currentFamilyId = userData['currentFamilyId'] as String?;
    final encryptionService = EncryptionService();

    if (currentFamilyId != null && currentFamilyId.isNotEmpty) {
      if (!await encryptionService.hasFMK(currentFamilyId)) {
        final legacyKey = await encryptionService.getFMK('primary_family');
        final key = legacyKey ?? await encryptionService.generateFMK();
        await encryptionService.saveFMK(currentFamilyId, key);
      }
      return currentFamilyId;
    }

    // Prefer a family the user already created, then any family they belong to.
    final ownedFamilies = await _firestore
        .collection('families')
        .where('createdBy', isEqualTo: user.uid)
        .limit(1)
        .get();

    final existingDoc = ownedFamilies.docs.isNotEmpty
        ? ownedFamilies.docs.first
        : (await _firestore
                .collection('families')
                .where('memberIds', arrayContains: user.uid)
                .limit(1)
                .get())
            .docs
            .firstOrNull;

    if (existingDoc != null) {
      final existingId = existingDoc.id;
      await userRef.set({
        'families': FieldValue.arrayUnion([existingId]),
        'currentFamilyId': existingId,
      }, SetOptions(merge: true));
      if (!await encryptionService.hasFMK(existingId)) {
        final legacyKey = await encryptionService.getFMK('primary_family');
        final key = legacyKey ?? await encryptionService.generateFMK();
        await encryptionService.saveFMK(existingId, key);
      }
      return existingId;
    }

    final familyRef = _firestore.collection('families').doc();
    final newFamilyId = familyRef.id;
    final displayName = (userData['name'] as String?)?.trim();
    final familyName = (displayName != null && displayName.isNotEmpty)
        ? "$displayName's Family"
        : 'My Family';

    final family = Family(
      id: newFamilyId,
      name: familyName,
      createdBy: user.uid,
      members: {user.uid: 'admin'},
      description: 'Family Group',
      icon: '🏠',
    );
    await createFamily(family);

    final legacyKey = await encryptionService.getFMK('primary_family');
    final fmk = legacyKey ?? await encryptionService.generateFMK();
    await encryptionService.saveFMK(newFamilyId, fmk);

    await userRef.set({
      'families': FieldValue.arrayUnion([newFamilyId]),
      'currentFamilyId': newFamilyId,
    }, SetOptions(merge: true));

    return newFamilyId;
  }
}
