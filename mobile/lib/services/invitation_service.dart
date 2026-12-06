import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/family.dart';
import '../models/group.dart';
import '../models/invitation.dart';
import 'encryption_service.dart';
import 'pending_invite_storage.dart';

class InvitationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final EncryptionService _encryptionService = EncryptionService();

  /// Creates a new invitation token.
  /// Prefer [groupId] (group-level invite with parent family metadata).
  Future<String> createInvitation({
    String? groupId,
    String? familyId,
    String? email,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User must be logged in');

    String resolvedFamilyId = familyId ?? '';
    String resolvedFamilyName = '';
    String? resolvedGroupId =
        (groupId != null && groupId.isNotEmpty) ? groupId : null;
    String resolvedGroupName = '';

    if (resolvedGroupId != null) {
      final groupDoc =
          await _firestore.collection('groups').doc(resolvedGroupId).get();
      if (!groupDoc.exists || groupDoc.data() == null) {
        throw Exception('Group not found');
      }
      final group = Group.fromMap(groupDoc.id, groupDoc.data()!);
      if (!group.isAdmin(user.uid)) {
        throw Exception('Only group admins can create invitations');
      }
      resolvedGroupName = group.name;
      if (resolvedFamilyId.isEmpty && group.familyId.isNotEmpty) {
        resolvedFamilyId = group.familyId;
      }
    } else if (resolvedFamilyId.isNotEmpty) {
      final familyDoc =
          await _firestore.collection('families').doc(resolvedFamilyId).get();
      if (!familyDoc.exists || familyDoc.data() == null) {
        throw Exception('Family not found');
      }
      final family = Family.fromMap(familyDoc.id, familyDoc.data()!);
      if (!family.isAdmin(user.uid)) {
        throw Exception('Only family admins can create invitations');
      }
      resolvedFamilyName = family.name;
    } else {
      throw Exception('A groupId or familyId is required to create an invite');
    }

    if (resolvedFamilyName.isEmpty && resolvedFamilyId.isNotEmpty) {
      try {
        final familyDoc =
            await _firestore.collection('families').doc(resolvedFamilyId).get();
        if (familyDoc.exists && familyDoc.data() != null) {
          resolvedFamilyName =
              (familyDoc.data()!['name'] as String?) ?? '';
        }
      } catch (_) {
        // Parent family metadata lookup is best-effort
      }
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

    final docRef = _firestore.collection('invitations').doc();
    final token = docRef.id;
    final expiresAt = DateTime.now().add(const Duration(days: 7));

    final invitation = Invitation(
      id: token,
      invitedBy: user.uid,
      inviterName: inviterName,
      familyId: resolvedFamilyId,
      familyName: resolvedFamilyName,
      groupId: resolvedGroupId,
      groupName: resolvedGroupName,
      email: email ?? 'whatsapp-share',
      status: 'pending',
      createdAt: DateTime.now(),
      expiresAt: expiresAt,
    );

    await docRef.set(invitation.toMap());
    debugPrint(
      'Created Invitation: $token for group: $resolvedGroupId (family: $resolvedFamilyId)',
    );

    return token;
  }

  /// Generates a full shareable URL scoped to [groupId] (or legacy [familyId]).
  Future<String> generateShareLink({
    String? groupId,
    String? familyId,
    required String domain, // e.g., famoria-app.web.app
  }) async {
    final token = await createInvitation(groupId: groupId, familyId: familyId);

    final hasGroup = groupId != null && groupId.isNotEmpty;
    final keyScopeId = hasGroup ? groupId : (familyId ?? '');
    if (keyScopeId.isEmpty) {
      throw Exception('Missing groupId or familyId for encryption key');
    }

    var masterKey = await _encryptionService.getFMK(keyScopeId);
    if (masterKey == null && hasGroup) {
      // Auto-provision a group master key if this group was created before GMK support
      masterKey = await _encryptionService.generateFMK();
      await _encryptionService.saveFMK(groupId, masterKey);
    }
    if (masterKey == null) {
      throw Exception('Master Key not found for: $keyScopeId');
    }

    final keyBase64 = base64UrlEncode(masterKey);

    // Format: https://<domain>/join?t=<TOKEN>&g=<GROUP_ID>[&f=<FAMILY_ID>]#k=<KEY>
    final queryParams = <String, String>{
      't': token,
      if (hasGroup) 'g': groupId,
      if (familyId != null && familyId.isNotEmpty) 'f': familyId,
    };
    final uri = Uri.https(domain, '/join', queryParams);
    return '${uri.toString()}#k=$keyBase64';
  }

  // Validate an invitation token
  Future<Invitation> validateInvitation(String token) async {
    final doc = await _firestore.collection('invitations').doc(token).get();

    if (!doc.exists) {
      throw Exception('Invitation not found');
    }

    final invitation = Invitation.fromMap(doc.id, doc.data()!);

    if (invitation.status == 'accepted' || invitation.acceptedBy != null) {
      throw Exception('This invitation has already been used by another person.');
    }
    if (invitation.status != 'pending') {
      throw Exception(
        'Invitation is no longer valid (Status: ${invitation.status})',
      );
    }

    if (invitation.expiresAt.isBefore(DateTime.now())) {
      throw Exception('Invitation has expired');
    }

    return invitation;
  }

  // Accept an invitation atomically so only one person can ever join per invite
  Future<void> acceptInvitation({
    required String token,
    required String keyBase64,
    String? familyId,
    String? groupId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User must be logged in to accept invitation');
    }

    // 1. Atomically claim the invitation in a transaction (single-use guarantee)
    final inviteRef = _firestore.collection('invitations').doc(token);
    final invitation = await _firestore.runTransaction<Invitation>((tx) async {
      final doc = await tx.get(inviteRef);
      if (!doc.exists || doc.data() == null) {
        throw Exception('Invitation not found');
      }

      final inv = Invitation.fromMap(doc.id, doc.data()!);

      if (inv.status == 'accepted' || inv.acceptedBy != null) {
        throw Exception(
          'This invitation has already been used by another person.',
        );
      }
      if (inv.status != 'pending') {
        throw Exception(
          'Invitation is no longer valid (Status: ${inv.status})',
        );
      }
      if (inv.expiresAt.isBefore(DateTime.now())) {
        throw Exception('Invitation has expired');
      }
      if (inv.invitedBy == user.uid) {
        throw Exception('You cannot accept your own invitation');
      }

      final checkGroupId =
          (groupId != null && groupId.isNotEmpty) ? groupId : inv.groupId;
      final checkFamilyId =
          (familyId != null && familyId.isNotEmpty) ? familyId : inv.familyId;

      if (checkGroupId != null &&
          checkGroupId.isNotEmpty &&
          inv.groupId != null &&
          inv.groupId!.isNotEmpty &&
          inv.groupId != checkGroupId) {
        throw Exception('Invitation group ID mismatch');
      }
      if (checkFamilyId.isNotEmpty &&
          inv.familyId.isNotEmpty &&
          inv.familyId != checkFamilyId) {
        throw Exception('Invitation family ID mismatch');
      }

      tx.update(inviteRef, {
        'status': 'accepted',
        'acceptedBy': user.uid,
        'acceptedAt': FieldValue.serverTimestamp(),
      });

      return inv;
    });

    final targetGroupId = (groupId != null && groupId.isNotEmpty)
        ? groupId
        : invitation.groupId;
    final targetFamilyId = (familyId != null && familyId.isNotEmpty)
        ? familyId
        : invitation.familyId;

    // 2. Save the Master Key securely (scoped to group when group-level, or family)
    final normalizedKey = keyBase64
        .trim()
        .replaceAll(' ', '+')
        .replaceAll('-', '+')
        .replaceAll('_', '/');
    final keyBytes = base64Decode(base64.normalize(normalizedKey));
    if (targetGroupId != null && targetGroupId.isNotEmpty) {
      await _encryptionService.saveFMK(targetGroupId, keyBytes);
    } else if (targetFamilyId.isNotEmpty) {
      await _encryptionService.saveFMK(targetFamilyId, keyBytes);
    }

    // 3. Add user to the specific invited group
    if (targetGroupId != null && targetGroupId.isNotEmpty) {
      await _firestore.collection('groups').doc(targetGroupId).update({
        'members': FieldValue.arrayUnion([user.uid]),
      });
    }

    // 4. Register user in parent family member directory metadata (if present)
    if (targetFamilyId.isNotEmpty) {
      try {
        await _firestore.collection('families').doc(targetFamilyId).update({
          'members.${user.uid}': 'member',
          'memberIds': FieldValue.arrayUnion([user.uid]),
        });
      } catch (e) {
        debugPrint('Parent family metadata update skipped for $targetFamilyId: $e');
      }
    }

    // 5. Update User Profile
    final userUpdates = <String, dynamic>{
      if (targetGroupId != null && targetGroupId.isNotEmpty)
        'groups': FieldValue.arrayUnion([targetGroupId]),
      if (targetFamilyId.isNotEmpty) ...{
        'families': FieldValue.arrayUnion([targetFamilyId]),
        'currentFamilyId': targetFamilyId,
      },
    };
    if (userUpdates.isNotEmpty) {
      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(userUpdates, SetOptions(merge: true));
    }

    debugPrint(
      'Accepted invitation $token for group=$targetGroupId family=$targetFamilyId',
    );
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
