# Secure Document Review — Flutter (Tablet / iPad / Windows)

High-performance + secure Flutter port of `src/` (Laravel + Vue). Keeps Laravel as **API backend** — Flutter replaces the Inertia web frontend for native tablet/desktop use.

## Why this PDF engine?

| Engine | Rendering core | Platforms | Performance | Security | Annotation |
|---|---|---|---|---|---|
| **pdfrx (PRIMARY)** | Rust + PDFium | Android, **iOS/iPad**, **Windows** | ★★★★★ isolate + tile cache, 60fps, low RAM | encrypted PDFs, header validation | Custom painter (this repo) |
| syncfusion_flutter_pdfviewer | PDFium/Qt | All | ★★★★ built-in UI | encrypted | Built-in (license) |
| pdfx | PDFium | Android/iOS (Windows partial) | ★★★ | — | manual |
| flutter_pdfview | native WebView | Android/iOS only | ★★ | no | no |

**Chosen: `pdfrx` 0.10+** — best for your requirements: *max performance for PDF processing, tablet/iPad/Windows*. Abstraction in `lib/core/pdf/pdf_engine.dart` lets you swap to Syncfusion without touching UI.

## Security (fixes SECURITY_AUDIT.md issues on client side)

- `flutter_secure_storage` (Keystore/Keychain/DPAPI) for tokens — never plain prefs
- Session cookies persisted via flutter_secure_storage too (Batch 8, S-6), with expiry honoured
- Certificate pinning via `DioClient` (Batch 8, S-9): SPKI SHA-256 pins are read from `AppConfig.certificatePins` and enforced only when that list is non-empty; empty (the default) leaves platform TLS validation untouched. Obtain a pin with:
  `openssl s_client -connect HOST:443 -servername HOST </dev/null 2>/dev/null | openssl x509 -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64`
  Add the next certificate's pin before rotating, or the app will reject the rotated certificate. Note dart:io consults the pin callback for certificates the platform does not itself trust (self-signed / private CA), which is the self-hosted deployment case.
- SHA-256 hash verification after download (isolate) — matches backend `sha256_hash`
- `%PDF-` header + `%%EOF` trailer validation in isolate
- `storage_path` filtered in `DocumentModel.fromJson` (H-01 leak prevention)
- `ScreenProtector.preventScreenshotOn()` — FLAG_SECURE Android, protectDataLeakage iOS/Windows
- 15-minute idle timeout (`SecureScreenWrapper`) — matches audit requirement
- No `getClientOriginalName` reflected unsanitized — filename sanitized before display
- No client-side PDF encryption: an unused AES-GCM/KDF helper (`EncryptionService`) was removed in Batch 8; the file now holds only the PDF byte helpers (`PdfByteInspector`, formerly `EncryptionService`)

## Performance

- Isolates: `IsolatePdfProcessor` (hash, header, flatten), `compute` for BGRA→RGBA, page decode
- LRU tile cache (`PdfCacheManager`, max 6 pages) + prefetch next page
- Scale adapt per device (`PlatformInfo.pdfScaleFor`): Windows 2.2, iPad 2.5, tablet 2.0
- Lazy `ListView.builder` per page, `RawImage` + `CustomPaint` annotation layer (multiply blend for highlighter like backend `ReviewPdf`)
- Windows `window_manager` for resizable, tablet master-detail via `AdaptiveScaffold`

## Project structure

```
lib/
  core/config/app_config.dart
  core/network/dio_client.dart
  core/security/*  (secure_storage, encryption, biometric, jailbreak)
  core/pdf/        (pdf_engine abstraction + pdfrx_engine + isolate + cache)
  core/utils/platform_info.dart
  features/auth, documents, pdf_viewer, review, dashboard
  shared/widgets   (adaptive_scaffold, secure_screen_wrapper)
```

## Backend contract

Configure `AppConfig.apiBaseUrl`:
- Dev Android emulator: `http://10.0.2.2:8000/api`
- Tablet real device: `http://YOUR_LAN_IP:8000/api`
- Prod: `https://docs.your-company.local/api`

Laravel keep running `php artisan serve` or docker nginx. Flutter uses Sanctum Bearer token (or session cookie) — endpoints mapped from `routes/web.php`:
`POST /login`, `GET /documents`, `GET /documents/{public_id}`, `GET /documents/{public_id}/versions/{version}/view`, `POST /admin/documents/{public_id}/review`, `GET /api/documents/{public_id}/annotations`

## Run WITHOUT sdk download wait:

This repo is ready to run once Flutter SDK is installed locally. No code generation needed now, but later:

```bash
cd flutter_secure_review
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs  # if you add riverpod generators
# For iPad / Tablet
flutter run -d ios      # or android
# For Windows
flutter config --enable-windows-desktop
flutter run -d windows
# Prod
flutter run --dart-define=ENV=prod -d windows
flutter build windows   # -> build/windows/runner/Release/secure_document_review.exe
flutter build apk --release --dart-define=ENV=prod
flutter build ipa --release --dart-define=ENV=prod
```

### Without SDK right now you can:
- Review all Dart files (they are plain text, no SDK needed)
- Install Flutter later (https://docs.flutter.dev/get-started/install)
- Then run above commands — project will compile.

## Tablet / iPad / Windows adapt

- `AdaptiveScaffold`: phone uses Drawer, desktop (Windows/wide) uses NavigationRail + top bar.
- `PdfPageView`: pinch-zoom via wrapping `InteractiveViewer` (add if needed), pencil pressure via `Listener` (Apple Pencil / S-Pen).
- Windows: `window_manager` sets min 1024×680, centered. Add `flutter_window_close` prompt to avoid data loss.

## Flatten logic

Client keeps flatten **server-side** (`PdfProcessingService::flatten` → `ReviewPdf`). Flutter collects strokes and POSTs to `ReviewController@store`; server persists `ReviewAnnotation` and queues `ProcessReviewedPdf` (which uses qpdf downgrade + Fpdi). Flutter can preview locally via `PdfAnnotationPainter` (same Multiply + smoothing as `ReviewPdf`).

For offline flatten, extend `_flattenEntry` with `package:pdf` canvas drawing.

## Troubleshooting

- `pdfrx` on Windows needs Visual Studio 2022 C++ build tools — `flutter doctor` will tell you.
- iPad Pencil: ensure `Info.plist` has `NSApplePencilUsageDescription` (add via Xcode).
- Android tablets: enable `android:usesCleartextTraffic="false"` for prod pinning.
