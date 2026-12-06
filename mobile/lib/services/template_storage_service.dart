import 'dart:convert';
import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/template_library_model.dart';

class StoreTemplateManifest {
  final int version;
  final List<TemplateAsset> backgrounds;
  final List<TemplateAsset> dateStyles;
  final List<TemplateAsset> photos;
  final Map<String, String> previews; // templateId -> storagePath

  const StoreTemplateManifest({
    required this.version,
    required this.backgrounds,
    required this.dateStyles,
    required this.photos,
    required this.previews,
  });

  factory StoreTemplateManifest.empty() => const StoreTemplateManifest(
        version: 0,
        backgrounds: [],
        dateStyles: [],
        photos: [],
        previews: {},
      );
}

class TemplateStorageService {
  TemplateStorageService._();
  static final TemplateStorageService instance = TemplateStorageService._();

  static const String manifestStoragePath = 'store_templates/manifest.json';

  final FirebaseStorage _storage = FirebaseStorage.instance;
  StoreTemplateManifest? _manifest;
  Future<StoreTemplateManifest>? _inFlightLoad;
  Directory? _cacheRoot;
  final Map<String, Future<File?>> _inFlightDownloads = {};

  StoreTemplateManifest get currentManifest =>
      _manifest ?? StoreTemplateManifest.empty();

  Future<Directory> _getCacheRoot() async {
    if (_cacheRoot != null) return _cacheRoot!;
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory('${supportDir.path}/store_templates_cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cacheRoot = dir;
    return dir;
  }

  /// Loads `store_templates/manifest.json` from Firebase Storage and caches it
  /// locally. Falls back to the cached manifest on disk when offline or if the
  /// remote manifest has not been uploaded yet.
  Future<StoreTemplateManifest> loadManifest({bool forceRefresh = false}) {
    if (!forceRefresh && _manifest != null) {
      return Future.value(_manifest);
    }
    if (!forceRefresh && _inFlightLoad != null) {
      return _inFlightLoad!;
    }
    _inFlightLoad = _loadManifestInternal(forceRefresh: forceRefresh);
    return _inFlightLoad!.whenComplete(() => _inFlightLoad = null);
  }

  Future<StoreTemplateManifest> _loadManifestInternal({
    required bool forceRefresh,
  }) async {
    final cacheRoot = await _getCacheRoot();
    final localManifestFile = File('${cacheRoot.path}/manifest.json');

    // 1. Try fetching latest manifest from Firebase Storage
    try {
      final bytes = await _storage
          .ref(manifestStoragePath)
          .getData(2 * 1024 * 1024);
      if (bytes != null && bytes.isNotEmpty) {
        final jsonStr = utf8.decode(bytes);
        final parsed = _parseManifest(jsonStr);
        await localManifestFile.writeAsString(jsonStr, flush: true);
        _manifest = parsed;
        return parsed;
      }
    } catch (e) {
      debugPrint('TemplateStorageService: remote manifest unavailable ($e)');
    }

    // 2. Fallback to cached manifest on disk
    if (await localManifestFile.exists()) {
      try {
        final jsonStr = await localManifestFile.readAsString();
        final parsed = _parseManifest(jsonStr);
        _manifest = parsed;
        return parsed;
      } catch (e) {
        debugPrint('TemplateStorageService: failed to parse cached manifest ($e)');
      }
    }

    _manifest ??= StoreTemplateManifest.empty();
    return _manifest!;
  }

  StoreTemplateManifest _parseManifest(String jsonStr) {
    final Map<String, dynamic> data = json.decode(jsonStr);
    final int version = (data['version'] is int) ? data['version'] as int : 1;

    List<TemplateAsset> parseList(
      dynamic rawList,
      TemplateCategory category,
    ) {
      if (rawList is! List) return [];
      final List<TemplateAsset> result = [];
      for (final item in rawList) {
        if (item is! Map) continue;
        final id = item['id']?.toString() ?? '';
        final name = item['name']?.toString() ?? '';
        final storagePath = item['storagePath']?.toString() ?? '';
        if (id.isEmpty || storagePath.isEmpty) continue;

        PageOrientation? orientation;
        if (category == TemplateCategory.backgrounds) {
          final rawOri = item['orientation']?.toString().toLowerCase();
          orientation = rawOri == 'landscape'
              ? PageOrientation.landscape
              : PageOrientation.portrait;
        }

        result.add(TemplateAsset(
          id: id,
          name: name.isEmpty ? id : name,
          assetPath: '',
          category: category,
          orientation: orientation,
          description: item['description']?.toString(),
          storagePath: storagePath,
          thumbStoragePath: item['thumbPath']?.toString(),
        ));
      }
      return result;
    }

    final Map<String, String> previews = {};
    final rawPreviews = data['previews'];
    if (rawPreviews is Map) {
      for (final entry in rawPreviews.entries) {
        final key = entry.key.toString();
        final val = entry.value?.toString() ?? '';
        if (key.isNotEmpty && val.isNotEmpty) {
          previews[key] = val;
        }
      }
    }

    return StoreTemplateManifest(
      version: version,
      backgrounds: parseList(data['backgrounds'], TemplateCategory.backgrounds),
      dateStyles: parseList(data['dateStyles'], TemplateCategory.dateStyles),
      photos: parseList(data['photos'], TemplateCategory.photos),
      previews: previews,
    );
  }

  /// Downloads and caches a Firebase Storage file by [storagePath], returning
  /// the local [File]. Concurrent requests for the same path share one download.
  Future<File?> getCachedFile(
    String storagePath, {
    bool forceRefresh = false,
  }) async {
    if (storagePath.isEmpty) return null;

    final cacheRoot = await _getCacheRoot();
    final safeRelative = storagePath.replaceAll(RegExp(r'^/+'), '');
    final targetFile = File('${cacheRoot.path}/$safeRelative');

    if (!forceRefresh && await targetFile.exists()) {
      final length = await targetFile.length();
      if (length > 0) return targetFile;
    }

    if (!forceRefresh && _inFlightDownloads.containsKey(storagePath)) {
      return _inFlightDownloads[storagePath];
    }

    final future = _downloadToFile(storagePath, targetFile);
    _inFlightDownloads[storagePath] = future;
    return future.whenComplete(() => _inFlightDownloads.remove(storagePath));
  }

  Future<File?> _downloadToFile(String storagePath, File targetFile) async {
    try {
      if (!await targetFile.parent.exists()) {
        await targetFile.parent.create(recursive: true);
      }
      final tempFile = File('${targetFile.path}.tmp');
      await _storage.ref(storagePath).writeToFile(tempFile);
      if (await tempFile.exists() && await tempFile.length() > 0) {
        if (await targetFile.exists()) {
          await targetFile.delete();
        }
        await tempFile.rename(targetFile.path);
        return targetFile;
      }
    } catch (e) {
      debugPrint('TemplateStorageService: download failed for $storagePath ($e)');
    }
    return null;
  }

  /// Returns the cached full-res file for a [TemplateAsset], downloading it
  /// from Firebase Storage if needed.
  Future<File?> resolveAssetFile(TemplateAsset asset, {bool thumbnail = false}) {
    final path = thumbnail
        ? (asset.thumbStoragePath ?? asset.storagePath ?? '')
        : (asset.storagePath ?? '');
    if (path.isEmpty) return Future.value(null);
    return getCachedFile(path);
  }

  /// Returns the cached preview file for a Store template card ID (from
  /// `manifest.previews[templateId]`), if configured remotely.
  Future<File?> getTemplatePreviewFile(String templateId) async {
    final manifest = await loadManifest();
    final storagePath = manifest.previews[templateId];
    if (storagePath == null || storagePath.isEmpty) return null;
    return getCachedFile(storagePath);
  }
}
