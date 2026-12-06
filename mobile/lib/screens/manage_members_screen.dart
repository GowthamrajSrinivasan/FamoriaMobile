import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../models/group.dart';
import '../models/invitation.dart';
import '../services/group_service.dart';
import '../services/invitation_service.dart';
import '../models/user_profile.dart';
import '../services/user_service.dart';

class ManageMembersScreen extends StatefulWidget {
  const ManageMembersScreen({super.key});

  @override
  State<ManageMembersScreen> createState() => _ManageMembersScreenState();
}

class _ManageMembersScreenState extends State<ManageMembersScreen> {
  final UserService _userService = UserService();
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> _inviteMember(UserProfile currentUserProfile) async {
    String? selectedGroupId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('groups')
                  .where('members', arrayContains: _currentUserId)
                  .snapshots(),
              builder: (context, snapshot) {
                final groups = (snapshot.data?.docs ?? [])
                    .map((d) => Group.fromMap(d.id, d.data() as Map<String, dynamic>))
                    .where((g) => g.isAdmin(_currentUserId))
                    .toList();

                if (groups.isNotEmpty &&
                    (selectedGroupId == null ||
                        !groups.any((g) => g.id == selectedGroupId))) {
                  selectedGroupId = groups.first.id;
                } else if (groups.isEmpty) {
                  selectedGroupId = null;
                }

                return Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Invite to Group',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Generate a secure link to invite a member to a specific group.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                      ),
                      const SizedBox(height: 20),
                      if (snapshot.connectionState == ConnectionState.waiting)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: CircularProgressIndicator(),
                        )
                      else if (groups.isNotEmpty)
                        DropdownButtonFormField<String>(
                          value: selectedGroupId,
                          decoration: InputDecoration(
                            labelText: 'Selected Group',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          items: groups.map((group) {
                            return DropdownMenuItem<String>(
                              value: group.id,
                              child: Text(
                                group.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: groups.length > 1
                              ? (val) {
                                  if (val != null) {
                                    setSheetState(() => selectedGroupId = val);
                                  }
                                }
                              : null,
                        )
                      else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'A default group will be created under your family automatically.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
                          ),
                        ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: snapshot.connectionState == ConnectionState.waiting
                              ? null
                              : () async {
                                  final chosenGroup = groups
                                      .where((g) => g.id == selectedGroupId)
                                      .firstOrNull;
                                  Navigator.pop(sheetContext); // Close sheet
                                  await _shareInvitation(
                                    selectedGroupId: chosenGroup?.id,
                                    selectedFamilyId: chosenGroup?.familyId ??
                                        currentUserProfile.activeFamilyId,
                                  );
                                },
                          icon: const Icon(Icons.share),
                          label: const Text('Share Invite Link'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _shareInvitation({
    String? selectedGroupId,
    String? selectedFamilyId,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Show loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Generating invitation link...')),
        );
      }

      String groupId;
      if (selectedGroupId != null && selectedGroupId.isNotEmpty) {
        groupId = selectedGroupId;
      } else {
        groupId = await GroupService().createGroup(
          'My Group',
          [],
          familyId: selectedFamilyId,
        );
      }

      final link = await InvitationService().generateShareLink(
        groupId: groupId,
        familyId: selectedFamilyId,
        domain: 'famoria-app.web.app',
      );

      await Share.share('Join my group on Famoria: $link');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create invitation: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildInviteOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: color),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  void _removeMember(UserProfile member) {
    // In a real app, this might involve complex permission logic
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Removal of ${member.name} is not implemented in this demo')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Manage Members', style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _currentUserId.isEmpty
          ? const Center(child: Text('Not authenticated'))
          : StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(_currentUserId)
                  .snapshots(),
              builder: (context, profileSnapshot) {
                if (profileSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final profileData = profileSnapshot.data?.data() as Map<String, dynamic>?;
                if (profileData == null) {
                  return const Center(child: Text('User Profile Not Found'));
                }
                final currentUserProfile = UserProfile.fromMap(profileData);

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('groups')
                      .where('members', arrayContains: _currentUserId)
                      .snapshots(),
                  builder: (context, groupsSnapshot) {
                    final groups = (groupsSnapshot.data?.docs ?? [])
                        .map((d) => Group.fromMap(d.id, d.data() as Map<String, dynamic>))
                        .toList();
                    final groupIds = groups.map((g) => g.id).toList();
                    final groupNameById = <String, String>{
                      for (final g in groups) g.id: g.name,
                    };

                    return StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('invitations')
                          .where('invitedBy', isEqualTo: _currentUserId)
                          .snapshots(),
                      builder: (context, invitesSnapshot) {
                        final invitations = (invitesSnapshot.data?.docs ?? [])
                            .map((d) => Invitation.fromMap(
                                d.id, d.data() as Map<String, dynamic>))
                            .toList();

                        final acceptedByUid = <String, Invitation>{};
                        final pendingInvites = <Invitation>[];
                        final now = DateTime.now();

                        for (final inv in invitations) {
                          if (inv.status == 'accepted' &&
                              inv.acceptedBy != null &&
                              inv.acceptedBy!.isNotEmpty) {
                            final existing = acceptedByUid[inv.acceptedBy!];
                            if (existing == null ||
                                (inv.acceptedAt != null &&
                                    (existing.acceptedAt == null ||
                                        inv.acceptedAt!
                                            .isAfter(existing.acceptedAt!)))) {
                              acceptedByUid[inv.acceptedBy!] = inv;
                            }
                          } else if (inv.status == 'pending' &&
                              inv.expiresAt.isAfter(now)) {
                            pendingInvites.add(inv);
                          }
                        }

                        return StreamBuilder<List<UserProfile>>(
                          stream: _userService.getUsersInFamiliesStream(
                              currentUserProfile.familyIds),
                          builder: (context, familyMembersSnap) {
                            return StreamBuilder<List<UserProfile>>(
                              stream: _userService.getUsersInGroupsStream(groupIds),
                              builder: (context, groupMembersSnap) {
                                if (familyMembersSnap.connectionState ==
                                        ConnectionState.waiting &&
                                    groupMembersSnap.connectionState ==
                                        ConnectionState.waiting) {
                                  return const Center(
                                      child: CircularProgressIndicator());
                                }

                                // Merge & deduplicate family + group members
                                final membersByUid = <String, UserProfile>{};
                                for (final m in familyMembersSnap.data ?? []) {
                                  membersByUid[m.uid] = m;
                                }
                                for (final m in groupMembersSnap.data ?? []) {
                                  membersByUid[m.uid] = m;
                                }

                                // Ensure current user is always shown
                                membersByUid.putIfAbsent(
                                    currentUserProfile.uid, () => currentUserProfile);

                                // Include any user who accepted an invite even if
                                // their profile query hasn't synced yet
                                final missingAcceptedUids = acceptedByUid.keys
                                    .where((uid) => !membersByUid.containsKey(uid))
                                    .toList();

                                return FutureBuilder<List<UserProfile>>(
                                  future: missingAcceptedUids.isEmpty
                                      ? Future.value(const <UserProfile>[])
                                      : Future.wait(
                                          missingAcceptedUids.map((uid) async {
                                            final profile =
                                                await _userService.getUserProfile(uid);
                                            return profile ??
                                                UserProfile(
                                                  uid: uid,
                                                  email: 'Joined via invite',
                                                  name: 'Joined Member',
                                                );
                                          }),
                                        ),
                                  builder: (context, extraSnap) {
                                    for (final m in extraSnap.data ?? []) {
                                      membersByUid[m.uid] = m;
                                    }

                                    final members = membersByUid.values.toList()
                                      ..sort((a, b) {
                                        if (a.uid == _currentUserId) return -1;
                                        if (b.uid == _currentUserId) return 1;
                                        return a.name
                                            .toLowerCase()
                                            .compareTo(b.name.toLowerCase());
                                      });

                                    return SingleChildScrollView(
                                      padding: const EdgeInsets.all(24),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (members.isEmpty)
                                            _buildEmptyState()
                                          else
                                            ...members.map((member) {
                                              final acceptedInvite =
                                                  acceptedByUid[member.uid];
                                              final memberGroups = groups
                                                  .where((g) => g.members
                                                      .contains(member.uid))
                                                  .map((g) => g.name)
                                                  .toList();
                                              if (memberGroups.isEmpty &&
                                                  acceptedInvite != null &&
                                                  acceptedInvite
                                                      .groupName.isNotEmpty) {
                                                memberGroups.add(
                                                    acceptedInvite.groupName);
                                              }
                                              if (memberGroups.isEmpty) {
                                                for (final gid
                                                    in member.groupIds) {
                                                  final gName =
                                                      groupNameById[gid];
                                                  if (gName != null &&
                                                      gName.isNotEmpty) {
                                                    memberGroups.add(gName);
                                                  }
                                                }
                                              }
                                              return _buildMemberCard(
                                                member,
                                                acceptedInvite: acceptedInvite,
                                                groupNames: memberGroups,
                                              );
                                            }),
                                          if (pendingInvites.isNotEmpty) ...[
                                            const SizedBox(height: 16),
                                            Text(
                                              'PENDING INVITES (${pendingInvites.length})',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.8,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            ...pendingInvites.map(
                                                _buildPendingInviteCard),
                                          ],
                                          const SizedBox(height: 32),
                                          ElevatedButton.icon(
                                            onPressed: () =>
                                                _inviteMember(currentUserProfile),
                                            icon: const Icon(
                                                Icons.person_add_alt_1),
                                            label: const Text(
                                              'Invite Family Member',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  const Color(0xFF2891BF),
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 32, vertical: 16),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(16)),
                                              elevation: 0,
                                              minimumSize:
                                                  const Size(double.infinity, 56),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildEmptyState() {
     return Center(
      child: Column(
        children: [
          const SizedBox(height: 60),
          Icon(Icons.person_outline, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 24),
          const Text('No Members Found', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildMemberCard(
    UserProfile member, {
    Invitation? acceptedInvite,
    List<String> groupNames = const [],
  }) {
    final isMe = member.uid == _currentUserId;
    final displayName = member.name.isNotEmpty ? member.name : 'Family Member';
    final initials = displayName.substring(0, 1).toUpperCase();
    final joinedDate = acceptedInvite?.acceptedAt != null
        ? DateFormat.yMMMd().format(acceptedInvite!.acceptedAt!)
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant, 
          width: 1.5,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.05),
            backgroundImage: member.photoUrl != null ? NetworkImage(member.photoUrl!) : null,
            child: member.photoUrl == null ? Text(
              initials,
              style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2891BF)),
            ) : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isMe ? '$displayName (You)' : displayName,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!isMe && acceptedInvite != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Joined',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  member.email,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                ),
                if (groupNames.isNotEmpty || joinedDate != null) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (groupNames.isNotEmpty)
                        Text(
                          'Groups: ${groupNames.join(', ')}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (joinedDate != null)
                        Text(
                          '• Joined $joinedDate',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (!isMe)
            IconButton(
              onPressed: () => _removeMember(member),
              icon: const Icon(Icons.person_remove_outlined, color: Colors.grey, size: 22),
            ),
        ],
      ),
    );
  }

  Widget _buildPendingInviteCard(Invitation invite) {
    final targetLabel = invite.groupName.isNotEmpty
        ? invite.groupName
        : (invite.familyName.isNotEmpty ? invite.familyName : 'Family Group');
    final expiresLabel = DateFormat.yMMMd().format(invite.expiresAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.link, size: 20, color: Color(0xFF2891BF)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invite for $targetLabel',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Single-use link • Expires $expiresLabel',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Pending',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB45309),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
