# Eisenorbit

Offline-Weltraumstrategie für Android in Draufsicht. Eigene Werft ausbauen, Erz abbauen, Flotten in Formation führen und die Werft des Gegners zerstören. Gebaut mit **Godot 4.7.2** (GDScript, Compatibility-Renderer für breite Geräteunterstützung).

## Spielaufbau

- **Gefecht gegen die KI:** Echtzeit. Drohnen fördern Erz, die Werft baut Schiffe und Geschütztürme.
- **Quadranten:** Jede Karte ist ein Gitter aus 9 bis 35 Quadranten. Wer Schiffe an der Relaisstation hält, erobert den Quadranten und bekommt dessen Bonus. Nur Quadranten mit Verbindung zur eigenen Werft zählen, abgeschnittene bringen nichts.
- **Rang 1 bis 5:** Genug verbundene Quadranten eine Zeit lang halten schaltet den nächsten Rang frei, damit bessere Schiffe.
- **Drei Fraktionen:** Union (starke Schilde), Dominat (hoher Schaden, schnell), Vael (Hülle heilt, baut schneller). Jede hat eigene Schiffsbilder, eine eigene Werft und ein eigenes Spezialschiff.
- **Türme:** Flak, Plasma und Raketen, höchstens 4 je eigenem Quadranten.
- **Sieg:** „Zerstörung“ (feindliche Werft fällt) oder „Vorherrschaft“ (wer weniger Quadranten hält, verliert Punkte).
- **Auswahl vor dem Start:** Fraktionen, 8 Karten, 4 Schwierigkeiten, Siegart, Startflotte und Startkapital. Bestzeiten je Karte und Stufe werden gespeichert.

## Updates

- **Handy:** Das installierte Spiel sucht beim Start nach einer neuen Version, lädt nur das Spielpaket (rund 7 MB), prüft die Signatur und zeigt „Update ist da“. Ohne Internet startet es normal. Startet ein Update zweimal nicht, nimmt das Spiel die alte Version. Code: `scripts/app/updater.gd` und `tools/engine.patch`.
- **PC:** `Scan.bat` im Projektordner starten und offen lassen. Sie gleicht jede Minute mit GitHub ab: eigene Änderungen gehen hoch, neue kommen herunter. Hochgeladen werden nur die Spielordner und `ideen/` (für Bilder und Notizen), weil hier alles öffentlich ist.
- **GitHub:** `.github/workflows/apk.yml` testet jede Änderung und veröffentlicht `Eisenorbit.apk`, `spiel.pck` und `update.json` als Release. Dafür muss das Repository öffentlich sein.
- Eine neue APK von Hand ist nur nötig, wenn sich die Engine ändert. Dann `android/engine.txt` hochzählen und `tools/build_engine.sh` laufen lassen.

Der Signaturschlüssel liegt nicht im Repository, sondern nur im Secret `SIGNING` (Base64 von `tar cz release.jks keystore.properties`).

## Steuerung

| Geste | Wirkung |
|---|---|
| Schiff antippen, doppelt antippen | auswählen, alle sichtbaren desselben Typs auswählen |
| Alle / Klein / Mittel / Groß (links) | ganze Gruppe auswählen, nochmal tippen hebt auf |
| Lange drücken und ziehen, oder „Rahmen“ | Auswahlrahmen |
| Karte antippen | Auswahl fliegt in Formation dorthin und bekämpft Gegner unterwegs |
| Gegner antippen | Fokusfeuer |
| Angriff / Halten / Rückzug | gilt für die Auswahl, ohne Auswahl für die ganze Flotte |
| Wischen, zwei Finger | Karte schieben, zoomen |
| Baukarte lange drücken | letzten Auftrag abbrechen, sonst Schiffsdaten zeigen |
| Türme (links unten) | Turm wählen, dann den Platz im eigenen Quadranten antippen |
| Sammeln | Punkt antippen, an dem sich neue Schiffe sammeln |
| Rangfeld oben | zeigt, was für den nächsten Rang fehlt |

## Ordner

```
data/            alle Spielwerte als .tres, im Godot-Inspektor änderbar
  ships/         12 Schiffstypen (3 davon Spezialschiffe), 3 Türme, Drohne, Werft
  factions/      3 Fraktionen mit ihren Vor- und Nachteilen
  upgrades/      6 Ausbauten der Werft
  abilities/     4 Kommandofähigkeiten
  maps/          8 Gefechtskarten
scripts/
  model/         Datenmodelle (ShipDef, WeaponDef, UpgradeDef, AbilityDef, MapDef) und Catalog
  sim/           Gefechtslogik ohne Grafik: BattleSim, Unit, TeamState, Formation, AiCommander
  view/          Darstellung: BattleView, SpriteBatch, FxPool, Shader
  ui/            HUD, Startbild, Gefechtsauswahl, Dialoge
  app/           Einstellungen, Bilanz, Ton
assets/          Atlas, Hintergrund, Schriften, Töne (aus tools/ erzeugt)
tools/           build_art.py, build_audio.py, build_apk.sh, build_engine.sh
test/            automatische Prüfungen
android/         schlanke Engine (engine-arm64.apk), lokal auch der Signaturschlüssel
```

## Datenmodelle

**ShipDef**: Klasse (`tier`), Reihe in der Formation, Baukosten, Bauzeit, Flottenlimit, nötiger Rang, Hülle, Schild, Tempo, Wendigkeit, Sichtweite, Ausweichchance, Waffenliste, optionaler Hangar.
**WeaponDef**: Art (Laser, Plasma, Flak, Rakete, Strahl), Schaden, Salve, Nachladezeit, Reichweite, Turmpositionen und Faktoren gegen kleine, mittlere, große Ziele und Stationen. Daraus entsteht das Kontersystem.
**UpgradeDef**: Kosten und Dauer je Stufe. Die Wirkung steht in `TeamState` und `BattleSim`.
**FactionDef**: Faktoren auf alle Schiffe, Spezialschiff, Wappen. `Catalog.fleet(f)` rechnet daraus fertige Baupläne.
**MapDef**: Spalten und Zeilen des Gitters, Quadrantengröße, Erzfelder, Nebel, Asteroidengürtel, Planet und Farbton.

Neue Schiffe: `.tres` anlegen, in `scripts/model/catalog.gd` eintragen, in `tools/build_art.py` für jede Fraktion als `u_<id>`, `d_<id>` und `v_<id>` zeichnen. Alles ist in Blau gezeichnet, Rot macht der Shader. Bauleiste und KI-Vorlieben sind auf zehn Typen ausgelegt und müssen dann mitwachsen.

## KI-Schleife (`scripts/sim/ai_commander.gd`)

Alle 0,5 bis 2,6 Sekunden, je nach Schwierigkeit:

1. **Lage:** gesichtete Feinde zählen, deren Stärke und Mischung merken
2. **Wirtschaft:** Ausbau oder Schiff wählen, Schiffstypen gegen die gesehene Mischung gewichten
3. **Stoßtrupps:** bis zu drei kleine Gruppen erobern Quadranten und jagen Drohnen
4. **Türme** an der Front setzen
5. **Hauptflotte:** Sammeln, Angriff, Verteidigung, Rückzug
6. **Fähigkeiten** einsetzen, wenn sie sich lohnen (ab „Normal“)

Drei Charaktere: Schwarm, Linie, Belagerer. Die KI nutzt dieselben Befehle wie der Spieler und sieht nur, was ihre Sensoren sehen. Schwierigkeit ändert Einkommen und Denkpause.

## Leistung

- Logik läuft mit festen 30 Schritten pro Sekunde, die Anzeige interpoliert auf 60 Bilder.
- Geschosse liegen in einem festen Feld mit 800 Plätzen, ohne Neuanlage im Gefecht.
- Alle Schiffe, Schüsse und Balken laufen über wenige `MultiMesh`-Aufrufe mit einem gemeinsamen Atlas.
- Partikel liegen in Ringpuffern (1200 leuchtend, 520 Feuer und Rauch) und werden im Shader animiert.
- Schäden, Bruchkanten der Wracks und die Teamfarbe Rot entstehen im Shader aus demselben Schiffsbild.
- Zielsuche und Sichtprüfung sind über mehrere Schritte verteilt.

## Schlanke Engine

`android/engine-arm64.apk` ist die Android-Exportvorlage von Godot 4.7.2 ohne 3D, Vulkan, Physik, Netzwerk und 32-Bit-Teil. Das drückt die APK von 55 auf 19 MB, an der Grafik ändert sich nichts. Neu bauen: `tools/build_engine.sh`, Optionen in `tools/engine_options.py`.

## APK bauen

Voraussetzungen: Godot 4.7.2 (Exportvorlagen sind unnötig, die schlanke Engine liegt bei), JDK 17 oder neuer, Android SDK mit `platform-tools` und `build-tools`.

```sh
ANDROID_HOME=/pfad/zum/sdk JAVA_HOME=/pfad/zum/jdk tools/build_apk.sh
```

Oder im Editor:

1. Projekt öffnen, `Editor > Exportvorlagen verwalten`, Vorlagen laden
2. `Editor-Einstellungen > Export > Android`: SDK- und Java-Pfad setzen
3. `Projekt > Exportieren > Android`: unter „Keystore“ `android/release.jks` eintragen, Benutzer und Passwort stehen in `android/keystore.properties`
4. „Mit Debug exportieren“ abwählen und exportieren

Vor jeder neuen Version `version/code` in `export_presets.cfg` erhöhen. **Den Schlüssel sicher aufbewahren und nicht veröffentlichen:** Updates lassen sich nur mit demselben Schlüssel über die installierte Version spielen.

## Prüfen

```sh
godot --headless --path . -s test/sim.gd -- 6 1 1        # KI gegen KI: Partien, Stufe Rot, Stufe Blau
godot --headless --path . -s test/balance.gd -- 0 1       # Fraktion 0 gegen 1 auf allen Karten
godot --headless --path . -s test/escape.gd                # Rückzug aus dem Kampf
godot --path . --resolution 1600x720 res://test/ui.tscn  # Bedienung mit künstlichen Berührungen
godot --path . res://test/perf.tscn                      # Rechenzeit einer Großschlacht
godot --path . --resolution 1600x720 res://test/shots.tscn -- fight bild.png   # Bildschirmfotos
```

## Lizenzen

Grafik, Töne und Musik sind für dieses Spiel erzeugt (`tools/`). Schriften: Chakra Petch und Orbitron (SIL OFL 1.1, Texte in `assets/fonts/`). Godot Engine: MIT.
