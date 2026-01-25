import '../models/template_library_model.dart';

class TemplateLibraryService {
  // This service manages the template library assets
  
  static List<TemplateAsset> getBackgroundTemplates({PageOrientation? orientation}) {
    final allBackgrounds = [
      // Portrait backgrounds
      TemplateAsset(
        id: 'bg_portrait_001',
        name: 'Elegant Pink',
        assetPath: 'assets/templates/backgrounds/portrait/bg_001.png',
        category: TemplateCategory.backgrounds,
        orientation: PageOrientation.portrait,
        description: 'Soft pink gradient background',
      ),
      TemplateAsset(
        id: 'bg_portrait_002',
        name: 'Floral Dream',
        assetPath: 'assets/templates/backgrounds/portrait/bg_002.png',
        category: TemplateCategory.backgrounds,
        orientation: PageOrientation.portrait,
        description: 'Delicate floral pattern',
      ),
      TemplateAsset(
        id: 'bg_portrait_003',
        name: 'Minimalist White',
        assetPath: 'assets/templates/backgrounds/portrait/bg_003.png',
        category: TemplateCategory.backgrounds,
        orientation: PageOrientation.portrait,
        description: 'Clean white background',
      ),
      
      // Landscape backgrounds
      TemplateAsset(
        id: 'bg_landscape_001',
        name: 'Sunset Horizon',
        assetPath: 'assets/templates/backgrounds/landscape/bg_001.png',
        category: TemplateCategory.backgrounds,
        orientation: PageOrientation.landscape,
        description: 'Warm sunset gradient',
      ),
      TemplateAsset(
        id: 'bg_landscape_002',
        name: 'Ocean Breeze',
        assetPath: 'assets/templates/backgrounds/landscape/bg_002.png',
        category: TemplateCategory.backgrounds,
        orientation: PageOrientation.landscape,
        description: 'Cool blue tones',
      ),
      TemplateAsset(
        id: 'bg_landscape_003',
        name: 'Forest Green',
        assetPath: 'assets/templates/backgrounds/landscape/bg_003.png',
        category: TemplateCategory.backgrounds,
        orientation: PageOrientation.landscape,
        description: 'Nature-inspired green',
      ),
    ];

    if (orientation != null) {
      return allBackgrounds
          .where((asset) => asset.orientation == orientation)
          .toList();
    }
    return allBackgrounds;
  }

  static List<TemplateAsset> getDateStyleTemplates() {
    return [
      TemplateAsset(
        id: 'date_style_001',
        name: 'Classic Grid',
        assetPath: 'assets/templates/date_styles/style_001.png',
        category: TemplateCategory.dateStyles,
        description: 'Traditional calendar grid with clean typography',
      ),
      TemplateAsset(
        id: 'date_style_002',
        name: 'Modern Minimal',
        assetPath: 'assets/templates/date_styles/style_002.png',
        category: TemplateCategory.dateStyles,
        description: 'Sleek minimalist date display',
      ),
      TemplateAsset(
        id: 'date_style_003',
        name: 'Handwritten',
        assetPath: 'assets/templates/date_styles/style_003.png',
        category: TemplateCategory.dateStyles,
        description: 'Casual handwritten font style',
      ),
      TemplateAsset(
        id: 'date_style_004',
        name: 'Bold Numbers',
        assetPath: 'assets/templates/date_styles/style_004.png',
        category: TemplateCategory.dateStyles,
        description: 'Large, bold date numbers',
      ),
    ];
  }

  static List<TemplateAsset> getPhotoTemplates() {
    return [
      TemplateAsset(
        id: 'photo_template_001',
        name: 'Family Portrait',
        assetPath: 'assets/templates/photos/photo_001.jpg',
        category: TemplateCategory.photos,
        description: 'Happy family portrait',
      ),
      TemplateAsset(
        id: 'photo_template_002',
        name: 'Celebration',
        assetPath: 'assets/templates/photos/photo_002.jpg',
        category: TemplateCategory.photos,
        description: 'Birthday celebration moment',
      ),
      TemplateAsset(
        id: 'photo_template_003',
        name: 'Nature Scene',
        assetPath: 'assets/templates/photos/photo_003.jpg',
        category: TemplateCategory.photos,
        description: 'Beautiful landscape',
      ),
      TemplateAsset(
        id: 'photo_template_004',
        name: 'Pet Photo',
        assetPath: 'assets/templates/photos/photo_004.jpg',
        category: TemplateCategory.photos,
        description: 'Adorable pet moment',
      ),
      TemplateAsset(
        id: 'photo_template_005',
        name: 'Food & Dining',
        assetPath: 'assets/templates/photos/photo_005.jpg',
        category: TemplateCategory.photos,
        description: 'Delicious meal',
      ),
      TemplateAsset(
        id: 'photo_template_006',
        name: 'Travel Memory',
        assetPath: 'assets/templates/photos/photo_006.jpg',
        category: TemplateCategory.photos,
        description: 'Adventure snapshot',
      ),
    ];
  }

  static TemplateAsset? getAssetById(String assetId) {
    final allAssets = [
      ...getBackgroundTemplates(),
      ...getDateStyleTemplates(),
      ...getPhotoTemplates(),
    ];
    
    try {
      return allAssets.firstWhere((asset) => asset.id == assetId);
    } catch (e) {
      return null;
    }
  }

  static List<TemplateAsset> getAssetsByCategory(TemplateCategory category, {PageOrientation? orientation}) {
    switch (category) {
      case TemplateCategory.backgrounds:
        return getBackgroundTemplates(orientation: orientation);
      case TemplateCategory.dateStyles:
        return getDateStyleTemplates();
      case TemplateCategory.photos:
        return getPhotoTemplates();
    }
  }
}
