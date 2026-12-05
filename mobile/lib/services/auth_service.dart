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
      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        provider.addScope('email');
        provider.addScope('profile');
        final userCredential = await _auth.signInWithPopup(provider);
        if (userCredential.user != null) {
          await _updateUserDocument(
            userCredential.user!,
            userCredential.user!.displayName,
          );
        }
        notifyListeners();
        return userCredential;
      }

      // Trigger the authentication flow (mobile)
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

  // Backup a specific family key to Drive manually (e.g., on creation)
  Future<void> backupFamilyKey(String familyId, Uint8List key) async {
    // Only works if signed in with Google
    if (await _googleSignIn.isSignedIn()) {
      await _encryptionService.syncFMKToDrive(_googleSignIn, familyId, key);
    }
  }

  Future<void> _handleFMKSync() async {
    const defaultFamilyId = 'primary_family'; // simplified for single-family MVP
    
    // Check if we have a key for the family locally
    final localFMK = await _encryptionService.getFMK(defaultFamilyId);
    
    if (localFMK == null) {
      // Try to fetch from Google Drive AppData
      final driveFMK = await _encryptionService.fetchFMKFromDrive(_googleSignIn, defaultFamilyId);
      
      if (driveFMK != null) {
        // Restore found key locally
        await _encryptionService.saveFMK(defaultFamilyId, driveFMK);
      } else {
        // Not found in Drive either, generate new key
        final newFMK = await _encryptionService.generateFMK();
        
        // Save locally and sync to Drive
        await _encryptionService.saveFMK(defaultFamilyId, newFMK);
        await _encryptionService.syncFMKToDrive(_googleSignIn, defaultFamilyId, newFMK);
      }
    } else {
      // Local key exists, ensure it's backed up to Drive (lazy sync)
      await _encryptionService.syncFMKToDrive(_googleSignIn, defaultFamilyId, localFMK);
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
    notifyListeners();
  }
}
