This is the KVIN Flutter app: one code base for iOS, Android and Web, three roles (driver, client, staff). Prioritize mobile-first patterns for the driver (one hand, bad network, sun glare) and a dense desktop layout for the dispatcher panel on the web.

## Flutter has changed — do not trust your training data

Flutter 3.50 / Dart 3.14, Riverpod 3, go_router 18, supabase_flutter 2, camera 0.12, geolocator 14 and the iOS 27 / Xcode 27 toolchain are newer than your training data. APIs you remember may be renamed or removed. Before writing code that touches one of them:

1. Read the version in `pubspec.lock`.
2. Read the installed package's source, `CHANGELOG.md` and example in `~/.pub-cache/hosted/pub.dev/<package>-<version>/` (the exact path is in `.dart_tool/package_config.json`).
3. For Flutter itself, check `flutter --version` and the docs for that version at https://docs.flutter.dev and https://api.flutter.dev; never answer from memory.

## Commands

```bash
flutter pub add <package>      # then check it supports iOS, Android AND web without Google/CDN at runtime
flutter pub get
python3 tool/gen_l10n.py && flutter gen-l10n   # after editing l10n/strings.csv
flutter analyze                # must be clean
flutter test
flutter run -d chrome --dart-define-from-file=env/local.json
flutter build web --release --no-web-resources-cdn --dart-define-from-file=env/local.json
```

Run analyze and test before declaring any task done. For a native change (plugin, Info.plist, AndroidManifest, entitlements) also build and run on the iOS simulator; camera, background GPS and push need a real iPhone.

## Structure and rules

- `lib/core/` — config, session and role routing (`router.dart`), errors, formatting, storage, push, theme. `lib/features/{auth,driver,client,staff,common}/` — screens and their data.
- State with Riverpod; navigation only through go_router (`core/router.dart`), role decides the shell.
- All UI text comes from `l10n/strings.csv` (RU, KZ, EN, FA). No hard-coded strings; check every new screen in Farsi (RTL).
- Server errors arrive as codes; map them in `core/errors.dart` with a string per code.
- Driver actions that change a trip go through the offline queue (`features/driver/local_db.dart`, `sync_service.dart`), never straight to the API.
- Keep the KVIN dark theme (`core/theme.dart`, `core/widgets.dart`); reuse its widgets instead of new styles.
- `ios/` and `android/` are committed: edit them by hand only when a plugin's install guide says so, and say why in the PR.
- Env files: only `env/local.json` and `env/example.json` are in git; real keys stay in other `env/*.json`.
