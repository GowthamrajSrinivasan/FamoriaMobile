import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/invitation.dart';
import 'encryption_service.dart';

class InvitationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final EncryptionService _encryptionService = EncryptionService();

  // Create a new invitation link
  Future<String> createInvitation({
    required String familyId,
    String? email, // Optional specific email
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    // Generate a new document reference to get the ID (Token)
    final docRef = _firestore.collection('invitations').doc();
    final token = docRef.id;

    final expirationDays = 7;
    final expiresAt = DateTime.now().add(Duration(days: expirationDays));

    final invitation = Invitation(
      id: token,
      invitedBy: user.uid,
      familyId: familyId,
      email: email ?? 'whatsapp-share',
      status: 'pending',
      createdAt: DateTime.now(),
      expiresAt: expiresAt,
    );

    await docRef.set(invitation.toMap());
    debugPrint('Created Invitation: $token for family: $familyId');

    return token;
  }

  // Generate the full shareable URL
  Future<String> generateShareLink({
    required String familyId,
    required String domain, // e.g., famoria.app or dynamic link domain
  }) async {
    // 1. Create Invitation
    final token = await createInvitation(familyId: familyId);

    // 2. Get Family Master Key
    final fmk = await _encryptionService.getFMK(familyId);
    if (fmk == null) {
      throw Exception('Family Master Key not found for family: $familyId');
    }
    final keyBase64 = base64Encode(fmk);

    // 3. Construct URL
    // Format: https://<domain>/join?t=<TOKEN>&f=<FAMILY_ID>#k=<KEY>
    final uri = Uri.https(domain, '/join', {
      't': token,
      'f': familyId,
    }); // key is NOT in query params

    // Append key as fragment
    return '${uri.toString()}#k=$keyBase64';
  }

  // Validate an invitation token
  Future<Invitation> validateInvitation(String token) async {
    final doc = await _firestore.collection('invitations').doc(token).get();
    
    if (!doc.exists) {
      throw Exception('Invitation not found');
    }

    final invitation = Invitation.fromMap(doc.id, doc.data()!);

    if (invitation.status != 'pending') {
      throw Exception('Invitation is no longer valid (Status: ${invitation.status})');
    }

    if (invitation.expiresAt.isBefore(DateTime.now())) {
      throw Exception('Invitation has expired');
    }

    return invitation;
  }

  // Accept an invitation
  Future<void> acceptInvitation({
    required String token,
    required String keyBase64,
    required String familyId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in to accept invitation');

    // 1. Validate again to be sure
    final invitation = await validateInvitation(token);
    if (invitation.familyId != familyId) {
      throw Exception('Invitation family ID mismatch');
    }

    // 2. Save the Family Master Key securely
    final fmk = base64Decode(keyBase64);
    await _encryptionService.saveFMK(familyId, fmk);

    // 3. Mark Invitation as Accepted
    await _firestore.collection('invitations').doc(token).update({
      'status': 'accepted',
      'acceptedBy': user.uid,
      'acceptedAt': FieldValue.serverTimestamp(),
    });

    // 4. Update User Profile
    await _firestore.collection('users').doc(user.uid).update({
      'families': FieldValue.arrayUnion([familyId]),
      'currentFamilyId': familyId, // Switch to joined family
    });

    // 5. Add user to family members list (using Map format)
    // 5. Add user to family members list (using Map format)
    // We update the members map: members.<uid> = 'member'
    // Also add to memberIds array for easier querying if we are maintaining it
    await _firestore.collection('families').doc(familyId).update({
      'members.${user.uid}': 'member',
      'memberIds': FieldValue.arrayUnion([user.uid])
    });

    debugPrint('Accepted invitation $token for family $familyId');
  }

  // Parse and handle a deep link URL
  Future<void> handleJoinLink(String url) async {
    final uri = Uri.parse(url);
    final token = uri.queryParameters['t'];
    final familyId = uri.queryParameters['f'];
    
    // Key might be in query (legacy/mobile-gen) OR fragment (web-gen)
    String? keyBase64 = uri.queryParameters['k'];
    
    if (keyBase64 == null && uri.fragment.isNotEmpty) {
      // Parse fragment: #k=KEY
      final fragmentParams = Uri.splitQueryString(uri.fragment);
      keyBase64 = fragmentParams['k'];
    }

    if (token == null || keyBase64 == null || familyId == null) {
      throw Exception('Invalid invitation link format');
    }

    await acceptInvitation(
      token: token,
      keyBase64: keyBase64,
      familyId: familyId,
    );
  }
}
