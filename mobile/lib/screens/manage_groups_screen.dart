import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/family.dart';
import '../services/family_service.dart';

class ManageGroupsScreen extends StatefulWidget {
  const ManageGroupsScreen({super.key});

  @override
  State<ManageGroupsScreen> createState() => _ManageGroupsScreenState();
}

class _ManageGroupsScreenState extends State<ManageGroupsScreen> {
  final FamilyService _familyService = FamilyService();
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  void _addGroup() {
    showDialog(
      context: context,
      builder: (context) {
        String newGroupName = '';
        return AlertDialog(
          title: const Text('Add New Family', style: TextStyle(fontWeight: FontWeight.bold)),
          content: TextField(
            onChanged: (value) => newGroupName = value,
            decoration: const InputDecoration(hintText: "Enter family name"),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (newGroupName.isNotEmpty) {
                  final navigator = Navigator.of(context);
                  final family = Family(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: newGroupName,
                    createdBy: _currentUserId,
                    members: {_currentUserId: 'admin'}, // Map format
                  );
                  await _familyService.createFamily(family);
                  navigator.pop();
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2891BF)),
              child: const Text('Create', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _removeGroup(Family family) async {
     await _familyService.deleteFamily(family.id);
     if (mounted) {
       ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(content: Text('${family.name} removed')),
       );
     }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Manage Groups', style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<List<Family>>(
        stream: _familyService.getFamiliesStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final families = snapshot.data ?? [];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                if (families.isEmpty)
                  _buildEmptyState()
                else
                  ...families.map((family) => _buildGroupCard(family)),
                
                const SizedBox(height: 32),
                
                ElevatedButton.icon(
                  onPressed: _addGroup,
                  icon: const Icon(Icons.add),
                  label: const Text('Create New Family', style: TextStyle(fontWeight: FontWeight.bold)),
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
        }
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 60),
          Icon(Icons.family_restroom, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 24),
          const Text('No Families Yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text('Create a family to organize your members.', 
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600)),
        ],
      ),
    );
  }

  Widget _buildGroupCard(Family family) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant, 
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
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.group, color: Color(0xFF2891BF), size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  family.name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(
                  '${family.members.length} members',
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _removeGroup(family),
            icon: const Icon(Icons.delete_outline, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
