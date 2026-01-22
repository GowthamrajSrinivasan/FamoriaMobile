import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'encryption_service.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: '827033947234-fmitsk15emtf2noq1t27nfep01dtcs4v.apps.googleusercontent.com',
    scopes: [
      drive.DriveApi.driveAppdataScope,
      'email',
      'profile',
    ],
  );
  final EncryptionService _encryptionService = EncryptionService();

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Sign in with Google
  Future<UserCredential> signInWithGoogle() async {
    try {
      // Trigger the authentication flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) throw Exception('Google Sign-In cancelled');

      // Obtain the auth details from the request
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // Create a new credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Once signed in, return the UserCredential
      final userCredential = await _auth.signInWithCredential(credential);

      // Create/Update user document in Firestore
      if (userCredential.user != null) {
        await _updateUserDocument(userCredential.user!, googleUser.displayName);
        // Handle FMK Retrieval/Sync
        await _handleFMKSync();
      }

      notifyListeners();
      return userCredential;
    } catch (e) {
      rethrow;
    }
  }

  // Sign in with email & password
  Future<UserCredential> signInWithEmailAndPassword(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      notifyListeners();
      return credential;
    } catch (e) {
      rethrow;
    }
  }

  // Sign up with email & password
  Future<UserCredential> signUpWithEmailAndPassword({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Create user document in Firestore
      if (credential.user != null) {
        await _updateUserDocument(credential.user!, name);
      }

      notifyListeners();
      return credential;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> _updateUserDocument(User user, String? name) async {
    await _firestore.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'email': user.email,
      'name': name ?? user.displayName,
      'photoUrl': user.photoURL,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _handleFMKSync() async {
    final localFMK = await _encryptionService.getFMK();
    if (localFMK == null) {
      // Try to fetch from Google Drive AppData
      final driveFMK = await _encryptionService.fetchFMKFromDrive(_googleSignIn);
      if (driveFMK != null) {
        await _encryptionService.saveFMK(driveFMK);
      } else {
        // Not found in Drive, generate new and save
        final newFMK = await _encryptionService.generateFMK();
        await _encryptionService.saveFMK(newFMK);
        // Sync to Google Drive AppData
        await _encryptionService.syncFMKToDrive(_googleSignIn, newFMK);
      }
    } else {
      // Local exists, ensure it's synced to Drive (lazy sync)
      // In a real app, you might want a more robust sync check
      await _encryptionService.syncFMKToDrive(_googleSignIn, localFMK);
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
    notifyListeners();
  }
}
