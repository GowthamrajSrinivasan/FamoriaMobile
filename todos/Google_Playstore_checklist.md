Ran list project root and mobile directory
Ran list Android build directories
Analyzed pubspec.yaml:L1-145
Analyzed AndroidManifest.xml:L1-57
Analyzed build.gradle.kts:L1-52
Analyzed build.gradle.kts:L1-24
Analyzed settings.gradle.kts:L1-27
Analyzed network_security_config.xml:L1-29
Analyzed gradle-wrapper.properties:L1-5
Ran check Android mipmap launcher icons

Here is a tailored Google Play Store publishing checklist for **Famoria** (`com.famoria.app`), based on your current Flutter/Android configuration.

---

### 1. Project & Release Build Configuration (Fixes Needed)

- [ ] **Configure a release signing key** in [build.gradle.kts](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/app/build.gradle.kts#L30-L36)
  - Currently `buildTypes.release` uses `signingConfig = signingConfigs.getByName("debug")`.
  - Generate an upload keystore (`keytool -genkey ...`), store credentials in `mobile/android/key.properties` (git-ignored), and wire `signingConfigs.create("release")` in `build.gradle.kts`.
- [ ] **Restrict Firebase App Check debug dependency to debug builds** in [build.gradle.kts](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/app/build.gradle.kts#L49-L52)
  - `com.google.firebase:firebase-appcheck-debug:18.0.0` is currently declared with `implementation(...)`. Change it to `debugImplementation(...)` and ensure your Dart code activates **Play Integrity** (`AndroidProvider.playIntegrity`) for release builds.
- [ ] **Enable code shrinking & obfuscation (R8/ProGuard)** in [build.gradle.kts](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/app/build.gradle.kts#L30-L36)
  - Set `isMinifyEnabled = true` and `isShrinkResources = true` in `release`, and verify ProGuard keep rules if needed for `googleapis`, `cryptography_flutter`, or Firebase.
- [ ] **Update the launcher app name** in [AndroidManifest.xml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/app/src/main/AndroidManifest.xml#L7)
  - `android:label="famoria"` is currently lowercase; change it to `"Famoria"` (or your desired display name).
- [ ] **Harden network security config for production** in [network_security_config.xml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/app/src/main/res/xml/network_security_config.xml)
  - Currently `<base-config>` trusts `<certificates src="user" />` and a `<domain-config cleartextTrafficPermitted="true">` allows cleartext for `localhost`, `10.0.2.2`, and `127.0.0.1`. Move user-installed certificates and localhost cleartext allowances into `<debug-overrides>` so release builds only trust system CAs.
- [ ] **Review Android storage permissions** in [AndroidManifest.xml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/app/src/main/AndroidManifest.xml#L2-L5)
  - `READ_EXTERNAL_STORAGE` and `WRITE_EXTERNAL_STORAGE` are declared without `android:maxSdkVersion`. Add `maxSdkVersion` bounds where appropriate (e.g., `maxSdkVersion="32"` for `READ_EXTERNAL_STORAGE`, `maxSdkVersion="29"` for `WRITE_EXTERNAL_STORAGE`) and verify how `image_picker`, `gal`, and `permission_handler` behave on Android 13–15+ (`READ_MEDIA_IMAGES` / Photo Picker).
- [ ] **Verify SDK & version numbers** in [pubspec.yaml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/pubspec.yaml#L19) and [build.gradle.kts](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/app/build.gradle.kts#L24-L27)
  - Confirm `flutter.targetSdkVersion` resolves to **API 35+** (required for new Play Store submissions).
  - Confirm `version: 1.0.0+1` (`versionName` / `versionCode`) and increment the build number (`+2`, `+3`, …) for every upload.
- [ ] **Add adaptive launcher icon (recommended)** in [pubspec.yaml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/pubspec.yaml#L138-L145)
  - Standard `ic_launcher.png` mipmaps exist, but `adaptive_icon_background` and `adaptive_icon_foreground` are commented out. Adding them prevents awkward icon cropping on modern Android launchers.

---

### 2. Play App Signing, Firebase & Deep Links

- [ ] **Enroll in Play App Signing** in Google Play Console when creating the app (mandatory for new apps).
- [ ] **Register Play App Signing fingerprints in Firebase**:
  - After uploading your first `.aab` to an internal/closed track, copy the **App signing key certificate** `SHA-1` and `SHA-256` from **Play Console → Setup → App integrity → App signing**.
  - Add both fingerprints (plus your upload key's `SHA-1`/`SHA-256` for local release testing) to your Android app in **Firebase Console → Project Settings**, then download the updated `google-services.json` into `mobile/android/app/google-services.json`.
  - This is required for `firebase_auth`, `google_sign_in`, and **Firebase App Check (Play Integrity)** to work on Play Store installs.
- [ ] **Verify Google OAuth Consent Screen & Scopes** (because `pubspec.yaml` uses `google_sign_in`, `googleapis`, and `extension_google_sign_in_as_googleapis_auth`):
  - In **Google Cloud Console → APIs & Services → OAuth consent screen**, publish the app from *Testing* to *In Production*.
  - If you request any sensitive or restricted Google API scopes (e.g., Google Drive), complete Google's OAuth app verification before launch.
- [ ] **Configure `assetlinks.json` for Deep Links** in [AndroidManifest.xml](file:///Users/gowthamrajsrinivasan/Developer/FamoriaMobile/mobile/android/app/src/main/AndroidManifest.xml#L32-L38)
  - Your manifest declares `android:autoVerify="true"` for `https://famoria-app.web.app/join`.
  - Host `https://famoria-app.web.app/.well-known/assetlinks.json` containing `package_name: "com.famoria.app"` and the **Play App Signing `SHA-256` fingerprint** so Android App Links verify automatically.

---

### 3. Google Play Console Policy & Compliance

- [ ] **Privacy Policy URL**: Host a public privacy policy covering Firebase Auth, Cloud Firestore, Firebase Storage, Google Sign-In, camera/photo access, and client-side encryption, and link it in Play Console (and ideally inside the app).
- [ ] **Account Deletion Compliance (Mandatory)**:
  - Since the app supports account creation (`firebase_auth` / `google_sign_in`), Google Play requires **both**:
    1. An **in-app account deletion** flow (deleting user auth + associated Firestore/Storage data).
    2. A **web link** where users can request account/data deletion without reinstalling the app, entered in Play Console's Data Safety form.
- [ ] **Data Safety Form**:
  - Declare all collected/shared data types (e.g., Name, Email, User IDs, Photos/Media, App Interactions/Diagnostics if applicable), whether data is encrypted in transit (HTTPS/TLS) and at rest, and whether users can request deletion.
- [ ] **Permissions & Photo/Video Justification**:
  - Be ready to justify `CAMERA` and media/gallery access in Play Console if prompted (e.g., capturing/selecting family photos for templates/albums).
- [ ] **App Access (Test Credentials for Reviewers)**:
  - Because the app requires sign-in, provide a working demo account (email/password or test instructions) in **Play Console → App content → App access** so Google reviewers can test all features.
- [ ] **Content Rating, Target Audience & Ads**:
  - Complete the IARC content rating questionnaire.
  - Declare the target age group (avoid selecting under-13 unless you fully comply with Google Play's Families Policy).
  - Declare whether the app contains ads.

---

### 4. Store Listing & Visual Assets

- [ ] **App Icon**: `512 × 512 px` PNG (32-bit, max 1 MB, no alpha if required by Play Console guidelines).
- [ ] **Feature Graphic**: `1024 × 500 px` PNG or JPEG.
- [ ] **Phone Screenshots**: Minimum 2 (recommended 4–8), 16:9 or 9:16, `320 px`–`3840 px`.
- [ ] **Tablet Screenshots** (recommended if supporting tablets): 7-inch and 10-inch screenshots.
- [ ] **Store Copy**:
  - App Title (max 30 characters)
  - Short Description (max 80 characters)
  - Full Description (max 4000 characters)
  - App Category, Tags, and Support Email / Website.

---

### 5. Build, Testing & Rollout

- [ ] **Build the signed App Bundle (`.aab`)**:
  ```bash
  cd mobile
  flutter clean
  flutter pub get
  flutter build appbundle --release
  ```
  Output: `mobile/build/app/outputs/bundle/release/app-release.aab` (Play Store requires `.aab`, not `.apk`).
- [ ] **Internal Testing Track**:
  - Upload `app-release.aab` to **Internal testing**, install via the Play Store link on a real Android device, and verify:
    - Google Sign-In & Firebase Auth
    - Firebase App Check (Play Integrity) with Firestore & Storage
    - Deep links (`https://famoria-app.web.app/join`)
    - Camera, photo picking, saving (`gal`), PDF/printing, and sharing
    - In-app account deletion
- [ ] **Closed Testing (If Using a Personal Play Developer Account)**:
  - Personal accounts created after Nov 2023 must run a **Closed test with at least 12 opted-in testers continuously for 14 days** before applying for Production access. (Organization accounts skip this requirement.)
- [ ] **Review Pre-Launch Report**:
  - Check **Play Console → Testing → Pre-launch report** for crashes, accessibility issues, security warnings, or layout bugs across Firebase Test Lab devices.
- [ ] **Submit to Production**:
  - Use a staged rollout (e.g., 10% → 50% → 100%) to catch any release issues early.