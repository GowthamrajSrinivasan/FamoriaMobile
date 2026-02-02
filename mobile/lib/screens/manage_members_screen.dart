import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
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
  UserProfile? _currentUserProfile;
  bool _isLoadingProfile = true;

  @override
  void initState() {
    super.initState();
    _fetchCurrentUserProfile();
  }

  Future<void> _fetchCurrentUserProfile() async {
    try {
      if (_currentUserId.isNotEmpty) {
        final profile = await _userService.getUserProfile(_currentUserId);
        if (mounted) {
          setState(() {
            _currentUserProfile = profile;
            _isLoadingProfile = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingProfile = false);
      }
    } catch (e) {
      debugPrint('Error fetching user profile: $e');
      if (mounted) {
        setState(() => _isLoadingProfile = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load profile: $e')),
        );
      }
    }
  }

  Future<void> _inviteMember() async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) {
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
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(context); // Close sheet
                    await _shareInvitation();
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
  }

  Future<void> _shareInvitation() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Show loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Generating invitation link...')),
        );
      }

      // Get current family ID
      // Logic: Prefer currentFamilyId from helper/provider if available.
      // Default to 'primary_family' or fetch from profile.
      String familyId = 'primary_family';
      final profile = await _userService.getUserProfile(user.uid);
      
      if (profile != null) {
        // Use the first family or familyGroupId
        if (profile.familyGroupId != null && profile.familyGroupId!.isNotEmpty) {
           familyId = profile.familyGroupId!;
        } else if (profile.familyIds.isNotEmpty) {
           familyId = profile.familyIds.first;
        }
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
      body: Builder(
        builder: (context) {
          if (_isLoadingProfile) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_currentUserProfile == null) {
            return const Center(child: Text('User Profile Not Found'));
          }

          return StreamBuilder<List<UserProfile>>(
            stream: _userService.getUsersInFamiliesStream(_currentUserProfile!.familyIds),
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
                      onPressed: _inviteMember,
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
