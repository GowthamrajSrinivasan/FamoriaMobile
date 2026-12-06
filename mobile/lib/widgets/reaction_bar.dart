import 'package:flutter/material.dart';
import 'reaction_badge.dart';
import 'reaction_picker_sheet.dart';

/// Displays the primary like/react button, add-reaction button, reaction
/// summary pills (emojis & stickers), and comments button.
class ReactionBar extends StatelessWidget {
  final Map<String, String> reactions;
  final String currentUserId;
  final int commentsCount;
  final ValueChanged<String?> onReactionChanged;
  final VoidCallback onCommentsTap;
  final bool isDarkOverlay;
  final Widget? trailing;

  const ReactionBar({
    super.key,
    required this.reactions,
    required this.currentUserId,
    required this.commentsCount,
    required this.onReactionChanged,
    required this.onCommentsTap,
    this.isDarkOverlay = false,
    this.trailing,
  });

  String? get _myReaction => reactions[currentUserId];

  List<MapEntry<String, int>> get _groupedReactions {
    final counts = <String, int>{};
    for (final value in reactions.values) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
    final list = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  Future<void> _openPicker(BuildContext context) async {
    final picked = await ReactionPickerSheet.show(
      context,
      currentReaction: _myReaction,
    );
    if (picked == null) return;
    if (picked == _myReaction) {
      onReactionChanged(null);
    } else {
      onReactionChanged(picked);
    }
  }

  void _handlePrimaryTap() {
    if (_myReaction != null) {
      onReactionChanged(null);
    } else {
      onReactionChanged('❤️');
    }
  }

  void _handlePillTap(String reaction) {
    if (_myReaction == reaction) {
      onReactionChanged(null);
    } else {
      onReactionChanged(reaction);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myReaction = _myReaction;
    final grouped = _groupedReactions;
    final iconColor = isDarkOverlay ? Colors.white : Colors.grey.shade600;
    final textColor = isDarkOverlay ? Colors.white : Colors.grey.shade700;
    final pillBg = isDarkOverlay
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.grey.shade100;
    final selectedPillBg = const Color(0xFF2891BF).withValues(
      alpha: isDarkOverlay ? 0.35 : 0.14,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            // Primary Like / Current Reaction toggle (long-press for picker)
            GestureDetector(
              onTap: _handlePrimaryTap,
              onLongPress: () => _openPicker(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (myReaction != null && myReaction != '❤️')
                    ReactionBadge(reaction: myReaction, size: isDarkOverlay ? 26 : 24)
                  else
                    Icon(
                      myReaction == '❤️' ? Icons.favorite : Icons.favorite_border,
                      color: myReaction == '❤️'
                          ? const Color(0xFF2891BF)
                          : iconColor,
                      size: isDarkOverlay ? 26 : 24,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    '${reactions.length}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: textColor,
                      fontSize: isDarkOverlay ? 15 : 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Add Emoji / Sticker Reaction button
            GestureDetector(
              onTap: () => _openPicker(context),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.add_reaction_outlined,
                  size: 18,
                  color: iconColor,
                ),
              ),
            ),
            const SizedBox(width: 18),

            // Comments button
            GestureDetector(
              onTap: onCommentsTap,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chat_bubble_outline,
                    color: iconColor,
                    size: isDarkOverlay ? 24 : 22,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$commentsCount',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: textColor,
                      fontSize: isDarkOverlay ? 15 : 14,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const Spacer(),
              trailing!,
            ],
          ],
        ),

        // Reaction summary pills when there are non-empty reactions
        if (grouped.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: grouped.map((entry) {
              final isMine = myReaction == entry.key;
              return GestureDetector(
                onTap: () => _handlePillTap(entry.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isMine ? selectedPillBg : pillBg,
                    borderRadius: BorderRadius.circular(16),
                    border: isMine
                        ? Border.all(
                            color: const Color(0xFF2891BF),
                            width: 1.2,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ReactionBadge(
                        reaction: entry.key,
                        size: 17,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${entry.value}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isMine ? FontWeight.w700 : FontWeight.w600,
                          color: isMine
                              ? (isDarkOverlay ? Colors.white : const Color(0xFF2891BF))
                              : textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}
