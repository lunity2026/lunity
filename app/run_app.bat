@echo off
REM Runs LUnity on the connected phone or emulator with your Supabase keys.
REM First time: copy env.example.json to env.json and paste the real URL and anon key.
cd /d "%~dp0"
if not exist env.json (
  echo env.json is missing. Copy env.example.json to env.json and fill in the Supabase keys.
  pause
  exit /b 1
)
flutter pub get
flutter run --dart-define-from-file=env.json
pause
