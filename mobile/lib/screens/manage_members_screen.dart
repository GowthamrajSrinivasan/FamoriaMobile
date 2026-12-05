import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import '../models/family.dart';
import '../services/family_service.dart';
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
    String? selectedFamilyId = currentUserProfile.activeFamilyId;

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
                  .collection('families')
                  .where('memberIds', arrayContains: _currentUserId)
                  .snapshots(),
              builder: (context, snapshot) {
                final families = (snapshot.data?.docs ?? [])
                    .map((d) => Family.fromMap(d.id, d.data() as Map<String, dynamic>))
                    .where((f) => f.isAdmin(_currentUserId))
                    .toList();

                if (families.isNotEmpty &&
                    (selectedFamilyId == null ||
                        !families.any((f) => f.id == selectedFamilyId))) {
                  selectedFamilyId = families.first.id;
                } else if (families.isEmpty) {
                  selectedFamilyId = null;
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
                        'Invite Family Member',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Generate a secure link to invite members to this family.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                      ),
                      const SizedBox(height: 20),
                      if (snapshot.connectionState == ConnectionState.waiting)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: CircularProgressIndicator(),
                        )
                      else if (families.isNotEmpty)
                        DropdownButtonFormField<String>(
                          value: selectedFamilyId,
                          decoration: InputDecoration(
                            labelText: 'Selected Family',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          items: families.map((family) {
                            return DropdownMenuItem<String>(
                              value: family.id,
                              child: Text(
                                '${family.icon.isNotEmpty ? '${family.icon} ' : ''}${family.name}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: families.length > 1
                              ? (val) {
                                  if (val != null) {
                                    setSheetState(() => selectedFamilyId = val);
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
                            'A default family will be created for you automatically.',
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
                                  final chosenId = selectedFamilyId;
                                  Navigator.pop(sheetContext); // Close sheet
                                  await _shareInvitation(selectedFamilyId: chosenId);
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

  Future<void> _shareInvitation({String? selectedFamilyId}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Show loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Generating invitation link...')),
        );
      }

      // Use selected family ID, or active family ID, or auto-create a default family
      String familyId;
      if (selectedFamilyId != null && selectedFamilyId.isNotEmpty) {
        familyId = selectedFamilyId;
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'currentFamilyId': familyId,
        }, SetOptions(merge: true));
      } else {
        final profile = await _userService.getUserProfile(user.uid);
        familyId = (profile?.activeFamilyId?.isNotEmpty == true)
            ? profile!.activeFamilyId!
            : await FamilyService().ensureDefaultFamily();
      }

      final link = await InvitationService().generateShareLink(
        familyId: familyId,
        domain: 'famoria-app.web.app',
      );

      await Share.share('Join my family on Famoria: $link');
      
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

                return StreamBuilder<List<UserProfile>>(
                  stream: _userService.getUsersInFamiliesStream(currentUserProfile.familyIds),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final members = snapshot.data ?? [];

                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          if (members.isEmpty)
                            _buildEmptyState()
                          else
                            ...members.map((member) => _buildMemberCard(member)),
                          
                          const SizedBox(height: 32),
                          
                          ElevatedButton.icon(
                            onPressed: () => _inviteMember(currentUserProfile),
                            icon: const Icon(Icons.person_add_alt_1),
                            label: const Text('Invite Family Member', style: TextStyle(fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2891BF),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              elevation: 0,
                              minimumSize: const Size(double.infinity, 56),
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildMemberCard(UserProfile member) {
    final isMe = member.uid == _currentUserId;
    final initials = member.name.isNotEmpty ? member.name.substring(0, 1).toUpperCase() : '?';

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
                Text(
                  isMe ? '${member.name} (You)' : member.name,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                Text(
                  member.email,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                ),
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
}
