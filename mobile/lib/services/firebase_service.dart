import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<Map<String, dynamic>> checkConnection() async {
    try {
      // 1. Check/Implement Authentication first, as rules require it
      User? user = _auth.currentUser;
      if (user == null) {
        debugPrint('No current user, attempting anonymous sign-in...');
        await _auth.signInAnonymously();
        user = _auth.currentUser;
      }

      // 2. Attempt to fetch data from 'users' collection
      final QuerySnapshot snapshot = await _firestore.collection('users').limit(1).get(
        const GetOptions(source: Source.serverAndCache)
      );
      
      return {
        'success': true,
        'message': 'Successfully connected and authenticated!',
        'userId': user?.uid,
        'count': snapshot.docs.length,
        'projectId': _firestore.app.options.projectId,
      };
    } catch (e) {
      // Differentiate between PERMISSION_DENIED and other errors
      String errorMsg = e.toString();
      bool isPermissionError = errorMsg.contains('permission-denied') || errorMsg.contains('PERMISSION_DENIED');
      bool isAuthDisabled = errorMsg.contains('admin-restricted-operation');
      
      return {
        'success': isPermissionError || isAuthDisabled, // Both indicate a successful project connection
        'message': isAuthDisabled
            ? 'Connected! But Anonymous Auth is disabled in Firebase Console.'
            : (isPermissionError 
                ? 'Connected! But access denied by rules (Auth required).' 
                : 'Failed to connect: $e'),
        'isPermissionError': isPermissionError,
        'isAuthDisabled': isAuthDisabled,
        'projectId': _firestore.app.options.projectId,
      };
    }
  }

  Stream<QuerySnapshot> getUsersStream() {
    return _firestore.collection('users').snapshots();
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
