# VRent manual production deployment (zero-cost release candidate)

## Status: uploads are NOT operational until you finish and verify these steps

This document is a manual runbook. No deployment credentials are stored in this
repository, and nothing here deploys, enables billing, or changes production by
itself. `config/deployment-lock.json` still has every approval set to `false`.
Do not change that file unless you have personally completed the corresponding
review and test.

The current live service was last observed with:

```json
"uploadEnabled": false,
"locationVerificationEnabled": false,
"geographicBoundaryReady": false
```

Treat media uploads as disabled until `/health` reports `uploadEnabled: true`
**and** `freeTierGuard.allowed: true` after your manual verification.

---

## 1. Cost guardrails (do not skip)

Use only these no-cost tiers:

- Cloudinary **Free**
- Firebase **Spark**
- Render **Free Web Service**

Rules:

1. Do not add a payment method, activate billing, upgrade to Blaze, or select a
   paid Render instance.
2. Do not change `CLOUDINARY_ASSET_TYPE` away from `authenticated` or `private`.
3. Do not use public Cloudinary delivery URLs.
4. Keep `PAYMENTS_ENABLED=false`.
5. Keep `MEDIA_UPLOAD_ENABLED=false` until the whole chain is verified.
6. If a dashboard asks for a card or offers more storage/bandwidth only after
   payment, stop and keep uploads disabled.

The backend now includes a conservative Cloudinary Free-tier guard. It calls
Cloudinary's Admin API usage report, caches it for five minutes, and pauses
uploads when:

- usage cannot be verified;
- the account is not on the Free plan;
- storage, bandwidth, or transformation usage exceeds 70% by default;
- storage exceeds the configured 20 GB conservative ceiling;
- a file exceeds the configured conservative image/video caps.

Verify the current Cloudinary Free allowances in your own dashboard before
changing any guard value. The configured defaults are deliberately below the
commonly advertised free allowances.

---

## 2. Cloudinary console

1. Sign in to <https://cloudinary.com/console>.
2. Open **Product Environment Credentials**.
3. Confirm the plan says **Free** and that no payment method is required.
4. Copy these values into the Render environment variables in section 5:
   - `CLOUDINARY_CLOUD_NAME`
   - `CLOUDINARY_API_KEY`
   - `CLOUDINARY_API_SECRET`
5. In **Settings > Upload**, confirm authenticated/private delivery is available.
6. In the Cloudinary dashboard usage page, record current storage, bandwidth,
   and transformation usage. Uploads must stay paused if these are already high.

Never paste these credentials into source code, the Flutter app, chat, GitHub,
or logs. They belong only in the Render service environment.

---

## 3. Firebase console

1. Open <https://console.firebase.google.com/> and select project `vrent-bh`.
2. Confirm the project is on the **Spark** plan. Do not upgrade to Blaze.
3. Open **Firestore Database > Rules**.
4. Compare the deployed rules with `firestore.rules` in this repository.
5. Confirm these properties:
   - `/rooms/{propertyId}/media/{mediaId}` allows `get, list` only for admins,
     the owning owner, or viewers of a published, unrestricted property whose
     media document is `ready`.
   - The same path denies all client `create`, `update`, and `delete`.
   - No rule uses `allow read, write: if true`.
   - RBAC/ARBAC, owner verification, and suspension checks are unchanged.
6. Publish the rules manually in the Firebase console only after the comparison
   is correct.
7. Create a Firebase service account with Firestore and Firebase Admin access:
   - Google Cloud console > **IAM & Admin > Service Accounts**
   - Create key > JSON
   - Download the JSON file to a private local folder.
   - Use it as a Render Secret File in section 5.
   - Delete any local copy after uploading it to Render.

Do not commit the service-account JSON or paste its contents into an environment
variable.

---

## 4. Build the app from a clean checkout

In PowerShell, from `D:\vrent_native`:

```powershell
Set-Location D:\vrent_native

Get-Content config\production.pending.json
```

Confirm the output contains:

```json
"APP_ENV": "production",
"MEDIA_API_URL": "https://vrent-native.onrender.com",
"ENABLE_VRENT_PAYMENTS": "false"
```

Then run:

```powershell
flutter pub get
flutter build apk --release --dart-define-from-file=config/production.pending.json
```

Copy the result to a new, uniquely named release-candidate file so no previous
APK is overwritten:

```powershell
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$destination = "D:\VRent_Releases\VRent_Release_Candidate_Media_$stamp.apk"

New-Item -ItemType Directory -Force -Path "D:\VRent_Releases"
Copy-Item "build\app\outputs\flutter-apk\app-release.apk" $destination
Get-FileHash $destination -Algorithm SHA256 | Format-List
```

Install that exact APK on a test device. Do not install it as a fully verified
production release until sections 5 and 6 pass.

---

## 5. Render Web Service

1. Sign in to <https://dashboard.render.com/>.
2. Select the existing `vrent-native` Web Service, or create a **Free Web Service**.
3. Set **Root Directory** to `media-api`.
4. Set **Runtime** to Node.
5. Set **Build Command** to:

   ```text
   npm install
   ```

   If `ffmpeg -version` is unavailable in the deployed runtime, use a build
   command that installs it, for example:

   ```text
   apt-get update && apt-get install -y ffmpeg && npm install
   ```

6. Set **Start Command** to:

   ```text
   npm start
   ```

7. Add the Firebase service-account JSON as a **Secret File** named:

   ```text
   firebase-service-account.json
   ```

8. Add these environment variables. Values shown as `false` are the safe
   initial state.

| Name | Value / where to obtain it |
|---|---|
| `NODE_ENV` | `production` |
| `PORT` | `8787` |
| `FIREBASE_PROJECT_ID` | `vrent-bh` |
| `USE_FIREBASE_EMULATORS` | `false` |
| `GOOGLE_APPLICATION_CREDENTIALS` | `/etc/secrets/firebase-service-account.json` |
| `CLOUDINARY_CLOUD_NAME` | Cloudinary console |
| `CLOUDINARY_API_KEY` | Cloudinary console |
| `CLOUDINARY_API_SECRET` | Cloudinary console |
| `CLOUDINARY_ASSET_TYPE` | `authenticated` |
| `CLOUDINARY_FOLDER` | `vrent` (or your chosen folder) |
| `MEDIA_FREE_TIER_GUARD` | `true` |
| `CLOUDINARY_REQUIRE_FREE_PLAN` | `true` |
| `CLOUDINARY_MAX_USED_PERCENT` | `70` |
| `CLOUDINARY_MAX_STORAGE_BYTES` | `20971520000` |
| `CLOUDINARY_MAX_IMAGE_BYTES` | `10485760` |
| `CLOUDINARY_MAX_VIDEO_BYTES` | `52428800` |
| `CLOUDINARY_USAGE_CACHE_MS` | `300000` |
| `MEDIA_UPLOAD_ENABLED` | `false` initially |
| `MEDIA_UPLOAD_URL_SECONDS` | `300` |
| `MEDIA_VIDEO_ENABLED` | `false` initially |
| `MEDIA_DELETION_ENABLED` | `false` initially |
| `MEDIA_CLEANUP_ENABLED` | `false` initially |
| `PAYMENTS_ENABLED` | `false` |
| `FFMPEG_PATH` | `ffmpeg` |
| `FFPROBE_PATH` | `ffprobe` |
| `ALLOWED_ORIGINS` | your approved web origins, comma-separated |
| `LOCATION_VERIFICATION_ENABLED` | `false` until separately verified |

9. Deploy manually from the Render dashboard.
10. In the Render **Shell**, verify:

   ```text
   ffmpeg -version
   ffprobe -version
   node -v
   ```

   Node should be 22.x. If ffmpeg or ffprobe is missing, fix the build command
   before enabling uploads.

---

## 6. Verify before enabling uploads

Run in PowerShell:

```powershell
$health = Invoke-RestMethod "https://vrent-native.onrender.com/health"
$health | ConvertTo-Json -Depth 6
```

Before enabling uploads, confirm:

- `success` is `true`
- `uploadEnabled` is `false`
- `uploadRequested` is `false`
- `freeTierGuard.enabled` is `true`
- service area is Oroquieta City / Misamis Occidental / Philippines

Now change **only these** Render variables:

```text
MEDIA_UPLOAD_ENABLED=true
MEDIA_VIDEO_ENABLED=true
MEDIA_DELETION_ENABLED=true
MEDIA_CLEANUP_ENABLED=true
```

Redeploy, then run the health check again:

```powershell
$health = Invoke-RestMethod "https://vrent-native.onrender.com/health"
$health | ConvertTo-Json -Depth 6
```

Do not proceed unless all of these are true:

- `uploadEnabled: true`
- `uploadRequested: true`
- `freeTierGuard.enabled: true`
- `freeTierGuard.allowed: true`
- `freeTierGuard.checked: true`

If `freeTierGuard.allowed` is false, keep uploads disabled and read the
Cloudinary usage/plan values in your own dashboard. Do not disable the guard to
force a pass.

---

## 7. Application smoke test

Use the release-candidate APK and a real verified-owner test account.

1. Create a property draft with one small compressed photo.
2. Confirm the draft is saved first and the photo uploads afterward.
3. Confirm the photo appears in owner media, renter details, and admin review.
4. Add a short MP4 walkthrough.
5. Confirm on-device compression completes below 50 MB and the video appears
   in the owner, renter, and admin media views.
6. Simulate a failed upload and confirm:
   - the property draft is not duplicated;
   - the prepared media remains in the form;
   - `Retry` succeeds without creating another property.
7. Confirm media URLs are signed/private and not publicly discoverable.
8. Confirm Cloudinary usage increased only by the expected small test amounts.
9. Confirm suspended/unverified owners cannot upload.
10. Confirm rendering the renter app never exposes owner-only media documents.

If any test fails, set `MEDIA_UPLOAD_ENABLED=false` in Render immediately and
redeploy.

---

## 8. Rollback

In the Render environment, set:

```text
MEDIA_UPLOAD_ENABLED=false
MEDIA_VIDEO_ENABLED=false
```

Then redeploy. Existing drafts and media references remain intact. Do not delete
Firestore or Cloudinary data as a rollback step.

---

## 9. Local targeted verification commands

From `D:\vrent_native`:

```powershell
flutter test test/media/video_validation_test.dart test/media/media_upload_service_test.dart test/media/property_media_test.dart test/media/prepared_video_test.dart
```

From `D:\vrent_native\media-api`:

```powershell
npm test -- --test-name-pattern="free-tier|video-verification"
```

These are targeted checks only. Do not run the full Flutter test suite or a full
`flutter analyze` without explicit authorization.
