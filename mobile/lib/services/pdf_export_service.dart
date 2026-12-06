import 'dart:io';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'dart:ui' show Color, Offset;
import '../models/template_model.dart';
import '../screens/store/template_editor_screen.dart';
import '../services/holiday_service.dart';
import '../services/template_library_service.dart';
import '../services/template_service.dart';
import '../services/template_storage_service.dart';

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
    Map<String, Offset>? slotPositions,
    Offset? monthBadgeOffset,
    Offset? dateGridOffset,
    Offset? holidaysOffset,
    String holidayRegion = 'India',
  }) async {
    final pdf = pw.Document();

    // Pre-load all template assets
    await TemplateLibraryService.ensureLoaded();
    pw.ImageProvider? bgImageProvider;
    if (backgroundFile != null) {
        final bytes = backgroundFile.readAsBytesSync();
        bgImageProvider = pw.MemoryImage(bytes);
    } else if (backgroundAssetId != null && !backgroundAssetId.startsWith('local_')) {
        // Load from template asset (remote cached or bundled)
        final asset = TemplateLibraryService.getAssetById(backgroundAssetId);
        if (asset != null) {
          if (asset.isRemote) {
            final cached = await TemplateStorageService.instance
                .resolveAssetFile(asset);
            if (cached != null && cached.existsSync()) {
              bgImageProvider = pw.MemoryImage(cached.readAsBytesSync());
            }
          } else if (asset.assetPath.isNotEmpty) {
            final bytes = await rootBundle.load(asset.assetPath);
            bgImageProvider = pw.MemoryImage(bytes.buffer.asUint8List());
          }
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
        // Use template asset (remote cached or bundled)
        final assetId = photoAssetIds[slot.id]!;
        if (!assetId.startsWith('local_')) {
          final asset = TemplateLibraryService.getAssetById(assetId);
          if (asset != null) {
            if (asset.isRemote) {
              final cached = await TemplateStorageService.instance
                  .resolveAssetFile(asset);
              if (cached != null && cached.existsSync()) {
                slotImages[slot.id] = pw.MemoryImage(cached.readAsBytesSync());
              }
            } else if (asset.assetPath.isNotEmpty) {
              final bytes = await rootBundle.load(asset.assetPath);
              slotImages[slot.id] = pw.MemoryImage(bytes.buffer.asUint8List());
            }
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

              // Slots
              ...template.slots.map((slot) {
                final slotImage = slotImages[slot.id];
                if (slotImage == null) return pw.SizedBox();

                final crop = crops[slot.id] ?? CropData();
                final pos = slotPositions?[slot.id] ?? Offset(slot.x, slot.y);

                return pw.Positioned(
                  left: pos.dx,
                  top: pos.dy,
                  child: pw.Container(
                    width: slot.width,
                    height: slot.height,
                    padding: template.type == TemplateType.calendar
                        ? const pw.EdgeInsets.all(6)
                        : pw.EdgeInsets.zero,
                    color: template.type == TemplateType.calendar
                        ? PdfColors.white
                        : null,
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

              // Calendar Month Badge, Date Grid & Govt Holidays
              if (template.type == TemplateType.calendar &&
                  template.month != null &&
                  template.year != null) ...[
                _buildMonthBadge(
                  template,
                  offset: monthBadgeOffset,
                ),
                _buildCalendarGrid(
                  template,
                  offset: dateGridOffset,
                  holidayRegion: holidayRegion,
                ),
                if (holidayRegion != 'None')
                  _buildHolidaysBox(
                    template,
                    offset: holidaysOffset,
                    holidayRegion: holidayRegion,
                  ),
              ],

              // Static Texts (non-calendar)
              if (template.type != TemplateType.calendar)
                ...template.texts.map((text) {
                  return pw.Positioned(
                    left: text.x,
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

              // Custom Texts
              if (customTexts != null)
                ...customTexts.map((textOverlay) {
                  return pw.Positioned(
                    left: textOverlay.position.dx,
                    top: textOverlay.position.dy,
                    child: pw.Text(
                      textOverlay.text,
                      style: pw.TextStyle(
                        fontSize: textOverlay.fontSize,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(textOverlay.color.toARGB32()),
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

  pw.Widget _buildMonthBadge(Template template, {Offset? offset}) {
    final month = template.month ?? 1;
    final year = template.year ?? 2027;
    final shortName = TemplateService.shortMonthNames[month - 1];
    final isLandscape = template.pageSize.contains('Landscape');
    final pos = offset ??
        (isLandscape ? const Offset(395, 36) : const Offset(37.5, 505));

    return pw.Positioned(
      left: pos.dx,
      top: pos.dy,
      child: pw.Container(
        width: isLandscape ? 200 : 135,
        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFF25B5A6),
          borderRadius: pw.BorderRadius.circular(18),
        ),
        child: pw.Column(
          children: [
            pw.Text(
              shortName,
              style: pw.TextStyle(
                fontSize: 28,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
            pw.Text(
              '$year',
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _buildCalendarGrid(
    Template template, {
    Offset? offset,
    String holidayRegion = 'India',
  }) {
    if (template.month == null || template.year == null) return pw.SizedBox();

    final isLandscape = template.pageSize.contains('Landscape');
    final pos = offset ??
        (isLandscape ? const Offset(395, 130) : const Offset(195, 495));
    final gridWidth = isLandscape ? 415.0 : 362.0;

    final daysInMonth = DateTime(template.year!, template.month! + 1, 0).day;
    final firstDay = DateTime(template.year!, template.month!, 1);
    final weekdayOffset = firstDay.weekday - 1; // Mon=0, Sun=6
    final holidays = HolidayService.getHolidaysForMonth(
      year: template.year!,
      month: template.month!,
      region: holidayRegion,
    );
    final holidayDays = holidays.map((h) => h.day).toSet();

    const headers = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final totalCells = ((weekdayOffset + daysInMonth + 6) ~/ 7) * 7;

    return pw.Positioned(
      left: pos.dx,
      top: pos.dy,
      child: pw.Container(
        width: gridWidth,
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xD9FFFFFF),
          borderRadius: pw.BorderRadius.circular(14),
        ),
        child: pw.Column(
          children: [
            pw.Row(
              children: List.generate(7, (col) {
                final isSunday = col == 6;
                return pw.Expanded(
                  child: pw.Center(
                    child: pw.Text(
                      headers[col],
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 14,
                        color: isSunday
                            ? const PdfColor.fromInt(0xFFDC2626)
                            : const PdfColor.fromInt(0xFF1F2937),
                      ),
                    ),
                  ),
                );
              }),
            ),
            pw.SizedBox(height: 8),
            ...List.generate(totalCells ~/ 7, (row) {
              return pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Row(
                  children: List.generate(7, (col) {
                    final cellIndex = row * 7 + col;
                    final dayNum = cellIndex - weekdayOffset + 1;
                    if (dayNum < 1 || dayNum > daysInMonth) {
                      return pw.Expanded(child: pw.SizedBox());
                    }
                    final isSunday = col == 6;
                    final isHoliday = holidayDays.contains(dayNum);

                    return pw.Expanded(
                      child: pw.Center(
                        child: pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: isHoliday
                              ? pw.BoxDecoration(
                                  color: const PdfColor.fromInt(0xFFFEE2E2),
                                  borderRadius: pw.BorderRadius.circular(6),
                                )
                              : null,
                          child: pw.Text(
                            '$dayNum',
                            style: pw.TextStyle(
                              fontSize: 14,
                              fontWeight: (isSunday || isHoliday)
                                  ? pw.FontWeight.bold
                                  : pw.FontWeight.normal,
                              color: (isSunday || isHoliday)
                                  ? const PdfColor.fromInt(0xFFDC2626)
                                  : const PdfColor.fromInt(0xFF111827),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  pw.Widget _buildHolidaysBox(
    Template template, {
    Offset? offset,
    String holidayRegion = 'India',
  }) {
    final month = template.month ?? 1;
    final year = template.year ?? 2027;
    final isLandscape = template.pageSize.contains('Landscape');
    final pos = offset ??
        (isLandscape ? const Offset(395, 445) : const Offset(37.5, 742));
    final boxWidth = isLandscape ? 415.0 : 520.0;
    final shortName = TemplateService.shortMonthNames[month - 1];

    final holidays = HolidayService.getHolidaysForMonth(
      year: year,
      month: month,
      region: holidayRegion,
    );

    final text = holidays.isEmpty
        ? 'No public holidays in $shortName $year ($holidayRegion)'
        : holidays.map((h) => '${h.day} $shortName: ${h.name}').join('  •  ');

    return pw.Positioned(
      left: pos.dx,
      top: pos.dy,
      child: pw.Container(
        width: boxWidth,
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xE0FFFFFF),
          borderRadius: pw.BorderRadius.circular(10),
          border: pw.Border.all(
            color: const PdfColor.fromInt(0xFFE5E7EB),
            width: 1,
          ),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'GOVT HOLIDAYS: ',
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: const PdfColor.fromInt(0xFFDC2626),
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                text,
                style: const pw.TextStyle(
                  fontSize: 10.5,
                  color: PdfColor.fromInt(0xFF374151),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  Future<void> previewPdf(Uint8List pdfBytes) async {
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
    );
  }
}
