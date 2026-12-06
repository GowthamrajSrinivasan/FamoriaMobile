enum TemplateCategory {
  backgrounds,
  dateStyles,
  photos,
}

enum PageOrientation {
  portrait,
  landscape,
}

class TemplateAsset {
  final String id;
  final String name;
  final String assetPath;
  final TemplateCategory category;
  final PageOrientation? orientation; // Only for backgrounds
  final String? description;
  final String? previewPath; // Optional thumbnail
  final String? storagePath; // Firebase Storage path for full-res asset
  final String? thumbStoragePath; // Firebase Storage path for thumbnail

  TemplateAsset({
    required this.id,
    required this.name,
    required this.assetPath,
    required this.category,
    this.orientation,
    this.description,
    this.previewPath,
    this.storagePath,
    this.thumbStoragePath,
  });

  bool get isRemote => storagePath != null && storagePath!.isNotEmpty;

  String get displayPath => previewPath ?? assetPath;
}

class TemplateSelection {
  String? backgroundAssetId;
  String? dateStyleAssetId;
  Map<String, String> photoAssetIds; // slotId -> assetId
  
  TemplateSelection({
    this.backgroundAssetId,
    this.dateStyleAssetId,
    this.photoAssetIds = const {},
  });

  TemplateSelection copyWith({
    String? backgroundAssetId,
    String? dateStyleAssetId,
    Map<String, String>? photoAssetIds,
  }) {
    return TemplateSelection(
      backgroundAssetId: backgroundAssetId ?? this.backgroundAssetId,
      dateStyleAssetId: dateStyleAssetId ?? this.dateStyleAssetId,
      photoAssetIds: photoAssetIds ?? this.photoAssetIds,
    );
  }
}
