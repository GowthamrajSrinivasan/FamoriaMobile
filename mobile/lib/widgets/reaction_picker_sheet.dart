import 'package:flutter/material.dart';
import '../models/reaction_catalog.dart';

/// Modern bottom sheet for choosing an emoji reaction.
class ReactionPickerSheet extends StatefulWidget {
  final String? currentReaction;
  final ValueChanged<String> onSelected;
  final String title;

  const ReactionPickerSheet({
    super.key,
    this.currentReaction,
    required this.onSelected,
    this.title = 'React to Memory',
  });

  static Future<String?> show(
    BuildContext context, {
    String? currentReaction,
    String title = 'React to Memory',
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReactionPickerSheet(
        currentReaction: currentReaction,
        title: title,
        onSelected: (value) => Navigator.of(ctx).pop(value),
      ),
    );
  }

  @override
  State<ReactionPickerSheet> createState() => _ReactionPickerSheetState();
}

class _ReactionPickerSheetState extends State<ReactionPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int _selectedCategoryIndex = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<EmojiItem> get _filteredEmojis {
    if (_searchQuery.isEmpty) {
      return ReactionCatalog.emojiCategories[_selectedCategoryIndex].emojis;
    }
    final q = _searchQuery.toLowerCase();
    final results = <EmojiItem>[];
    final seen = <String>{};
    for (final cat in ReactionCatalog.emojiCategories) {
      for (final item in cat.emojis) {
        if (seen.contains(item.emoji)) continue;
        final matches = item.emoji.contains(q) ||
            item.keywords.any((kw) => kw.toLowerCase().contains(q));
        if (matches) {
          seen.add(item.emoji);
          results.add(item);
        }
      }
    }
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surfaceColor = theme.colorScheme.surface;
    final chipBg = isDark ? Colors.white10 : Colors.grey.shade100;
    final emojis = _filteredEmojis;

    return Container(
      height: MediaQuery.of(context).size.height * 0.65,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade400.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                if (widget.currentReaction != null)
                  TextButton(
                    onPressed: () => widget.onSelected(widget.currentReaction!),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Remove',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Quick Reactions Strip
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: ReactionCatalog.quickReactions.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final emoji = ReactionCatalog.quickReactions[index];
                final isSelected = widget.currentReaction == emoji;
                return GestureDetector(
                  onTap: () => widget.onSelected(emoji),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF2891BF).withValues(alpha: 0.18)
                          : chipBg,
                      borderRadius: BorderRadius.circular(14),
                      border: isSelected
                          ? Border.all(color: const Color(0xFF2891BF), width: 1.5)
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(emoji, style: const TextStyle(fontSize: 22)),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: InputDecoration(
                hintText: 'Search emojis...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: chipBg,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          if (_searchQuery.isEmpty)
            SizedBox(
              height: 46,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                scrollDirection: Axis.horizontal,
                itemCount: ReactionCatalog.emojiCategories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = ReactionCatalog.emojiCategories[index];
                  final isSelected = _selectedCategoryIndex == index;
                  return ChoiceChip(
                    label: Text('${cat.icon} ${cat.title}'),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedCategoryIndex = index),
                    selectedColor: const Color(0xFF2891BF).withValues(alpha: 0.16),
                    backgroundColor: chipBg,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFF2891BF)
                          : theme.colorScheme.onSurface,
                    ),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  );
                },
              ),
            ),

          Expanded(
            child: emojis.isEmpty
                ? Center(
                    child: Text(
                      'No matching emojis',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 6,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: emojis.length,
                    itemBuilder: (context, index) {
                      final item = emojis[index];
                      final isSelected = widget.currentReaction == item.emoji;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onSelected(item.emoji),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF2891BF).withValues(alpha: 0.18)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: isSelected
                                ? Border.all(
                                    color: const Color(0xFF2891BF),
                                    width: 1.5,
                                  )
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            item.emoji,
                            style: const TextStyle(fontSize: 28),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
