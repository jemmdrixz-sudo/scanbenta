# ScanBenta Flutter App

This folder contains the Flutter/Dart application source. It is an Android app, not the Vite preview at the repository root.

## Included features

- Live camera scanner that checks a still frame every two seconds with Google ML Kit barcode scanning.
- Optional Gemini 2.0 Flash image recognition when a barcode is not in the saved catalog.
- Product catalog, editable prices and barcodes, cart quantity controls, and saved sales history.
- Receipt preview with store name, timestamp, quantity, unit price, line totals, and total.
- Bluetooth Classic ESC/POS printing for paired 58 mm and 80 mm thermal printers.
- A4 PDF generation, Android system print dialog, and Android share sheet for sending a PDF.
- Alphabetical product price list for PDF and thermal printing.

## Build APK in Android Studio

1. Install Flutter 3.27 or newer, Android Studio, and the Android SDK. In Android Studio, install the Flutter and Dart plugins. Confirm `flutter doctor` has no Android toolchain errors.
2. Create the Android platform scaffold once from Android Studio Terminal or a system terminal:

   ```bash
   flutter create --platforms=android --org com.scanbenta scanbenta_android
   ```

3. Copy this folder's `pubspec.yaml` over `scanbenta_android/pubspec.yaml`, copy this folder's entire `lib/` directory over `scanbenta_android/lib/`, and copy `android/app/src/main/AndroidManifest.xml` from this folder to the same path in `scanbenta_android/`.
4. In Android Studio, open the generated `scanbenta_android` folder. Open its `android/app/build.gradle.kts` (or `build.gradle`) and set `minSdk` / `minSdkVersion` to `23` if it is lower. Sync Gradle, then run `flutter pub get` in the Android Studio Terminal.
5. Connect an Android phone with USB debugging enabled, or create an Android emulator. The camera and Bluetooth thermal printer features require a physical phone for realistic testing.
6. To build with Gemini Vision, create an API key in Google AI Studio, then build from Android Studio Terminal:

   ```bash
   flutter build apk --release --dart-define=GEMINI_API_KEY=YOUR_GEMINI_API_KEY
   ```

   To build without AI fallback, omit the `--dart-define` argument. ML Kit barcode scanning still works.
7. The APK is written to:

   ```text
   build/app/outputs/flutter-apk/app-release.apk
   ```

8. To install it over USB, run:

   ```bash
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```

   You can also copy `app-release.apk` to the phone and open it. Allow Android to install apps from that source if prompted.

The same release build can be started from Android Studio's Flutter build action after the generated project is open. The Terminal command above is the deterministic way to include the Gemini key.

## Camera And AI Setup

The manifest in this folder includes camera and Android 12+ Nearby devices permissions. The first camera scan asks for camera access. The app checks barcode values against the saved product list first; if there is no catalog match, it sends the captured image to the requested Gemini model when a key is configured. If an AI result is new, the cashier must set its price before adding it to the sale. The model is never asked to invent a price.

Google controls the Gemini model's availability and free-tier quota. The app currently calls `gemini-2.0-flash`; if Google retires or disables that model for your API key, update `GeminiVisionService.model` in `lib/services/gemini_vision_service.dart` to a supported vision model.

An API key passed through `--dart-define` is still extractable from a distributed APK. Restrict the key and usage in Google AI Studio, or proxy the request through a backend before public distribution. Do not commit a real API key to source control.

## Thermal Printer Setup

Pair the printer in Android Settings first, then select it from ScanBenta Settings. The print screen supports 58 mm and 80 mm paper. Most low-cost receipt printers use Bluetooth Classic SPP, so the project uses `print_bluetooth_thermal` with `esc_pos_utils_plus` for ESC/POS bytes. `flutter_blue_plus` only supports Bluetooth Low Energy and cannot connect to those common SPP printers. The legacy `esc_pos_bluetooth` package publishes an SDK constraint below Dart 3, so it is not used. Thermal paper code pages often cannot encode the peso sign; thermal text therefore uses `PHP`, while the screen and PDF use `₱`.

## Source Files

- `lib/main.dart` - app entry point and theme setup.
- `lib/app_theme.dart` - ScanBenta colors, typography, and Material theme.
- `lib/models.dart` and `lib/store.dart` - product, sale, cart, and local persistence.
- `lib/services/gemini_vision_service.dart` - Gemini REST image fallback.
- `lib/services/receipt_service.dart` - A4 receipt and alphabetical price-list PDFs.
- `lib/services/thermal_printer_service.dart` - paired Bluetooth thermal printer output.
- `lib/screens/scanner_screen.dart` - camera, ML Kit barcode scan, gallery, laser, result editor, and add-to-list flow.
- `lib/screens/history_screen.dart` - current list, quantity changes, printing, and past receipts.
- `lib/screens/print_preview_screen.dart` - receipt preview, A4 print, PDF share, and thermal print actions.
- `lib/screens/settings_screen.dart` - store name, catalog, printer, and price-list settings.
- `lib/screens/home_screen.dart` and `lib/screens/app_shell.dart` - home view and bottom navigation.