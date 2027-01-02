#!/usr/bin/env python3
"""Baut die Handyversion, nur mit dem Bodenkampf: build/Eisenorbit-Bodenkampf.apk

    python tools/boden_handy.py            fürs Handy (arm64)
    python tools/boden_handy.py --emulator  für das nachgemachte Handy am PC (x86_64)

Braucht Java ab 17, das Android SDK und build/boden-android/android_debug.apk, die Godot-Vorlage mit 3D.
Nichts davon wird veröffentlicht. Unterschrieben wird mit einem eigenen Testschlüssel in build/,
damit das Handy eine neuere Testversion über die alte installieren kann.
"""
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FROM, BUILD = ROOT / "tools/boden", ROOT / "build"
STAGE, HOME = BUILD / "boden-handy", BUILD / "godot-einstellungen"
TEMPLATE = BUILD / "boden-android/android_debug.apk"
GODOT = os.environ.get("GODOT") or BUILD / "Godot_v4.7.2-stable_win64.exe"
LINK = re.compile(rb"res://(?!assets/|\.\./)([A-Za-z0-9_]+\.[a-z]+)")
PICTURES = ["nebula", "fire", "bodenkampf"]


def java():
    say = subprocess.run(["java", "-XshowSettings:properties", "-version"], capture_output=True, text=True).stderr
    return Path(re.search(r"java\.home = (.+)", say).group(1).strip())


def collect():
    todo, out = ["handy.tscn", "boden.svg"], {}
    while todo:
        name = todo.pop()
        if name in out or not (FROM / name).exists():
            continue
        out[name] = (FROM / name).read_bytes()
        if Path(name).suffix in {".gd", ".gdshader", ".tscn"}:
            todo += [m.decode() for m in LINK.findall(out[name])]
    return out


def put(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.exists() or path.read_bytes() != data:
        path.write_bytes(data)


def export(stage, preset, out):
    """Baut aus dem Ordner stage eine APK mit dem eigenen Testschlüssel."""
    sdk = Path(os.environ.get("ANDROID_HOME") or Path(os.environ["LOCALAPPDATA"]) / "Android/Sdk")
    jdk = java()
    key = BUILD / "boden-test.keystore"
    if not key.exists():
        subprocess.run([jdk / "bin/keytool", "-genkeypair", "-keystore", key, "-storepass", "android", "-keypass", "android", "-alias", "androiddebugkey",
                        "-keyalg", "RSA", "-keysize", "2048", "-validity", "9999", "-dname", "CN=Eisenorbit Test"], check=True)
    put(HOME / ("Godot" if os.name == "nt" else "godot") / "editor_settings-4.7.tres", (
        '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
        f'export/android/android_sdk_path = "{sdk.as_posix()}"\nexport/android/java_sdk_path = "{jdk.as_posix()}"\n').encode())
    env = dict(os.environ, APPDATA=str(HOME), LOCALAPPDATA=str(HOME), XDG_CONFIG_HOME=str(HOME), GODOT_ANDROID_KEYSTORE_DEBUG_PATH=str(key),
               GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey", GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android")
    out.unlink(missing_ok=True)
    subprocess.run([GODOT, "--headless", "--path", stage, "--import"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    log = subprocess.run([GODOT, "--headless", "--path", stage, "--export-debug", preset, out], env=env, capture_output=True, text=True, encoding="utf8", errors="replace")
    if not out.exists():
        print(log.stdout[-3000:], log.stderr[-3000:])
        return 1
    print(f"{out.name}: {out.stat().st_size / 1e6:.0f} MB")
    return 0


def main():
    emulator = "--emulator" in sys.argv
    files = collect()
    STAGE.mkdir(parents=True, exist_ok=True)
    for old in STAGE.glob("*.gd*"):
        if old.name.removesuffix(".uid") not in files:
            old.unlink()
    for name, data in files.items():
        put(STAGE / name, data)
    assets = [ROOT / f"assets/{p}.webp" for p in PICTURES] + sorted((ROOT / "assets").glob("world_*.webp")) + sorted((ROOT / "assets/audio").glob("*.ogg"))
    for src in assets:
        put(STAGE / src.relative_to(ROOT), src.read_bytes())
    project = (FROM / "project.godot").read_text(encoding="utf8")
    project = project.replace("res://feld.tscn", "res://handy.tscn").replace("Eisenorbit Bodenprobe", "Eisenorbit Bodenkampf")
    put(STAGE / "project.godot", project.encode())
    preset = (FROM / "export_presets.cfg").read_text(encoding="utf8")
    preset = preset.replace("res://android_debug.apk", TEMPLATE.as_posix())
    if emulator:
        preset = preset.replace("arm64-v8a=true", "arm64-v8a=false").replace("x86_64=false", "x86_64=true")
    put(STAGE / "export_presets.cfg", preset.encode())

    return export(STAGE, "Boden", BUILD / ("Eisenorbit-Bodenkampf-Emulator.apk" if emulator else "Eisenorbit-Bodenkampf.apk"))


if __name__ == "__main__":
    sys.exit(main())
