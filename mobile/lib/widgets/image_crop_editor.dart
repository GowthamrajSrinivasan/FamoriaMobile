import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/template_model.dart';

class ImageCropEditor extends StatefulWidget {
  final File? imageFile;
  final String? assetPath;
  final CropData initialCropData;
  final Function(CropData) onCropChanged;
  final VoidCallback onClose;

  const ImageCropEditor({
    super.key,
    this.imageFile,
    this.assetPath,
    required this.initialCropData,
    required this.onCropChanged,
    required this.onClose,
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
    _dx = widget.initialCropData.dx;
    _dy = widget.initialCropData.dy;
  }

  void _onScaleStart(ScaleStartDetails details) {
    _baseScale = _scale;
    _baseOffset = Offset(_dx, _dy);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      // Update scale (zoom)
      _scale = (_baseScale * details.scale).clamp(0.5, 3.0);
      
      // Update position (pan)
      final delta = details.focalPointDelta;
      _dx = _baseOffset.dx + delta.dx;
      _dy = _baseOffset.dy + delta.dy;
    });
  }

  void _onScaleEnd(ScaleEndDetails details) {
    // Save the final crop data
    widget.onCropChanged(CropData(scale: _scale, dx: _dx, dy: _dy));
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
              child: ClipRect(
                child: GestureDetector(
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onScaleEnd: _onScaleEnd,
                  child: Transform.scale(
                    scale: _scale,
                    child: Transform.translate(
                      offset: Offset(_dx, _dy),
                      child: widget.imageFile != null
                          ? Image.file(
                              widget.imageFile!,
                              fit: BoxFit.contain,
                            )
                          : widget.assetPath != null
                              ? Image.asset(
                                  widget.assetPath!,
                                  fit: BoxFit.contain,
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
