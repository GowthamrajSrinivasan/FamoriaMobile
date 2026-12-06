import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/upload_provider.dart';
import '../providers/enhancement_provider.dart';

class UploadProgressWidget extends StatefulWidget {
  const UploadProgressWidget({super.key});

  @override
  State<UploadProgressWidget> createState() => _UploadProgressWidgetState();
}

class _UploadProgressWidgetState extends State<UploadProgressWidget> {
  bool _isMaximized = true;

  @override
  Widget build(BuildContext context) {
    return Consumer2<UploadProvider, EnhancementProvider>(
      builder: (context, uploadProvider, enhancementProvider, child) {
        final bool isUploading = uploadProvider.isUploading;
        final bool isEnhancing = enhancementProvider.isProcessing;
        if (!isUploading && !isEnhancing) return const SizedBox.shrink();

        final bool showUpload = isUploading;
        final String headerText = showUpload
            ? (uploadProvider.pendingTasks > 0
                ? 'Wait: ${uploadProvider.pendingTasks + 1} tasks'
                : 'Processing...')
            : 'Enhancing Photo...';
        final String? thumbnailPath = showUpload
            ? uploadProvider.currentThumbnailPath
            : enhancementProvider.originalImage?.path;
        final String taskTitle = showUpload
            ? uploadProvider.currentTaskTitle
            : 'AI Magic Enhance';
        final double progress = showUpload
            ? uploadProvider.progress
            : enhancementProvider.progress;
        final String statusMessage = showUpload
            ? uploadProvider.statusMessage
            : enhancementProvider.progressMessage;
        final IconData headerIcon = showUpload
            ? Icons.cloud_upload_outlined
            : Icons.auto_fix_high;
        final IconData statusIcon = showUpload
            ? (uploadProvider.currentTaskTitle.contains('Album')
                ? Icons.folder_open
                : Icons.camera_alt)
            : Icons.auto_fix_high;

        return AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          bottom: 24,
          left: 20,
          right: 20,
          child: Material(
            elevation: 12,
            borderRadius: BorderRadius.circular(20),
            color: Colors.white,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [const Color(0xFFB9E6FF), Theme.of(context).primaryColor],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Row(
                    children: [
                      Icon(headerIcon, color: Colors.white, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        headerText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => setState(() => _isMaximized = !_isMaximized),
                        child: Icon(
                          _isMaximized ? Icons.unfold_less : Icons.unfold_more,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () {
                          // In a real app, we might want to cancel the upload
                          // For now, we'll just hide it if they really want
                        },
                        child: const Icon(Icons.close, color: Colors.white, size: 18),
                      ),
                    ],
                  ),
                ),

                // Body
                if (_isMaximized)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Thumbnail
                        if (thumbnailPath != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(thumbnailPath),
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.image, color: Colors.grey),
                          ),
                        const SizedBox(width: 12),
                        
                        // Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      taskTitle,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: Theme.of(context).colorScheme.onSurface,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${(progress * 100).toInt()}%',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              
                              // Progress Bar
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: progress > 0 ? progress : null,
                                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                                  valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                                  minHeight: 6,
                                ),
                              ),
                              const SizedBox(height: 8),
                              
                              // Status Message
                              Row(
                                children: [
                                  Icon(
                                    statusIcon, 
                                    size: 12, 
                                    color: Colors.grey
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      statusMessage,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
