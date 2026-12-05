import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/memory.dart';
import '../models/album.dart';
import '../services/memory_service.dart';
import '../services/album_service.dart';

abstract class QueueTask {
  String get title;
  Future<void> execute(UploadProvider provider);
}

class CreateAlbumTask extends QueueTask {
  final String name;
  final File? coverImage;
  final List<String> members;
  final String userId;
  final String category;
  final String? familyGroupId;

  CreateAlbumTask({
    required this.name,
    this.coverImage,
    required this.members,
    required this.userId,
    this.category = 'General',
    this.familyGroupId,
  });

  @override
  String get title => 'Creating Album: $name';

  @override
  Future<void> execute(UploadProvider provider) async {
    final albumService = AlbumService();
    final now = DateTime.now();
    final albumId = provider._generateId('albums');

    String? coverUrl;
    if (coverImage != null) {
      provider._updateTaskProgress(0.2, 'Uploading cover photo...');
      coverUrl = await albumService.uploadAlbumCover(albumId, coverImage!);
    }

    final album = Album(
      id: albumId,
      name: name,
      coverPhoto: coverUrl,
      description: '',
      createdBy: userId,
      userId: userId,
      members: members,
      createdAt: now,
      updatedAt: now.millisecondsSinceEpoch,
      photoCount: 0,
      privacy: 'family',
      category: category,
      masterKeyId: 'FAMILY_MASTER_KEY',
      familyGroupId: familyGroupId,
    );

    provider._updateTaskProgress(0.8, 'Finalizing album...');
    await albumService.createAlbum(album);
    provider._updateTaskProgress(1.0, 'Album created!');
  }
}

class UpdateAlbumTask extends QueueTask {
  final Album album;
  final File? newCoverImage;

  UpdateAlbumTask({
    required this.album,
    this.newCoverImage,
  });

  @override
  String get title => 'Updating Album: ${album.name}';

  @override
  Future<void> execute(UploadProvider provider) async {
    final albumService = AlbumService();
    
    String? coverUrl = album.coverPhoto;
    if (newCoverImage != null) {
      provider._updateTaskProgress(0.2, 'Updating cover photo...');
      coverUrl = await albumService.uploadAlbumCover(album.id, newCoverImage!);
    }

    final updatedAlbum = Album(
      id: album.id,
      name: album.name,
      coverPhoto: coverUrl,
      description: album.description,
      createdBy: album.createdBy,
      userId: album.userId,
      members: album.members,
      createdAt: album.createdAt,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
      photoCount: album.photoCount,
      privacy: album.privacy,
      category: album.category,
      masterKeyId: album.masterKeyId,
      familyGroupId: album.familyGroupId,
    );

    provider._updateTaskProgress(0.8, 'Finalizing updates...');
    await albumService.updateAlbum(updatedAlbum);
    provider._updateTaskProgress(1.0, 'Album updated!');
  }
}

class UploadMemoryTask extends QueueTask {
  final Memory memory;
  final List<File> photos;

  UploadMemoryTask({required this.memory, required this.photos});

  @override
  String get title => 'Uploading Memory: ${memory.title}';

  @override
  Future<void> execute(UploadProvider provider) async {
    final memoryService = MemoryService();
    final albumService = AlbumService();

    provider._updateTaskProgress(0.0, 'Encrypting & Uploading...');
    
    final imageUrls = await memoryService.uploadPhotos(
      memory.albumId,
      photos,
      familyId: memory.familyGroupId,
      onBatchProgress: (p) {
        final completed = (p * photos.length).toInt();
        provider._updateTaskProgress(p, 'Uploading $completed of ${photos.length}');
      },
    );

    provider._updateTaskProgress(0.9, 'Finalizing memory...');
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
      familyGroupId: memory.familyGroupId,
    );

    await memoryService.createMemory(finalizedMemory);

    // Auto-cover logic
    try {
      final album = await albumService.getAlbum(memory.albumId);
      if ((album.coverPhoto == null || album.coverPhoto!.isEmpty) && imageUrls.isNotEmpty) {
        provider._updateTaskProgress(0.95, 'Updating album cover...');
        await albumService.updateAlbumCover(album.id, imageUrls[0]);
      }
    } catch (e) {
      debugPrint('Failed to update album cover: $e');
    }

    provider._updateTaskProgress(1.0, 'Upload complete!');
  }
}

class UploadProvider extends ChangeNotifier {
  final MemoryService _memoryService = MemoryService();

  final List<QueueTask> _queue = [];
  bool _isProcessing = false;
  
  QueueTask? _currentTask;
  double _taskProgress = 0;
  String _statusMessage = '';
  
  bool get isUploading => _isProcessing;
  int get pendingTasks => _queue.length;
  String get currentTaskTitle => _currentTask?.title ?? '';
  double get progress => _taskProgress;
  String get statusMessage => _statusMessage;
  
  // For backward compatibility or simplification in widget
  int get currentFileIndex => (_taskProgress * 10).toInt(); // Placeholder
  int get totalFiles => 10; // Placeholder
  String? get currentThumbnailPath => null;
  String? get currentFileName => _currentTask?.title;

  void addCreateAlbumTask({
    required String name,
    File? coverImage,
    required List<String> members,
    required String userId,
    String category = 'General',
    String? familyGroupId,
  }) {
    _queue.add(CreateAlbumTask(
      name: name,
      coverImage: coverImage,
      members: members,
      userId: userId,
      category: category,
      familyGroupId: familyGroupId,
    ));
    _startProcessing();
  }

  void addUpdateAlbumTask(Album album, File? newCoverImage) {
    _queue.add(UpdateAlbumTask(album: album, newCoverImage: newCoverImage));
    _startProcessing();
  }

  void addUploadMemoryTask(Memory memory, List<File> photos) {
    _queue.add(UploadMemoryTask(memory: memory, photos: photos));
    _startProcessing();
  }

  // Helper for UI to trigger from AddMemoryScreen (refactoring existing)
  void startUpload(Memory memory, List<File> photos) {
    addUploadMemoryTask(memory, photos);
  }

  Future<void> _startProcessing() async {
    if (_isProcessing) {
      notifyListeners();
      return;
    }

    _isProcessing = true;
    notifyListeners();

    while (_queue.isNotEmpty) {
      _currentTask = _queue.removeAt(0);
      _taskProgress = 0;
      _statusMessage = 'Starting...';
      notifyListeners();

      try {
        await _currentTask!.execute(this);
        await Future.delayed(const Duration(seconds: 1)); // Brief pause for user to see completion
      } catch (e) {
        _statusMessage = 'Error: $e';
        notifyListeners();
        await Future.delayed(const Duration(seconds: 3));
      }
    }

    _isProcessing = false;
    _currentTask = null;
    _taskProgress = 0;
    _statusMessage = '';
    notifyListeners();
  }

  void _updateTaskProgress(double progress, String message) {
    _taskProgress = progress;
    _statusMessage = message;
    notifyListeners();
  }

  String _generateId(String collection) {
    return _memoryService.generateId(collection); // Assuming memoryService has this or similar
  }
}
