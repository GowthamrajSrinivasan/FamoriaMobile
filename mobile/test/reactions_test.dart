import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:famoria/models/memory.dart';
import 'package:famoria/models/reaction_catalog.dart';
import 'package:famoria/widgets/reaction_bar.dart';
import 'package:famoria/widgets/reaction_picker_sheet.dart';

void main() {
  group('Memory reactions', () {
    test('effectiveReactions merges legacy likes and explicit reactions', () {
      final memory = Memory.fromMap('m1', {
        'albumId': 'a1',
        'title': 'Beach Day',
        'location': 'Goa',
        'date': '2026-12-01',
        'description': '',
        'photoUrls': <String>[],
        'tags': <String>[],
        'createdBy': 'u1',
        'authorId': 'u1',
        'likes': ['u2', 'u3'],
        'reactions': {'u3': '🫶', 'u4': '🥳'},
      });

      final effective = memory.effectiveReactions;
      expect(effective['u2'], '❤️');
      expect(effective['u3'], '🫶');
      expect(effective['u4'], '🥳');
      expect(memory.totalReactionsCount, 3);
      expect(memory.reactionForUser('u4'), '🥳');
    });
  });

  group('ReactionCatalog', () {
    test('provides quick reactions and modern emoji categories', () {
      expect(ReactionCatalog.quickReactions, contains('🫶'));
      expect(ReactionCatalog.displayLabel('🫶'), '🫶');
      expect(ReactionCatalog.emojiCategories.length, greaterThanOrEqualTo(4));
    });
  });

  group('ReactionBar & ReactionPickerSheet widgets', () {
    testWidgets('ReactionBar displays reaction pills and triggers callbacks',
        (tester) async {
      String? updatedReaction;
      var commentsTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReactionBar(
              reactions: const {'u1': '🫶', 'u2': '🫶', 'u3': '🔥'},
              currentUserId: 'u1',
              commentsCount: 4,
              onReactionChanged: (val) => updatedReaction = val,
              onCommentsTap: () => commentsTapped = true,
            ),
          ),
        ),
      );

      expect(find.text('3'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);

      await tester.tap(find.text('4'));
      expect(commentsTapped, isTrue);

      await tester.tap(find.text('2'));
      expect(updatedReaction, isNull);
    });

    testWidgets('ReactionPickerSheet filters emojis and selects an emoji',
        (tester) async {
      String? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReactionPickerSheet(
              onSelected: (val) => selected = val,
            ),
          ),
        ),
      );

      expect(find.text('🫶'), findsWidgets);

      await tester.enterText(find.byType(TextField), 'disco');
      await tester.pumpAndSettle();

      expect(find.text('🪩'), findsOneWidget);
      await tester.tap(find.text('🪩'));
      expect(selected, '🪩');
    });
  });
}
