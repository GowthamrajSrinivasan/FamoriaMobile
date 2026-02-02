import 'package:flutter/material.dart';
import '../../models/template_model.dart';
import '../../services/template_service.dart';
import 'template_editor_screen.dart';

class TemplateSelectionScreen extends StatelessWidget {
  final TemplateType templateType;

  const TemplateSelectionScreen({super.key, required this.templateType});

  @override
  Widget build(BuildContext context) {
    final allTemplates = TemplateService.getTemplates(templateType);
    final title = templateType == TemplateType.calendar ? 'Select Calendar' : 'Select Collage';

    final portraitTemplates = allTemplates.where((t) => !t.pageSize.contains('Landscape')).toList();
    final landscapeTemplates = allTemplates.where((t) => t.pageSize.contains('Landscape')).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Portrait'),
              Tab(text: 'Landscape'),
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
        childAspectRatio: 0.7,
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Image.asset(
                    template.backgroundAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (ctx, err, stack) => Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.image_not_supported),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Text(
                    template.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    textAlign: TextAlign.center,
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
