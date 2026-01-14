import 'package:flutter/material.dart';
import '../models/album.dart';
import '../services/album_service.dart';
import '../widgets/album_card.dart';
import '../widgets/memory_post_card.dart';
import '../widgets/create_album_modal.dart';

class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key});

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen> {
  final AlbumService _albumService = AlbumService();
  int _selectedCategoryIndex = 0;
  final List<String> _categories = ['All Albums', 'Vacations', 'Kids', 'Holidays', 'Home', 'Events'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 15, 20, 10),
              child: const Text(
                'Famoria',
                style: TextStyle(
                  color: Color(0xFFFF385C),
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F4F7),
                  borderRadius: BorderRadius.circular(25),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: Colors.grey.shade400, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Search your memories...',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    Icon(Icons.tune, color: Colors.grey.shade600, size: 22),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Category Tabs
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                itemCount: _categories.length,
                itemBuilder: (context, index) {
                  final isSelected = _selectedCategoryIndex == index;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedCategoryIndex = index;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: isSelected ? const Color(0xFFFF385C) : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          _categories[index],
                          style: TextStyle(
                            color: isSelected ? Colors.black : Colors.grey.shade600,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const Divider(height: 1),

            const SizedBox(height: 20),

            // Dynamic section header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedCategoryIndex == 0 ? 'Albums' : _categories[_selectedCategoryIndex],
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _selectedCategoryIndex == 0 
                      ? 'Organize your memories by collection'
                      : 'Memories from ${_categories[_selectedCategoryIndex]}',
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Content List (Albums or Memory Posts)
            Expanded(
              child: _selectedCategoryIndex == 0
                ? _buildAlbumsList()
                : _buildCategoryFeed(),
            ),
          ],
        ),
      ),
      floatingActionButton: _selectedCategoryIndex == 0 
        ? FloatingActionButton(
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) => const CreateAlbumModal(),
              );
            },
            backgroundColor: const Color(0xFFFF385C),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            child: const Icon(Icons.add, color: Colors.white, size: 30),
          )
        : null,
    );
  }

  Widget _buildAlbumsList() {
    return StreamBuilder<List<Album>>(
      stream: _albumService.getAlbumsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFFFF385C)),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Error loading albums: ${snapshot.error}'),
          );
        }

        final albums = snapshot.data ?? [];

        if (albums.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.collections_outlined, size: 64, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text(
                  'No albums yet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Create your first album to get started',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade400,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          physics: const BouncingScrollPhysics(),
          itemCount: albums.length,
          itemBuilder: (context, index) {
            final album = albums[index];
            return AlbumCard(
              title: album.name,
              photoCount: album.photoCount,
              imageUrl: album.coverPhoto,
            );
          },
        );
      },
    );
  }

  Widget _buildCategoryFeed() {
    // Mock data for specific categories
    final List<Widget> items = [];
    
    if (_categories[_selectedCategoryIndex] == 'Vacations') {
      items.add(
        const MemoryPostCard(
          title: 'Beach Day',
          location: 'Malibu',
          date: 'January 10, 2026',
          imageUrl: 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?q=80&w=2073&auto=format&fit=crop',
          isLiked: false,
        ),
      );
    } else if (_categories[_selectedCategoryIndex] == 'Home') {
       items.add(
        const MemoryPostCard(
          title: 'Cozy Living Room',
          location: 'Home',
          date: 'January 5, 2026',
          imageUrl: 'https://images.unsplash.com/photo-1586023492125-27b2c045efd7?q=80&w=2158&auto=format&fit=crop',
          isLiked: true,
        ),
      );
    } else {
      // General placeholder if no specific mock data
      items.add(
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 50),
              Icon(Icons.photo_library_outlined, size: 60, color: Colors.grey.shade300),
              const SizedBox(height: 20),
              Text(
                'No memories yet in ${_categories[_selectedCategoryIndex]}',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      physics: const BouncingScrollPhysics(),
      children: items,
    );
  }
}
