import 'package:flutter/material.dart';
import '../models/album.dart';
import '../services/album_service.dart';
import '../widgets/album_card.dart';
import '../widgets/create_album_modal.dart';
import 'album_details_screen.dart';

class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key});

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen> with TickerProviderStateMixin {
  final AlbumService _albumService = AlbumService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  late TabController _tabController;
  int _tabCount = 1;
  List<String> _categories = ['All'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 1, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Album>>(
      stream: _albumService.getAlbumsStream(),
      builder: (context, snapshot) {
        final albums = snapshot.data ?? [];
        
        // Extract unique categories
        final categories = ['All', ...albums.map((a) => a.category).toSet()];
        
        // Update TabController if categories changed
        if (categories.length != _categories.length) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() {
              final oldIndex = _tabController.index;
              _tabController.dispose();
              _categories = categories;
              _tabCount = categories.length;
              _tabController = TabController(
                length: _tabCount,
                vsync: this,
                initialIndex: oldIndex < _tabCount ? oldIndex : 0,
              );
            });
          });
        }

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 15, 20, 10),
                  child: Image.asset(
                    'assets/icon/app_icon.png',
                    height: 32,
                    fit: BoxFit.contain,
                  ),
                ),

                // Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search, color: Colors.grey.shade400, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (value) {
                              setState(() {
                                _searchQuery = value.toLowerCase();
                              });
                            },
                            decoration: const InputDecoration(
                              hintText: 'Search your memories...',
                              hintStyle: TextStyle(
                                color: Color(0xFF6B7280),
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

                const SizedBox(height: 10),

                // Tabs - only build if controller is in sync
                if (_categories.length > 1 && _tabController.length == _categories.length)
                  TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    indicatorColor: Theme.of(context).primaryColor,
                    labelColor: Colors.black,
                    unselectedLabelColor: Colors.grey,
                    labelStyle: const TextStyle(fontWeight: FontWeight.bold),
                    tabs: _categories.map((cat) => Tab(text: cat)).toList(),
                  ),

                const SizedBox(height: 10),
                
                // Header Section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Albums',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Showing ${_categories[_tabController.index.clamp(0, _categories.length - 1)]} collections',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // Content List
                Expanded(
                  child: snapshot.connectionState == ConnectionState.waiting
                      ? Center(child: CircularProgressIndicator(color: Theme.of(context).primaryColor))
                      : _buildAlbumsList(albums),
                ),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) => const CreateAlbumModal(),
              );
            },
            backgroundColor: Theme.of(context).primaryColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            child: const Icon(Icons.add, color: Colors.white, size: 30),
          ),
        );
      },
    );
  }

  Widget _buildAlbumsList(List<Album> allAlbums) {
    if (_categories.isEmpty || _tabController.index >= _categories.length || _tabController.length != _categories.length) {
      return const Center(child: CircularProgressIndicator());
    }
    final int safeIndex = _tabController.index.clamp(0, _categories.length - 1);
    final selectedCategory = _categories[safeIndex];
    final filteredAlbums = allAlbums.where((a) {
      final matchesCat = selectedCategory == 'All' || a.category == selectedCategory;
      final matchesSearch = _searchQuery.isEmpty || a.name.toLowerCase().contains(_searchQuery);
      return matchesCat && matchesSearch;
    }).toList();

    if (filteredAlbums.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.collections_outlined, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              'No albums in this category',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      physics: const BouncingScrollPhysics(),
      itemCount: filteredAlbums.length,
      itemBuilder: (context, index) {
        final album = filteredAlbums[index];
        return AlbumCard(
          title: album.name,
          id: album.id,
          photoCount: album.photoCount,
          imageUrl: album.coverPhoto,
          onTap: () {
            if (selectedCategory == 'All') {
              // Automatically switch to the corresponding category tab
              final catIndex = _categories.indexOf(album.category);
              if (catIndex != -1 && catIndex != _tabController.index) {
                _tabController.animateTo(catIndex);
                setState(() {}); // Refresh subtitle
                return;
              }
            }
            
            // If already in dynamic tab or no category switch needed, go to details
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AlbumDetailsScreen(album: album),
              ),
            );
          },
        );
      },
    );
  }
}
