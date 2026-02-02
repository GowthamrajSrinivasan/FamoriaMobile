import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'albums_screen.dart';
import 'add_memory_screen.dart';
import 'store_screen.dart';
import 'profile_screen.dart';
import '../widgets/upload_progress_widget.dart';
import '../services/deep_link_manager.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;

  final List<Widget> _screens = [
    const HomeScreen(),
    const AlbumsScreen(),
    const SizedBox.shrink(), // Placeholder for Upload
    const StoreScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // Initialize Deep Link Manager
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DeepLinkManager().init(context);
    });
  }

  @override
  void dispose() {
    DeepLinkManager().dispose();
    super.dispose();
  }

  void _onItemTapped(int index) {
    if (index == 2) {
      // Navigate to AddMemoryScreen
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AddMemoryScreen()),
      );
      return;
    }
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          body: IndexedStack(
            index: _selectedIndex,
            children: _screens,
          ),
          bottomNavigationBar: Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Theme.of(context).primaryColor.withValues(alpha: 0.05),
                  blurRadius: 30,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavIcon(0, Icons.home_outlined, Icons.home),
                _buildNavIcon(1, Icons.photo_library_outlined, Icons.photo_library),
                _buildNavIcon(2, Icons.add_circle_outline, Icons.add_circle, isUpload: true),
                _buildNavIcon(3, Icons.shopping_bag_outlined, Icons.shopping_bag),
                _buildNavIcon(4, Icons.person_outline, Icons.person),
              ],
            ),
          ),
        ),
        const UploadProgressWidget(),
      ],
    );
  }

  Widget _buildNavIcon(int index, IconData icon, IconData activeIcon, {bool isUpload = false}) {
    final isSelected = _selectedIndex == index && !isUpload;
    
    return GestureDetector(
      onTap: () => _onItemTapped(index),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF2891BF).withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          isSelected ? activeIcon : icon,
          color: isSelected
              ? const Color(0xFF2891BF)
              : isUpload
                  ? const Color(0xFF2891BF)
                  : Colors.grey.shade600,
          size: isUpload ? 32 : 26,
        ),
      ),
    );
  }
}
