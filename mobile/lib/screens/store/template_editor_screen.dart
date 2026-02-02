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
import 'package:screenshot/screenshot.dart';
import 'package:gal/gal.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'dart:typed_data';
import 'package:uuid/uuid.dart';

class TemplateEditorScreen extends StatefulWidget {
  final Template template;

  const TemplateEditorScreen({super.key, required this.template});

  @override
  State<TemplateEditorScreen> createState() => _TemplateEditorScreenState();
}

class CustomTextOverlay {
  String id;
  String text;
  Color color;
  double fontSize;
  Offset position;

  CustomTextOverlay({
    required this.id,
    this.text = 'New Text',
    this.color = Colors.black,
    this.fontSize = 24,
    this.position = const Offset(100, 100),
  });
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
  
  // New features state
  final ScreenshotController _screenshotController = ScreenshotController();
  final List<CustomTextOverlay> _customTexts = [];
  final Map<String, ColorFilter?> _imageFilters = {};
  Color? _backgroundColor;
  Color _pickerColor = Colors.white; // Current color in picker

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
        backgroundColor: _backgroundColor,
        customTexts: _customTexts,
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

  Future<void> _saveToGallery() async {
    setState(() => _isGenerating = true);
    
    // Slight delay to ensure content is ready
    await Future.delayed(const Duration(milliseconds: 100));

    try {
      // Reconstruct the widget for capture to avoid screen-bounds issues
      final bool isLandscape = widget.template.pageSize.contains('Landscape');
      final double baseWidth = isLandscape ? 842.0 : 595.0;
      final double baseHeight = isLandscape ? 595.0 : 842.0;

      // We render at 2x resolution
      final double targetWidth = baseWidth * 2;
      final double targetHeight = baseHeight * 2;
      final double scale = 2.0;

      final widgetToCapture = Container(
        width: targetWidth,
        height: targetHeight,
        decoration: BoxDecoration(
          color: Colors.white,
        ),
        child: Stack(
          children: [
            // Background
            Positioned.fill(
              child: _buildBackgroundPreview(),
            ),
            
            // Date Style / Calendar Overlay
            if (widget.template.type == TemplateType.calendar)
              Positioned.fill(
                child: _buildDateStylePreview(),
              ),

            // Slots
            ...widget.template.slots.map((slot) {
              final cropData = _crops[slot.id] ?? CropData();
              
              // Rendered Slot Dimensions
              final slotW = slot.width * scale;
              final slotH = slot.height * scale;

              return Positioned(
                left: slot.x * scale,
                top: slot.y * scale,
                width: slotW,
                height: slotH,
                child: Container(
                    width: slotW,
                    height: slotH,
                    child: ClipRect(
                      child: Transform.scale(
                        scale: cropData.scale,
                        child: Transform.translate(
                          offset: Offset(cropData.dx * slotW, cropData.dy * slotH),
                          child: _buildPreviewImage(slot.id),
                        ),
                      ),
                    ),
                  ),
              );
            }),

            // Static Texts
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
                    // Ensure no decoration needed for export
                    decoration: TextDecoration.none,
                  ),
                ),
              );
            }),

             // Custom Texts
            ..._customTexts.map((textOverlay) {
              return Positioned(
                left: textOverlay.position.dx * scale,
                top: textOverlay.position.dy * scale,
                child: Text(
                  textOverlay.text,
                  style: TextStyle(
                    fontSize: textOverlay.fontSize * scale,
                    color: textOverlay.color,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        blurRadius: 2.0 * scale,
                        color: Colors.black.withOpacity(0.5),
                        offset: Offset(1.0 * scale, 1.0 * scale),
                      ),
                    ],
                    decoration: TextDecoration.none, 
                  ),
                ),
              );
            }),
          ],
        ),
      );

      final Uint8List? imageBytes = await _screenshotController.captureFromWidget(
        widgetToCapture,
        delay: const Duration(milliseconds: 100),
        pixelRatio: 1.0, // Widget is already scaled 2x via dimensions
        context: context,
      );
      
      if (imageBytes != null) {
        // Save using Gal
        await Gal.putImageBytes(
          imageBytes,
          name: "famoria_collage_${DateTime.now().millisecondsSinceEpoch}",
        );
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Saved to Gallery!'), 
              backgroundColor: Colors.green
            ),
          );
        }
      } else {
        throw Exception('Failed to generate image');
      }
    } on GalException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Access denied: ${e.type.message}'), 
            backgroundColor: Colors.red
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Failed to save: $e'),
            backgroundColor: Colors.red
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  void _addCustomText() {
    setState(() {
      _customTexts.add(CustomTextOverlay(
        id: const Uuid().v4(),
      ));
    });
  }

  void _editCustomText(CustomTextOverlay textOverlay) {
    TextEditingController textCtrl = TextEditingController(text: textOverlay.text);
    Color currentColor = textOverlay.color;
    double currentSize = textOverlay.fontSize;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('Edit Text'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: textCtrl, decoration: const InputDecoration(labelText: 'Text')),
                  const SizedBox(height: 16),
                  const Text('Size'),
                  Slider(
                    value: currentSize,
                    min: 10,
                    max: 100,
                    divisions: 90,
                    label: currentSize.round().toString(),
                    onChanged: (val) => setState(() => currentSize = val),
                  ),
                  const SizedBox(height: 16),
                  const Text('Color'),
                  BlockPicker(
                    pickerColor: currentColor,
                    onColorChanged: (color) => setState(() => currentColor = color),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _customTexts.removeWhere((t) => t.id == textOverlay.id);
                  });
                  Navigator.pop(context);
                  // Update parent state
                  this.setState(() {}); 
                },
                child: const Text('Delete', style: TextStyle(color: Colors.red)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                   this.setState(() {
                     final index = _customTexts.indexWhere((t) => t.id == textOverlay.id);
                     if (index != -1) {
                       _customTexts[index] = CustomTextOverlay(
                         id: textOverlay.id,
                         text: textCtrl.text,
                         color: currentColor,
                         fontSize: currentSize,
                         position: textOverlay.position,
                       );
                     }
                   });
                   Navigator.pop(context);
                },
                child: const Text('Save'),
              ),
            ],
          );
        }
      ),
    );
  }

  void _pickBackgroundColor() {
     showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pick Background Color'),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: _pickerColor,
            onColorChanged: (color) => _pickerColor = color,
          ),
        ),
        actions: [
          TextButton(
             onPressed: () {
               setState(() {
                 _backgroundColor = _pickerColor;
                 _backgroundAssetId = null; // Clear asset if solid color chosen
                 _backgroundFile = null;
               });
               Navigator.of(context).pop();
             },
             child: const Text('Select'),
          ),
        ],
      ),
    );
  }

  void _showFilterSelector(String slotId) {
    // Basic Color Filters
    final filters = <String, ColorFilter?>{
      'None': null,
      'B&W': const ColorFilter.mode(Colors.grey, BlendMode.saturation),
      'Sepia': const ColorFilter.matrix([
        0.393, 0.769, 0.189, 0, 0,
        0.349, 0.686, 0.168, 0, 0,
        0.272, 0.534, 0.131, 0, 0,
        0, 0, 0, 1, 0,
      ]),
      'Invert': const ColorFilter.matrix([
        -1, 0, 0, 0, 255,
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
      ]),
      'Vivid': const ColorFilter.matrix([
        1.2, 0, 0, 0, 0,
        0, 1.2, 0, 0, 0,
        0, 0, 1.2, 0, 0,
        0, 0, 0, 1, 0,
      ]), // Saturation boost approximation
    };

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Container(
          height: 150,
          padding: const EdgeInsets.all(16),
          child: Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               const Text('Apply Filter', style: TextStyle(fontWeight: FontWeight.bold)),
               const SizedBox(height: 10),
               Expanded(
                 child: ListView(
                   scrollDirection: Axis.horizontal,
                   children: filters.entries.map((entry) {
                     return GestureDetector(
                       onTap: () {
                         setState(() {
                           _imageFilters[slotId] = entry.value;
                         });
                         Navigator.pop(context);
                       },
                       child: Container(
                         margin: const EdgeInsets.only(right: 12),
                         width: 80,
                         color: Colors.grey.shade200,
                         alignment: Alignment.center,
                         child: Text(entry.key),
                       ),
                     );
                   }).toList(),
                 ),
               )
             ],
          ),
        );
      }
    );
  }

  void _swapImages(String slotId1, String slotId2) {
    setState(() {
       // Swap Files
       final file1 = _photos[slotId1];
       final file2 = _photos[slotId2];
       if (file1 != null) _photos[slotId2] = file1; else _photos.remove(slotId2);
       if (file2 != null) _photos[slotId1] = file2; else _photos.remove(slotId1);

       // Swap Assets
       final asset1 = _photoAssetIds[slotId1];
       final asset2 = _photoAssetIds[slotId2];
       if (asset1 != null) _photoAssetIds[slotId2] = asset1; else _photoAssetIds.remove(slotId2);
       if (asset2 != null) _photoAssetIds[slotId1] = asset2; else _photoAssetIds.remove(slotId1);

       // Swap Crops
       final crop1 = _crops[slotId1];
       final crop2 = _crops[slotId2];
       if (crop1 != null) _crops[slotId2] = crop1; else _crops.remove(slotId2);
       if (crop2 != null) _crops[slotId1] = crop2; else _crops.remove(slotId1);
       
       // Swap Filters
       final filter1 = _imageFilters[slotId1];
       final filter2 = _imageFilters[slotId2];
       if (filter1 != null) _imageFilters[slotId2] = filter1; else _imageFilters.remove(slotId2);
       if (filter2 != null) _imageFilters[slotId1] = filter2; else _imageFilters.remove(slotId1);
    });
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
    // Get Aspect Ratio for this slot
    double? aspectRatio;
    try {
      final slot = widget.template.slots.firstWhere((s) => s.id == slotId);
      if (slot.height > 0) {
        aspectRatio = slot.width / slot.height;
      }
    } catch (_) {}

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ImageCropEditor(
        imageFile: imageFile,
        assetPath: assetPath,
        initialCropData: currentCrop,
        aspectRatio: aspectRatio,
        onCropChanged: (newCropData) {
          setState(() {
            _crops[slotId] = newCropData;
          });
        },
        onClose: () => Navigator.of(context).pop(),
      ),
    );
  }

  void _showSlotOptions(String slotId) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        height: 150,
        child: Column(
          children: [
            const Text('Image Options', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildOptionIcon(Icons.edit, 'Crop', () { Navigator.pop(context); _openCropEditor(slotId); }),
                _buildOptionIcon(Icons.photo_filter, 'Filter', () { Navigator.pop(context); _showFilterSelector(slotId); }),
                _buildOptionIcon(Icons.refresh, 'Replace', () { Navigator.pop(context); _showTemplateLibrary(TemplateCategory.photos, slotId: slotId); }),
                _buildOptionIcon(Icons.delete, 'Remove', () { 
                  setState(() {
                    _photos.remove(slotId);
                    _photoAssetIds.remove(slotId);
                    _crops.remove(slotId);
                    _imageFilters.remove(slotId);
                  });
                  Navigator.pop(context); 
                }),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildOptionIcon(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildPreviewImage(String slotId) {
    Widget image;
    // Check if we have a local file
    if (_photos.containsKey(slotId)) {
      image = Image.file(_photos[slotId]!, fit: BoxFit.cover);
    }
    // Check if we have a template asset
    else if (_photoAssetIds.containsKey(slotId)) {
      final assetId = _photoAssetIds[slotId]!;
      final asset = TemplateLibraryService.getAssetById(assetId);
      if (asset != null) {
        image = Image.asset(asset.assetPath, fit: BoxFit.cover,
          errorBuilder: (ctx, err, stack) => const Icon(Icons.image, color: Colors.white),
        );
      } else {
         image = const Icon(Icons.add_photo_alternate, color: Colors.white);
      }
    } else {
      image = const Icon(Icons.add_photo_alternate, color: Colors.white);
    }

    // Apply Filter
    final filter = _imageFilters[slotId];
    if (filter != null) {
      return ColorFiltered(colorFilter: filter, child: image);
    }
    return image;
  }

  Widget _buildBackgroundPreview() {
    // Solid Color
    if (_backgroundColor != null) {
      return Container(color: _backgroundColor);
    }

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

  Widget _buildDateStylePreview() {
    // Local file takes precedence
    if (_dateStyleFile != null) {
      return Image.file(_dateStyleFile!, fit: BoxFit.contain);
    }

    // Check template asset
    if (_dateStyleAssetId != null && !_dateStyleAssetId!.startsWith('local_')) {
      final asset = TemplateLibraryService.getAssetById(_dateStyleAssetId!);
      if (asset != null) {
        return Image.asset(asset.assetPath, fit: BoxFit.contain,
           // If asset fails, don't render anything (transparent)
           errorBuilder: (ctx, err, stack) => const SizedBox(),
        );
      }
    }
    
    // If no explicit selection but it's a calendar, maybe show default?
    // For now, return empty if nothing selected
    return const SizedBox();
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
             icon: const Icon(Icons.save_alt),
             onPressed: _saveToGallery,
             tooltip: 'Save to Gallery',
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
                      child: Screenshot(
                        controller: _screenshotController,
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
                                    
                                    // Date Style / Calendar Overlay
                                    if (widget.template.type == TemplateType.calendar)
                                      Positioned.fill(
                                        child: _buildDateStylePreview(),
                                      ),
                          
                                    // Slots
                                    ...widget.template.slots.map((slot) {
                                      final hasImage = _photos.containsKey(slot.id) || 
                                                      _photoAssetIds.containsKey(slot.id);
                                      final cropData = _crops[slot.id] ?? CropData();
                                      
                                      // Rendered Slot Dimensions
                                      final slotW = slot.width * scale;
                                      final slotH = slot.height * scale;

                                      return Positioned(
                                        left: slot.x * scale,
                                        top: slot.y * scale,
                                        width: slotW,
                                        height: slotH,
                                        child: DragTarget<String>(
                                          onAccept: (fromSlot) {
                                             if (fromSlot != slot.id) _swapImages(fromSlot, slot.id);
                                          },
                                          builder: (context, _, __) {
                                            // Content
                                            final content = Container(
                                              width: slotW,
                                              height: slotH,
                                              decoration: BoxDecoration(
                                                color: Colors.grey.withOpacity(0.3),
                                                border: Border.all(
                                                  color: hasImage 
                                                    ? Theme.of(context).primaryColor.withOpacity(0.5)
                                                    : Colors.grey.shade400,
                                                  width: hasImage ? 2 : 1,
                                                ),
                                              ),
                                              child: ClipRect(
                                                child: Transform.scale(
                                                  scale: cropData.scale,
                                                  child: Transform.translate(
                                                    // DENORMALIZE: dx/dy are percentages (0.0-1.0)
                                                    offset: Offset(cropData.dx * slotW, cropData.dy * slotH),
                                                    child: _buildPreviewImage(slot.id),
                                                  ),
                                                ),
                                              ),
                                            );

                                            return LongPressDraggable<String>(
                                              data: slot.id,
                                              feedback: Opacity(
                                                opacity: 0.7, 
                                                child: SizedBox(
                                                  width: slotW,
                                                  height: slotH,
                                                  child: Material(child: _buildPreviewImage(slot.id)) // Needs material
                                                )
                                              ),
                                              childWhenDragging: Opacity(opacity: 0.3, child: content),
                                              child: GestureDetector(
                                                onTap: () {
                                                  if (hasImage) {
                                                    _showSlotOptions(slot.id);
                                                  } else {
                                                    _showTemplateLibrary(TemplateCategory.photos, slotId: slot.id);
                                                  }
                                                },
                                                onLongPress: hasImage ? () => _openCropEditor(slot.id) : null,
                                                child: content,
                                              ),
                                            );
                                          }
                                        ),
                                      );
                                    }),
                          
                                    // Static Texts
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

                                    // Custom Texts
                                    ..._customTexts.map((textOverlay) {
                                      return Positioned(
                                        left: textOverlay.position.dx * scale,
                                        top: textOverlay.position.dy * scale,
                                        child: GestureDetector(
                                          onPanUpdate: (details) {
                                            setState(() {
                                              textOverlay.position += details.delta / scale;
                                            });
                                          },
                                          onTap: () => _editCustomText(textOverlay),
                                          child: Text(
                                            textOverlay.text,
                                            style: TextStyle(
                                              fontSize: textOverlay.fontSize * scale,
                                              color: textOverlay.color,
                                              fontWeight: FontWeight.bold,
                                              shadows: [
                                                Shadow(
                                                  blurRadius: 2.0,
                                                  color: Colors.black.withOpacity(0.5),
                                                  offset: const Offset(1.0, 1.0),
                                                ),
                                              ],
                                            ),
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
              ),
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.grey.shade100,
                child: Column(
                  children: [
                    const Text('Tap Image for Options • Hold & Drag to Swap', style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                           _buildControlChip(Icons.add_a_photo, 'Add/Replace', null),
                           const SizedBox(width: 8),
                           _buildControlChip(Icons.text_fields, 'Add Text', _addCustomText),
                           const SizedBox(width: 8),
                           _buildControlChip(Icons.format_color_fill, 'Back Color', _pickBackgroundColor),
                           const SizedBox(width: 8),
                           _buildControlChip(Icons.wallpaper, 'Back Image', () => _showTemplateLibrary(TemplateCategory.backgrounds)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
    );
  }

  Widget _buildControlChip(IconData icon, String label, VoidCallback? onTap) {
     return ActionChip(
       avatar: Icon(icon, size: 16),
       label: Text(label),
       onPressed: onTap,
     );
  }
}
