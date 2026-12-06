import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/template_model.dart';
import '../../services/template_library_service.dart';
import '../../services/template_service.dart';
import '../../services/template_storage_service.dart';
import 'template_editor_screen.dart';

class TemplateSelectionScreen extends StatefulWidget {
  final TemplateType templateType;

  const TemplateSelectionScreen({super.key, required this.templateType});

  @override
  State<TemplateSelectionScreen> createState() =>
      _TemplateSelectionScreenState();
}

class _TemplateSelectionScreenState extends State<TemplateSelectionScreen> {
  int _selectedYear = 2027;
  static const List<int> _availableYears = [2026, 2027, 2028];

  @override
  void initState() {
    super.initState();
    TemplateLibraryService.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<File?> _resolveCardPreview(Template template) async {
    final direct = await TemplateStorageService.instance
        .getTemplatePreviewFile(template.id);
    if (direct != null) return direct;

    // For 12-month calendars, cycle through uploaded background thumbnails if available
    if (template.type == TemplateType.calendar && template.month != null) {
      final isLandscape = template.pageSize.contains('Landscape');
      final manifest = TemplateStorageService.instance.currentManifest;
      final bgs = manifest.backgrounds
          .where((b) => isLandscape
              ? b.orientation?.name == 'landscape'
              : b.orientation?.name == 'portrait')
          .toList();
      if (bgs.isNotEmpty) {
        final picked = bgs[(template.month! - 1) % bgs.length];
        return TemplateStorageService.instance
            .resolveAssetFile(picked, thumbnail: true);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final allTemplates = TemplateService.getTemplates(
      widget.templateType,
      year: _selectedYear,
    );
    final title = widget.templateType == TemplateType.calendar
        ? 'Select Calendar'
        : 'Select Collage';

    final portraitTemplates = allTemplates
        .where((t) => !t.pageSize.contains('Landscape'))
        .toList();
    final landscapeTemplates = allTemplates
        .where((t) => t.pageSize.contains('Landscape'))
        .toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            if (widget.templateType == TemplateType.calendar)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedYear,
                    borderRadius: BorderRadius.circular(12),
                    items: _availableYears
                        .map((y) => DropdownMenuItem<int>(
                              value: y,
                              child: Text(
                                '$y',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedYear = val);
                      }
                    },
                  ),
                ),
              ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.stay_current_portrait, size: 18),
                text: 'Portrait (12 Months)',
              ),
              Tab(
                icon: Icon(Icons.stay_current_landscape, size: 18),
                text: 'Landscape (12 Months)',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildTemplateGrid(context, portraitTemplates),
            _buildTemplateGrid(context, landscapeTemplates),
          ],
        ),
      ),
    );
  }

  Widget _buildTemplateGrid(BuildContext context, List<Template> templates) {
    if (templates.isEmpty) {
      return const Center(child: Text('No templates available'));
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.72,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: templates.length,
      itemBuilder: (context, index) {
        final template = templates[index];
        return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => TemplateEditorScreen(template: template),
              ),
            );
          },
          child: Card(
            clipBehavior: Clip.antiAlias,
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FutureBuilder<File?>(
                        future: _resolveCardPreview(template),
                        builder: (context, snapshot) {
                          final file = snapshot.data;
                          if (file != null) {
                            return Image.file(file, fit: BoxFit.cover);
                          }
                          return Image.asset(
                            template.backgroundAsset,
                            fit: BoxFit.cover,
                            errorBuilder: (ctx, err, stack) => Container(
                              color: Colors.grey.shade200,
                              child: Icon(
                                widget.templateType == TemplateType.calendar
                                    ? Icons.calendar_month_outlined
                                    : Icons.grid_view_rounded,
                                size: 40,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          );
                        },
                      ),
                      if (template.type == TemplateType.calendar &&
                          template.month != null)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              TemplateService
                                  .shortMonthNames[template.month! - 1],
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10.0),
                  child: Text(
                    template.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
