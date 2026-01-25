import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/decrypted_image.dart';
import '../models/memory.dart';
import '../services/interaction_service.dart';
import '../services/memory_service.dart';
import '../widgets/comments_sheet.dart';

class PhotoViewerScreen extends StatefulWidget {
  final Memory memory;
  final int initialIndex;

  const PhotoViewerScreen({
    super.key,
    required this.memory,
    this.initialIndex = 0,
  });

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  final List<TransformationController> _transformationControllers = [];
  bool _isZoomed = false;

  final InteractionService _interactionService = InteractionService();
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    for (int i = 0; i < widget.memory.photoUrls.length; i++) {
      _transformationControllers.add(TransformationController());
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (var controller in _transformationControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onTransformationChanged() {
    final controller = _transformationControllers[_currentIndex];
    final scale = controller.value.getMaxScaleOnAxis();
    if (scale > 1.0 && !_isZoomed) {
      setState(() => _isZoomed = true);
    } else if (scale <= 1.0 && _isZoomed) {
      setState(() => _isZoomed = false);
    }
  }


  void _showComments() {
    print('🔵 Comment button tapped!');
    print('🔵 Memory ID: ${widget.memory.id}');
    print('🔵 Post Owner ID: ${widget.memory.authorId}');
    
    try {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) {
          print('🟢 Building CommentsSheet...');
          return CommentsSheet(
            memoryId: widget.memory.id,
            postOwnerId: widget.memory.authorId,
          );
        },
      ).then((value) {
        print('🟡 Modal closed');
      }).catchError((error) {
        print('🔴 Error showing modal: $error');
      });
    } catch (e) {
      print('🔴 Exception in _showComments: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.memory.photoUrls.length,
            physics: _isZoomed ? const NeverScrollableScrollPhysics() : const BouncingScrollPhysics(),
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
                _isZoomed = false;
              });
            },
            itemBuilder: (context, index) {
              return InteractiveViewer(
                transformationController: _transformationControllers[index],
                onInteractionUpdate: (_) => _onTransformationChanged(),
                onInteractionEnd: (_) => _onTransformationChanged(),
                minScale: 1.0,
                maxScale: 4.0,
                child: Center(
                  child: DecryptedImage(
                    imageUrl: widget.memory.photoUrls[index],
                    albumId: widget.memory.albumId,
                    fit: BoxFit.contain,
                    placeholder: const Center(child: CircularProgressIndicator(color: Colors.white)),
                  ),
                ),
              );
            },
          ),
          
          // Custom Header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 50, 20, 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withValues(alpha: 0.7), Colors.transparent],
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.memory.title,
                          style: const TextStyle(
                            color: Colors.white, 
                            fontSize: 18, 
                            fontWeight: FontWeight.bold
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${widget.memory.location} • ${widget.memory.date}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7), 
                            fontSize: 13
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_currentIndex + 1} / ${widget.memory.photoUrls.length}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),

          // Interaction Bar (Bottom)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: StreamBuilder<Memory>(
              stream: MemoryService().getMemoryStream(widget.memory.id),
              initialData: widget.memory,
              builder: (context, snapshot) {
                final memory = snapshot.data ?? widget.memory;
                final isLiked = memory.likes.contains(_currentUserId);
                
                return Container(
                  padding: const EdgeInsets.fromLTRB(25, 20, 25, 40),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Colors.black.withValues(alpha: 0.7), Colors.transparent],
                    ),
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => _toggleLike(isLiked),
                        child: Row(
                          children: [
                            Icon(
                              isLiked ? Icons.favorite : Icons.favorite_border,
                              color: isLiked ? const Color(0xFF2891BF) : Colors.white,
                              size: 28,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${memory.likes.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 30),
                      GestureDetector(
                        onTap: _showComments,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.chat_bubble_outline,
                              color: Colors.white,
                              size: 26,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${memory.commentsCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _toggleLike(bool isCurrentlyLiked) async {
    try {
      await _interactionService.toggleLike(
        memoryId: widget.memory.id,
        postOwnerId: widget.memory.authorId,
        isCurrentlyLiked: isCurrentlyLiked,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update like: $e')),
      );
    }
  }
}
