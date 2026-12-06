class EmojiItem {
  final String emoji;
  final List<String> keywords;

  const EmojiItem(this.emoji, this.keywords);
}

class EmojiCategory {
  final String id;
  final String title;
  final String icon;
  final List<EmojiItem> emojis;

  const EmojiCategory({
    required this.id,
    required this.title,
    required this.icon,
    required this.emojis,
  });
}

class ReactionCatalog {
  static const List<String> quickReactions = [
    '❤️',
    '🫶',
    '😂',
    '🥹',
    '🔥',
    '🥳',
    '👏',
    '💯',
  ];

  static String displayLabel(String value) => value;

  static const List<EmojiCategory> emojiCategories = [
    EmojiCategory(
      id: 'modern',
      title: 'Trending & Modern',
      icon: '✨',
      emojis: [
        EmojiItem('🫶', ['heart hands', 'love', 'care', 'modern']),
        EmojiItem('🥹', ['holding back tears', 'emotional', 'touched', 'aww']),
        EmojiItem('🫠', ['melting', 'cute', 'overwhelmed', 'hot']),
        EmojiItem('🫡', ['salute', 'respect', 'yes']),
        EmojiItem('🫣', ['peeking', 'shy', 'omg']),
        EmojiItem('🫢', ['gasp', 'oops', 'surprise']),
        EmojiItem('🫨', ['shaking', 'shocked', 'excited']),
        EmojiItem('🩷', ['pink heart', 'love', 'cute']),
        EmojiItem('🩵', ['light blue heart', 'love', 'calm']),
        EmojiItem('🩶', ['grey heart', 'silver', 'love']),
        EmojiItem('🪻', ['hyacinth', 'flower', 'lavender']),
        EmojiItem('🪽', ['wing', 'angel', 'fly']),
        EmojiItem('🫧', ['bubbles', 'clean', 'fun']),
        EmojiItem('🪩', ['disco', 'party', 'dance']),
        EmojiItem('🤌', ['chefs kiss', 'perfect', 'italian']),
        EmojiItem('✨', ['sparkles', 'magic', 'shine']),
        EmojiItem('🔥', ['fire', 'lit', 'amazing']),
        EmojiItem('💯', ['100', 'perfect', 'facts']),
        EmojiItem('👑', ['crown', 'king', 'queen', 'best']),
        EmojiItem('🦋', ['butterfly', 'pretty', 'nature']),
        EmojiItem('🤯', ['mind blown', 'wow', 'crazy']),
        EmojiItem('🤩', ['star struck', 'excited', 'wow']),
        EmojiItem('💥', ['boom', 'pow', 'wow']),
        EmojiItem('🧿', ['nazar', 'blessing', 'protect']),
      ],
    ),
    EmojiCategory(
      id: 'smileys',
      title: 'Smileys & Vibes',
      icon: '😊',
      emojis: [
        EmojiItem('😀', ['happy', 'smile', 'grin']),
        EmojiItem('😂', ['laugh', 'crying laughing', 'funny', 'lol']),
        EmojiItem('🤣', ['rofl', 'laughing', 'hilarious']),
        EmojiItem('😊', ['blush', 'warm', 'smile']),
        EmojiItem('😇', ['angel', 'innocent', 'blessed']),
        EmojiItem('🥰', ['hearts', 'adore', 'love']),
        EmojiItem('😍', ['heart eyes', 'love', 'crush']),
        EmojiItem('😘', ['kiss', 'love', 'mwah']),
        EmojiItem('🥳', ['party', 'celebrate', 'birthday']),
        EmojiItem('😎', ['cool', 'sunglasses', 'chill']),
        EmojiItem('🤗', ['hug', 'warm', 'care']),
        EmojiItem('🤭', ['giggle', 'teehee', 'shy']),
        EmojiItem('🤔', ['think', 'hmm', 'wonder']),
        EmojiItem('😮', ['wow', 'surprised', 'gasp']),
        EmojiItem('😭', ['sob', 'tears', 'aww']),
        EmojiItem('🙏', ['pray', 'thank you', 'grateful']),
        EmojiItem('💪', ['strong', 'muscle', 'proud']),
        EmojiItem('🤝', ['handshake', 'deal', 'together']),
        EmojiItem('👏', ['clap', 'bravo', 'applause']),
        EmojiItem('🙌', ['yay', 'hands up', 'celebrate']),
      ],
    ),
    EmojiCategory(
      id: 'family',
      title: 'Family & Celebrations',
      icon: '🏡',
      emojis: [
        EmojiItem('❤️', ['red heart', 'love', 'like']),
        EmojiItem('🧡', ['orange heart', 'warm', 'love']),
        EmojiItem('💛', ['yellow heart', 'joy', 'friendship']),
        EmojiItem('💚', ['green heart', 'nature', 'love']),
        EmojiItem('💙', ['blue heart', 'trust', 'love']),
        EmojiItem('💜', ['purple heart', 'love', 'sweet']),
        EmojiItem('💖', ['sparkling heart', 'love']),
        EmojiItem('💝', ['gift heart', 'love']),
        EmojiItem('💐', ['bouquet', 'flowers', 'congrats']),
        EmojiItem('🎂', ['cake', 'birthday', 'party']),
        EmojiItem('🥂', ['cheers', 'toast', 'celebrate']),
        EmojiItem('🎉', ['party popper', 'congrats', 'yay']),
        EmojiItem('🎊', ['confetti', 'celebrate']),
        EmojiItem('🎈', ['balloon', 'birthday', 'fun']),
        EmojiItem('🎁', ['gift', 'present', 'surprise']),
        EmojiItem('🏡', ['home', 'family', 'house']),
        EmojiItem('🫂', ['hugging', 'embrace', 'family']),
        EmojiItem('👶', ['baby', 'cute', 'little']),
        EmojiItem('🐾', ['paw', 'pet', 'dog', 'cat']),
        EmojiItem('📸', ['camera', 'photo', 'memory']),
      ],
    ),
    EmojiCategory(
      id: 'nature',
      title: 'Travel & Moments',
      icon: '🌈',
      emojis: [
        EmojiItem('🌞', ['sun', 'bright', 'summer']),
        EmojiItem('🌈', ['rainbow', 'hope', 'colorful']),
        EmojiItem('🌊', ['ocean', 'beach', 'wave']),
        EmojiItem('🏔️', ['mountain', 'trip', 'hike']),
        EmojiItem('🏕️', ['camping', 'outdoors', 'nature']),
        EmojiItem('✈️', ['plane', 'travel', 'vacation']),
        EmojiItem('🌅', ['sunrise', 'sunset', 'view']),
        EmojiItem('🌸', ['cherry blossom', 'spring', 'flower']),
        EmojiItem('🌻', ['sunflower', 'happy', 'bright']),
        EmojiItem('🍀', ['clover', 'lucky', 'green']),
        EmojiItem('🍕', ['pizza', 'food', 'yum']),
        EmojiItem('☕', ['coffee', 'cozy', 'morning']),
        EmojiItem('🍰', ['cake', 'sweet', 'dessert']),
        EmojiItem('🎵', ['music', 'song', 'vibe']),
        EmojiItem('⭐', ['star', 'favorite', 'great']),
        EmojiItem('🌟', ['glowing star', 'amazing']),
        EmojiItem('🌙', ['moon', 'night', 'dream']),
        EmojiItem('❄️', ['snow', 'winter', 'cold']),
      ],
    ),
  ];
}
