@echo off
REM Pushes the whole LUnity project to https://github.com/lunity2026/lunity (private).
REM Double-click to run. The first time, Git opens your browser: sign in to GitHub as lunity2026.
REM Run it again any time to upload your latest changes.
cd /d "%~dp0"

where git >nul 2>nul
if errorlevel 1 (
  echo Git is not installed. Install it from https://git-scm.com/download/win and run this again.
  pause
  exit /b 1
)

if not exist .git git init
git branch -M main

REM Point the project at the new repository (works whether or not a remote already exists).
git remote remove origin >nul 2>nul
git remote add origin https://github.com/lunity2026/lunity.git

REM Commit author for this project only (needed once per computer).
git config user.name >nul 2>nul || git config user.name "lunity2026"
git config user.email >nul 2>nul || git config user.email "lunity2026@gmail.com"

git add -A
git commit -m "LUnity update: Flutter app, Supabase schema, designs and docs"
git push -u origin main
if errorlevel 1 goto failed

echo.
echo Done. Open https://github.com/lunity2026/lunity to check.
echo Invite teammates in the repository's Settings ^> Collaborators.
pause
exit /b 0

:failed
echo.
echo Push failed. Make sure you signed in as lunity2026 in the browser window, then run this again.
pause
exit /b 1
