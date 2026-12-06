import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/template_library_model.dart';
import '../../services/template_library_service.dart';
import '../../services/template_storage_service.dart';
import '../../services/memory_service.dart'; // Added
import '../../services/decryption_manager.dart'; // Added
import '../../widgets/decrypted_image.dart'; // Added
import 'package:path_provider/path_provider.dart'; // Added
import '../../models/memory.dart'; // Added

enum ImageSourceType {
  localPhotos,
  famoriaPhotos, // Added option
  templates,
}

class TemplateLibraryModal extends StatefulWidget {
  final TemplateCategory category;
  final PageOrientation? orientation;
  final String? currentAssetId; // Currently selected template asset ID
  final Function(String assetId, File? localFile) onAssetSelected;

  const TemplateLibraryModal({
    super.key,
    required this.category,
    this.orientation,
    this.currentAssetId,
    required this.onAssetSelected,
  });

  @override
  State<TemplateLibraryModal> createState() => _TemplateLibraryModalState();
}

class _TemplateLibraryModalState extends State<TemplateLibraryModal>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoadingTemplates = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadRemoteTemplates();
  }

  Future<void> _loadRemoteTemplates() async {
    await TemplateLibraryService.ensureLoaded();
    if (mounted) {
      setState(() {
        _isLoadingTemplates = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _getCategoryDisplayName() {
    switch (widget.category) {
      case TemplateCategory.backgrounds:
        return 'Background';
      case TemplateCategory.dateStyles:
        return 'Date Style';
      case TemplateCategory.photos:
        return 'Photo';
    }
  }

  Future<void> _pickLocalImage() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      // Generate a unique ID for local files
      final localId = 'local_${DateTime.now().millisecondsSinceEpoch}';
      widget.onAssetSelected(localId, File(image.path));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoryName = _getCategoryDisplayName();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: double.infinity,
        height: MediaQuery.of(context).size.height * 0.72,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Select $categoryName',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Segmented Tab Bar
            Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.08)
                    : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelPadding: EdgeInsets.zero,
                splashBorderRadius: BorderRadius.circular(9),
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: theme.primaryColor,
                ),
                labelColor: Colors.white,
                unselectedLabelColor:
                    isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                tabs: const [
                  Tab(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Famoria'),
                      ),
                    ),
                  ),
                  Tab(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Templates'),
                      ),
                    ),
                  ),
                  Tab(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Local Photos'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Famoria Photos Tab (First)
                  _buildFamoriaPhotosTab(),

                  // Templates Tab
                  _buildTemplatesGrid(),

                  // Local Photos Tab
                  _buildLocalPhotosTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnavailablePreview(bool isDark) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: isDark ? Colors.white.withOpacity(0.06) : Colors.grey.shade200,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.image_not_supported_outlined,
              color: Colors.grey.shade400, size: 36),
          const SizedBox(height: 8),
          Text(
            'Preview Unavailable',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplatesGrid() {
    if (_isLoadingTemplates) {
      return const Center(child: CircularProgressIndicator());
    }
    final templates = TemplateLibraryService.getAssetsByCategory(
      widget.category,
      orientation: widget.orientation,
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (templates.isEmpty) {
      final isBackground = widget.category == TemplateCategory.backgrounds;
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withOpacity(0.06)
                      : Colors.grey.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isBackground
                      ? Icons.wallpaper_outlined
                      : Icons.photo_library_outlined,
                  size: 40,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isBackground
                    ? 'No background templates yet'
                    : 'No templates available',
                style: TextStyle(
                  color: isDark ? Colors.grey.shade200 : Colors.grey.shade800,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Select an image from Famoria or Local Photos instead.',
                style: TextStyle(
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.8,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: templates.length,
      itemBuilder: (context, index) {
        final template = templates[index];
        final isSelected = template.id == widget.currentAssetId;

        return GestureDetector(
          onTap: () {
            widget.onAssetSelected(template.id, null);
            Navigator.of(context).pop();
          },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? Theme.of(context).primaryColor : Colors.grey.shade300,
                width: isSelected ? 3 : 1,
              ),
              boxShadow: [
                if (isSelected)
                  BoxShadow(
                    color: Theme.of(context).primaryColor.withOpacity(0.3),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        template.isRemote
                            ? FutureBuilder<File?>(
                                future: TemplateStorageService.instance
                                    .resolveAssetFile(template, thumbnail: true),
                                builder: (ctx, snap) {
                                  if (snap.connectionState ==
                                      ConnectionState.waiting) {
                                    return Container(
                                      color: isDark
                                          ? Colors.white.withOpacity(0.06)
                                          : Colors.grey.shade200,
                                      child: const Center(
                                        child: SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                  final file = snap.data;
                                  if (file != null) {
                                    return Image.file(
                                      file,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: double.infinity,
                                    );
                                  }
                                  return _buildUnavailablePreview(isDark);
                                },
                              )
                            : Image.asset(
                                template.displayPath,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                errorBuilder: (ctx, err, stack) =>
                                    _buildUnavailablePreview(isDark),
                              ),
                        if (isSelected)
                          Positioned.fill(
                            child: Container(
                              color: Theme.of(context).primaryColor.withOpacity(0.2),
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.check,
                                    color: Theme.of(context).primaryColor,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    color: isSelected 
                      ? Theme.of(context).primaryColor.withOpacity(0.1)
                      : Colors.white,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          template.name,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isSelected ? Theme.of(context).primaryColor : Colors.black,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (template.description != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            template.description!,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLocalPhotosTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.photo_library,
            size: 80,
            color: Theme.of(context).primaryColor.withOpacity(0.7),
          ),
          const SizedBox(height: 24),
          Text(
            'Choose from your photos',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.grey.shade200 : Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Select an image from your device gallery',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: _pickLocalImage,
            icon: const Icon(Icons.folder_open),
            label: const Text('Browse Photos'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFamoriaPhotosTab() {
    // We only show Famoria photos when picking photos, not backgrounds/dates generally
    // But allowing it for backgrounds is also cool.
    
    return StreamBuilder<List<Memory>>(
      stream: MemoryService().getMemoriesStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
           return const Center(child: CircularProgressIndicator());
        }
        
        final memories = snapshot.data ?? [];
        // Flatten to list of photos
        final List<Map<String, String>> photos = [];
        for (var m in memories) {
          for (var url in m.photoUrls) {
            photos.add({'url': url, 'albumId': m.albumId});
          }
        }

        if (photos.isEmpty) {
          return Center(
             child: Column(
               mainAxisAlignment: MainAxisAlignment.center,
               children: [
                 Icon(Icons.photo_album_outlined, size: 60, color: Colors.grey.shade400),
                 const SizedBox(height: 16),
                 Text('No photos found in your Famoria memories', style: TextStyle(color: Colors.grey.shade600))
               ],
             )
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 1.0,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: photos.length,
          itemBuilder: (context, index) {
            final photo = photos[index];
            final url = photo['url']!;
            final albumId = photo['albumId'];

            return GestureDetector(
              onTap: () => _selectFamoriaPhoto(url, albumId),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: DecryptedImage(
                  imageUrl: url,
                  albumId: albumId,
                  isEncrypted: true, // Assuming stored photos are encrypted
                  fit: BoxFit.cover,
                  cacheWidth: 200, // Optimize thumbnail
                ),
              ),
            );
          },
        );
      }
    );
  }

  Future<void> _selectFamoriaPhoto(String url, String? albumId) async {
    // Show Loading
    showDialog(
      context: context, 
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator())
    );

    try {
      final decryptionManager = DecryptionManager();
      // Fetch full res
      final Uint8List bytes = await decryptionManager.getDecryptedImage(
        url,
        forceDecrypt: true, // Assuming encrypted
      );

      // Write to temp file
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/famoria_select_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await tempFile.writeAsBytes(bytes);

      if (mounted) {
         Navigator.pop(context); // Close loading
         widget.onAssetSelected(url, tempFile); // Return file
         Navigator.pop(context); // Close Library Modal
      }
    } catch (e) {
      if (mounted) {
         Navigator.pop(context);
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load image: $e')));
      }
    }
  }
}
