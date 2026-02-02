import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/template_model.dart';

class ImageCropEditor extends StatefulWidget {
  final File? imageFile;
  final String? assetPath;
  final CropData initialCropData;
  final Function(CropData) onCropChanged;
  final double? aspectRatio;

  final VoidCallback onClose;

  const ImageCropEditor({
    super.key,
    this.imageFile,
    this.assetPath,
    required this.initialCropData,
    required this.onCropChanged,
    required this.onClose,
    this.aspectRatio,
  });

  @override
  State<ImageCropEditor> createState() => _ImageCropEditorState();
}

class _ImageCropEditorState extends State<ImageCropEditor> {
  late double _scale;
  late double _dx;
  late double _dy;
  
  double _baseScale = 1.0;
  Offset _baseOffset = Offset.zero;

  @override
  void initState() {
    super.initState();
    _scale = widget.initialCropData.scale;
    // Note: We cannot denormalize here because we don't know the size yet.
    // We'll initialize to 0 for now and reset it once we have layout info?
    // Or we expect initialCropData passed in to be Normalized? YES.
    // But to render interatively, we need pixels.
    // We'll init with 0 and update in build? NO, standard pattern is:
    _dx = 0; 
    _dy = 0;
  }
  
  bool _isInitialized = false;

  Offset _startFocalPoint = Offset.zero;

  void _onScaleStart(ScaleStartDetails details) {
    _baseScale = _scale;
    _baseOffset = Offset(_dx, _dy);
    _startFocalPoint = details.focalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      // Update scale (zoom)
      _scale = (_baseScale * details.scale).clamp(0.5, 3.0);
      
      // Update position (pan)
      final delta = details.focalPoint - _startFocalPoint;
      _dx = _baseOffset.dx + delta.dx;
      _dy = _baseOffset.dy + delta.dy;
    });
  }

  Size _viewportSize = Size.zero;

  void _onScaleEnd(ScaleEndDetails details) {
    if (_viewportSize.width > 0 && _viewportSize.height > 0) {
      // Return normalized values (fraction of viewport)
      widget.onCropChanged(CropData(
        scale: _scale, 
        dx: _dx / _viewportSize.width, 
        dy: _dy / _viewportSize.height
      ));
    } else {
       widget.onCropChanged(CropData(scale: _scale, dx: _dx, dy: _dy));
    }
  }

  void _resetCrop() {
    setState(() {
      _scale = 1.0;
      _dx = 0.0;
      _dy = 0.0;
    });
    widget.onCropChanged(CropData(scale: 1.0, dx: 0.0, dy: 0.0));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black87,
      insetPadding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.black,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Adjust Image Position',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      onPressed: _resetCrop,
                      tooltip: 'Reset',
                    ),
                    IconButton(
                      icon: const Icon(Icons.check, color: Colors.green),
                      onPressed: widget.onClose,
                      tooltip: 'Done',
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Image editor area
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                   // Calculate optimal size for the editor view based on aspect ratio
                   double width = constraints.maxWidth;
                   double height = constraints.maxHeight;
                   
                   if (widget.aspectRatio != null) {
                     if (width / height > widget.aspectRatio!) {
                       width = height * widget.aspectRatio!;
                     } else {
                       height = width / widget.aspectRatio!;
                     }
                   }
                   
                   // Store for normalization and init
                   WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!_isInitialized) {
                          setState(() {
                             _viewportSize = Size(width, height);
                             // Denormalize the initial data into pixels for editing
                             _dx = widget.initialCropData.dx * width;
                             _dy = widget.initialCropData.dy * height;
                             _isInitialized = true;
                          });
                      } else if (_viewportSize.width != width || _viewportSize.height != height) {
                        _viewportSize = Size(width, height);
                      }
                   });

                   return SizedBox(
                     width: width,
                     height: height,
                     child: ClipRect(
                      child: GestureDetector(
                        onScaleStart: _onScaleStart,
                        onScaleUpdate: _onScaleUpdate,
                        onScaleEnd: _onScaleEnd,
                        child: Transform.scale(
                          scale: _scale,
                          child: Transform.translate(
                            // When rendering HERE, we use PIXELS.
                            // But wait! _dx and _dy are continuously updated in pixels during drag.
                            // If we pass in Normalized data initially, we must DENORMALIZE it first.
                            offset: Offset(_dx, _dy),
                            child: widget.imageFile != null
                                ? Image.file(
                                    widget.imageFile!,
                                    fit: BoxFit.cover, // Match slot behavior
                                  )
                                : widget.assetPath != null
                                    ? Image.asset(
                                        widget.assetPath!,
                                        fit: BoxFit.cover, // Match slot behavior
                                      )
                                    : Container(
                                        color: Colors.grey,
                                        child: const Icon(
                                          Icons.image,
                                          color: Colors.white,
                                          size: 64,
                                        ),
                                      ),
                          ),
                        ),
                      ),
                    ),
                   );
                }
              ),
            ),
          ),

          // Controls info
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.black,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildInfoChip(
                      icon: Icons.zoom_in,
                      label: 'Pinch to zoom',
                    ),
                    _buildInfoChip(
                      icon: Icons.pan_tool,
                      label: 'Drag to move',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Zoom: ${_scale.toStringAsFixed(1)}x',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip({required IconData icon, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white70, size: 16),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }
}
