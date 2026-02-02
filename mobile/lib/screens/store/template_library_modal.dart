import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/template_library_model.dart';
import '../../services/template_library_service.dart';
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
  ImageSourceType _selectedSourceType = ImageSourceType.templates;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this); // Changed to 3
    _tabController.addListener(() {
      setState(() {
        if (_tabController.index == 0) {
           _selectedSourceType = ImageSourceType.templates;
        } else if (_tabController.index == 1) {
           _selectedSourceType = ImageSourceType.famoriaPhotos;
        } else {
           _selectedSourceType = ImageSourceType.localPhotos;
        }
      });
    });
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

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.7,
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
            const SizedBox(height: 16),

            // Tab Bar
            Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(25),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  color: Theme.of(context).primaryColor,
                ),
                labelColor: Colors.white,
                unselectedLabelColor: Colors.grey.shade700,
                tabs: const [
                  Tab(text: 'Templates'),
                  Tab(text: 'Famoria'), // New Tab
                  Tab(text: 'Local Photos'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Templates Tab
                  _buildTemplatesGrid(),
                  
                  // Famoria Photos Tab (New)
                  _buildFamoriaPhotosTab(),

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

  Widget _buildTemplatesGrid() {
    final templates = TemplateLibraryService.getAssetsByCategory(
      widget.category,
      orientation: widget.orientation,
    );

    if (templates.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.photo_library_outlined, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No templates available',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
            ),
          ],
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
                        Image.asset(
                          template.displayPath,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          errorBuilder: (ctx, err, stack) => Container(
                            color: Colors.grey.shade200,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.image_not_supported, 
                                  color: Colors.grey.shade400, size: 48),
                                const SizedBox(height: 8),
                                Text(
                                  'Preview\nUnavailable',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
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
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.photo_library,
            size: 80,
            color: Theme.of(context).primaryColor.withOpacity(0.5),
          ),
          const SizedBox(height: 24),
          Text(
            'Choose from your photos',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Select an image from your device gallery',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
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
