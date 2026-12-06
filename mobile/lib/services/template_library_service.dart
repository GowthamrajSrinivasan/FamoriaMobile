import '../models/template_library_model.dart';
import 'template_storage_service.dart';

class TemplateLibraryService {
  // Bundled fallback date style (always available offline)
  static final List<TemplateAsset> _bundledDateStyles = [
    TemplateAsset(
      id: 'date_style_001',
      name: 'Famoria Calendar',
      assetPath: 'assets/templates/date_styles/Calender-famoria.png',
      category: TemplateCategory.dateStyles,
      description: 'Standard Famoria Calendar Layout',
    ),
  ];

  /// Fetches the remote `store_templates/manifest.json` (with local cache fallback)
  /// so subsequent synchronous/asynchronous lookups include all uploaded templates.
  static Future<void> ensureLoaded({bool forceRefresh = false}) async {
    await TemplateStorageService.instance.loadManifest(forceRefresh: forceRefresh);
  }

  static List<TemplateAsset> getBackgroundTemplates({PageOrientation? orientation}) {
    final remote = TemplateStorageService.instance.currentManifest.backgrounds;
    if (orientation != null) {
      return remote.where((a) => a.orientation == orientation).toList();
    }
    return remote;
  }

  static List<TemplateAsset> getDateStyleTemplates() {
    final remote = TemplateStorageService.instance.currentManifest.dateStyles;
    final byId = <String, TemplateAsset>{
      for (final asset in _bundledDateStyles) asset.id: asset,
      for (final asset in remote) asset.id: asset,
    };
    return byId.values.toList();
  }

  static List<TemplateAsset> getPhotoTemplates() {
    return TemplateStorageService.instance.currentManifest.photos;
  }

  static TemplateAsset? getAssetById(String assetId) {
    final allAssets = [
      ...getBackgroundTemplates(),
      ...getDateStyleTemplates(),
      ...getPhotoTemplates(),
    ];

    try {
      return allAssets.firstWhere((asset) => asset.id == assetId);
    } catch (_) {
      return null;
    }
  }

  static List<TemplateAsset> getAssetsByCategory(
    TemplateCategory category, {
    PageOrientation? orientation,
  }) {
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
