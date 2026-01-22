import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/encryption_service.dart';

class DecryptedImage extends StatefulWidget {
  final String imageUrl;
  final double? height;
  final double? width;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;

  const DecryptedImage({
    super.key,
    required this.imageUrl,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
  });

  @override
  State<DecryptedImage> createState() => _DecryptedImageState();
}

class _DecryptedImageState extends State<DecryptedImage> {
  final EncryptionService _encryptionService = EncryptionService();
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
      // Check if it's an encrypted URL
      // Firebase Storage URLs for encrypted photos end with .enc (before query params)
      final uri = Uri.parse(widget.imageUrl);
      final path = uri.path;
      final isEncrypted = path.contains('.enc');

      if (!isEncrypted) {
        // Fallback to normal network image bytes if not encrypted
        final response = await http.get(uri);
        if (response.statusCode == 200) {
          if (mounted) {
            setState(() {
              _decryptedBytes = response.bodyBytes;
              _isLoading = false;
            });
          }
        } else {
          throw Exception('Failed to load image');
        }
        return;
      }

      // 1. Fetch encrypted bytes
      final response = await http.get(uri);
      if (response.statusCode != 200) {
        throw Exception('Failed to fetch encrypted image');
      }
      final encryptedBytes = response.bodyBytes;

      // 2. Extract photoId from URL
      // Path format: /v0/b/.../o/photos%2F<userId>%2F<photoId>.enc
      final decodedPath = Uri.decodeComponent(path);
      final photoIdMatch = RegExp(r'photos/[^/]+/([^/]+)\.enc').firstMatch(decodedPath);
      
      if (photoIdMatch == null) {
        throw Exception('Could not extract photoId from URL');
      }
      final photoId = photoIdMatch.group(1)!;

      // 3. Get FMK
      final fmk = await _encryptionService.getFMK();
      if (fmk == null) throw Exception('FMK missing');

      // 4. Decrypt (using compute to keep UI responsive)
      final decrypted = await compute(_decryptTask, {
        'bytes': encryptedBytes,
        'fmk': fmk,
        'photoId': photoId,
      });

      if (mounted) {
        setState(() {
          _decryptedBytes = decrypted;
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

/// Decryption task to be run in a separate isolate
Future<Uint8List> _decryptTask(Map<String, dynamic> params) async {
  final Uint8List bytes = params['bytes'];
  final Uint8List fmk = params['fmk'];
  final String photoId = params['photoId'];

  final encryptionService = EncryptionService();
  final photoKey = await encryptionService.derivePhotoKey(fmk, photoId);
  return await encryptionService.decrypt(bytes, photoKey);
}
