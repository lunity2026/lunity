@echo off
REM One-time setup: creates the android/ and ios/ folders, icons and splash.
REM lib/ and pubspec.yaml are kept; flutter create does not overwrite existing files.
cd /d "%~dp0"
flutter create --platforms=android,ios,web --org edu.lus --project-name lunity .
REM Release builds need the INTERNET permission to reach Supabase.
powershell -NoProfile -Command "$p='android\app\src\main\AndroidManifest.xml'; $c=Get-Content $p -Raw; if ($c -notmatch 'android.permission.INTERNET') { $c=$c -replace '<application', ('<uses-permission android:name=\"android.permission.INTERNET\"/>' + [Environment]::NewLine + '    <application'); Set-Content -Path $p -Value $c -NoNewline }"
REM Show "LUnity" under the app icon.
powershell -NoProfile -Command "$p='android\app\src\main\AndroidManifest.xml'; $c=Get-Content $p -Raw; $c=$c -replace 'android:label=\"[^\"]*\"','android:label=\"LUnity\"'; Set-Content -Path $p -Value $c -NoNewline"
if exist test\widget_test.dart del test\widget_test.dart
flutter pub get
dart run flutter_launcher_icons
dart run flutter_native_splash:create
if not exist env.json copy env.example.json env.json
echo.
echo Done. The Supabase keys are already set. Now double-click run_app.bat
pause
