import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/family.dart';
import '../models/invitation.dart';
import 'encryption_service.dart';
import 'pending_invite_storage.dart';

class InvitationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final EncryptionService _encryptionService = EncryptionService();

  // Create a new invitation link (admin-only)
  Future<String> createInvitation({
    required String familyId,
    String? groupId,
    String? email, // Optional specific email
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    // Verify family exists and user is an admin
    final familyDoc = await _firestore.collection('families').doc(familyId).get();
    if (!familyDoc.exists || familyDoc.data() == null) {
      throw Exception('Family not found');
    }
    final family = Family.fromMap(familyDoc.id, familyDoc.data()!);
    if (!family.isAdmin(user.uid)) {
      throw Exception('Only family admins can create invitations');
    }

    // Resolve inviter display name for the invite preview panel
    String inviterName = user.displayName?.trim() ?? '';
    if (inviterName.isEmpty) {
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      inviterName = (userDoc.data()?['name'] as String?)?.trim() ?? '';
    }
    if (inviterName.isEmpty) {
      inviterName = user.email?.split('@').first ?? 'A family member';
    }

    // Generate a new document reference to get the ID (Token)
    final docRef = _firestore.collection('invitations').doc();
    final token = docRef.id;

    final expirationDays = 7;
    final expiresAt = DateTime.now().add(Duration(days: expirationDays));

    final invitation = Invitation(
      id: token,
      invitedBy: user.uid,
      inviterName: inviterName,
      familyId: familyId,
      familyName: family.name,
      groupId: groupId,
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
    String? groupId,
    required String domain, // e.g., famoria-app.web.app
  }) async {
    // 1. Create Invitation
    final token = await createInvitation(familyId: familyId, groupId: groupId);

    // 2. Get Family Master Key
    final fmk = await _encryptionService.getFMK(familyId);
    if (fmk == null) {
      throw Exception('Family Master Key not found for family: $familyId');
    }
    final keyBase64 = base64UrlEncode(fmk);

    // 3. Construct URL
    // Format: https://<domain>/join?t=<TOKEN>&f=<FAMILY_ID>[&g=<GROUP_ID>]#k=<KEY>
    final queryParams = <String, String>{
      't': token,
      'f': familyId,
      if (groupId != null && groupId.isNotEmpty) 'g': groupId,
    };
    final uri = Uri.https(domain, '/join', queryParams); // key is NOT in query params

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
    String? groupId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in to accept invitation');

    // 1. Validate again to be sure
    final invitation = await validateInvitation(token);
    if (invitation.familyId != familyId) {
      throw Exception('Invitation family ID mismatch');
    }
    if (invitation.invitedBy == user.uid) {
      throw Exception('You cannot accept your own invitation');
    }

    // 2. Save the Family Master Key securely (supports standard & URL-safe base64)
    final normalizedKey = keyBase64
        .trim()
        .replaceAll(' ', '+')
        .replaceAll('-', '+')
        .replaceAll('_', '/');
    final fmk = base64Decode(base64.normalize(normalizedKey));
    await _encryptionService.saveFMK(familyId, fmk);

    // 3. Mark Invitation as Accepted
    await _firestore.collection('invitations').doc(token).update({
      'status': 'accepted',
      'acceptedBy': user.uid,
      'acceptedAt': FieldValue.serverTimestamp(),
    });

    // 4. Update User Profile
    await _firestore.collection('users').doc(user.uid).set({
      'families': FieldValue.arrayUnion([familyId]),
      'currentFamilyId': familyId, // Switch to joined family
    }, SetOptions(merge: true));

    // 5. Add user to family members list (using Map format)
    await _firestore.collection('families').doc(familyId).update({
      'members.${user.uid}': 'member',
      'memberIds': FieldValue.arrayUnion([user.uid])
    });

    // 6. If the invite targets a specific group, add user to that group as well
    final targetGroupId = (groupId != null && groupId.isNotEmpty)
        ? groupId
        : invitation.groupId;
    if (targetGroupId != null && targetGroupId.isNotEmpty) {
      try {
        await _firestore.collection('groups').doc(targetGroupId).update({
          'members': FieldValue.arrayUnion([user.uid]),
        });
      } catch (e) {
        debugPrint('Optional group join skipped for $targetGroupId: $e');
      }
    }

    debugPrint('Accepted invitation $token for family $familyId');
  }

  // Parse and handle a deep link URL
  Future<void> handleJoinLink(String url) async {
    final parsed = PendingInviteData.tryParseUri(Uri.parse(url));
    if (parsed == null) {
      throw Exception('Invalid invitation link format');
    }

    await acceptInvitation(
      token: parsed.token,
      keyBase64: parsed.keyBase64,
      familyId: parsed.familyId,
      groupId: parsed.groupId,
    );
  }
}
