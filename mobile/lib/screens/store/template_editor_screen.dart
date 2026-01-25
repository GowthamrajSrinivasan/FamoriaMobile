import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../models/template_model.dart';
import '../../models/template_library_model.dart';
import '../../services/pdf_export_service.dart';
import '../../services/template_library_service.dart';
import 'template_library_modal.dart';
import '../../widgets/image_crop_editor.dart';

class TemplateEditorScreen extends StatefulWidget {
  final Template template;

  const TemplateEditorScreen({super.key, required this.template});

  @override
  State<TemplateEditorScreen> createState() => _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends State<TemplateEditorScreen> {
  final Map<String, File> _photos = {};
  final Map<String, CropData> _crops = {};
  bool _isGenerating = false;
  final PdfExportService _pdfService = PdfExportService();

  // Template selection state
  File? _backgroundFile;
  File? _dateStyleFile;
  String? _backgroundAssetId;
  String? _dateStyleAssetId;
  Map<String, String> _photoAssetIds = {};

  @override
  void initState() {
    super.initState();
    _loadPreviousSelections();
  }

  Future<void> _loadPreviousSelections() async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'template_selection_${widget.template.id}';
    final selectionJson = prefs.getString(key);
    
    if (selectionJson != null) {
      try {
        final data = json.decode(selectionJson);
        setState(() {
          _backgroundAssetId = data['backgroundAssetId'];
          _dateStyleAssetId = data['dateStyleAssetId'];
          _photoAssetIds = Map<String, String>.from(data['photoAssetIds'] ?? {});
        });

        // Load template assets into files
        await _loadTemplateAssets();
      } catch (e) {
        debugPrint('Error loading previous selections: $e');
      }
    }
  }

  Future<void> _saveSelections() async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'template_selection_${widget.template.id}';
    final data = {
      'backgroundAssetId': _backgroundAssetId,
      'dateStyleAssetId': _dateStyleAssetId,
      'photoAssetIds': _photoAssetIds,
    };
    await prefs.setString(key, json.encode(data));
  }

  Future<void> _loadTemplateAssets() async {
    // Load background from template
    if (_backgroundAssetId != null && !_backgroundAssetId!.startsWith('local_')) {
      final asset = TemplateLibraryService.getAssetById(_backgroundAssetId!);
      if (asset != null) {
        // For asset-based backgrounds, we'll use them directly in PDF export
        // No need to load as File here
      }
    }

    // Load date style from template
    if (_dateStyleAssetId != null && !_dateStyleAssetId!.startsWith('local_')) {
      final asset = TemplateLibraryService.getAssetById(_dateStyleAssetId!);
      if (asset != null) {
        // Similar to background, use in PDF export
      }
    }

    // Load photos from templates
    for (final entry in _photoAssetIds.entries) {
      final slotId = entry.key;
      final assetId = entry.value;
      
      if (!assetId.startsWith('local_')) {
        final asset = TemplateLibraryService.getAssetById(assetId);
        if (asset != null) {
          // For templates, we need to convert asset path to actual file
          // This will be handled in the preview/export
        }
      }
    }
  }

  void _showTemplateLibrary(TemplateCategory category, {String? slotId}) {
    final bool isLandscape = widget.template.pageSize.contains('Landscape');
    final orientation = isLandscape ? PageOrientation.landscape : PageOrientation.portrait;

    String? currentAssetId;
    if (category == TemplateCategory.backgrounds) {
      currentAssetId = _backgroundAssetId;
    } else if (category == TemplateCategory.dateStyles) {
      currentAssetId = _dateStyleAssetId;
    } else if (slotId != null) {
      currentAssetId = _photoAssetIds[slotId];
    }

    showDialog(
      context: context,
      builder: (context) => TemplateLibraryModal(
        category: category,
        orientation: category == TemplateCategory.backgrounds ? orientation : null,
        currentAssetId: currentAssetId,
        onAssetSelected: (assetId, localFile) {
          setState(() {
            if (category == TemplateCategory.backgrounds) {
              _backgroundAssetId = assetId;
              if (localFile != null) {
                _backgroundFile = localFile;
              } else {
                // Load from asset
                final asset = TemplateLibraryService.getAssetById(assetId);
                _backgroundFile = null; // Will use asset path in PDF
              }
            } else if (category == TemplateCategory.dateStyles) {
              _dateStyleAssetId = assetId;
              if (localFile != null) {
                _dateStyleFile = localFile;
              } else {
                final asset = TemplateLibraryService.getAssetById(assetId);
                _dateStyleFile = null;
              }
            } else if (slotId != null) {
              _photoAssetIds[slotId] = assetId;
              if (localFile != null) {
                _photos[slotId] = localFile;
                _crops[slotId] = CropData();
              } else {
                // For template photos, we'll handle them differently
                final asset = TemplateLibraryService.getAssetById(assetId);
                if (asset != null) {
                  // Mark this for loading from asset
                  _photos.remove(slotId);
                }
              }
            }
          });
          _saveSelections();
        },
      ),
    );
  }

  Future<void> _exportPdf() async {
    setState(() => _isGenerating = true);
    
    try {
      final pdfBytes = await _pdfService.generatePdf(
        template: widget.template,
        photos: _photos,
        crops: _crops,
        backgroundFile: _backgroundFile,
        backgroundAssetId: _backgroundAssetId,
        dateStyleAssetId: _dateStyleAssetId,
        photoAssetIds: _photoAssetIds,
      );
      
      await _pdfService.previewPdf(pdfBytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  void _openCropEditor(String slotId) {
    File? imageFile = _photos[slotId];
    String? assetPath;
    
    // If no local file, check if we have a template asset
    if (imageFile == null && _photoAssetIds.containsKey(slotId)) {
      final assetId = _photoAssetIds[slotId]!;
      final asset = TemplateLibraryService.getAssetById(assetId);
      if (asset != null) {
        assetPath = asset.assetPath;
      }
    }

    // Only open if we have an image
    if (imageFile == null && assetPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add an image first to adjust it')),
      );
      return;
    }

    final currentCrop = _crops[slotId] ?? CropData();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ImageCropEditor(
        imageFile: imageFile,
        assetPath: assetPath,
        initialCropData: currentCrop,
        onCropChanged: (newCropData) {
          setState(() {
            _crops[slotId] = newCropData;
          });
        },
        onClose: () => Navigator.of(context).pop(),
      ),
    );
  }

  Widget _buildPreviewImage(String slotId) {
    // Check if we have a local file
    if (_photos.containsKey(slotId)) {
      return Image.file(_photos[slotId]!, fit: BoxFit.cover);
    }

    // Check if we have a template asset
    if (_photoAssetIds.containsKey(slotId)) {
      final assetId = _photoAssetIds[slotId]!;
      final asset = TemplateLibraryService.getAssetById(assetId);
      if (asset != null) {
        return Image.asset(asset.assetPath, fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => const Icon(Icons.image, color: Colors.white),
        );
      }
    }

    return const Icon(Icons.add_photo_alternate, color: Colors.white);
  }

  Widget _buildBackgroundPreview() {
    // Local file takes precedence
    if (_backgroundFile != null) {
      return Image.file(_backgroundFile!, fit: BoxFit.cover);
    }

    // Check template asset
    if (_backgroundAssetId != null && !_backgroundAssetId!.startsWith('local_')) {
      final asset = TemplateLibraryService.getAssetById(_backgroundAssetId!);
      if (asset != null) {
        return Image.asset(asset.assetPath, fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => Container(color: const Color(0xFFFFE6E6)),
        );
      }
    }

    // Default background
    return Container(color: const Color(0xFFFFE6E6));
  }

  @override
  Widget build(BuildContext context) {
    final bool isLandscape = widget.template.pageSize.contains('Landscape');
    final double aspectRatio = isLandscape ? 1.414 : 1 / 1.414;
    final double baseWidth = isLandscape ? 842.0 : 595.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.template.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.wallpaper),
            onPressed: () => _showTemplateLibrary(TemplateCategory.backgrounds),
            tooltip: 'Change Background',
          ),
          if (widget.template.type == TemplateType.calendar)
            IconButton(
              icon: const Icon(Icons.calendar_today),
              onPressed: () => _showTemplateLibrary(TemplateCategory.dateStyles),
              tooltip: 'Change Date Style',
            ),
          IconButton(
            icon: const Icon(Icons.print),
            onPressed: _isGenerating ? null : _exportPdf,
            tooltip: 'Print / Export PDF',
          )
        ],
      ),
      body: _isGenerating 
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: AspectRatio(
                        aspectRatio: aspectRatio, 
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final scale = constraints.maxWidth / baseWidth;
                            
                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 10,
                                  )
                                ]
                              ),
                              child: Stack(
                                children: [
                                  // Background
                                  Positioned.fill(
                                    child: _buildBackgroundPreview(),
                                  ),
                        
                                  // Slots
                                  ...widget.template.slots.map((slot) {
                                    final hasImage = _photos.containsKey(slot.id) || 
                                                    _photoAssetIds.containsKey(slot.id);
                                    final cropData = _crops[slot.id] ?? CropData();
                                    
                                    return Positioned(
                                      left: slot.x * scale,
                                      top: slot.y * scale,
                                      width: slot.width * scale,
                                      height: slot.height * scale,
                                      child: GestureDetector(
                                        onTap: () => _showTemplateLibrary(
                                          TemplateCategory.photos,
                                          slotId: slot.id,
                                        ),
                                        onLongPress: hasImage ? () => _openCropEditor(slot.id) : null,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Colors.grey.withOpacity(0.3),
                                            border: Border.all(
                                              color: hasImage 
                                                ? Theme.of(context).primaryColor.withOpacity(0.5)
                                                : Colors.grey.shade400,
                                              width: hasImage ? 2 : 1,
                                            ),
                                          ),
                                          child: Stack(
                                            children: [
                                              // Image with crop transformation
                                              ClipRect(
                                                child: Transform.scale(
                                                  scale: cropData.scale,
                                                  child: Transform.translate(
                                                    offset: Offset(cropData.dx, cropData.dy),
                                                    child: _buildPreviewImage(slot.id),
                                                  ),
                                                ),
                                              ),
                                              // Long-press hint when image exists
                                              if (hasImage)
                                                Positioned(
                                                  bottom: 4,
                                                  right: 4,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black.withOpacity(0.6),
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons.touch_app,
                                                          size: 10 * scale,
                                                          color: Colors.white,
                                                        ),
                                                        SizedBox(width: 2 * scale),
                                                        Text(
                                                          'Hold to adjust',
                                                          style: TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 8 * scale,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                        
                                  // Texts
                                  ...widget.template.texts.map((text) {
                                    return Positioned(
                                      left: text.x * scale,
                                      top: text.y * scale,
                                      child: Text(
                                        text.defaultValue,
                                        style: TextStyle(
                                          fontSize: text.fontSize * scale,
                                          fontFamily: text.font,
                                          color: Color(text.color).withOpacity(1.0),
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            );
                          }
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.grey.shade100,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.touch_app, size: 16),
                        const SizedBox(width: 4),
                        const Text('Tap to add image'),
                        const SizedBox(width: 16),
                        Icon(Icons.pan_tool, size: 16, color: Colors.grey.shade700),
                        const SizedBox(width: 4),
                        Text('Hold to adjust', style: TextStyle(color: Colors.grey.shade700)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        Chip(
                          avatar: const Icon(Icons.wallpaper, size: 16),
                          label: Text(_backgroundAssetId != null ? 'Custom BG' : 'Default BG'),
                        ),
                        if (widget.template.type == TemplateType.calendar)
                          Chip(
                            avatar: const Icon(Icons.calendar_today, size: 16),
                            label: Text(_dateStyleAssetId != null ? 'Custom Dates' : 'Default Dates'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
    );
  }
}
