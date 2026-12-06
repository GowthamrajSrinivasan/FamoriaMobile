import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../models/template_model.dart';
import '../../models/template_library_model.dart';
import '../../services/holiday_service.dart';
import '../../services/pdf_export_service.dart';
import '../../services/template_library_service.dart';
import '../../services/template_service.dart';
import '../../services/template_storage_service.dart';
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

  // Draggable layout positions (in base canvas coordinates)
  final Map<String, Offset> _slotPositions = {};
  Offset _monthBadgeOffset = const Offset(37.5, 505);
  Offset _dateGridOffset = const Offset(195, 495);
  Offset _holidaysOffset = const Offset(37.5, 742);
  String _holidayRegion = 'India';

  @override
  void initState() {
    super.initState();
    _initDefaultLayout();
    _loadPreviousSelections();
  }

  void _initDefaultLayout() {
    final bool isLandscape = widget.template.pageSize.contains('Landscape');
    for (final slot in widget.template.slots) {
      _slotPositions[slot.id] = Offset(slot.x, slot.y);
    }
    if (isLandscape) {
      _monthBadgeOffset = const Offset(395, 36);
      _dateGridOffset = const Offset(395, 130);
      _holidaysOffset = const Offset(395, 445);
    } else {
      _monthBadgeOffset = const Offset(37.5, 505);
      _dateGridOffset = const Offset(195, 495);
      _holidaysOffset = const Offset(37.5, 742);
    }
  }

  Future<void> _loadPreviousSelections() async {
    await TemplateLibraryService.ensureLoaded();
    final prefs = await SharedPreferences.getInstance();
    final key = 'template_selection_${widget.template.id}';
    final selectionJson = prefs.getString(key);
    
    if (selectionJson != null) {
      try {
        final data = json.decode(selectionJson);
        if (!mounted) return;
        setState(() {
          _backgroundAssetId = data['backgroundAssetId'];
          _dateStyleAssetId = data['dateStyleAssetId'];
          _photoAssetIds = Map<String, String>.from(data['photoAssetIds'] ?? {});
          if (data['holidayRegion'] is String) {
            _holidayRegion = data['holidayRegion'] as String;
          }
          if (data['slotPositions'] is Map) {
            final raw = Map<String, dynamic>.from(data['slotPositions']);
            for (final entry in raw.entries) {
              if (entry.value is Map) {
                final m = Map<String, dynamic>.from(entry.value);
                final dx = (m['dx'] as num?)?.toDouble();
                final dy = (m['dy'] as num?)?.toDouble();
                if (dx != null && dy != null) {
                  _slotPositions[entry.key] = Offset(dx, dy);
                }
              }
            }
          }
          if (data['monthBadgeOffset'] is Map) {
            final m = Map<String, dynamic>.from(data['monthBadgeOffset']);
            _monthBadgeOffset = Offset(
              (m['dx'] as num?)?.toDouble() ?? _monthBadgeOffset.dx,
              (m['dy'] as num?)?.toDouble() ?? _monthBadgeOffset.dy,
            );
          }
          if (data['dateGridOffset'] is Map) {
            final m = Map<String, dynamic>.from(data['dateGridOffset']);
            _dateGridOffset = Offset(
              (m['dx'] as num?)?.toDouble() ?? _dateGridOffset.dx,
              (m['dy'] as num?)?.toDouble() ?? _dateGridOffset.dy,
            );
          }
          if (data['holidaysOffset'] is Map) {
            final m = Map<String, dynamic>.from(data['holidaysOffset']);
            _holidaysOffset = Offset(
              (m['dx'] as num?)?.toDouble() ?? _holidaysOffset.dx,
              (m['dy'] as num?)?.toDouble() ?? _holidaysOffset.dy,
            );
          }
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
      'holidayRegion': _holidayRegion,
      'slotPositions': _slotPositions.map(
        (k, v) => MapEntry(k, {'dx': v.dx, 'dy': v.dy}),
      ),
      'monthBadgeOffset': {
        'dx': _monthBadgeOffset.dx,
        'dy': _monthBadgeOffset.dy,
      },
      'dateGridOffset': {
        'dx': _dateGridOffset.dx,
        'dy': _dateGridOffset.dy,
      },
      'holidaysOffset': {
        'dx': _holidaysOffset.dx,
        'dy': _holidaysOffset.dy,
      },
    };
    await prefs.setString(key, json.encode(data));
  }

  Future<void> _loadTemplateAssets() async {
    // Load background from template
    if (_backgroundAssetId != null && !_backgroundAssetId!.startsWith('local_')) {
      await _resolveRemoteAssetToState(
        TemplateCategory.backgrounds,
        _backgroundAssetId!,
      );
    }

    // Load date style from template
    if (_dateStyleAssetId != null && !_dateStyleAssetId!.startsWith('local_')) {
      await _resolveRemoteAssetToState(
        TemplateCategory.dateStyles,
        _dateStyleAssetId!,
      );
    }

    // Load photos from templates
    for (final entry in _photoAssetIds.entries) {
      final slotId = entry.key;
      final assetId = entry.value;

      if (!assetId.startsWith('local_')) {
        await _resolveRemoteAssetToState(
          TemplateCategory.photos,
          assetId,
          slotId: slotId,
        );
      }
    }
  }

  /// Resolves a remote [TemplateAsset] into a local [File] in state.
  /// Shows the cached thumbnail immediately if available, then upgrades to
  /// the full-resolution file once downloaded.
  Future<void> _resolveRemoteAssetToState(
    TemplateCategory category,
    String assetId, {
    String? slotId,
  }) async {
    await TemplateLibraryService.ensureLoaded();
    final asset = TemplateLibraryService.getAssetById(assetId);
    if (asset == null || !asset.isRemote) return;

    void applyFile(File file) {
      if (!mounted) return;
      setState(() {
        if (category == TemplateCategory.backgrounds) {
          if (_backgroundAssetId == assetId) {
            _backgroundFile = file;
          }
        } else if (category == TemplateCategory.dateStyles) {
          if (_dateStyleAssetId == assetId) {
            _dateStyleFile = file;
          }
        } else if (slotId != null) {
          if (_photoAssetIds[slotId] == assetId) {
            _photos[slotId] = file;
          }
        }
      });
    }

    if (asset.thumbStoragePath != null &&
        asset.thumbStoragePath!.isNotEmpty &&
        asset.thumbStoragePath != asset.storagePath) {
      final thumbFile = await TemplateStorageService.instance
          .resolveAssetFile(asset, thumbnail: true);
      if (thumbFile != null) {
        applyFile(thumbFile);
      }
    }

    final fullFile = await TemplateStorageService.instance
        .resolveAssetFile(asset, thumbnail: false);
    if (fullFile != null) {
      applyFile(fullFile);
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
              _backgroundColor = null; // Clear solid color when image chosen
              if (localFile != null) {
                _backgroundFile = localFile;
              } else {
                _backgroundFile = null;
              }
            } else if (category == TemplateCategory.dateStyles) {
              _dateStyleAssetId = assetId;
              if (localFile != null) {
                _dateStyleFile = localFile;
              } else {
                _dateStyleFile = null;
              }
            } else if (slotId != null) {
              _photoAssetIds[slotId] = assetId;
              if (localFile != null) {
                _photos[slotId] = localFile;
                _crops[slotId] = CropData();
              } else {
                _photos.remove(slotId);
                _crops[slotId] = CropData();
              }
            }
          });
          if (localFile == null) {
            _resolveRemoteAssetToState(category, assetId, slotId: slotId);
          }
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
        slotPositions: _slotPositions,
        monthBadgeOffset: _monthBadgeOffset,
        dateGridOffset: _dateGridOffset,
        holidaysOffset: _holidaysOffset,
        holidayRegion: _holidayRegion,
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
              final pos = _slotPositions[slot.id] ?? Offset(slot.x, slot.y);
              final slotW = slot.width * scale;
              final slotH = slot.height * scale;

              return Positioned(
                left: pos.dx * scale,
                top: pos.dy * scale,
                width: slotW,
                height: slotH,
                child: Container(
                  padding: widget.template.type == TemplateType.calendar
                      ? EdgeInsets.all(6 * scale)
                      : EdgeInsets.zero,
                  decoration: widget.template.type == TemplateType.calendar
                      ? BoxDecoration(
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 6 * scale,
                            ),
                          ],
                        )
                      : null,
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

            // Calendar Month Badge, Date Grid & Govt Holidays
            if (widget.template.type == TemplateType.calendar &&
                widget.template.month != null &&
                widget.template.year != null) ...[
              Positioned(
                left: _monthBadgeOffset.dx * scale,
                top: _monthBadgeOffset.dy * scale,
                child: _buildCalendarMonthBadge(scale, isExport: true),
              ),
              Positioned(
                left: _dateGridOffset.dx * scale,
                top: _dateGridOffset.dy * scale,
                child: _buildCalendarDateGrid(scale),
              ),
              if (_holidayRegion != 'None')
                Positioned(
                  left: _holidaysOffset.dx * scale,
                  top: _holidaysOffset.dy * scale,
                  child: _buildCalendarHolidaysBox(scale),
                ),
            ],

            // Static Texts (non-calendar templates)
            if (widget.template.type != TemplateType.calendar)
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

  Future<void> _openCropEditor(String slotId) async {
    File? imageFile = _photos[slotId];
    String? assetPath;

    // If no local file, check if we have a template asset
    if (imageFile == null && _photoAssetIds.containsKey(slotId)) {
      final assetId = _photoAssetIds[slotId]!;
      final asset = TemplateLibraryService.getAssetById(assetId);
      if (asset != null) {
        if (asset.isRemote) {
          imageFile = await TemplateStorageService.instance
              .resolveAssetFile(asset);
        } else {
          assetPath = asset.assetPath;
        }
      }
    }

    if (!mounted) return;

    // Only open if we have an image
    if (imageFile == null && (assetPath == null || assetPath.isEmpty)) {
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

  Widget _buildTemplateAssetImage(
    TemplateAsset asset, {
    required BoxFit fit,
    required Widget fallback,
  }) {
    if (asset.isRemote) {
      return FutureBuilder<File?>(
        future: TemplateStorageService.instance.resolveAssetFile(asset),
        builder: (ctx, snapshot) {
          final file = snapshot.data;
          if (file != null) {
            return Image.file(file, fit: fit);
          }
          return fallback;
        },
      );
    }
    if (asset.assetPath.isEmpty) return fallback;
    return Image.asset(
      asset.assetPath,
      fit: fit,
      errorBuilder: (ctx, err, stack) => fallback,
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
        image = _buildTemplateAssetImage(
          asset,
          fit: BoxFit.cover,
          fallback: const Icon(Icons.image, color: Colors.white),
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
        return _buildTemplateAssetImage(
          asset,
          fit: BoxFit.cover,
          fallback: Container(color: const Color(0xFFFFE6E6)),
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
        return _buildTemplateAssetImage(
          asset,
          fit: BoxFit.contain,
          fallback: const SizedBox(),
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
                          
                                    // Slots (every slot is draggable anywhere on the canvas)
                                    ...widget.template.slots.map((slot) {
                                      final hasImage = _photos.containsKey(slot.id) ||
                                          _photoAssetIds.containsKey(slot.id);
                                      final cropData = _crops[slot.id] ?? CropData();
                                      final pos = _slotPositions[slot.id] ??
                                          Offset(slot.x, slot.y);

                                      final slotW = slot.width * scale;
                                      final slotH = slot.height * scale;
                                      final baseH = isLandscape ? 595.0 : 842.0;

                                      return Positioned(
                                        left: pos.dx * scale,
                                        top: pos.dy * scale,
                                        width: slotW,
                                        height: slotH,
                                        child: DragTarget<String>(
                                          onAccept: (fromSlot) {
                                            if (fromSlot != slot.id) {
                                              _swapImages(fromSlot, slot.id);
                                            }
                                          },
                                          builder: (context, _, __) {
                                            final content = Container(
                                              width: slotW,
                                              height: slotH,
                                              padding: widget.template.type ==
                                                      TemplateType.calendar
                                                  ? EdgeInsets.all(6 * scale)
                                                  : EdgeInsets.zero,
                                              decoration: BoxDecoration(
                                                color: widget.template.type ==
                                                        TemplateType.calendar
                                                    ? Colors.white
                                                    : Colors.grey
                                                        .withValues(alpha: 0.3),
                                                border: Border.all(
                                                  color: hasImage
                                                      ? Theme.of(context)
                                                          .primaryColor
                                                          .withValues(alpha: 0.5)
                                                      : Colors.grey.shade400,
                                                  width: hasImage ? 2 : 1,
                                                ),
                                                boxShadow: widget.template.type ==
                                                        TemplateType.calendar
                                                    ? [
                                                        BoxShadow(
                                                          color: Colors.black
                                                              .withValues(
                                                                  alpha: 0.12),
                                                          blurRadius: 6 * scale,
                                                        ),
                                                      ]
                                                    : null,
                                              ),
                                              child: ClipRect(
                                                child: Transform.scale(
                                                  scale: cropData.scale,
                                                  child: Transform.translate(
                                                    offset: Offset(
                                                        cropData.dx * slotW,
                                                        cropData.dy * slotH),
                                                    child: _buildPreviewImage(
                                                        slot.id),
                                                  ),
                                                ),
                                              ),
                                            );

                                            return GestureDetector(
                                              onPanUpdate: (details) {
                                                setState(() {
                                                  final next = pos +
                                                      details.delta / scale;
                                                  _slotPositions[slot.id] =
                                                      _clampOffset(
                                                    next,
                                                    maxX: baseWidth - slot.width,
                                                    maxY: baseH - slot.height,
                                                  );
                                                });
                                              },
                                              onPanEnd: (_) => _saveSelections(),
                                              onTap: () {
                                                if (hasImage) {
                                                  _showSlotOptions(slot.id);
                                                } else {
                                                  _showTemplateLibrary(
                                                    TemplateCategory.photos,
                                                    slotId: slot.id,
                                                  );
                                                }
                                              },
                                              onLongPress: hasImage
                                                  ? () =>
                                                      _openCropEditor(slot.id)
                                                  : null,
                                              child: content,
                                            );
                                          },
                                        ),
                                      );
                                    }),

                                    // Draggable Calendar Month Badge, Date Grid & Govt Holidays
                                    if (widget.template.type ==
                                            TemplateType.calendar &&
                                        widget.template.month != null &&
                                        widget.template.year != null) ...[
                                      Positioned(
                                        left: _monthBadgeOffset.dx * scale,
                                        top: _monthBadgeOffset.dy * scale,
                                        child: GestureDetector(
                                          onPanUpdate: (details) {
                                            final baseH =
                                                isLandscape ? 595.0 : 842.0;
                                            setState(() {
                                              _monthBadgeOffset = _clampOffset(
                                                _monthBadgeOffset +
                                                    details.delta / scale,
                                                maxX: baseWidth - 110,
                                                maxY: baseH - 70,
                                              );
                                            });
                                          },
                                          onPanEnd: (_) => _saveSelections(),
                                          child: _buildCalendarMonthBadge(scale),
                                        ),
                                      ),
                                      Positioned(
                                        left: _dateGridOffset.dx * scale,
                                        top: _dateGridOffset.dy * scale,
                                        child: GestureDetector(
                                          onPanUpdate: (details) {
                                            final baseH =
                                                isLandscape ? 595.0 : 842.0;
                                            setState(() {
                                              _dateGridOffset = _clampOffset(
                                                _dateGridOffset +
                                                    details.delta / scale,
                                                maxX: baseWidth - 260,
                                                maxY: baseH - 180,
                                              );
                                            });
                                          },
                                          onPanEnd: (_) => _saveSelections(),
                                          child: _buildCalendarDateGrid(scale),
                                        ),
                                      ),
                                      if (_holidayRegion != 'None')
                                        Positioned(
                                          left: _holidaysOffset.dx * scale,
                                          top: _holidaysOffset.dy * scale,
                                          child: GestureDetector(
                                            onPanUpdate: (details) {
                                              final baseH =
                                                  isLandscape ? 595.0 : 842.0;
                                              setState(() {
                                                _holidaysOffset = _clampOffset(
                                                  _holidaysOffset +
                                                      details.delta / scale,
                                                  maxX: baseWidth - 260,
                                                  maxY: baseH - 60,
                                                );
                                              });
                                            },
                                            onPanEnd: (_) => _saveSelections(),
                                            child:
                                                _buildCalendarHolidaysBox(scale),
                                          ),
                                        ),
                                    ],

                                    // Static Texts (non-calendar)
                                    if (widget.template.type !=
                                        TemplateType.calendar)
                                      ...widget.template.texts.map((text) {
                                        return Positioned(
                                          left: text.x * scale,
                                          top: text.y * scale,
                                          child: Text(
                                            text.defaultValue,
                                            style: TextStyle(
                                              fontSize: text.fontSize * scale,
                                              fontFamily: text.font,
                                              color: Color(text.color)
                                                  .withOpacity(1.0),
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
                    Text(
                      widget.template.type == TemplateType.calendar
                          ? 'Drag any item (photo, month, dates, holidays) • Tap photo to change'
                          : 'Tap Image for Options • Drag items to reposition',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildControlChip(
                            Icons.add_a_photo,
                            'Photo',
                            widget.template.slots.isNotEmpty
                                ? () => _showTemplateLibrary(
                                      TemplateCategory.photos,
                                      slotId: widget.template.slots.first.id,
                                    )
                                : null,
                          ),
                          const SizedBox(width: 8),
                          _buildControlChip(
                              Icons.wallpaper,
                              'Background',
                              () => _showTemplateLibrary(
                                  TemplateCategory.backgrounds)),
                          const SizedBox(width: 8),
                          _buildControlChip(Icons.format_color_fill,
                              'Back Color', _pickBackgroundColor),
                          const SizedBox(width: 8),
                          _buildControlChip(
                              Icons.text_fields, 'Add Text', _addCustomText),
                          if (widget.template.type ==
                              TemplateType.calendar) ...[
                            const SizedBox(width: 8),
                            _buildControlChip(
                              Icons.event_available,
                              'Holidays: $_holidayRegion',
                              _pickHolidayRegion,
                            ),
                          ],
                          const SizedBox(width: 8),
                          _buildControlChip(
                            Icons.restart_alt,
                            'Reset Layout',
                            () {
                              setState(_initDefaultLayout);
                              _saveSelections();
                            },
                          ),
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

  Offset _clampOffset(
    Offset raw, {
    required double maxX,
    required double maxY,
  }) {
    final clampedX = raw.dx.clamp(0.0, maxX > 0 ? maxX : 0.0);
    final clampedY = raw.dy.clamp(0.0, maxY > 0 ? maxY : 0.0);
    return Offset(clampedX, clampedY);
  }

  void _pickHolidayRegion() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Government Holidays Region',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ...HolidayService.supportedRegions.map((region) {
              return ListTile(
                leading: Icon(
                  _holidayRegion == region
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: const Color(0xFF2891BF),
                ),
                title: Text(region),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _holidayRegion = region);
                  _saveSelections();
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarMonthBadge(double scale, {bool isExport = false}) {
    final month = widget.template.month ?? 1;
    final year = widget.template.year ?? 2027;
    final shortName = TemplateService.shortMonthNames[month - 1];
    final isLandscape = widget.template.pageSize.contains('Landscape');

    return Container(
      width: (isLandscape ? 200 : 135) * scale,
      padding: EdgeInsets.symmetric(
        horizontal: 14 * scale,
        vertical: 12 * scale,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF25B5A6),
        borderRadius: BorderRadius.circular(18 * scale),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 6 * scale,
            offset: Offset(0, 2 * scale),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            shortName,
            style: TextStyle(
              fontSize: 28 * scale,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 1.5 * scale,
              decoration: isExport ? TextDecoration.none : null,
            ),
          ),
          Text(
            '$year',
            style: TextStyle(
              fontSize: 22 * scale,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.95),
              decoration: isExport ? TextDecoration.none : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarDateGrid(double scale) {
    final month = widget.template.month ?? 1;
    final year = widget.template.year ?? 2027;
    final isLandscape = widget.template.pageSize.contains('Landscape');
    final gridWidth = (isLandscape ? 415.0 : 362.0) * scale;

    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstDay = DateTime(year, month, 1);
    final weekdayOffset = firstDay.weekday - 1; // Mon = 0, Sun = 6
    final holidays = HolidayService.getHolidaysForMonth(
      year: year,
      month: month,
      region: _holidayRegion,
    );
    final holidayDays = holidays.map((h) => h.day).toSet();

    const headers = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final totalCells = ((weekdayOffset + daysInMonth + 6) ~/ 7) * 7;

    return Container(
      width: gridWidth,
      padding: EdgeInsets.all(12 * scale),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14 * scale),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 6 * scale,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Weekday headers on top
          Row(
            children: List.generate(7, (col) {
              final isSunday = col == 6;
              return Expanded(
                child: Center(
                  child: Text(
                    headers[col],
                    style: TextStyle(
                      fontSize: 14 * scale,
                      fontWeight: FontWeight.w800,
                      color: isSunday
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF1F2937),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              );
            }),
          ),
          SizedBox(height: 8 * scale),
          // Day rows
          ...List.generate(totalCells ~/ 7, (row) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: 4 * scale),
              child: Row(
                children: List.generate(7, (col) {
                  final cellIndex = row * 7 + col;
                  final dayNum = cellIndex - weekdayOffset + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const Expanded(child: SizedBox());
                  }
                  final isSunday = col == 6;
                  final isHoliday = holidayDays.contains(dayNum);

                  return Expanded(
                    child: Center(
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 5 * scale,
                          vertical: 2 * scale,
                        ),
                        decoration: isHoliday
                            ? BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(6 * scale),
                              )
                            : null,
                        child: Text(
                          '$dayNum',
                          style: TextStyle(
                            fontSize: 14 * scale,
                            fontWeight: (isSunday || isHoliday)
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: (isSunday || isHoliday)
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF111827),
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCalendarHolidaysBox(double scale) {
    final month = widget.template.month ?? 1;
    final year = widget.template.year ?? 2027;
    final isLandscape = widget.template.pageSize.contains('Landscape');
    final boxWidth = (isLandscape ? 415.0 : 520.0) * scale;
    final shortName = TemplateService.shortMonthNames[month - 1];

    final holidays = HolidayService.getHolidaysForMonth(
      year: year,
      month: month,
      region: _holidayRegion,
    );

    final text = holidays.isEmpty
        ? 'No public holidays in $shortName $year ($_holidayRegion)'
        : holidays.map((h) => '${h.day} $shortName: ${h.name}').join('  •  ');

    return Container(
      width: boxWidth,
      padding: EdgeInsets.symmetric(
        horizontal: 12 * scale,
        vertical: 8 * scale,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(10 * scale),
        border: Border.all(
          color: const Color(0xFFE5E7EB),
          width: 1 * scale,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'GOVT HOLIDAYS: ',
            style: TextStyle(
              fontSize: 10.5 * scale,
              fontWeight: FontWeight.w800,
              color: const Color(0xFFDC2626),
              decoration: TextDecoration.none,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 10.5 * scale,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF374151),
                decoration: TextDecoration.none,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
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
