@echo off
rem Gleicht den Ordner mit GitHub ab. Bleibt offen und wiederholt das jede Minute.
rem Scan.bat einmal   -> nur ein Durchlauf
chcp 65001 >nul
setlocal
title Eisenorbit Scan
rem Laeuft als Kopie im Temp-Ordner, damit ein Update diese Datei gefahrlos ersetzen kann.
if /i not "%~2"=="kopie" (
  copy /y "%~f0" "%TEMP%\eisenorbit-scan.bat" >nul || exit /b 1
  "%TEMP%\eisenorbit-scan.bat" "%~1" kopie "%~dp0."
)
cd /d "%~3" || exit /b 1
set "REPO=https://github.com/RO486666/eisenorbit.git"
set "LETZTER="
set "ORDNER=.github android assets data ideen scenes scripts test tools"
set "GRENZE=95"
echo.
echo   EISENORBIT SCAN
echo   Ordner: %cd%
echo   Aenderungen gehen automatisch zu GitHub, neue Staende kommen automatisch hierher.
echo   Das Repository ist oeffentlich: Was im Ordner "ideen" oder in den Spielordnern liegt, kann jeder sehen.
echo   Fenster offen lassen. Zum Beenden einfach schliessen.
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
rem Nur fuer diesen Ordner: anonyme Adresse, damit keine private E-Mail im Verlauf steht.
git config --local user.name "RO486666"
git config --local user.email "RO486666@users.noreply.github.com"

:runde
if not exist "project.godot" (
  echo   Hier fehlt das Spiel, project.godot ist weg. Ich lade nichts hoch.
  goto ende
)
rem Das Repository ist oeffentlich. Darum gehen nur bekannte Spieldateien und diese Ordner hoch.
rem Andere neue Dateien im Ordner Game bleiben auf dem PC.
rem GitHub nimmt keine Datei ueber 100 MB. Groessere gehen in Teilen hoch, die Datei selbst bleibt unveraendert hier.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$max=%GRENZE%MB; $o=(Get-Location).Path; $ex=Join-Path $o '.git\info\exclude'; foreach($d in '%ORDNER%'.Split(' ')){ if(Test-Path $d){ Get-ChildItem $d -Recurse -File | Where-Object { $_.Length -gt $max } | ForEach-Object { $f=$_; $rel=$f.FullName.Substring($o.Length+1).Replace('\','/'); $line='/'+($rel -replace '([\[\]*?])','\$1'); if(-not (Test-Path $ex) -or -not ((Get-Content $ex -Encoding UTF8) -contains $line)){ [IO.File]::AppendAllText($ex,[Environment]::NewLine+$line+[Environment]::NewLine) }; git rm -q --cached --ignore-unmatch -- $rel; $n=[int][Math]::Ceiling($f.Length/$max); $alt=@(Get-ChildItem -LiteralPath $f.DirectoryName -File | Where-Object { $_.Name.StartsWith($f.Name+'.teil') }); if($alt.Count -ne $n -or @($alt | Where-Object { $_.LastWriteTime -lt $f.LastWriteTime }).Count){ $alt | Remove-Item; $in=[IO.File]::OpenRead($f.FullName); try { $buf=New-Object byte[] (1MB); for($i=1;$i -le $n;$i++){ $out=[IO.File]::Create($f.FullName+('.teil{0:000}' -f $i)); try { $left=$max; while($left -gt 0){ $k=$in.Read($buf,0,[int][Math]::Min($buf.Length,$left)); if($k -le 0){break}; $out.Write($buf,0,$k); $left-=$k } } finally { $out.Close() } } } finally { $in.Close() }; Write-Host ('  Zu gross fuer GitHub, geht in '+$n+' Teilen hoch: '+$rel) } } } }"
if errorlevel 1 echo   Eine sehr grosse Datei liess sich nicht teilen, der Rest geht trotzdem hoch.
git add -u || goto spaeter
for %%d in (%ORDNER%) do if exist "%%d\" git add -A -- "%%d"
rem Doppelte Sicherung: Signaturschluessel niemals hochladen, auch wenn .gitignore fehlt.
git diff --cached --name-only | findstr /i /r "\.jks$ \.keystore$ \.pem$ \.p12$ \.env$ keystore\.properties Schluessel" >nul
if not errorlevel 1 (
  git reset -q
  echo   Halt: Eine Schluesseldatei waere mit hochgeladen worden. Ich lade nichts hoch.
  goto ende
)
git diff --cached --quiet
if errorlevel 1 (
  git diff --cached --stat
  git commit -q -m "Update vom PC" || goto spaeter
)
set "VORHER="
for /f %%n in ('git rev-parse origin/main') do set "VORHER=%%n"
git fetch -q origin main || goto spaeter
git rebase -q origin/main >nul 2>nul
if errorlevel 1 (
  git rebase --abort >nul 2>nul
  echo.
  echo   Dieselbe Stelle wurde hier und auf GitHub geaendert.
  echo   Nichts ist verloren, aber das muss Claude zusammenfuehren.
  goto ende
)
set "JETZT="
for /f %%n in ('git rev-parse origin/main') do set "JETZT=%%n"
if not "%VORHER%"=="%JETZT%" (
  echo   %TIME:~0,5%  Neues von GitHub geholt:
  git log --format="           %%s" -5 "%VORHER%..%JETZT%"
)
set "NEU=0"
for /f %%n in ('git rev-list --count origin/main..HEAD') do set "NEU=%%n"
if not "%NEU%"=="0" (
  git push -q origin HEAD:main || goto nichthoch
  echo   %TIME:~0,5%  Hochgeladen. Das Update kommt in ein paar Minuten aufs Handy.
)
if "%LETZTER%"=="" echo   %TIME:~0,5%  Alles aktuell, ich passe weiter auf ...
set "LETZTER=1"
goto pause

:nichthoch
rem Alles noch einmal neu packen. So bleibt eine abgelehnte Datei nicht fuer immer im Weg.
git reset -q --soft origin/main
:spaeter
echo   %TIME:~0,5%  Hat gerade nicht geklappt, zum Beispiel ohne Internet. Naechster Versuch in einer Minute.

:pause
if /i "%~1"=="einmal" goto ende
if /i "%~1"=="auto" goto ende
timeout /t 60 /nobreak >nul
goto runde

:erstfehler
rmdir /s /q ".git"
:fehler
echo.
echo   Das hat nicht geklappt. Die Meldung oben sagt, warum.
:ende
echo.
if "%~1"=="" pause
