# Template Library Guide

## Overview
This guide explains the template library system for calendar designs, including image specifications and folder structure.

## 📁 Folder Structure

All template images should be placed in the following directories:

```
mobile/
  assets/
    templates/
      backgrounds/
        portrait/          ← Place portrait background images here
          bg_001.png
          bg_002.png
          bg_003.png
        landscape/         ← Place landscape background images here
          bg_001.png
          bg_002.png
          bg_003.png
      date_styles/         ← Place calendar date grid templates here
        style_001.png
        style_002.png
        style_003.png
        style_004.png
      photos/              ← Place photo templates here
        photo_001.jpg
        photo_002.jpg
        photo_003.jpg
        ...
```

## 🖼️ Image Specifications for Best Print Results

### Background Images

#### Portrait Orientation (A4)
- **Recommended Size**: 2480 x 3508 pixels (at 300 DPI)
- **Aspect Ratio**: 1:1.414 (A4 standard)
- **Format**: PNG (for transparency/gradients) or JPEG (for photos)
- **Color Mode**: RGB
- **Resolution**: 300 DPI minimum for professional printing

#### Landscape Orientation (A4)
- **Recommended Size**: 3508 x 2480 pixels (at 300 DPI)
- **Aspect Ratio**: 1.414:1 (A4 landscape)
- **Format**: PNG (for transparency/gradients) or JPEG (for photos)
- **Color Mode**: RGB
- **Resolution**: 300 DPI minimum for professional printing

### Date Style Templates
- **Recommended Size**: 1800 x 1400 pixels minimum
- **Format**: PNG (with transparency for overlay effects)
- **Purpose**: These are calendar grid overlays that show different date number styles
- **Design Tips**: 
  - Include numbers 1-31 in your preferred typography
  - Use clear, readable fonts
  - Consider including day-of-week headers (M, T, W, T, F, S, SU)
  - Leave space for the month/year title

### Photo Templates
- **Recommended Size**: 2000 x 2000 pixels minimum (square)
- **Alternative Sizes**: 
  - 3000 x 2000 pixels (3:2 ratio for landscape photos)
  - 2000 x 2667 pixels (3:4 ratio for portrait photos)
- **Format**: JPEG (for photos) or PNG (for graphics with transparency)
- **Resolution**: 300 DPI minimum
- **Purpose**: Pre-made photos users can choose from instead of using their own

## 🎨 Design Guidelines

### Background Images
1. **Use subtle patterns** - Avoid overly busy designs that distract from photos
2. **Test contrast** - Ensure calendar dates will be readable
3. **Consider margins** - Leave safe zones around edges (at least 0.5 inch / 1.27 cm)
4. **Color palettes** - Use print-safe colors (avoid pure RGB colors, test CMYK compatibility)

### Date Style Templates
1. **Typography** - Use fonts that are clear at small sizes
2. **Spacing** - Ensure adequate spacing between date numbers
3. **Hierarchy** - Make current/important dates standout-able through color/weight
4. **Alignment** - Keep numbers properly aligned in grid format

### Photo Templates
1. **High quality** - Use sharp, well-composed images
2. **Variety** - Provide different themes (family, nature, celebrations, etc.)
3. **Color grading** - Ensure consistent color treatment
4. **Safe areas** - Avoid important elements at edges that might get cropped

## 📝 Naming Conventions

### Backgrounds
- Portrait: `bg_001.png`, `bg_002.png`, `bg_003.png`, etc.
- Landscape: `bg_001.png`, `bg_002.png`, `bg_003.png`, etc.

### Date Styles
- `style_001.png`, `style_002.png`, `style_003.png`, etc.

### Photos
- `photo_001.jpg`, `photo_002.jpg`, `photo_003.jpg`, etc.

## 🔧 Technical Requirements

### File Formats
- **PNG**: For images with transparency, gradients, or text
- **JPEG**: For photographic content without transparency
- **Quality**: Save JPEGs at 90-100% quality

### File Sizes
- Keep individual files under 5MB for optimal app performance
- Compress images without losing visible quality
- Use tools like TinyPNG or ImageOptim for compression

### Color Profiles
- **sRGB** color space for digital viewing
- Test prints to ensure colors match expectations
- Avoid using pure black (#000000), use rich black instead

## 📋 Template Library Service

The template library is managed in `template_library_service.dart`. To add new templates:

1. **Add images** to the appropriate folder
2. **Update the service** in `lib/services/template_library_service.dart`
3. Add new `TemplateAsset` entries with:
   - Unique `id`
   - Display `name`
   - Asset `path`
   - Category type
   - Optional `description`

Example:
```dart
TemplateAsset(
  id: 'bg_portrait_004',
  name: 'Summer Vibes',
  assetPath: 'assets/templates/backgrounds/portrait/bg_004.png',
  category: TemplateCategory.backgrounds,
  orientation: PageOrientation.portrait,
  description: 'Bright summer gradient background',
),
```

## 🚀 Features Implemented

### User Features
- ✅ Choose between **Templates** or **Local Photos** via tabbed interface
- ✅ Browse template library for backgrounds, date styles, and photos
- ✅ State persistence - selections are remembered per template
- ✅ Live preview of selected templates
- ✅ Export to PDF with all customizations

### Template Categories
1. **Backgrounds** - Customizable calendar backgrounds (orientation-aware)
2. **Date Styles** - Different calendar date grid designs
3. **Photos** - Pre-made photo templates users can use

### Technical Features
- Persistent selection storage using SharedPreferences
- Support for both asset-based templates and local files
- Automatic orientation detection (portrait/landscape)
- High-quality PDF export at 300 DPI
- Memory-efficient image loading

## 📱 User Workflow

1. **Open Template Editor** - Select a calendar template
2. **Customize Background** - Tap wallpaper icon → Choose from Templates or Local Photos
3. **Customize Date Style** - Tap calendar icon → Select date grid style (for calendars)
4. **Add Photos** - Tap photo slots → Choose from Templates or Local Photos
5. **Preview** - See real-time preview of the calendar
6. **Export** - Tap print icon → Generate and preview PDF

## 🎯 Best Practices

### For Template Creators
1. Always create images at 300 DPI for print quality
2. Use consistent color themes across template sets
3. Test templates in the app before finalizing
4. Provide variety in styles (minimalist, ornate, modern, classic)

### For App Performance
1. Optimize images before adding to assets
2. Don't exceed 5MB per image
3. Use appropriate formats (PNG vs JPEG)
4. Test on actual devices for memory usage

## 🔄 Future Enhancements

Potential additions to the template library:
- [ ] Custom font selection for date numbers
- [ ] Template preview thumbnails
- [ ] Template categories/tags for easier browsing
- [ ] User-uploaded templates (cloud sync)
- [ ] Seasonal/holiday template packs
- [ ] Template rating/favorites system

## 📞 Support

For questions or issues with the template library:
- Check image specifications match recommendations
- Verify file paths in `template_library_service.dart`
- Ensure `pubspec.yaml` includes all template asset directories
- Test with different template types to isolate issues

---

**Last Updated**: January 25, 2026
**Version**: 1.0.0
