import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import '../models/album.dart';
import '../services/album_service.dart';

class CreateAlbumModal extends StatefulWidget {
  const CreateAlbumModal({super.key});

  @override
  State<CreateAlbumModal> createState() => _CreateAlbumModalState();
}

class _CreateAlbumModalState extends State<CreateAlbumModal> {
  final TextEditingController _nameController = TextEditingController();
  final AlbumService _albumService = AlbumService();
  final ImagePicker _picker = ImagePicker();
  
  File? _selectedImage;
  bool _isLoading = false;
  bool _isGroupsSelected = true;
  
  // Mock members for the "Shared with" section
  final List<Map<String, dynamic>> _members = [
    {'id': 'mem_1', 'name': 'Mom', 'selected': true, 'image': 'https://i.pravatar.cc/150?u=mom'},
    {'id': 'mem_2', 'name': 'Dad', 'selected': false, 'image': 'https://i.pravatar.cc/150?u=dad'},
    {'id': 'mem_3', 'name': 'Sarah', 'selected': true, 'image': 'https://i.pravatar.cc/150?u=sarah'},
  ];

  // Mock groups for the "Shared with" section
  final List<Map<String, dynamic>> _groups = [
    {'id': 'group_1', 'name': 'Family', 'selected': true, 'icon': Icons.family_restroom},
    {'id': 'group_2', 'name': 'Work', 'selected': false, 'icon': Icons.work},
    {'id': 'group_3', 'name': 'Friends', 'selected': false, 'icon': Icons.people},
  ];

  Future<void> _pickImage() async {
    if (_isLoading) return;
    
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

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Not authenticated');

      final selectedIds = <String>[];
      
      // Add selected members
      selectedIds.addAll(_members
          .where((m) => m['selected'] == true)
          .map((m) => m['id'] as String));
          
      // Add selected groups
      selectedIds.addAll(_groups
          .where((g) => g['selected'] == true)
          .map((g) => g['id'] as String));

      final now = DateTime.now();
      final albumId = FirebaseFirestore.instance.collection('albums').doc().id;

      String? coverUrl;
      if (_selectedImage != null) {
        coverUrl = await _albumService.uploadAlbumCover(albumId, _selectedImage!);
      }

      final album = Album(
        id: albumId,
        name: name,
        coverPhoto: coverUrl,
        description: '',
        createdBy: user.uid,
        userId: user.uid,
        members: selectedIds.isEmpty ? [user.uid] : [user.uid, ...selectedIds],
        createdAt: now,
        updatedAt: now.millisecondsSinceEpoch,
        photoCount: 0,
        privacy: 'family',
        masterKeyId: 'FAMILY_MASTER_KEY',
      );

      await _albumService.createAlbum(album);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Album created successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error creating album: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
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
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.black, size: 28),
                  ),
                ],
              ),
              Text(
                'Create New Album',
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
                enabled: !_isLoading,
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
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (_isGroupsSelected)
                      ..._groups.map((group) => _buildSelectionItem(
                        name: group['name'],
                        isSelected: group['selected'],
                        onTap: () => setState(() => group['selected'] = !group['selected']),
                        icon: group['icon'],
                      ))
                    else
                      ..._members.map((member) => _buildSelectionItem(
                        name: member['name'],
                        isSelected: member['selected'],
                        onTap: () => setState(() => member['selected'] = !member['selected']),
                        imageUrl: member['image'],
                      )),
                    
                    // Invite Button
                    Column(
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
                  ],
                ),
              ),
              
              const SizedBox(height: 48),
              
              // Create Button
              ElevatedButton(
                onPressed: _isLoading ? null : _createAlbum,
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
                child: _isLoading 
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text(
                      'Create Album',
                      style: TextStyle(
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
    required String name,
    required bool isSelected,
    required VoidCallback onTap,
    IconData? icon,
    String? imageUrl,
  }) {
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
                    child: icon != null ? Icon(icon, color: isSelected ? Theme.of(context).primaryColor : const Color(0xFF9CA3AF), size: 28) : null,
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
          Text(
            name,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.black : const Color(0xFF6B7280), // Darker unselected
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
