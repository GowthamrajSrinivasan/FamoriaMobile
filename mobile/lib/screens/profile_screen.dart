import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/memory_service.dart';
import '../services/album_service.dart';
import 'manage_groups_screen.dart';
import 'manage_members_screen.dart';
import 'settings_screen.dart';
import 'family_selection_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final user = authService.currentUser;
    final email = user?.email ?? '';
    final displayName = email.contains('@') 
        ? email.split('@')[0].toUpperCase() 
        : (email.isNotEmpty ? email.toUpperCase() : 'USER');
    final initials = displayName.length >= 2 ? displayName.substring(0, 2) : (displayName.isNotEmpty ? displayName : '??');

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 40),
              
              // Profile Header
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 55,
                      backgroundColor: const Color(0xFF2891BF),
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user?.email ?? 'Family Memories Curator',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 40),
              
              // Statistics Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(left: 8, bottom: 20),
                        child: Text(
                          'Statistics',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          StreamBuilder(
                            stream: authService.currentUser != null ? MemoryService().getMemoriesStream() : Stream.value([]),
                            builder: (context, snapshot) => _buildStatItem('${snapshot.data?.length ?? 0}', 'Photos'),
                          ),
                          StreamBuilder(
                            stream: authService.currentUser != null ? AlbumService().getAlbumsStream() : Stream.value([]),
                            builder: (context, snapshot) => _buildStatItem('${snapshot.data?.length ?? 0}', 'Albums'),
                          ),
                          _buildStatItem('0', 'Favorites'), // Favorites logic pending
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Action List
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    _buildActionItem(
                      context,
                      'Manage Groups',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const ManageGroupsScreen()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildActionItem(
                      context,
                      'Manage Members',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const ManageMembersScreen()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildActionItem(
                      context,
                      'Settings',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const SettingsScreen()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildActionItem(
                      context,
                      'Switch Family',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const FamilySelectionScreen()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildActionItem(
                      context,
                      'Logout',
                      isLogout: true,
                      onTap: () async {
                        await authService.signOut();
                      },
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String count, String label) {
    return Column(
      children: [
        Text(
          count,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Color(0xFF2891BF),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildActionItem(BuildContext context, String title, {VoidCallback? onTap, bool isLogout = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isLogout 
                ? Colors.red.withValues(alpha: 0.1)
                : Theme.of(context).colorScheme.outlineVariant, 
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isLogout ? Colors.red : Theme.of(context).colorScheme.onSurface,
              ),
            ),
            Icon(
              isLogout ? Icons.logout : Icons.arrow_forward_ios, 
              size: 16, 
              color: isLogout ? Colors.red : Colors.grey,
            ),
          ],
        ),
      ),
    );
  }
}
