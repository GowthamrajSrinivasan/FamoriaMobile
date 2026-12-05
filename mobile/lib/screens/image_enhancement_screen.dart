import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/upscaler_export.dart';
import 'package:path_provider/path_provider.dart';
import 'package:gal/gal.dart';

class ImageEnhancementScreen extends StatefulWidget {
  const ImageEnhancementScreen({super.key});

  @override
  State<ImageEnhancementScreen> createState() => _ImageEnhancementScreenState();
}

class _ImageEnhancementScreenState extends State<ImageEnhancementScreen> {
  final ImagePicker _picker = ImagePicker();
  File? _originalImage;
  File? _enhancedImage;
  bool _isProcessing = false;
  bool _isModelInitialized = false;
  double _progress = 0.0;
  String _progressMessage = 'Magic at work...';
  String? _errorMessage;
  final FlutterUpscaler _upscaler = FlutterUpscaler();

  @override
  void dispose() {
    _upscaler.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _originalImage = File(image.path);
        _enhancedImage = null;
        _errorMessage = null;
        _progress = 0.0;
      });
    }
  }


  Future<ui.Image> _bytesToImage(Uint8List bytes) async {
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo frameInfo = await codec.getNextFrame();
    return frameInfo.image;
  }

  Future<void> _enhanceImage() async {
    if (_originalImage == null || _isProcessing) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _progress = 0.0;
      _progressMessage = 'Initializing AI model...';
    });

    ui.Image? inputImage;
    ui.Image? resultImage;

    try {
      // Step 1: Initialize model once
      if (!_isModelInitialized) {
        await _upscaler.initializeModel('assets/models/super_resolution.onnx');
        _isModelInitialized = true;
      }

      // Step 2: Convert File to ui.Image
      final Uint8List inputBytes = await _originalImage!.readAsBytes();
      inputImage = await _bytesToImage(inputBytes);

      // Step 3: Super Resolution processing (3x for super_resolution.onnx)
      resultImage = await _upscaler.upscaleImage(
        inputImage,
        3,
        onProgress: (double p, String message) {
          if (!mounted) return;
          setState(() {
            _progress = p.clamp(0.0, 1.0);
            if (message.isNotEmpty) {
              _progressMessage = message;
            }
          });
        },
      );

      if (resultImage != null) {
        // Step 4: Convert ui.Image back to File
        final ByteData? byteData =
            await resultImage.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          throw Exception('Failed to convert enhanced image to bytes');
        }

        final Uint8List resultBytes = byteData.buffer.asUint8List();
        final tempDir = await getTemporaryDirectory();
        final outputPath =
            '${tempDir.path}/enhanced_${DateTime.now().millisecondsSinceEpoch}.png';
        final File outputFile = File(outputPath);
        await outputFile.writeAsBytes(resultBytes);

        if (!mounted) return;
        setState(() {
          _enhancedImage = outputFile;
        });
      } else {
        throw Exception('Upscaling failed to produce output');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error enhancing image: $e';
      });
    } finally {
      inputImage?.dispose();
      resultImage?.dispose();
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _saveToGallery() async {
    if (_enhancedImage == null) return;
    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        final granted = await Gal.requestAccess();
        if (!granted) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gallery permission is required to save photos.')),
          );
          return;
        }
      }
      await Gal.putImage(_enhancedImage!.path);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enhanced photo saved to gallery!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save photo: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('AI Magic Enhance', style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            if (_originalImage == null) ...[
              _buildEmptyState(),
            ] else ...[
              _buildImageComparisons(),
              const SizedBox(height: 32),
              if (_isProcessing) _buildProgressIndicator(),
              if (_errorMessage != null) _buildErrorState(),
              const SizedBox(height: 24),
              _buildActionButtons(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 60),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_fix_high_outlined, size: 60, color: Color(0xFF2891BF)),
          ),
          const SizedBox(height: 24),
          const Text(
            'Restore Your Memories',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            'Upscale old family photos to high resolution using local AI. Free and works offline.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 48),
          ElevatedButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.photo_library),
            label: const Text('Pick a Photo'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2891BF),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageComparisons() {
    return Column(
      children: [
        if (_enhancedImage != null) ...[
          const Text('ENHANCED RESULT', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563), letterSpacing: 1.2)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.file(_enhancedImage!, fit: BoxFit.cover),
          ),
          const SizedBox(height: 32),
          const Text('ORIGINAL PHOTO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563), letterSpacing: 1.2)),
        ] else ...[
          const Text('SELECTED PHOTO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563), letterSpacing: 1.2)),
        ],
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Opacity(
            opacity: _isProcessing ? 0.5 : 1.0,
            child: Image.file(_originalImage!, fit: BoxFit.cover),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressIndicator() {
    return Column(
      children: [
        LinearProgressIndicator(
          value: _progress > 0 ? _progress : null, // Null for indeterminate if 0
          backgroundColor: Colors.grey.shade200,
          color: const Color(0xFF2891BF),
          borderRadius: BorderRadius.circular(8),
          minHeight: 8,
        ),
        const SizedBox(height: 8),
        Text(
          '$_progressMessage ${(_progress * 100).toInt()}%',
          style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF2891BF)),
        ),
      ],
    );
  }

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _isProcessing ? null : _pickImage,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  side: const BorderSide(color: Color(0xFFE5E7EB)),
                ),
                child: Text(
                  'Pick Another', 
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface, 
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _isProcessing ? null : _enhanceImage,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2891BF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _isProcessing
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(_enhancedImage != null ? 'Enhance Again' : 'Enhance Photo', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
        if (_enhancedImage != null && !_isProcessing) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _saveToGallery,
              icon: const Icon(Icons.save_alt),
              label: const Text('Save to Gallery', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
