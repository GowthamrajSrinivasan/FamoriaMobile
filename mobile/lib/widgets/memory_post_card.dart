import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'decrypted_image.dart';
import '../screens/photo_viewer_screen.dart';
import '../models/memory.dart';
import '../services/interaction_service.dart';
import 'comments_sheet.dart';
import 'reaction_bar.dart';

class MemoryPostCard extends StatefulWidget {
  final Memory memory;
  final bool isLiked; // This can be removed soon as we use memory.likes

  const MemoryPostCard({
    super.key,
    required this.memory,
    this.isLiked = false,
  });

  @override
  State<MemoryPostCard> createState() => _MemoryPostCardState();
}

class _MemoryPostCardState extends State<MemoryPostCard> {
  int _currentIndex = 0;
  final InteractionService _interactionService = InteractionService();
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  late Map<String, String> _localReactions;

  @override
  void initState() {
    super.initState();
    _localReactions = Map<String, String>.from(widget.memory.effectiveReactions);
  }

  @override
  void didUpdateWidget(MemoryPostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memory.reactions != widget.memory.reactions ||
        oldWidget.memory.likes != widget.memory.likes) {
      _localReactions = Map<String, String>.from(widget.memory.effectiveReactions);
    }
  }

  void _setReaction(String? reaction) async {
    if (_currentUserId.isEmpty) return;
    final previous = Map<String, String>.from(_localReactions);

    // Optimistic Update
    setState(() {
      if (reaction == null || reaction.isEmpty) {
        _localReactions.remove(_currentUserId);
      } else {
        _localReactions[_currentUserId] = reaction;
      }
    });

    try {
      await _interactionService.setReaction(
        memoryId: widget.memory.id,
        postOwnerId: widget.memory.authorId,
        reaction: reaction,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _localReactions = previous;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update reaction: $e')),
      );
    }
  }

  void _showComments() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CommentsSheet(
        memoryId: widget.memory.id,
        postOwnerId: widget.memory.authorId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            SizedBox(
              height: 320,
              width: double.infinity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: widget.memory.photoUrls.isEmpty
                    ? Container(color: Colors.grey.shade200, child: const Icon(Icons.broken_image))
                    : PageView.builder(
                        itemCount: widget.memory.photoUrls.length,
                        onPageChanged: (index) {
                          setState(() {
                            _currentIndex = index;
                          });
                        },
                        itemBuilder: (context, index) {
                          return GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => PhotoViewerScreen(
                                    memory: widget.memory,
                                    initialIndex: index,
                                  ),
                                ),
                              );
                            },
                            child: DecryptedImage(
                              imageUrl: widget.memory.photoUrls[index],
                              albumId: widget.memory.albumId,
                              height: 320,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          );
                        },
                      ),
              ),
            ),
            
            // Image Count Indicator
            if (widget.memory.photoUrls.length > 1)
              Positioned(
                top: 15,
                left: 15,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    '${_currentIndex + 1} / ${widget.memory.photoUrls.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

            // Subtle Dots for multi-image
            if (widget.memory.photoUrls.length > 1)
              Positioned(
                bottom: 15,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: widget.memory.photoUrls.asMap().entries.map((entry) {
                    return Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _currentIndex == entry.key
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.5),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        
        // Interaction Row
        ReactionBar(
          reactions: _localReactions,
          currentUserId: _currentUserId,
          commentsCount: widget.memory.commentsCount,
          onReactionChanged: _setReaction,
          onCommentsTap: _showComments,
        ),

        const SizedBox(height: 12),
        Text(
          widget.memory.title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              Icons.location_on_outlined, 
              size: 16, 
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              widget.memory.location,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              Icons.calendar_month_outlined, 
              size: 16, 
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              widget.memory.date,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
