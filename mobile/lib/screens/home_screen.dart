import 'package:flutter/material.dart';
import '../models/memory.dart';
import '../services/memory_service.dart';
import '../widgets/memory_post_card.dart';
import '../services/decryption_manager.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MemoryService _memoryService = MemoryService();
  final DecryptionManager _decryptionManager = DecryptionManager();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // App Bar / Logo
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
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant, 
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.search, 
                      color: Theme.of(context).colorScheme.onSurfaceVariant, 
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value.toLowerCase();
                          });
                        },
                        decoration: InputDecoration(
                          hintText: 'Search your memories...',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade600, // Darker hint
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
            
            const SizedBox(height: 30),
            
            // Your Memories Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   const Text(
                    'Your Memories',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  StreamBuilder<List<Memory>>(
                    stream: _memoryService.getMemoriesStream(),
                    builder: (context, snapshot) {
                      final count = snapshot.data?.length ?? 0;
                      return Text(
                        '$count moments capturing precious memories',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey.shade600, // Darker subtitle
                          fontWeight: FontWeight.w500,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 25),
            
            // List of Memories
            Expanded(
              child: StreamBuilder<List<Memory>>(
                stream: _memoryService.getMemoriesStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                      child: CircularProgressIndicator(color: Theme.of(context).primaryColor),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }

                  final memories = (snapshot.data ?? []).where((m) {
                    if (_searchQuery.isEmpty) return true;
                    return m.title.toLowerCase().contains(_searchQuery) ||
                           m.location.toLowerCase().contains(_searchQuery);
                  }).toList();

                  if (memories.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.auto_awesome_outlined, size: 64, color: Colors.grey.shade300),
                          const SizedBox(height: 16),
                          Text(
                            'No memories yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap the Upload button to add your first memory',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification is ScrollEndNotification) {
                        // Estimate current index based on typical item height (320 + 15 + 19 + 6 + 16 + 6 + 14 + 16 + 6 + 14 + 30 ~= 460)
                        final double itemHeight = 460.0;
                        final int currentIndex = (_scrollController.offset / itemHeight).floor();
                        
                        final nextIndices = List.generate(3, (i) => currentIndex + i + 1)
                            .where((i) => i >= 0 && i < memories.length);
                        
                        final nextUrls = nextIndices
                            .map((i) => memories[i].photoUrls)
                            .expand((urls) => urls)
                            .toList();
                            
                        if (nextUrls.isNotEmpty) {
                          _decryptionManager.preDecrypt(nextUrls);
                        }
                      }
                      return false;
                    },
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                      physics: const BouncingScrollPhysics(),
                      itemCount: memories.length,
                      itemBuilder: (context, index) {
                        final memory = memories[index];
                        return Column(
                          children: [
                            MemoryPostCard(
                              title: memory.title,
                              location: memory.location,
                              date: memory.date,
                              imageUrl: memory.photoUrls.isNotEmpty 
                                ? memory.photoUrls.first 
                                : 'https://images.unsplash.com/photo-1511285560929-80b456fea0bc?q=60&w=800&auto=format&fit=crop',
                              albumId: memory.albumId,
                              isLiked: false,
                            ),
                            const SizedBox(height: 30),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
