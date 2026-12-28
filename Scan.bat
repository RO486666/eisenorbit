@echo off
chcp 65001 >nul
setlocal
title Eisenorbit Scan
cd /d "%~dp0"
set "REPO=https://github.com/RO486666/eisenorbit.git"
echo.
echo   EISENORBIT SCAN
echo   Ordner: %cd%
echo.

where git >nul 2>nul
if errorlevel 1 (
  echo   Git fehlt auf diesem PC. Bitte installieren: https://git-scm.com/download/win
  goto ende
)

if not exist ".git" (
  echo   Verbinde den Ordner mit GitHub ...
  git init -q -b main || goto fehler
  git remote add origin "%REPO%" || goto fehler
  git fetch -q origin main || goto erstfehler
  git reset -q --mixed origin/main || goto fehler
  git branch -q --set-upstream-to=origin/main main
  rem Nur fehlende Dateien holen, vorhandene bleiben, wie sie sind.
  git ls-files -d -z | git checkout-index -z --stdin -u || goto fehler
)

rem Sicherung: niemals in ein anderes Repository hochladen.
set "ZIEL="
for /f "delims=" %%u in ('git remote get-url origin') do set "ZIEL=%%u"
if /i not "%ZIEL%"=="%REPO%" (
  echo   Dieser Ordner gehoert zu einem anderen Repository: %ZIEL%
  echo   Ich lade nichts hoch.
  goto ende
)

git config user.name >nul || git config user.name "RO486666"
git config user.email >nul || git config user.email "RO486666@users.noreply.github.com"

echo   Suche Aenderungen ...
if not exist "project.godot" (
  echo   Hier fehlt das Spiel ^(project.godot^). Ich lade nichts hoch.
  goto ende
)
git add -A || goto fehler
git diff --cached --quiet
if errorlevel 1 (
  git diff --cached --stat
  git commit -q -m "Update vom PC" || goto fehler
) else (
  echo   Keine eigenen Aenderungen.
)

echo   Gleiche mit GitHub ab ...
git pull -q --rebase origin main
if errorlevel 1 (
  git rebase --abort >nul 2>nul
  echo.
  echo   Dieselbe Stelle wurde hier und auf GitHub geaendert.
  echo   Nichts ist verloren, aber das muss Claude zusammenfuehren.
  goto ende
)
git push -q origin HEAD:main || goto fehler
echo.
echo   Fertig. In etwa 5 Minuten liegt die neue APK hier:
echo   https://github.com/RO486666/eisenorbit/releases/latest
goto ende

:erstfehler
rmdir /s /q ".git"
:fehler
echo.
echo   Das hat nicht geklappt. Die Meldung oben sagt, warum.
:ende
echo.
if /i not "%~1"=="auto" pause
