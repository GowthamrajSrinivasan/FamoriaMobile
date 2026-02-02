# Save to Gallery & PDF Export Fixes

**Date:** 2026-02-02
**Feature:** Template Editor - Save to Gallery & PDF Export

## 1. Problem Description
Users reported two main issues when attempting to save their created collages:
1.  **"Failed to capture screenshot" Error:** When saving to the local gallery, the app would throw an exception. This was caused by the `screenshot` package trying to capture a widget that might be partially off-screen, obscured, or not fully repainted in the current frame. High pixel ratios (3.0x) also occasionally caused texture size limits to be exceeded on some devices.
2.  **PDF Export Empty/Misaligned:** The exported PDF showed empty slots or images that were significantly shifted out of their frames. This was due to incorrect application of normalized crop data (0.0 - 1.0) directly as pixel offsets.

## 2. Implemented Solutions

### A. Robust "Save to Gallery" (Image)
We completely refactored the `_saveToGallery` method in `TemplateEditorScreen` to use a more stable approach.

**Key Changes:**
*   **Off-Screen Capture (`captureFromWidget`):** Instead of trying to screenshot the active UI context (which is fragile), we now **reconstruct the entire collage widget tree** in memory.
    *   We create a dedicated `Container` with a `Stack` that exactly mimics the editor's visual structure (Background, Slots, Images, Text).
    *   This logic is encapsulated within the `_saveToGallery` method.
*   **Widget Reconstruction:**
    *   **Backgrounds:** Reuses `_buildBackgroundPreview()`.
    *   **Images:** Reuses `_buildPreviewImage()` with correct cropping transforms.
    *   **Text:** Renders both static template text and custom user text overlays.
    *   **Clean Output:** The reconstructed widget intentionally excludes interactive elements like `GestureDetector` or edit handles, ensuring a clean final image.
*   **Resolution Control:**
    *   Hardcoded a `2.0x` scale for the reconstructed widget to ensure high quality without hitting GPU texture limits.
    *   Used `pixelRatio: 1.0` in the capture call since the widget itself is already scaled.
*   **Permission Handling:**
    *   Migrated to the `gal` package for saving.
    *   Removed manual `permission_handler` logic, relying on `gal`'s robust internal permission requests (especially for Android 13+).
    *   Added `GalException` handling to provide user-friendly error messages (e.g., "Access Denied").

**Code Snippet (Simplified):**
```dart
// Reconstruct widget in memory
final widgetToCapture = Container(
  width: targetWidth,
  height: targetHeight,
  child: Stack(
    children: [
       // ... Rebuilt layers (Background, Slots, Text)
    ]
  )
);

// Capture this specific widget, independent of the screen
final imageBytes = await _screenshotController.captureFromWidget(
  widgetToCapture,
  delay: const Duration(milliseconds: 100),
  context: context,
);

// Save to Gallery
await Gal.putImageBytes(imageBytes);
```

### B. PDF Export Fixes
We corrected the coordinate system mapping in `PdfExportService`.

**Key Changes:**
*   **Crop Data Denormalization:** The app tracks crop offsets (`dx`, `dy`) as percentages (0.0 - 1.0). The PDF generator previously used these small values directly as PDF points.
*   **Fix:** We now multiply the normalized values by the slot dimensions to get the correct pixel/point offset.

**Code Snippet:**
```dart
// Old (Incorrect)
offset: PdfPoint(crop.dx, crop.dy)

// New (Correct)
offset: PdfPoint(crop.dx * slot.width, crop.dy * slot.height)
```

## 3. Benefits
*   **Reliability:** Saving works even if the user has scrolled the editor or if visual elements are partially hidden.
*   **Quality:** Consistently produces high-resolution (2x) output.
*   **User Experience:** "Access Denied" and other errors are now clearly communicated via Snackbars.
*   **Accuracy:** PDF exports now exactly match the on-screen preview.
