import 'package:firebase_core/firebase_core.dart';
import 'package:famoria/services/firestore_service.dart';
import 'package:famoria/services/flashcard_service.dart';
import 'package:famoria/firebase_options.dart';

/// Script to generate flashcards from knowledge base items and push them to Firestore
///
/// Run this script with: flutter run -t scripts/generate_flashcards.dart
void main() async {
  print('========================================');
  print('Flashcard Generation Script');
  print('========================================\n');

  // Initialize Firebase
  print('Initializing Firebase...');
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  print('Firebase initialized!\n');

  final firestoreService = FirestoreService();
  final flashcardService = FlashcardService();

  try {
    // Step 1: Fetch all knowledge base items
    print('Step 1: Fetching knowledge base items from Firestore...');
    final knowledgeItems = await firestoreService.getKnowledgeBaseOnce();
    print('Found ${knowledgeItems.length} knowledge base items\n');

    if (knowledgeItems.isEmpty) {
      print('No knowledge base items found. Please add knowledge base items first.');
      return;
    }

    // Step 2: Generate flashcards
    print('Step 2: Generating flashcards from knowledge base...');
    final flashcards = flashcardService.generateFlashcardsFromKnowledge(knowledgeItems);
    print('Generated ${flashcards.length} flashcards\n');

    if (flashcards.isEmpty) {
      print('No flashcards generated. Check your knowledge base content.');
      return;
    }

    // Step 3: Display summary
    print('Flashcard Summary:');
    final categories = flashcards.map((card) => card.category).toSet();
    for (final category in categories) {
      final count = flashcards.where((card) => card.category == category).length;
      print('  - $category: $count flashcards');
    }
    print('');

    // Step 4: Push flashcards to Firestore
    print('Step 3: Pushing flashcards to Firestore...');
    await firestoreService.addFlashcardsBatch(flashcards);
    print('Successfully pushed ${flashcards.length} flashcards to Firestore!\n');

    print('========================================');
    print('Flashcard generation completed!');
    print('========================================');
  } catch (e) {
    print('Error: $e');
  }
}
