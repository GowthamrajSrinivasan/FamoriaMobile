import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../services/deep_link_manager.dart';
import '../services/encryption_service.dart';
import '../services/family_service.dart';
import '../models/family.dart';

class FamilySelectionScreen extends StatefulWidget {
  const FamilySelectionScreen({super.key});

  @override
  State<FamilySelectionScreen> createState() => _FamilySelectionScreenState();
}

class _FamilySelectionScreenState extends State<FamilySelectionScreen> {
  final _encryptionService = EncryptionService();
  bool _isCreating = false;

  Future<void> _createFamily(String name) async {
    final user = FirebaseAuth.instance.currentUser;
    final auth = Provider.of<AuthService>(context, listen: false);
    if (user == null) return;

    setState(() => _isCreating = true);

    try {
      if (await FamilyService().hasOwnedFamily(user.uid)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You already own a family. You can join other families via an invite link.'),
            ),
          );
        }
        return;
      }

      final familyRef = FirebaseFirestore.instance.collection('families').doc();
      final newFamilyId = familyRef.id;

      final newFamily = Family(
        id: newFamilyId,
        name: name,
        createdBy: user.uid,
        members: {user.uid: 'admin'}, // Map format
        description: 'Family Group',
        icon: '🏠',
      );

      // 1. Create Family Document
      final data = newFamily.toMap();
      data['memberIds'] = [user.uid]; // Add for querying
      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();
      
      await familyRef.set(data);

      // 2. Generate and Save FMK
      final fmk = await _encryptionService.generateFMK();
      await _encryptionService.saveFMK(newFamilyId, fmk);
      
      // 3. Backup FMK to Drive immediately
      await auth.backupFamilyKey(newFamilyId, fmk);

      // 4. Update User Profile
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'families': FieldValue.arrayUnion([newFamilyId]),
        'currentFamilyId': newFamilyId,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Family "$name" created successfully!')),
        );
        Navigator.pop(context); 
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error creating family: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  void _showJoinByLinkDialog(BuildContext context) {
    final linkController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Join Family via Link'),
        content: TextField(
          controller: linkController,
          decoration: const InputDecoration(
            labelText: 'Invite Link',
            hintText: 'Paste https://... or famoria://... link',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
          minLines: 1,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final url = linkController.text.trim();
              if (url.isNotEmpty) {
                Navigator.pop(dialogContext);
                DeepLinkManager().joinFromUrl(context, url);
              }
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  void _showCreateFamilyDialog(BuildContext context) {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create New Family'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'Family Name',
            hintText: 'e.g. The Smiths',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                Navigator.pop(context); 
                _createFamily(nameController.text.trim());
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final user = auth.currentUser;

    if (user == null) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('families')
          .where('memberIds', arrayContains: user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final hasOwnedFamily = docs.any((d) {
          final data = d.data() as Map<String, dynamic>?;
          return data?['createdBy'] == user.uid;
        });

        return Scaffold(
          appBar: AppBar(
            title: const Text('Switch Family'),
            centerTitle: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.link),
                onPressed: () => _showJoinByLinkDialog(context),
                tooltip: 'Join with Invite Link',
              ),
              if (!hasOwnedFamily && snapshot.connectionState != ConnectionState.waiting)
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => _showCreateFamilyDialog(context),
                  tooltip: 'Create My Family',
                ),
            ],
          ),
          body: _isCreating
              ? const Center(child: CircularProgressIndicator())
              : _buildBody(context, user, snapshot, docs),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    User user,
    AsyncSnapshot<QuerySnapshot> snapshot,
    List<QueryDocumentSnapshot> docs,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.hasError) {
      return Center(child: Text('Error: ${snapshot.error}'));
    }

    if (docs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.family_restroom, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'You are not part of any family yet.',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => _showCreateFamilyDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Create My Family'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _showJoinByLinkDialog(context),
              icon: const Icon(Icons.link),
              label: const Text('Join with Invite Link'),
            ),
          ],
        ),
      );
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, userSnapshot) {
        final currentFamilyId = userSnapshot.data?.data() != null
            ? (userSnapshot.data!.data() as Map<String, dynamic>)['currentFamilyId']
            : null;

        return ListView.builder(
          itemCount: docs.length,
          padding: const EdgeInsets.all(16),
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final family = Family.fromMap(docs[index].id, data);
            final isAdmin = family.isAdmin(user.uid);
            final isSelected = family.id == currentFamilyId;

            return Card(
              elevation: 0,
              color: Theme.of(context).colorScheme.surfaceContainer,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isSelected
                      ? Theme.of(context).primaryColor
                      : Theme.of(context).colorScheme.outlineVariant,
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  radius: 24,
                  backgroundColor: Theme.of(context).primaryColor,
                  child: Text(
                    family.icon.isNotEmpty ? family.icon : family.name[0],
                    style: const TextStyle(color: Colors.white, fontSize: 20),
                  ),
                ),
                title: Text(
                  family.name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: isAdmin ? Colors.orange.withValues(alpha: 0.2) : Colors.blue.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        isAdmin ? 'Admin' : 'Member',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isAdmin ? Colors.deepOrange : Colors.blue[800],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${family.members.length} members',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
                trailing: isSelected
                    ? Icon(Icons.check_circle, color: Theme.of(context).primaryColor)
                    : const SizedBox.shrink(),
                onTap: () => _switchFamily(context, user.uid, family),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _switchFamily(BuildContext context, String uid, Family family) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'currentFamilyId': family.id
      });
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Switched to ${family.name}')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error switching family: $e')),
        );
      }
    }
  }
}
