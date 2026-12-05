import 'dart:ui' as ui;

/// Web stub for `FlutterUpscaler` when `dart:ffi` is unavailable.
class FlutterUpscaler {
  Future<void> initializeModel(String assetPath) async {}

  Future<ui.Image?> upscaleImage(
    ui.Image inputImage,
    int scale, {
    void Function(double, String)? onProgress,
  }) async {
    throw UnsupportedError('Image super-resolution is not supported on Web.');
  }

  void dispose() {}
}
