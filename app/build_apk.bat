@echo off
REM Builds the release APK to share with the team.
cd /d "%~dp0"
if not exist env.json (
  echo env.json is missing. Copy env.example.json to env.json and fill in the Supabase keys.
  pause
  exit /b 1
)
flutter pub get
flutter build apk --release --dart-define-from-file=env.json
echo.
echo APK ready: build\app\outputs\flutter-apk\app-release.apk
explorer build\app\outputs\flutter-apk
pause
