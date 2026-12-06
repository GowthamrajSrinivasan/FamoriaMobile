import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../utils/upscaler_export.dart';

class EnhancementProvider extends ChangeNotifier {
  static const int _upscaleFactor = 3;
  static const int _maxInputDimension = 1280;
  // FlutterUpscaler defaults to maxOutputMemoryMB = 128 and allocates
  // 8 * finalWidth * finalHeight bytes. Keep a safe 110 MB ceiling.
  static const int _maxOutputMemoryBytes = 110 * 1024 * 1024;

  final FlutterUpscaler _upscaler = FlutterUpscaler();
  bool _isModelInitialized = false;

  File? _originalImage;
  File? _enhancedImage;
  bool _isProcessing = false;
  double _progress = 0.0;
  String _progressMessage = 'Magic at work...';
  String? _errorMessage;

  File? get originalImage => _originalImage;
  File? get enhancedImage => _enhancedImage;
  bool get isProcessing => _isProcessing;
  double get progress => _progress;
  String get progressMessage => _progressMessage;
  String? get errorMessage => _errorMessage;

  void setOriginalImage(File file) {
    if (_isProcessing) return;
    _originalImage = file;
    _enhancedImage = null;
    _errorMessage = null;
    _progress = 0.0;
    _progressMessage = 'Magic at work...';
    notifyListeners();
  }

  /// Decodes [bytes] into a [ui.Image], downsampling oversized photos so
  /// 3x super-resolution stays within FlutterUpscaler's memory budget.
  Future<ui.Image> _bytesToImage(Uint8List bytes) async {
    final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final int srcWidth = descriptor.width;
      final int srcHeight = descriptor.height;

      double scale = 1.0;
      final int maxDim = math.max(srcWidth, srcHeight);
      if (maxDim > _maxInputDimension) {
        scale = math.min(scale, _maxInputDimension / maxDim);
      }

      const int bytesPerInputPixelAtUpscale =
          8 * _upscaleFactor * _upscaleFactor;
      final double maxInputPixels =
          _maxOutputMemoryBytes / bytesPerInputPixelAtUpscale;
      final double currentPixels = srcWidth * srcHeight.toDouble();
      if (currentPixels * scale * scale > maxInputPixels) {
        scale = math.min(scale, math.sqrt(maxInputPixels / currentPixels));
      }

      if (scale < 1.0) {
        final int targetWidth = math.max(1, (srcWidth * scale).floor());
        final int targetHeight = math.max(1, (srcHeight * scale).floor());
        codec = await descriptor.instantiateCodec(
          targetWidth: targetWidth,
          targetHeight: targetHeight,
        );
      } else {
        codec = await descriptor.instantiateCodec();
      }

      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      return frameInfo.image;
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  Future<void> enhanceImage() async {
    if (_originalImage == null || _isProcessing) return;

    _isProcessing = true;
    _errorMessage = null;
    _progress = 0.0;
    _progressMessage = 'Initializing AI model...';
    notifyListeners();

    ui.Image? inputImage;
    ui.Image? resultImage;

    try {
      // Step 1: Initialize model once
      if (!_isModelInitialized) {
        await _upscaler.initializeModel('assets/models/super_resolution.onnx');
        _isModelInitialized = true;
      }

      // Step 2: Convert File to ui.Image (downsampling oversized inputs safely)
      _progressMessage = 'Preparing image...';
      notifyListeners();

      final Uint8List inputBytes = await _originalImage!.readAsBytes();
      inputImage = await _bytesToImage(inputBytes);

      // Step 3: Super Resolution processing (3x for super_resolution.onnx)
      resultImage = await _upscaler.upscaleImage(
        inputImage,
        _upscaleFactor,
        onProgress: (double p, String message) {
          _progress = p.clamp(0.0, 1.0);
          if (message.isNotEmpty) {
            _progressMessage = message;
          }
          notifyListeners();
        },
      );

      if (resultImage != null) {
        _progressMessage = 'Saving enhanced image...';
        _progress = 0.98;
        notifyListeners();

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

        _enhancedImage = outputFile;
        _progress = 1.0;
        _progressMessage = 'Enhancement complete!';
      } else {
        throw Exception('Upscaling failed to produce output');
      }
    } catch (e) {
      _errorMessage = 'Error enhancing image: $e';
    } finally {
      inputImage?.dispose();
      resultImage?.dispose();
      _isProcessing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _upscaler.dispose();
    super.dispose();
  }
}
