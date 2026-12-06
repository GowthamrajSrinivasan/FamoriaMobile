import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:gal/gal.dart';
import 'package:provider/provider.dart';
import '../providers/enhancement_provider.dart';

class ImageEnhancementScreen extends StatefulWidget {
  const ImageEnhancementScreen({super.key});

  @override
  State<ImageEnhancementScreen> createState() => _ImageEnhancementScreenState();
}

class _ImageEnhancementScreenState extends State<ImageEnhancementScreen> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage() async {
    final provider = context.read<EnhancementProvider>();
    if (provider.isProcessing) return;

    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null && mounted) {
      provider.setOriginalImage(File(image.path));
    }
  }

  Future<void> _enhanceImage() async {
    final provider = context.read<EnhancementProvider>();
    await provider.enhanceImage();
  }

  Future<void> _saveToGallery(File? enhancedImage) async {
    if (enhancedImage == null) return;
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
      await Gal.putImage(enhancedImage.path);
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
    final provider = context.watch<EnhancementProvider>();
    final originalImage = provider.originalImage;
    final enhancedImage = provider.enhancedImage;
    final isProcessing = provider.isProcessing;
    final errorMessage = provider.errorMessage;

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
            if (originalImage == null) ...[
              _buildEmptyState(),
            ] else ...[
              _buildImageComparisons(originalImage, enhancedImage, isProcessing),
              const SizedBox(height: 32),
              if (isProcessing) _buildProgressIndicator(provider.progress, provider.progressMessage),
              if (errorMessage != null) _buildErrorState(errorMessage),
              const SizedBox(height: 24),
              _buildActionButtons(enhancedImage, isProcessing),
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

  Widget _buildImageComparisons(
    File originalImage,
    File? enhancedImage,
    bool isProcessing,
  ) {
    return Column(
      children: [
        if (enhancedImage != null) ...[
          const Text('ENHANCED RESULT', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF4B5563), letterSpacing: 1.2)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.file(enhancedImage, fit: BoxFit.cover),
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
            opacity: isProcessing ? 0.5 : 1.0,
            child: Image.file(originalImage, fit: BoxFit.cover),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressIndicator(double progress, String progressMessage) {
    return Column(
      children: [
        LinearProgressIndicator(
          value: progress > 0 ? progress : null, // Null for indeterminate if 0
          backgroundColor: Colors.grey.shade200,
          color: const Color(0xFF2891BF),
          borderRadius: BorderRadius.circular(8),
          minHeight: 8,
        ),
        const SizedBox(height: 8),
        Text(
          '$progressMessage ${(progress * 100).toInt()}%',
          style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF2891BF)),
        ),
      ],
    );
  }

  Widget _buildErrorState(String errorMessage) {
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
            child: Text(errorMessage, style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(File? enhancedImage, bool isProcessing) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: isProcessing ? null : _pickImage,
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
                onPressed: isProcessing ? null : _enhanceImage,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2891BF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: isProcessing
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(enhancedImage != null ? 'Enhance Again' : 'Enhance Photo', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
        if (enhancedImage != null && !isProcessing) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _saveToGallery(enhancedImage),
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
