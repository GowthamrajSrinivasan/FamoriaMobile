import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/album.dart';
import '../models/memory.dart';
import '../services/memory_service.dart';
import '../widgets/create_album_modal.dart';
import '../widgets/decrypted_image.dart';
import '../widgets/comments_sheet.dart';
import '../services/decryption_manager.dart';
import '../services/interaction_service.dart';

class AlbumDetailsScreen extends StatefulWidget {
  final Album album;

  const AlbumDetailsScreen({super.key, required this.album});

  @override
  State<AlbumDetailsScreen> createState() => _AlbumDetailsScreenState();
}

class _AlbumDetailsScreenState extends State<AlbumDetailsScreen> {
  final MemoryService _memoryService = MemoryService();
  final DecryptionManager _decryptionManager = DecryptionManager();
  final InteractionService _interactionService = InteractionService();
  final ScrollController _scrollController = ScrollController();
  final Map<int, TransformationController> _transformationControllers = {};
  late PageController _pageController;
  int _currentIndex = 0;
  bool _isGridView = false;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _scrollController.dispose();
    for (final controller in _transformationControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TransformationController _getTransformationController(int index) {
    return _transformationControllers.putIfAbsent(
      index,
      () => TransformationController(),
    );
  }

  void _onTransformationChanged(int index) {
    final controller = _transformationControllers[index];
    if (controller == null) return;
    final scale = controller.value.getMaxScaleOnAxis();
    if (scale > 1.0 && !_isZoomed) {
      setState(() => _isZoomed = true);
    } else if (scale <= 1.0 && _isZoomed) {
      setState(() => _isZoomed = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: StreamBuilder<List<Memory>>(
        stream: _memoryService.getMemoriesStream(albumId: widget.album.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            debugPrint('Error loading album ${widget.album.id}: ${snapshot.error}');
            return Center(
              child: Text(
                'Error loading photos\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.white));
          }

          final memories = snapshot.data ?? [];
          debugPrint('Album ${widget.album.id} loaded: ${memories.length} memories');
          
          final List<({String url, Memory memory})> entries = [];
          for (var m in memories) {
            // Filter out memories with no photos to avoid issues
            if (m.photoUrls.isEmpty) continue;
            
            for (var u in m.photoUrls) {
              entries.add((url: u, memory: m));
            }
          }

          if (entries.isEmpty) {
            debugPrint('Album has memories but no valid photo entries found.');
            return _buildEmptyState();
          }

          return Stack(
            children: [
              // Main Content: Grid or Individual
              _isGridView 
                ? _buildGridView(entries) 
                : _buildIndividualView(entries),

              // Header Overlay
              _buildHeader(entries.length),

              // Bottom Info Overlay (Only in Individual View)
              if (!_isGridView && _currentIndex < entries.length) 
                _buildBottomInfo(entries[_currentIndex]),
            ],
          );
        },
      ),
    );
  }

  Widget _buildGridView(List<({String url, Memory memory})> entries) {
    return Padding(
      padding: const EdgeInsets.only(top: 120),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollEndNotification) {
            final double gridOffset = _scrollController.offset;
            // Rough estimate for grid: 3-column, approx 130px height per row
            final int currentRow = (gridOffset / 130).floor();
            final int currentIndex = currentRow * 3;
            
            final nextIndices = List.generate(9, (i) => currentIndex + 3 + i)
                .where((i) => i >= 0 && i < entries.length);
            
            final nextUrls = nextIndices.map((i) => entries[i].url).toList();
            if (nextUrls.isNotEmpty) {
              _decryptionManager.preDecrypt(nextUrls);
            }
          }
          return false;
        },
        child: GridView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            return GestureDetector(
              onTap: () {
                _pageController.dispose();
                setState(() {
                  _isGridView = false;
                  _currentIndex = index;
                  _isZoomed = false;
                  _pageController = PageController(initialPage: index);
                });
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: DecryptedImage(
                  imageUrl: entries[index].url,
                  albumId: widget.album.id,
                  fit: BoxFit.cover,
                  cacheWidth: 300,
                  placeholder: Container(color: Colors.grey.shade900),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildIndividualView(List<({String url, Memory memory})> entries) {
    return PageView.builder(
      controller: _pageController,
      itemCount: entries.length,
      physics: _isZoomed
          ? const NeverScrollableScrollPhysics()
          : const BouncingScrollPhysics(),
      onPageChanged: (index) {
        setState(() {
          _currentIndex = index;
          _isZoomed = false;
        });
      },
      itemBuilder: (context, index) {
        final controller = _getTransformationController(index);
        return InteractiveViewer(
          transformationController: controller,
          onInteractionUpdate: (_) => _onTransformationChanged(index),
          onInteractionEnd: (_) => _onTransformationChanged(index),
          minScale: 1.0,
          maxScale: 4.0,
          child: Center(
            child: DecryptedImage(
              imageUrl: entries[index].url,
              albumId: widget.album.id,
              fit: BoxFit.contain,
              placeholder: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(int total) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final isOwner = widget.album.createdBy == currentUserId;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black.withValues(alpha: 0.8), Colors.transparent],
          ),
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 8),
            // Grid/Individual Toggle
            IconButton(
              onPressed: () => setState(() => _isGridView = !_isGridView),
              icon: Icon(_isGridView ? Icons.view_carousel : Icons.grid_view, color: Colors.white),
            ),
            if (isOwner)
              IconButton(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (context) => CreateAlbumModal(album: widget.album),
                  );
                },
                icon: const Icon(Icons.edit_outlined, color: Colors.white),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.album.name,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (!_isGridView)
                    Text(
                      '${_currentIndex + 1} / $total photos',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomInfo(({String url, Memory memory}) entry) {
    final memory = entry.memory;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: StreamBuilder<Memory>(
        stream: _memoryService.getMemoryStream(memory.id),
        initialData: memory,
        builder: (context, snapshot) {
          final liveMemory = snapshot.data ?? memory;
          final isLiked = liveMemory.likes.contains(currentUserId);

          return Container(
            padding: const EdgeInsets.fromLTRB(20, 40, 20, 40),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black.withValues(alpha: 0.9), Colors.transparent],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  liveMemory.title,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.location_on, color: Colors.white.withValues(alpha: 0.7), size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '${liveMemory.location} • ${liveMemory.date}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _toggleLike(liveMemory, isLiked),
                      child: Row(
                        children: [
                          Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            color: isLiked ? const Color(0xFF2891BF) : Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Text('${liveMemory.likes.length}', style: const TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    GestureDetector(
                      onTap: () => _showComments(liveMemory),
                      child: Row(
                        children: [
                          const Icon(Icons.chat_bubble_outline, color: Colors.white),
                          const SizedBox(width: 8),
                          Text('${liveMemory.commentsCount}', style: const TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.share_outlined, color: Colors.white),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _toggleLike(Memory memory, bool isCurrentlyLiked) async {
    try {
      await _interactionService.toggleLike(
        memoryId: memory.id,
        postOwnerId: memory.authorId,
        isCurrentlyLiked: isCurrentlyLiked,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update like: $e')),
      );
    }
  }

  void _showComments(Memory memory) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CommentsSheet(
        memoryId: memory.id,
        postOwnerId: memory.authorId,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          ),
          const SizedBox(height: 20),
          Icon(Icons.photo_library_outlined, size: 64, color: Colors.grey.shade600),
          const SizedBox(height: 16),
          Text(
            'No photos in this album',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade400,
            ),
          ),
        ],
      ),
    );
  }
}
