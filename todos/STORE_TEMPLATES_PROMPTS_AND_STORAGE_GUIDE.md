# Famoria Store: Global Template Prompts & Firebase Storage Guide

This guide provides **country-neutral, universally appealing** image generation prompts, **exact export specifications**, and the **recommended Firebase Storage structure + `manifest.json` schema** so you can generate templates offline, upload them to Firebase Storage, and serve them dynamically to all Famoria users without app updates.

---

## 1. Export Format & Resolution Specs (Best for Print + Mobile)

Keep two tiers for backgrounds (or one high-res WebP/PNG if using thumbnails) so the template picker loads fast while PDF exports stay crisp at **300 DPI** (`A4` = `595 × 842 pt`).

| Category | Aspect Ratio | Print / Full-Res Size | Thumbnail Size (Optional, for Grid) | Format | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Backgrounds (Portrait)** | `1 : 1.414` (A4) | `2480 × 3508 px` (or `1240 × 1754 px`) | `400 × 566 px` | **PNG** or **WebP (lossless/90%)** | Subtle borders/textures; keep center clean so photos & calendar grids remain readable. |
| **Backgrounds (Landscape)** | `1.414 : 1` (A4) | `3508 × 2480 px` (or `1754 × 1240 px`) | `566 × 400 px` | **PNG** or **WebP (90%)** | Right-half calm/light for calendar date grids; left-half compatible with photo slot. |
| **Template Selection Previews** | `1 : 1.414` / `1.414 : 1` | `800 × 1131 px` / `1131 × 800 px` | — | **WebP** or **PNG** | Used on `TemplateSelectionScreen` cards (`calendar_bg_*`, `collage_bg_*`). |
| **Date Styles / Calendar Overlays** | `16 : 9` or `4 : 3` | `1600 × 900 px` | `400 × 225 px` | **PNG (Transparent)** | Must have transparent background so it overlays cleanly on any background color/image. |
| **Sample Photos (Inspiration)** | `4 : 3` or `1 : 1` | `1200 × 900 px` | `400 × 300 px` | **JPEG (85%)** or **WebP** | Neutral lifestyle/nature/family-safe placeholders. |

> **Rule of thumb for all prompts**: Avoid country-specific flags, currency, religious/holiday symbols, or legible text/watermarks so every template feels native to users in any region.

---

## 2. Country-Neutral Image Generation Prompts

### A. Portrait Backgrounds (`2480 × 3508 px` / `--ar 5:7` or `210:297`)

1. **`bg_portrait_001` — Soft Warm Parchment (Classic)**
   > Minimalist warm cream and soft ivory watercolor paper texture, very subtle golden-beige organic edge vignette, large clean uncluttered center space for photos, gentle natural paper grain, timeless family album aesthetic, no text, no people, no symbols, flat top-down view, high resolution.
2. **`bg_portrait_002` — Botanical Sage & Eucalyptus**
   > Delicate hand-painted watercolor sage green eucalyptus and olive leaf sprigs arranged lightly along the outer corners and edges only, soft off-white linen background, wide empty clean center, calm organic aesthetic, globally appealing, no text, no watermarks, flat lay.
3. **`bg_portrait_003` — Minimalist Cloud & Pastel Mist**
   > Ultra-clean soft pastel sky gradient blending pale mist blue into warm alabaster white, subtle matte cotton paper texture, serene airy minimalist stationery background, completely empty center, no objects, no text, high resolution.
4. **`bg_portrait_004` — Soft Blush & Terracotta Minimal**
   > Modern minimalist abstract background with soft muted blush, warm sand, and gentle terracotta organic curved shapes in the top-left and bottom-right corners only, clean off-white center canvas, Scandinavian stationery style, no text, no letters.
5. **`bg_portrait_005` — Midnight Starlight (Dark Elegance)**
   > Deep matte navy-indigo night sky paper texture with very subtle fine gold dust speckles near the borders, clean dark uncluttered center, luxury photo book page background, no moons or religious symbols, no text, high resolution.
6. **`bg_portrait_006` — Pressed Wildflowers Border**
   > Subtle pressed neutral wildflowers and dried meadow grasses softly framing the outer perimeter on warm eggshell paper, soft natural lighting, large blank center area for photo collage, no text, no insects, timeless editorial look.

---

### B. Landscape Backgrounds (`3508 × 2480 px` / `--ar 7:5` or `297:210`)

1. **`bg_landscape_001` — Golden Hour Horizon**
   > Soft minimalist abstract watercolor wash inspired by a warm sunset horizon, muted peach, apricot, and pale cream tones fading to clean white across the right half, subtle fine art paper grain, calm horizontal layout, no text, no silhouettes.
2. **`bg_landscape_002` — Coastal Mist & Seafoam**
   > Clean minimalist coastal watercolor background, soft seafoam blue-green and pale sand tones along the outer edges, bright airy white-cream center and right side for calendar readability, gentle paper texture, no text, no boats or people.
3. **`bg_landscape_003` — Nordic Forest Linen**
   > Subtle woven natural linen texture in soft warm stone grey with delicate muted pine-green botanical corner accents on the far edges, wide clean light-colored workspace, modern Nordic stationery design, no text, no logos.
4. **`bg_landscape_004` — Warm Terracotta & Linen**
   > Contemporary minimalist horizontal stationery background, soft warm beige canvas with subtle abstract clay and ochre brushstrokes along the bottom edge, clean bright upper and right areas, matte fine paper feel, no text.
5. **`bg_landscape_005` — Lavender & Morning Dew**
   > Gentle pastel lavender and soft periwinkle watercolor mist softly framing the edges of a crisp white cotton paper sheet, peaceful and timeless mood, clean unobstructed center, no text, high resolution.
6. **`bg_landscape_006` — Monochrome Editorial Frame**
   > Ultra-clean off-white museum-grade matboard background with a thin, subtle warm charcoal double-line border inset near the edges, crisp minimalist gallery aesthetic, completely blank interior, no text.

---

### C. Calendar & Collage Selection Card Previews (`TemplateSelectionScreen`)

Use these for the store's template picker cards (`calendar_split_aug_2026`, `calendar_jan_2026`, `collage_2x2`, `collage_3`, `collage_4_strips`, etc.) so users see clean, attractive previews instead of broken images:

1. **Landscape Calendar Preview (`calendar_bg_landscape`)**
   > Clean top-down flat-lay mockup of an A4 horizontal wall calendar page on a neutral light oak desk, left side showing a soft pastel landscape photo frame, right side showing a clean minimalist grid layout with soft warm cream paper, no legible text or numbers, studio daylight, crisp editorial photography.
2. **Portrait Calendar Preview (`calendar_bg_portrait`)**
   > Minimalist A4 vertical wall calendar page mockup on soft linen surface, large clean photo placeholder area in the upper two-thirds, clean minimalist calendar grid space below, warm neutral palette, no legible text, soft natural shadow.
3. **Grid 2×2 Collage Preview (`collage_bg_2x2`)**
   > Minimalist A4 vertical photo collage layout template on clean white archival paper, four equal square photo frames arranged in a neat 2x2 grid with generous white borders, soft studio light, no people, no text.
4. **Triple Story Collage Preview (`collage_bg_triple`)**
   > Modern editorial A4 vertical photo collage template on warm cream paper, one large wide rectangular frame on top and two smaller side-by-side frames below, clean minimalist gallery aesthetic, no text.
5. **Vertical Strips Collage Preview (`collage_bg_strips`)**
   > Minimalist A4 photo print template featuring four clean vertical photobooth-style strip frames side by side on soft pastel alabaster paper, crisp spacing, modern stationery look, no text.

---

### D. Date Style / Accent Overlays (Transparent PNG, `1600 × 900 px`)

1. **`date_style_modern_minimal`**
   > Minimalist black geometric frame and thin horizontal divider line ornament for a modern calendar header, crisp vector-style graphic isolated on a pure solid white background (for easy transparency removal), no text, no numbers, clean minimalist design.
2. **`date_style_botanical_divider`**
   > Delicate minimalist gold-and-sage-green botanical leaf divider line and corner flourish for a calendar header, isolated on a pure solid white background, flat vector illustration, no text, no numbers.

---

### E. Sample Inspiration Photos (`1200 × 900 px`, Neutral & Global)

1. **`photo_001` — Family Gathering (Warm & Universal)**
   > Warm candid lifestyle photograph of a multi-generational family laughing together around an outdoor wooden table in soft golden-hour sunlight, neutral casual clothing, natural greenery in background, no text, no logos, photorealistic.
2. **`photo_002` — Celebration Moment**
   > Joyful candid celebration photo with warm sparklers and soft bokeh fairy lights in a cozy garden evening, diverse friends and family smiling, warm timeless film photography aesthetic, no text, no logos.
3. **`photo_003` — Scenic Mountain Lake**
   > Serene wide landscape photograph of a crystal-clear alpine lake reflecting snow-dusted mountains and pine trees at sunrise, calm pastel sky, crisp nature photography, no people, no text.
4. **`photo_004` — Cozy Pet Portrait**
   > Heartwarming natural-light portrait of a golden retriever resting on a soft woven knit blanket by a sunlit window, warm cozy home atmosphere, shallow depth of field, photorealistic.
5. **`photo_005` — Shared Meal**
   > Overhead flat-lay photograph of a colorful Mediterranean-inspired homemade brunch spread with fresh fruit, artisan bread, and ceramic bowls on a rustic linen table, warm morning light, no text.
6. **`photo_006` — Coastal Adventure**
   > Scenic travel photograph of a winding coastal cliff path overlooking turquoise ocean waves under a bright clear sky, vibrant natural colors, inspiring travel memory aesthetic, no text.

---

## 3. Recommended Firebase Storage Structure

Store all Store template assets under a dedicated top-level folder `store_templates/` in your Firebase Storage bucket (`famoria-app.firebasestorage.app`), completely separate from user encrypted media (`families/` or `albums/`).

```text
gs://famoria-app.firebasestorage.app/
└── store_templates/
    ├── manifest.json                         # Single source of truth fetched by the app
    ├── previews/
    │   ├── calendar_bg_landscape.webp
    │   ├── calendar_bg_1.webp
    │   ├── calendar_bg_2.webp
    │   ├── collage_bg_1.webp
    │   └── collage_bg_simple.webp
    ├── backgrounds/
    │   ├── portrait/
    │   │   ├── bg_001.webp                   # Full-res for PDF/export
    │   │   ├── bg_001_thumb.webp             # Lightweight for modal grid
    │   │   ├── bg_002.webp
    │   │   ├── bg_002_thumb.webp
    │   │   └── ...
    │   └── landscape/
    │       ├── bg_001.webp
    │       ├── bg_001_thumb.webp
    │       └── ...
    ├── date_styles/
    │   └── Calender-famoria.png
    └── photos/
        ├── photo_001.webp
        ├── photo_001_thumb.webp
        └── ...
```

---

## 4. Recommended `manifest.json` Format

Uploading a `store_templates/manifest.json` file lets the app discover newly added templates **without releasing a new APK/AAB**. The app can cache `manifest.json` + downloaded images locally (`path_provider`) for offline reuse.

```json
{
  "version": 1,
  "updatedAt": "2026-12-03T00:00:00Z",
  "backgrounds": [
    {
      "id": "bg_portrait_001",
      "name": "Soft Warm Parchment",
      "description": "Warm cream watercolor paper texture",
      "orientation": "portrait",
      "storagePath": "store_templates/backgrounds/portrait/bg_001.webp",
      "thumbPath": "store_templates/backgrounds/portrait/bg_001_thumb.webp",
      "isFree": true
    },
    {
      "id": "bg_landscape_001",
      "name": "Golden Hour Horizon",
      "description": "Warm sunset watercolor wash",
      "orientation": "landscape",
      "storagePath": "store_templates/backgrounds/landscape/bg_001.webp",
      "thumbPath": "store_templates/backgrounds/landscape/bg_001_thumb.webp",
      "isFree": true
    }
  ],
  "dateStyles": [
    {
      "id": "date_style_001",
      "name": "Famoria Calendar",
      "description": "Standard Famoria Calendar Layout",
      "storagePath": "store_templates/date_styles/Calender-famoria.png",
      "thumbPath": "store_templates/date_styles/Calender-famoria.png",
      "isFree": true
    }
  ],
  "photos": [
    {
      "id": "photo_template_001",
      "name": "Family Gathering",
      "description": "Warm outdoor family moment",
      "storagePath": "store_templates/photos/photo_001.webp",
      "thumbPath": "store_templates/photos/photo_001_thumb.webp",
      "isFree": true
    }
  ]
}
```

---

## 5. Recommended Firebase Storage Security Rules

Add this block inside your `storage.rules` so all signed-in users (or everyone, if you want pre-login Store browsing) can read `store_templates/**`, while only admins/Console can write:

```text
match /store_templates/{allPaths=**} {
  allow read: if request.auth != null;
  allow write: if false; // Upload via Firebase Console or Admin SDK only
}
```

*(Change `if request.auth != null;` to `if true;` if unauthenticated users should also be able to preview Store templates.)*

---

## 6. Next Step When You Upload

Once you generate the images offline and upload them to `store_templates/` in Firebase Storage (with `manifest.json`), share that here and we can update `TemplateService`, `TemplateLibraryService`, `TemplateSelectionScreen`, and `PdfExportService` in `mobile/` to fetch, cache, and render them automatically.
