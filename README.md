# CivicPulse Mobile (Flutter)

[![Flutter](https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.14.2-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Material 3](https://img.shields.io/badge/Design-Material%203-1E877B)](https://m3.material.io)
[![Release](https://img.shields.io/badge/Release-v1.0.0-146C40)](./releases/CivicPulse-v1.0.0.apk)

**CivicPulse** is an Android-first Material 3 Flutter application for camera-only pothole reporting, on-device TensorFlow Lite verification, citizen status tracking, field-worker repair proof submission, and municipal admin operations.

It pairs with the [CivicPulse FastAPI & React Deployment](https://github.com/mg626604/civicpulse-deployment) backend and is configured by default for HTTPS production deployments (`https://civicpulse-website.onrender.com`).

---

## Key Features

### 1. Citizen Report (`Report`)
- **Camera-only capture**: Uses the back camera directly (`camera`); gallery uploads are disabled to ensure fresh road captures.
- **On-device AI verification**: Evaluates every capture locally with `assets/models/best.tflite` before any network request is made.
- **High-accuracy GPS lock**: Requires live device GPS with accuracy `<= 50 m` (`geolocator`) and supports retrying GPS without retaking the photo.
- **Idempotent uploads & digital receipt**: Reuses the same `device_report_id` (UUID v4) and 256-bit `receipt_token` on retry, displays real-time upload progress, and saves a local receipt for one-tap tracking.

### 2. Citizen Status Tracking (`Track`)
- Mirrors the web `/check` workflow (`GET /api/citizen/reports/{report_id}` and `/resolution-image`).
- Lists recent submissions stored locally on the device for one-tap status checks.
- Displays a 3-step progress tracker (`Submitted` → `In Progress` → `Resolved`) and the worker's verified repair proof photo once resolved.

### 3. Field Worker Console (`Worker`)
- Email/password login (`POST /api/worker/auth/login`) with persisted local session.
- Lists open assigned tickets (`GET /api/worker/reports`).
- Captures live resolution proof photos with back camera + flash toggle and verifies live GPS location (`<= 50 m`) via `POST /api/worker/reports/{report_id}/resolve`.

### 4. Admin Operations (`Admin`)
- Cookie-authenticated admin session (`POST /api/admin/auth/login`, `GET /api/admin/auth/me`, `POST /api/admin/auth/logout`).
- 2×2 KPI dashboard (`Total`, `Submitted`, `In Progress`, `Resolved`), 15-second auto-refresh, search, and status filtering.
- Interactive OpenStreetMap view (`flutter_map`) with status-colored markers.
- Report detail drawer with authenticated original & resolution images, worker assignment, and status management.

### 5. Accessibility & Senior-Friendly Design
- **Teal Material 3 palette** matching the CivicPulse web console (`#1E877B` teal, `#152C3E` navy, `#F4F7F7` light canvas, plus full Dark Mode and optional Material You dynamic color).
- **Clear step-by-step guidance** (`1. Photo` → `2. Check` → `3. Send`) with plain-language prompts and status feedback.
- **Large touch targets & typography**: `54–62dp` buttons, `80dp` navigation bar, high-contrast outlines, and an in-app **Text Size** selector (`Standard`, `Large`, `Extra Large`) persisted across restarts.

---

## On-Device Verification Specs

| Parameter | Value |
|---|---|
| Model asset | `assets/models/best.tflite` (`CivicPulseLocal-best.tflite`) |
| Input tensor | `[1, 3, 640, 640]` `float32` (letterboxed RGB normalized `0..1`) |
| Output tensor | `[1, 5, 8400]` `float32` (plane index `4` = pothole confidence) |
| Confidence threshold | `>= 0.70` (`70%`) |
| Minimum GPS accuracy | `<= 50 m` |
| Image upload format | EXIF-oriented JPEG, max dimension `2048 px`, quality `85` |

---

## Project Structure

```text
lib/
├── main.dart                          # App initialization & dependency wiring
├── app.dart                           # Material 3 shell, theming, and 4-tab navigation
├── data/
│   ├── models/                        # AppSettings, ReportReceipt, PotholeReport, Worker & Dashboard models
│   ├── repositories/
│   │   └── civicpulse_repository.dart # Coordinates API client, local storage, and location
│   └── services/
│       ├── civicpulse_api_client.dart # Dio HTTP client + PersistCookieJar + all FastAPI endpoints
│       ├── location_service.dart      # Geolocator permission & <= 50 m accuracy verification
│       ├── pothole_detector.dart      # TFLite isolate interpreter & confidence scoring
│       └── storage_service.dart       # SharedPreferences persistence (settings, worker session, receipts)
└── ui/
    ├── core/                          # Theme, formatters, StatusChip, FeedbackBanner, SettingsSheet
    └── features/
        ├── report/                    # Citizen capture, AI check, GPS, and receipt upload
        ├── track/                     # Citizen ticket status & resolution proof viewer
        ├── worker/                    # Field worker sign-in, ticket list, and proof capture
        └── admin/                     # Admin KPIs, OpenStreetMap, assignment, and status controls
```

---

## API Contract

| Role | Method | Endpoint | Purpose |
|---|---|---|---|
| System | `GET` | `/api/health` | Backend health check |
| Mobile | `POST` | `/api/mobile/auth/check` | Validate `MOBILE_API_TOKEN` |
| Mobile | `POST` | `/api/mobile/reports` | Upload verified pothole photo (`image`, `latitude`, `longitude`, `gps_accuracy`, `captured_at`, `detection_confidence`, `detection_model`, `device_report_id`, `receipt_token`) |
| Citizen | `GET` | `/api/citizen/reports/{report_id}` | Check report status using bearer `receipt_token` |
| Citizen | `GET` | `/api/citizen/reports/{report_id}/resolution-image` | Stream worker proof photo |
| Worker | `POST` | `/api/worker/auth/login` | Field worker authentication |
| Worker | `GET` | `/api/worker/reports` | List assigned open tickets |
| Worker | `POST` | `/api/worker/reports/{report_id}/resolve` | Upload GPS-verified repair proof photo |
| Admin | `POST` / `GET` | `/api/admin/auth/*`, `/api/admin/dashboard`, `/api/reports*`, `/api/admin/workers` | Admin login, dashboard counts, map/list data, worker assignment, and status updates |

---

## Getting Started & Building

### Prerequisites
- Flutter SDK `3.50+` (Dart `^3.14.2`)
- Android SDK (compile/target SDK configured via Flutter Gradle plugin, NDK `28.2.13676358`, Java 17)

### Install Dependencies & Verify

```powershell
flutter pub get
flutter analyze
flutter test
```

### Build Release APK

Release builds enforce `https://` URLs and reject `localhost`, `10.0.2.2`, and private LAN IP addresses.

```powershell
flutter build apk --release `
  --dart-define=CIVICPULSE_API_BASE_URL=https://civicpulse-website.onrender.com `
  --dart-define=CIVICPULSE_MOBILE_TOKEN=<YOUR_MOBILE_API_TOKEN>
```

> **Note:** For local testing, both the API Base URL and Mobile API Token can also be updated and tested directly on-device via the **Settings** sheet in the app bar, and are persisted automatically across app restarts.

---

## Prebuilt Releases

- [`releases/CivicPulse-v1.0.0.apk`](./releases/CivicPulse-v1.0.0.apk) — Release APK built from `1.0.0+1` targeting `https://civicpulse-website.onrender.com`.

> [!IMPORTANT]
> Before public distribution, rotate your production `MOBILE_API_TOKEN` on the backend and supply the production token at build time via `--dart-define=CIVICPULSE_MOBILE_TOKEN=...` instead of relying on a development fallback.
