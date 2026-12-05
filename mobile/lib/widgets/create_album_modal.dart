import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/upload_provider.dart';
import '../models/album.dart';
import '../models/user_profile.dart';
import '../models/group.dart';
import '../services/family_service.dart';
import '../services/invitation_service.dart';
import '../services/user_service.dart';
import '../services/group_service.dart';

class CreateAlbumModal extends StatefulWidget {
  final Album? album;
  const CreateAlbumModal({super.key, this.album});

  @override
  State<CreateAlbumModal> createState() => _CreateAlbumModalState();
}

class _CreateAlbumModalState extends State<CreateAlbumModal> {
  final TextEditingController _nameController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final UserService _userService = UserService();
  final GroupService _groupService = GroupService();
  
  File? _selectedImage;
  bool _isGroupsSelected = true;
  String _selectedCategory = 'General';
  Set<String> _selectedIds = {};
  final Set<String> _selectedGroupIds = {};
  final Map<String, Group> _groupsById = {};
  UserProfile? _currentUserProfile;
  bool _isLoadingProfile = true;

  final List<String> _categories = [
    'General',
    'Vacations',
    'Family',
    'Friends',
    'Special Events',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.album != null) {
      _nameController.text = widget.album!.name;
      _selectedCategory = widget.album!.category;
      _selectedIds = widget.album!.members.toSet();
      // Current user is always implicit but for editing we keep track of what's stored
    }
    _fetchCurrentUserProfile();
  }
  
  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
      );
      
      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking image: $e')),
        );
      }
    }
  }

  Future<void> _createAlbum() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an album name')),
      );
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Not authenticated');

      final Set<String> memberSet = {user.uid, ..._selectedIds};
      for (final groupId in _selectedGroupIds) {
        final group = _groupsById[groupId];
        if (group != null) {
          memberSet.addAll(group.members);
        }
      }
      final members = memberSet.toList();
      final familyGroupId = widget.album?.familyGroupId ?? _currentUserProfile?.activeFamilyId;

      if (widget.album != null) {
        // Update existing album
        final updatedAlbum = Album(
          id: widget.album!.id,
          name: name,
          coverPhoto: widget.album!.coverPhoto, // Keep old cover unless updated by task
          description: widget.album!.description,
          createdBy: widget.album!.createdBy,
          userId: widget.album!.userId,
          members: members,
          createdAt: widget.album!.createdAt,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
          photoCount: widget.album!.photoCount,
          privacy: widget.album!.privacy,
          category: _selectedCategory,
          masterKeyId: widget.album!.masterKeyId,
          familyGroupId: familyGroupId,
        );

        context.read<UploadProvider>().addUpdateAlbumTask(updatedAlbum, _selectedImage);
        
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Album update queued in background')),
          );
        }
      } else {
        // Create new album
        context.read<UploadProvider>().addCreateAlbumTask(
          name: name,
          coverImage: _selectedImage,
          members: members,
          userId: user.uid,
          category: _selectedCategory,
          familyGroupId: familyGroupId,
        );

        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Album creation queued in background')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _fetchCurrentUserProfile() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final profile = await _userService.getUserProfile(user.uid);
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
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                   const SizedBox(width: 24),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.black, size: 28),
                  ),
                ],
              ),
              Text(
                widget.album != null ? 'Edit Album' : 'Create New Album',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 32),
              
              // Details
              const Text(
                'DETAILS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF4B5563), // Darker grey
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameController,
                enabled: true,
                style: TextStyle(fontSize: 18, color: Theme.of(context).colorScheme.onSurface),
                decoration: InputDecoration(
                  hintText: 'Album name',
                  hintStyle: const TextStyle(
                    color: Color(0xFF9CA3AF), // Darker hint text
                    fontSize: 18,
                    fontWeight: FontWeight.w400,
                  ),
                  enabledBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFF3F4F6), width: 1.5),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
              
              const SizedBox(height: 40),
              
              // Cover Photo
              Text(
                'Add a cover photo',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  width: double.infinity,
                  height: 200,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(24),
                    image: _selectedImage != null
                        ? DecorationImage(
                            image: FileImage(_selectedImage!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: _selectedImage == null
                      ? CustomPaint(
                          painter: DashedRectPainter(color: const Color(0xFFB9E6FF)),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.add, color: Theme.of(context).primaryColor, size: 32),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Choose a photo',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context).primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedImage = null),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.4),
                                    shape: BoxShape.circle,
                                  ),
                                child: const Icon(Icons.close, color: Colors.white, size: 16),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              
              const SizedBox(height: 40),
              
              // Category Selection
              Text(
                'Category',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _categories.map((cat) {
                    final isSel = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: isSel,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _selectedCategory = cat);
                          }
                        },
                        selectedColor: Theme.of(context).primaryColor,
                        labelStyle: TextStyle(
                          color: isSel ? Colors.white : Colors.black,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              
              const SizedBox(height: 40),
              
              // Shared with Header & Toggle
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Shared with',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  Container(
                    height: 36,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        _buildToggleButton('Groups', _isGroupsSelected, () => setState(() => _isGroupsSelected = true)),
                        _buildToggleButton('Members', !_isGroupsSelected, () => setState(() => _isGroupsSelected = false)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildSharedSection(),
              
              const SizedBox(height: 48),
              
              // Create Button
              ElevatedButton(
                onPressed: _createAlbum,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 64),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 0,
                  disabledBackgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.6),
                ),
                child: Text(
                  widget.album != null ? 'Save Changes' : 'Create Album',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSharedSection() {
    if (_isGroupsSelected) {
      return StreamBuilder<List<Group>>(
        stream: _groupService.getGroupsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final groups = snapshot.data ?? [];
          for (final g in groups) {
            _groupsById[g.id] = g;
          }
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...groups.map((group) => _buildSelectionItem(
                  id: group.id,
                  name: group.name,
                  isSelected: _selectedGroupIds.contains(group.id),
                  onTap: () => setState(() {
                    if (_selectedGroupIds.contains(group.id)) {
                      _selectedGroupIds.remove(group.id);
                    } else {
                      _selectedGroupIds.add(group.id);
                    }
                  }),
                  icon: Icons.people,
                )),
                _buildInviteButton(),
              ],
            ),
          );
        },
      );
    } else {
      if (_isLoadingProfile) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      
      if (_currentUserProfile == null) {
         return const SizedBox.shrink();
      }

      return StreamBuilder<List<UserProfile>>(
        stream: _userService.getUsersInFamiliesStream(_currentUserProfile!.familyIds),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final users = snapshot.data ?? [];
          final currentUserId = FirebaseAuth.instance.currentUser?.uid;
          final otherUsers = users.where((u) => u.uid != currentUserId).toList();

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...otherUsers.map((user) => _buildSelectionItem(
                  id: user.uid,
                  name: user.name,
                  isSelected: _selectedIds.contains(user.uid),
                  onTap: () => setState(() {
                    if (_selectedIds.contains(user.uid)) {
                      _selectedIds.remove(user.uid);
                    } else {
                      _selectedIds.add(user.uid);
                    }
                  }),
                  imageUrl: user.photoUrl,
                )),
                _buildInviteButton(),
              ],
            ),
          );
        },
      );
    }
  }

  Future<void> _inviteMember() async {
    try {
      final familyId = (_currentUserProfile?.activeFamilyId?.isNotEmpty == true)
          ? _currentUserProfile!.activeFamilyId!
          : await FamilyService().ensureDefaultFamily();
      final link = await InvitationService().generateShareLink(
        familyId: familyId,
        domain: 'famoria-app.web.app',
      );
      await Share.share('Join my family on Famoria: $link');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create invitation: $e')),
        );
      }
    }
  }

  Widget _buildInviteButton() {
    return GestureDetector(
      onTap: _inviteMember,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              color: Color(0xFFF3F4F6),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_add_outlined, color: Color(0xFF9CA3AF)),
          ),
          const SizedBox(height: 8),
          const Text(
            'Invite',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF9CA3AF),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleButton(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected 
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2))]
            : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
            color: isSelected ? Colors.black : const Color(0xFF6B7280), // Darker unselected
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionItem({
    required String id,
    required String name,
    required bool isSelected,
    required VoidCallback onTap,
    IconData? icon,
    String? imageUrl,
  }) {
    final initials = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?';
    
    return Padding(
      padding: const EdgeInsets.only(right: 20),
      child: Column(
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? Theme.of(context).primaryColor : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: const Color(0xFFF0F9FF),
                    backgroundImage: imageUrl != null ? NetworkImage(imageUrl) : null,
                    child: imageUrl == null 
                        ? (icon != null 
                            ? Icon(icon, color: isSelected ? Theme.of(context).primaryColor : const Color(0xFF9CA3AF), size: 28)
                            : Text(initials, style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold)))
                        : null,
                  ),
                ),
              ),
              if (isSelected)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, color: Colors.white, size: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 70,
            child: Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.black : const Color(0xFF6B7280),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DashedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;

  DashedRectPainter({
    this.color = Colors.black,
    this.strokeWidth = 1.0,
    this.gap = 5.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final Path path = Path();
    const double radius = 24.0;
    
    path.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      const Radius.circular(radius),
    ));

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
