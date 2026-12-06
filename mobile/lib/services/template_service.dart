import '../models/template_model.dart';

class TemplateService {
  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> shortMonthNames = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  static List<Template> getTemplates(TemplateType type, {int year = 2027}) {
    if (type == TemplateType.calendar) {
      return _getCalendarTemplates(year: year);
    } else {
      return _getCollageTemplates();
    }
  }

  static List<Template> _getCalendarTemplates({int year = 2027}) {
    final List<Template> templates = [];

    for (int month = 1; month <= 12; month++) {
      final monthName = monthNames[month - 1];
      final shortName = shortMonthNames[month - 1];

      // Portrait A4 (595 x 842)
      templates.add(
        Template(
          id: 'calendar_portrait_${year}_$month',
          name: '$monthName $year',
          type: TemplateType.calendar,
          pageSize: 'A4',
          dpi: 300,
          backgroundAsset: 'assets/images/calendar_bg_1.png',
          month: month,
          year: year,
          slots: [
            TemplateSlot(
              id: 'cover_photo',
              x: 37.5,
              y: 36,
              width: 520,
              height: 430,
              shape: SlotShape.rect,
            ),
          ],
          texts: [
            TemplateText(
              id: 'month_title',
              x: 42,
              y: 520,
              fontSize: 30,
              font: 'Serif',
              align: 'center',
              defaultValue: '$shortName\n$year',
            ),
          ],
        ),
      );

      // Landscape A4 (842 x 595)
      templates.add(
        Template(
          id: 'calendar_landscape_${year}_$month',
          name: '$monthName $year',
          type: TemplateType.calendar,
          pageSize: 'A4_Landscape',
          dpi: 300,
          backgroundAsset: 'assets/images/calendar_bg_landscape.png',
          month: month,
          year: year,
          slots: [
            TemplateSlot(
              id: 'photo_left',
              x: 30,
              y: 30,
              width: 340,
              height: 535,
              shape: SlotShape.rect,
            ),
          ],
          texts: [
            TemplateText(
              id: 'month_title',
              x: 400,
              y: 42,
              fontSize: 32,
              font: 'Serif',
              align: 'center',
              defaultValue: '$shortName $year',
            ),
          ],
        ),
      );
    }

    return templates;
  }

  static List<Template> _getCollageTemplates() {
    return [
      // --- PORTRAIT ---
      Template(
        id: 'collage_2x2',
        name: 'Grid 2x2',
        type: TemplateType.collage,
        pageSize: 'A4',
        dpi: 300,
        backgroundAsset: 'assets/images/collage_bg_1.png',
        slots: [
          TemplateSlot(id: 'slot_1', x: 20, y: 20, width: 270, height: 270),
          TemplateSlot(id: 'slot_2', x: 305, y: 20, width: 270, height: 270),
          TemplateSlot(id: 'slot_3', x: 20, y: 305, width: 270, height: 270),
          TemplateSlot(id: 'slot_4', x: 305, y: 305, width: 270, height: 270),
        ],
      ),
      Template(
        id: 'collage_3',
        name: 'Triple Story',
        type: TemplateType.collage,
        pageSize: 'A4',
        dpi: 300,
        backgroundAsset: 'assets/images/collage_bg_simple.png',
        slots: [
          TemplateSlot(id: 'slot_main', x: 20, y: 20, width: 555, height: 400),
          TemplateSlot(id: 'slot_sub1', x: 20, y: 440, width: 270, height: 350),
          TemplateSlot(id: 'slot_sub2', x: 305, y: 440, width: 270, height: 350),
        ],
      ),
      Template(
        id: 'collage_4_strips',
        name: 'Vertical Strips',
        type: TemplateType.collage,
        pageSize: 'A4',
        dpi: 300,
        backgroundAsset: 'assets/images/collage_bg_simple.png',
        slots: [
          TemplateSlot(id: 'strip_1', x: 20, y: 20, width: 130, height: 800),
          TemplateSlot(id: 'strip_2', x: 160, y: 20, width: 130, height: 800),
          TemplateSlot(id: 'strip_3', x: 300, y: 20, width: 130, height: 800),
          TemplateSlot(id: 'strip_4', x: 440, y: 20, width: 130, height: 800),
        ],
      ),

      // --- LANDSCAPE ---
      Template(
        id: 'collage_land_2',
        name: 'Side by Side',
        type: TemplateType.collage,
        pageSize: 'A4_Landscape',
        dpi: 300,
        backgroundAsset: 'assets/images/collage_bg_simple.png',
        slots: [
          TemplateSlot(id: 'left', x: 20, y: 20, width: 390, height: 555),
          TemplateSlot(id: 'right', x: 430, y: 20, width: 390, height: 555),
        ],
      ),
      Template(
        id: 'collage_land_3_cols',
        name: '3 Columns',
        type: TemplateType.collage,
        pageSize: 'A4_Landscape',
        dpi: 300,
        backgroundAsset: 'assets/images/collage_bg_simple.png',
        slots: [
          TemplateSlot(id: 'col_1', x: 20, y: 20, width: 250, height: 555),
          TemplateSlot(id: 'col_2', x: 290, y: 20, width: 250, height: 555),
          TemplateSlot(id: 'col_3', x: 560, y: 20, width: 250, height: 555),
        ],
      ),
      Template(
        id: 'collage_land_4_grid',
        name: '4-Photo Grid',
        type: TemplateType.collage,
        pageSize: 'A4_Landscape',
        dpi: 300,
        backgroundAsset: 'assets/images/collage_bg_simple.png',
        slots: [
          TemplateSlot(id: 'tl', x: 20, y: 20, width: 390, height: 265),
          TemplateSlot(id: 'tr', x: 430, y: 20, width: 390, height: 265),
          TemplateSlot(id: 'bl', x: 20, y: 305, width: 390, height: 265),
          TemplateSlot(id: 'br', x: 430, y: 305, width: 390, height: 265),
        ],
      ),
      Template(
        id: 'collage_land_main_side',
        name: 'Feature + 2',
        type: TemplateType.collage,
        pageSize: 'A4_Landscape',
        dpi: 300,
        backgroundAsset: 'assets/images/collage_bg_simple.png',
        slots: [
          TemplateSlot(id: 'main', x: 20, y: 20, width: 500, height: 555),
          TemplateSlot(id: 'side_top', x: 540, y: 20, width: 280, height: 265),
          TemplateSlot(id: 'side_bot', x: 540, y: 305, width: 280, height: 265),
        ],
      ),
    ];
  }
}
