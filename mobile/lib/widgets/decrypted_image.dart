import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../services/decryption_manager.dart';

class DecryptedImage extends StatefulWidget {
  final String imageUrl;
  final double? height;
  final double? width;
  final int? cacheWidth;
  final int? cacheHeight;
  final FilterQuality filterQuality;
  final BoxFit fit;
  final String? albumId;
  final bool? isEncrypted;
  final Widget? placeholder;
  final Widget? errorWidget;

  const DecryptedImage({
    super.key,
    required this.imageUrl,
    this.albumId,
    this.isEncrypted,
    this.height,
    this.width,
    this.cacheWidth,
    this.cacheHeight,
    this.filterQuality = FilterQuality.low,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
  });

  @override
  State<DecryptedImage> createState() => _DecryptedImageState();
}

class _DecryptedImageState extends State<DecryptedImage> {
  final DecryptionManager _decryptionManager = DecryptionManager();
  Uint8List? _decryptedBytes;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAndDecrypt();
  }

  @override
  void didUpdateWidget(DecryptedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _loadAndDecrypt();
    }
  }

  Future<void> _loadAndDecrypt() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _error = null;
      _decryptedBytes = null;
    });

    try {
      final bool needsDecryption = widget.albumId != null && widget.isEncrypted != false;
      final bytes = await _decryptionManager.getDecryptedImage(
        widget.imageUrl, 
        forceDecrypt: needsDecryption,
      );
      
      if (mounted) {
        setState(() {
          _decryptedBytes = bytes;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Decryption error: $e');
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return widget.placeholder ?? _buildDefaultPlaceholder();
    }

    if (_error != null || _decryptedBytes == null) {
      return widget.errorWidget ?? _buildDefaultError();
    }

    return Image.memory(
      _decryptedBytes!,
      height: widget.height,
      width: widget.width,
      cacheWidth: widget.cacheWidth,
      cacheHeight: widget.cacheHeight,
      filterQuality: widget.filterQuality,
      fit: widget.fit,
      gaplessPlayback: true,
    );
  }

  Widget _buildDefaultPlaceholder() {
    return Container(
      height: widget.height,
      width: widget.width,
      color: Colors.grey.shade100,
      child: const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _buildDefaultError() {
    return Container(
      height: widget.height,
      width: widget.width,
      color: Colors.grey.shade50,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image_outlined, color: Colors.grey.shade400, size: 32),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                _error!,
                style: const TextStyle(fontSize: 10, color: Colors.grey),
                textAlign: TextAlign.center,
                maxLines: 2,
              ),
            ),
        ],
      ),
    );
  }
}
