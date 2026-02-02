import '../models/template_model.dart';

class TemplateService {
  // Mock data for now, would eventually load from JSON assets or API
  
  static List<Template> getTemplates(TemplateType type) {
    if (type == TemplateType.calendar) {
      return _getCalendarTemplates();
    } else {
      return _getCollageTemplates();
    }
  }

  static List<Template> _getCalendarTemplates() {
    return [
      Template(
        id: 'calendar_split_aug_2026',
        name: 'Split Landscape (Aug 2026)',
        type: TemplateType.calendar,
        pageSize: 'A4_Landscape', // 842 x 595
        dpi: 300,
        backgroundAsset: 'assets/images/calendar_bg_landscape.png', 
        month: 8,
        year: 2026,
        slots: [
          TemplateSlot(
            id: 'photo_left',
            x: 0,
            y: 0,
            width: 350, // Approx 40% of width
            height: 595, // Full height
            shape: SlotShape.rect,
          ),
        ],
        texts: [
          TemplateText(
            id: 'month_title',
            x: 600, // Center of right side approx
            y: 100,
            fontSize: 40,
            font: 'Serif',
            align: 'center',
            defaultValue: 'AUGUST',
          ),
        ],
      ),
      Template(
        id: 'calendar_jan_2026',
        name: 'January 2026 (Portrait)',
        type: TemplateType.calendar,
        pageSize: 'A4',
        dpi: 300,
        backgroundAsset: 'assets/images/calendar_bg_1.png', 
        month: 1,
        year: 2026,
        slots: [
          TemplateSlot(
            id: 'cover_photo',
            x: 40,
            y: 100,
            width: 515,
            height: 400,
            shape: SlotShape.rect,
          ),
        ],
        texts: [
          TemplateText(
            id: 'month_title',
            x: 297.5, 
            y: 40,
            fontSize: 32,
            font: 'Serif',
            align: 'center',
            defaultValue: 'January 2026',
          ),
        ],
      ),
      Template(
        id: 'calendar_feb_2026',
        name: 'February 2026',
        type: TemplateType.calendar,
        pageSize: 'A4',
        dpi: 300,
        backgroundAsset: 'assets/images/calendar_bg_2.png', // Placeholder
        slots: [
             TemplateSlot(
            id: 'cover_photo',
            x: 40,
            y: 100,
            width: 515,
            height: 400,
            shape: SlotShape.rect,
          ),
        ],
        texts: [
          TemplateText(
            id: 'month_title',
            x: 297.5,
            y: 40,
            fontSize: 32,
            font: 'Serif',
            align: 'center',
            defaultValue: 'February 2026',
          ),
        ],
      ),
    ];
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
        name: 'Split Landscape',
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
        name: 'Three Columns',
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
        name: 'Landscape Grid',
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
        name: 'Feature + Side',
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
