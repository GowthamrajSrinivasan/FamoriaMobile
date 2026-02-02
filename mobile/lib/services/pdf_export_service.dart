import 'dart:io';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'dart:ui' show Color;
import '../models/template_model.dart';
import '../screens/store/template_editor_screen.dart'; // For CustomTextOverlay (if it's public) or defined elsewhere
import '../services/template_library_service.dart';

class PdfExportService {
  Future<Uint8List> generatePdf({
    required Template template,
    required Map<String, File> photos,
    required Map<String, CropData> crops,
    File? backgroundFile,
    String? backgroundAssetId,
    String? dateStyleAssetId,
    Map<String, String>? photoAssetIds,
    Color? backgroundColor,
    List<CustomTextOverlay>? customTexts,
  }) async {
    final pdf = pw.Document();

    // Pre-load all template assets
    pw.ImageProvider? bgImageProvider;
    if (backgroundFile != null) {
        final bytes = backgroundFile.readAsBytesSync();
        bgImageProvider = pw.MemoryImage(bytes);
    } else if (backgroundAssetId != null && !backgroundAssetId.startsWith('local_')) {
        // Load from template asset
        final asset = TemplateLibraryService.getAssetById(backgroundAssetId);
        if (asset != null) {
            final bytes = await rootBundle.load(asset.assetPath);
            bgImageProvider = pw.MemoryImage(bytes.buffer.asUint8List());
        }
    }

    // Pre-load all photo slot images
    final Map<String, pw.ImageProvider> slotImages = {};
    for (final slot in template.slots) {
      final photoFile = photos[slot.id];
      
      if (photoFile != null) {
        // Use local file
        try {
          if (photoFile.existsSync()) {
            final imageBytes = photoFile.readAsBytesSync();
            slotImages[slot.id] = pw.MemoryImage(imageBytes);
          } else {
             print('PDF Export Warning: File not found: ${photoFile.path}');
          }
        } catch (e) {
          print('PDF Export Error reading file: $e');
        }
      } else if (photoAssetIds != null && photoAssetIds.containsKey(slot.id)) {
        // Use template asset
        final assetId = photoAssetIds[slot.id]!;
        if (!assetId.startsWith('local_')) {
          final asset = TemplateLibraryService.getAssetById(assetId);
          if (asset != null) {
            final bytes = await rootBundle.load(asset.assetPath);
            slotImages[slot.id] = pw.MemoryImage(bytes.buffer.asUint8List());
          }
        }
      }
    }

    // Determine page format
    PdfPageFormat pageFormat = PdfPageFormat.a4;
    if (template.pageSize == 'A4_Landscape') {
        pageFormat = PdfPageFormat.a4.landscape;
    }

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (pw.Context context) {
          return pw.Stack(
            children: [
              // Background
              if (bgImageProvider != null)
                pw.Positioned.fill(
                    child: pw.Image(bgImageProvider, fit: pw.BoxFit.cover),
                )

              else if (backgroundColor != null)
                 pw.Positioned.fill(
                    child: pw.Container(color: PdfColor.fromInt(backgroundColor.value)),
                 )
              else
                 pw.Positioned.fill(
                    child: pw.Container(color: PdfColor.fromInt(0xFFFFE6E6)),
                 ),

              // Dynamic Calendar Grid (if applicable)
              if (template.type == TemplateType.calendar && template.month != null && template.year != null)
                 _buildCalendarGrid(template),

              // Slots
              ...template.slots.map((slot) {
                final slotImage = slotImages[slot.id];
                if (slotImage == null) return pw.SizedBox();

                final crop = crops[slot.id] ?? CropData();

                return pw.Positioned(
                  left: slot.x,
                  top: slot.y,
                  child: pw.SizedBox(
                    width: slot.width,
                    height: slot.height,
                    child: pw.ClipRect(
                      child: pw.Transform.scale(
                        scale: crop.scale,
                        child: pw.Transform.translate(
                          offset: PdfPoint(crop.dx * slot.width, crop.dy * slot.height),
                          child: pw.Image(slotImage, fit: pw.BoxFit.cover),
                        ),
                      ),
                    ),
                  ),
                );
              }),

              // Texts
              ...template.texts.map((text) {
                 return pw.Positioned(
                  left: text.x, // Adjust based on alignment?
                  top: text.y,
                  child: pw.Text(
                    text.defaultValue,
                    style: pw.TextStyle(
                      fontSize: text.fontSize,
                      color: PdfColor.fromInt(text.color),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildCalendarGrid(Template template) {
      if (template.month == null || template.year == null) return pw.SizedBox();
      
      // Simple logic for "Split Landscape" layout
      // Grid goes on the right side.
      // Approx area: x=370, y=200, w=450, h=350
      
      final daysInMonth = DateTime(template.year!, template.month! + 1, 0).day;
      final firstDay = DateTime(template.year!, template.month!, 1);
      final weekdayOffset = firstDay.weekday - 1; // Mon=0, Sun=6

      final headers = ['M', 'T', 'W', 'T', 'F', 'S', 'SU'];

      return pw.Positioned(
          left: 370,
          top: 180,
          child: pw.Container(
              width: 450,
              height: 350,
              decoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFFFE6E6),
              ),
              child: pw.Column(
                  children: [
                      // Headers
                      pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                          children: headers.map((h) => pw.Text(h, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16))).toList(),
                      ),
                      pw.SizedBox(height: 20),
                      // Days
                      pw.Wrap(
                          spacing: 20, // Horizontal gap
                          runSpacing: 20, // Vertical gap
                          children: List.generate(42, (index) {
                              final dayNum = index - weekdayOffset + 1;
                              if (dayNum < 1 || dayNum > daysInMonth) {
                                  return pw.SizedBox(width: 40, height: 20); // Placeholder
                              }
                              return pw.SizedBox(
                                  width: 40, 
                                  child: pw.Center(
                                      child: pw.Text(
                                          dayNum.toString(), 
                                          style: pw.TextStyle(fontSize: 16, color: dayNum == 1 ? PdfColors.red : PdfColors.black) // Just example hook for 1st
                                      )
                                  )
                              );
                          }),
                      )
                  ]
              )
          )
      );
  }


  Future<void> previewPdf(Uint8List pdfBytes) async {
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
    );
  }
}
