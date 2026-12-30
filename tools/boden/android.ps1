param([string]$Godot,[string]$Template)
$ErrorActionPreference="Stop"
$root=(Resolve-Path "$PSScriptRoot/../..").Path
$stage="$root/build/boden-android"
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item "$PSScriptRoot/*" $stage -Include *.gd,*.tscn,*.godot,*.gdshader,*.cfg,*.svg
Copy-Item "$root/assets/fire.webp","$root/assets/audio/boom_m.ogg","$root/assets/audio/boom_l.ogg" $stage
Copy-Item $Template "$stage/android_debug.apk"
& $Godot --headless --path $stage --import
if ($LASTEXITCODE) {throw "Import"}
& $Godot --headless --path $stage --export-debug Boden "$root/build/Eisenorbit-Bodenprobe.apk"
if ($LASTEXITCODE) {throw "Export"}
