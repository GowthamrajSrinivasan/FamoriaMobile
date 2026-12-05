# Famoria Mobile: AI & Store Full-Mode Implementation Plan (Play Store Prep)

This plan covers every gap identified across **AI features**, **Famoria Store features**, **`.env.local` / API key wiring**, and **build/test readiness** so you can hand this file back to the agent to execute phase-by-phase while tracking the manual steps required from your side.

---

## Manual Steps Required From You (Owner Checklist)

Complete these items from your side (some can be done in parallel with agent work):

- [ ] **Decide on AI Magic Enhance approach**:
  - **Option A (Offline ONNX — matches existing UI)**: Re-enable `flutter_super_resolution` with `mobile/assets/models/super_resolution.onnx`. (No API key needed, works offline, but requires testing native Android/iOS build compatibility.)
  - **Option B (Cloud Gemini AI)**: Use `VITE_GEMINI_API_KEY` from `.env.local` for AI features (e.g., photo captioning/tagging, memory stories, or cloud image enhancement). **Play Store Security Note**: Do not bundle raw Gemini API keys in a production APK/AAB—if using Gemini in production, deploy a **Firebase Cloud Function** (requires Firebase Blaze plan) to proxy requests securely.
- [ ] **Provide or approve Store Template Assets**:
  - Currently `mobile/assets/templates/backgrounds/portrait/`, `landscape/`, `photos/`, and `assets/images/` are missing.
  - Either provide your final PNG/JPG artwork for calendar/collage backgrounds and sample photos, **or** tell the agent to generate placeholder/production-ready template images into those directories.
- [ ] **Decide on Physical Store Products (Premium Photo Albums & Professional Prints)**:
  - Confirm whether these should remain `SOON` for v1.0 Play Store launch, **or** be enabled now.
  - If enabling now:
    - Confirm Razorpay account status (Test vs. Live keys) for `VITE_RAZORPAY_KEY_ID` in `.env.local`.
    - Provide backend/Cloud Function endpoint details (or approve creating Firebase Cloud Functions) for Razorpay order creation & signature verification.
    - Define product catalog, pricing, shipping address fields, and fulfillment workflow.
- [ ] **Play Store Release Prerequisites** (see [Google_Playstore_checklist.md](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/Google_Playstore_checklist.md)):
  - Generate Android upload keystore (`key.properties`) for release signing.
  - Provide demo reviewer account credentials for Google Play Console App Access.
  - Host Privacy Policy URL and Account Deletion web link.

---

## Phase 1: Environment & Key Wiring (`.env.local`)

**Goal**: Make local environment configuration usable by the Flutter app without leaking secrets into Git or production binaries.

- [ ] **1.1 Add environment loading to `mobile/`**
  - Add `flutter_dotenv` to [pubspec.yaml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/pubspec.yaml) (or standardize on `--dart-define-from-file=../.env.local` in build/run scripts).
  - Map `VITE_GEMINI_API_KEY` (and `VITE_RAZORPAY_KEY_ID` if needed) cleanly so the mobile app can read them during local testing.
  - Verify `.env.local` remains in `.gitignore` and is never committed.
- [ ] **1.2 Verify Firebase & App Check configuration**
  - Confirm [firebase_options.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/lib/firebase_options.dart) and `mobile/android/app/google-services.json` match the target Firebase project.

---

## Phase 2: AI Features

**Goal**: Restore **AI Magic Enhance** and wire any **Gemini AI** features cleanly.

- [x] **2.1 Re-enable & test `AI Magic Enhance` (`ImageEnhancementScreen`)**
  - Uncommented `flutter_super_resolution` in [pubspec.yaml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/pubspec.yaml#L46) (resolved `1.1.1` + `onnxruntime 1.4.1`).
  - Restored ONNX upscaling logic (`3x` scale, `0.0–1.0` progress mapping, `ui.Image` decoding, and **Save to Gallery** via `gal`) in [image_enhancement_screen.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/lib/screens/image_enhancement_screen.dart).
  - Updated [build.gradle.kts](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/build.gradle.kts) (`LibraryAndroidComponentsExtension.finalizeDsl`) so `:onnxruntime` compiles against API 35+; `flutter build apk --debug` succeeded.
  - Added `NSPhotoLibraryAddUsageDescription` to [Info.plist](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/ios/Runner/Info.plist). (Note: `flutter build ios --no-codesign` could not complete due to only `233 MiB` free disk space on `/` while extracting Flutter iOS artifacts.)
- [ ] **2.2 Add Gemini AI feature(s) (if selected)**
  - Implement a dedicated `GeminiService` in `mobile/lib/services/` (using the validated key from `.env.local` in dev, and a Cloud Function proxy for release).
  - Connect to the desired UI flow (e.g., AI caption/story suggestions in `AddMemoryScreen`, or AI-assisted memory search/tagging).

---

## Phase 3: Famoria Store — Templates, Assets & Editor

**Goal**: Fix all broken template previews, missing asset directories, and editor/PDF export gaps.

- [ ] **3.1 Fix missing template assets & `pubspec.yaml` warnings**
  - Populate the missing directories declared in [pubspec.yaml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/pubspec.yaml#L103-L107):
    - `mobile/assets/templates/backgrounds/portrait/` (`bg_001.png`, `bg_002.png`, `bg_003.png`)
    - `mobile/assets/templates/backgrounds/landscape/` (`bg_001.png`, `bg_002.png`, `bg_003.png`)
    - `mobile/assets/templates/photos/` (`photo_001.jpg` – `photo_006.jpg`)
  - Fix or add the preview thumbnails referenced in [template_service.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/lib/services/template_service.dart) (`assets/images/calendar_bg_*.png`, `collage_bg_*.png`) so [template_selection_screen.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/lib/screens/store/template_selection_screen.dart) no longer shows `Icons.image_not_supported`.
- [ ] **3.2 Complete PDF Export parity in `PdfExportService`**
  - Update `generatePdf()` in [pdf_export_service.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/lib/services/pdf_export_service.dart) to:
    - Render `customTexts` (`CustomTextOverlay` list) at their configured positions, sizes, and colors.
    - Render `dateStyleAssetId` overlay when selected.
    - Apply slot image color filters (or document/align filter behavior between preview and PDF).
    - Adapt `_buildCalendarGrid` coordinates dynamically for both Portrait (`A4`) and Landscape (`A4_Landscape`) calendar templates.
- [ ] **3.3 Clean up `TemplateEditorScreen` & `TemplateLibraryModal` analyzer warnings**
  - Remove unused imports/fields and guard `BuildContext` across async gaps in [template_editor_screen.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/lib/screens/store/template_editor_screen.dart) and [template_library_modal.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/lib/screens/store/template_library_modal.dart).

---

## Phase 4: Physical Store Products & Razorpay Checkout (Optional for v1.0 / Required if Launching Store Orders)

**Goal**: Enable ordering **Premium Photo Albums** and **Professional Prints** with Razorpay.

- [ ] **4.1 Product & Cart Flow**
  - Replace `onTap: null` (`SOON` cards) in [store_screen.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/lib/screens/store_screen.dart) with product configuration screens (size, finish, quantity, shipping address).
- [ ] **4.2 Razorpay Payment Integration**
  - Add `razorpay_flutter` to `mobile/pubspec.yaml`.
  - Wire `VITE_RAZORPAY_KEY_ID` (key ID only; **never** put Razorpay key secret in the mobile app).
  - Create backend/Firebase Cloud Functions for `createOrder` and `verifyPaymentSignature`, and record orders in Firestore.

---

## Phase 5: Verification & Google Play Store Readiness

**Goal**: Ensure clean static analysis, passing tests, and a verified release `.aab`.

- [ ] **5.1 Fix `flutter test` & add targeted tests**
  - Fix [widget_test.dart](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/test/widget_test.dart) (currently fails with `ProviderNotFoundException` for `ThemeProvider`).
  - Add unit/widget tests for `TemplateService`, `TemplateLibraryService`, `PdfExportService`, and `ImageEnhancementScreen`.
- [ ] **5.2 Clean `flutter analyze`**
  - Resolve asset directory warnings and any errors/warnings in modified Store and AI files.
- [ ] **5.3 Release Build & Device Verification**
  - Apply the Android release fixes from [Google_Playstore_checklist.md](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/Google_Playstore_checklist.md) (release signing, `debugImplementation` for App Check debug, `minifyEnabled`, `network_security_config.xml`).
  - Run `flutter build appbundle --release` and test all AI + Store flows on a real Android device via Play Internal Testing.
