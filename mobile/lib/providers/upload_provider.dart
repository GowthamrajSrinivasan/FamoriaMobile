import 'dart:io';
import 'package:flutter/material.dart';
import '../models/memory.dart';
import '../services/memory_service.dart';
import '../services/album_service.dart';

class UploadProvider extends ChangeNotifier {
  final MemoryService _memoryService = MemoryService();
  final AlbumService _albumService = AlbumService();

  bool _isUploading = false;
  int _currentFileIndex = 0;
  int _totalFiles = 0;
  double _progress = 0;
  String _statusMessage = '';
  String? _currentThumbnailPath;
  String? _currentFileName;

  bool get isUploading => _isUploading;
  int get currentFileIndex => _currentFileIndex;
  int get totalFiles => _totalFiles;
  double get progress => _progress;
  String get statusMessage => _statusMessage;
  String? get currentThumbnailPath => _currentThumbnailPath;
  String? get currentFileName => _currentFileName;

  Future<void> startUpload(Memory memory, List<File> photos) async {
    if (_isUploading) return;

    _isUploading = true;
    _totalFiles = photos.length;
    _currentFileIndex = 0;
    _progress = 0;
    _statusMessage = 'Starting upload...';
    notifyListeners();

    try {
      List<String> imageUrls = [];
      
      for (int i = 0; i < photos.length; i++) {
        _currentFileIndex = i + 1;
        _currentFileName = photos[i].path.split('/').last;
        _currentThumbnailPath = photos[i].path;
        _statusMessage = 'Uploading ${i + 1} of ${photos.length}';
        _progress = 0;
        notifyListeners();

        // Upload single photo with progress reporting
        final url = await _memoryService.uploadSinglePhoto(
          memory.authorId,
          photos[i],
          (p) {
            _progress = p;
            notifyListeners();
          },
        );
        imageUrls.add(url);
      }

      _statusMessage = 'Finalizing memory...';
      _progress = 1.0;
      notifyListeners();

      final finalizedMemory = Memory(
        id: memory.id,
        albumId: memory.albumId,
        title: memory.title,
        location: memory.location,
        date: memory.date,
        description: memory.description,
        photoUrls: imageUrls,
        tags: memory.tags,
        createdAt: memory.createdAt,
        createdBy: memory.createdBy,
        authorId: memory.authorId,
      );

      await _memoryService.createMemory(finalizedMemory);

      // --- AUTO-COVER LOGIC ---
      try {
        final album = await _albumService.getAlbum(memory.albumId);
        if ((album.coverPhoto == null || album.coverPhoto!.isEmpty) && imageUrls.isNotEmpty) {
          _statusMessage = 'Updating album cover...';
          notifyListeners();
          await _albumService.updateAlbumCover(album.id, imageUrls[0]);
        }
      } catch (e) {
        debugPrint('Failed to update album cover: $e');
      }
      // ------------------------

      _statusMessage = 'Upload complete!';
      notifyListeners();
      
      await Future.delayed(const Duration(seconds: 2));
    } catch (e) {
      _statusMessage = 'Upload failed: $e';
      notifyListeners();
      await Future.delayed(const Duration(seconds: 3));
    } finally {
      _isUploading = false;
      _currentFileIndex = 0;
      _totalFiles = 0;
      _progress = 0;
      _statusMessage = '';
      _currentThumbnailPath = null;
      _currentFileName = null;
      notifyListeners();
    }
  }
}
