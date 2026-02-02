# Deep Link Configuration Guide (Firebase Hosting)

**⚠️ MMPORTANT: Firebase Dynamic Links is Deprecated**
Firebase Dynamic Links will stop working on **August 25, 2025**. Do **NOT** use the Firebase Dynamic Links SDK for this new feature.

**The Solution:**
We use **Firebase Hosting** to serve standard **App Links (Android)** and **Universal Links (iOS)**. This works natively with the OS and is the recommended modern approach.

---

## 1. Setup Firebase Hosting
If you haven't set up Firebase Hosting yet:
1.  Run `firebase init hosting` in your project root (or `web` folder).
2.  Choose your project: `famoria-app`.
3.  Set your public directory (e.g., `build/web` or `public`).
4.  Configure as a single-page app: **Yes**.

## 2. Create Association Files
You must host two specific files to prove you own the domain. Create a `.well-known` folder in your hosting public directory (e.g., `public/.well-known/` or `web/.well-known/`).

### A. Android: `assetlinks.json`
Create `public/.well-known/assetlinks.json`:

```json
[
  {
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "com.famoria.app",
      "sha256_cert_fingerprints": [
        "YOUR_SHA256_FINGERPRINT_FROM_PLAY_CONSOLE_OR_KEYSTORE"
      ]
    }
  }
]
```
*   **Action**: Replace `YOUR_SHA256...` with your actual Release SHA-256 fingerprint.

### B. iOS: `apple-app-site-association`
Create `public/.well-known/apple-app-site-association` (No extension!):

```json
{
  "applinks": {
    "apps": [],
    "details": [
      {
        "appID": "<YOUR_TEAM_ID>.com.famoria.app",
        "paths": ["/join*"]
      }
    ]
  }
}
```
*   **Action**: Replace `<YOUR_TEAM_ID>` with your Apple Developer Team ID (found in Apple Developer Account).

## 3. Configure `firebase.json`
Update `firebase.json` to ensure these files are served with the correct headers (especially for iOS):

```json
{
  "hosting": {
    "public": "public",
    "ignore": [
      "firebase.json",
      "**/.*",
      "**/node_modules/**"
    ],
    "headers": [
      {
        "source": "/.well-known/apple-app-site-association",
        "headers": [
          {
            "key": "Content-Type",
            "value": "application/json"
          }
        ]
      }
    ],
    "rewrites": [
      {
        "source": "**",
        "destination": "/index.html"
      }
    ]
  }
}
```

## 4. Deploy
Run:
```bash
firebase deploy --only hosting
```

Your links will now be live at `https://famoria-app.web.app/join...` (or your custom domain).

## 5. Update Application Code

### A. AndroidManifest.xml
We have already configured this, but ensure the `host` matches your hosting domain:

```xml
<data android:scheme="https" android:host="famoria.app" android:pathPrefix="/join" />
```
*   **If using default Firebase domain**, change `host` to `famoria-app.web.app`.

### B. iOS Capabilities
1.  Open `ios/Runner.xcworkspace` in Xcode.
2.  Go to **Signing & Capabilities**.
3.  Add **Associated Domains**.
4.  Add entry: `applinks:famoria.app` (or `applinks:famoria-app.web.app`).

### C. Dart Code
In `lib/screens/manage_members_screen.dart`, update the `domain` parameter in `_shareInvitation`:

```dart
final link = await InvitationService().generateShareLink(
  familyId: familyId,
  domain: 'famoria-app.web.app', // OR 'famoria.app'
);
```

## 6. Testing
1.  Install the app on a device.
2.  Send the link to yourself (e.g., via WhatsApp).
3.  Click the link.
    *   **Result**: It should open the Famoria app directly and show the "Join Family?" dialog.
