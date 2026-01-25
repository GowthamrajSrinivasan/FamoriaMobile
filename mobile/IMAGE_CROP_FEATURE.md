# Image Crop & Position Feature

## Overview
Users can now **adjust how images fit within calendar and collage slots** using intuitive pan and zoom gestures.

## 🎯 How It Works

### Adding Images
1. **Tap** on any empty slot
2. Choose image source:
   - **Templates Tab** - Select from pre-made templates
   - **Local Photos Tab** - Pick from device gallery
3. Image appears in the slot

### Adjusting Image Position & Zoom
1. **Long-press** (hold) on any slot with an image
2. The **Image Crop Editor** opens with the image
3. Use gestures to adjust:
   - 🤏 **Pinch to zoom** - Scale the image (0.5x to 3x)
   - 👆 **Drag to pan** - Move the image around
4. **Reset** button - Return to original position
5. **Done** (✓) - Save your adjustments

## 🎨 Visual Indicators

### In Preview
- **Slots with images** have:
  - Colored border (primary theme color)
  - "Hold to adjust" hint at bottom-right
  - Live preview of crop transformation

### In Crop Editor
- **Black background** for clear visibility
- **Zoom indicator** shows current scale (e.g., "1.5x")
- **Gesture hints** at the bottom
- **Reset & Done buttons** in the header

## 💡 Features

### Gesture Controls
- **Single finger drag** - Pan/move image
- **Two finger pinch** - Zoom in/out
- **Double tap** - (Future: Quick zoom)

### Zoom Range
- **Minimum**: 0.5x (zoom out to see more)
- **Maximum**: 3.0x (zoom in for details)
- **Default**: 1.0x (original size)

### Position Freedom
- **No limits** on panning
- Drag image to frame it perfectly
- Works with both axes (horizontal & vertical)

## 🔄 State Persistence

### What's Saved
- Zoom level (scale)
- Horizontal position (dx)
- Vertical position (dy)
- Per slot, per template

### When It's Saved
- Every gesture adjustment saves automatically
- Persists when closing the editor
- Maintained in PDF export

## 📄 PDF Export Behavior

The crop/position adjustments are **applied to the final PDF**:
- Image is rendered at the adjusted zoom level
- Position offsets are preserved
- High quality maintained (300 DPI)

## 🎯 Use Cases

### Perfect Framing
- **Portrait photos** - Center faces in slots
- **Landscape photos** - Focus on key elements
- **Product shots** - Highlight specific details

### Creative Layouts
- **Zoom in** for dramatic close-ups
- **Zoom out** to show full scene
- **Reposition** for visual balance

### Print Quality
- Adjust framing without re-cropping original
- Non-destructive editing
- Original image quality preserved

## 🛠️ Technical Details

### CropData Model
```dart
class CropData {
  final double scale;  // Zoom level
  final double dx;     // Horizontal offset
  final double dy;     // Vertical offset
}
```

### Transform Application
```dart
Transform.scale(
  scale: cropData.scale,
  child: Transform.translate(
    offset: Offset(cropData.dx, cropData.dy),
    child: Image(...),
  ),
)
```

### Storage
- Stored in `_crops` map (slotId → CropData)
- Could be extended to SharedPreferences for persistence
- Currently session-based (resets on app restart)

## 📱 User Experience Flow

```
1. Open Template Editor
     ↓
2. Tap slot → Select image
     ↓
3. Image appears with "Hold to adjust" hint
     ↓
4. Long-press slot → Crop Editor opens
     ↓
5. Pinch/Drag to adjust
     ↓
6. Tap ✓ Done → Returns to editor
     ↓
7. Preview shows adjusted image
     ↓
8. Export to PDF → Adjustments applied
```

## 🚀 Future Enhancements

Potential improvements:
- [ ] **Double-tap to zoom** to 2x quickly
- [ ] **Crop handles** for precise boundary control
- [ ] **Grid overlay** for alignment help
- [ ] **Undo/Redo** for crop adjustments
- [ ] **Presets** (Center, Fill, Fit)
- [ ] **Rotation** support
- [ ] **Flip** horizontal/vertical
- [ ] **Save crop presets** per slot

## 🔍 Troubleshooting

**Can't open crop editor?**
- Make sure you added an image first

**Gestures not working?**
- Try using two fingers for pinch zoom
- Single finger for dragging

**Adjustments not showing in preview?**
- Check if you pressed Done (✓) button
- Preview should update automatically

**Adjustments lost after export?**
- They are applied to PDF - check the exported file
- Preview matches final output

## 📚 Related Files

- **Widget**: `lib/widgets/image_crop_editor.dart`
- **Editor Screen**: `lib/screens/store/template_editor_screen.dart`
- **PDF Export**: `lib/services/pdf_export_service.dart`
- **Model**: `lib/models/template_model.dart` (CropData)

---

**Feature Added**: January 25, 2026
**Status**: ✅ Implemented and Ready
