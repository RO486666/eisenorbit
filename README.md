# Eisenorbit

Offline-Weltraumstrategie für Android in Draufsicht. Eigene Werft ausbauen, Erz abbauen, Flotten in Formation führen, Sternsystem für Sternsystem erobern. Gebaut mit **Godot 4.7.2** (GDScript, Compatibility-Renderer für breite Geräteunterstützung).

## Spielaufbau

- **Feldzug:** Galaxiekarte mit 14 Systemen. Eroberte Systeme bringen jede Runde Credits für Flotte, Forschung und Verteidigung. Ohne Verbindung zur Hauptwelt kommt nur ein Viertel des Einkommens an. Der Gegner greift an, du verteidigst selbst oder lässt automatisch entscheiden.
- **Gefecht:** Echtzeit. Drohnen fördern Erz, die Werft baut Schiffe, Relaisstationen bringen Boni. Fällt eine Werft, ist das Gefecht entschieden.
- **Schnelles Gefecht:** drei Kartengrößen, drei Schwierigkeitsgrade.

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

## Ordner

```
data/            alle Spielwerte als .tres, im Godot-Inspektor änderbar
  ships/         8 Schiffstypen, Drohne, Werft
  upgrades/      6 Ausbauten der Werft
  abilities/     4 Kommandofähigkeiten
  sectors/       14 Sternsysteme mit Schlachtfeld
scripts/
  model/         Datenmodelle (ShipDef, WeaponDef, UpgradeDef, AbilityDef, SectorDef) und Catalog
  sim/           Gefechtslogik ohne Grafik: BattleSim, Unit, TeamState, Formation, AiCommander
  campaign/      Feldzug: Besitz, Nachschub, Forschung, Runden, Speichern
  view/          Darstellung: BattleView, SpriteBatch, FxPool, Shader
  ui/            HUD, Startbild, Galaxiekarte, Dialoge
  app/           Einstellungen, Spielstand, Ton
assets/          Atlas, Hintergrund, Schriften, Töne (aus tools/ erzeugt)
tools/           build_art.py, build_audio.py, build_apk.sh
test/            automatische Prüfungen
android/         Signaturschlüssel
```

## Datenmodelle

**ShipDef**: Klasse (`tier`), Reihe in der Formation, Baukosten, Bauzeit, Flottenlimit, nötige Werftstufe, Hülle, Schild, Tempo, Wendigkeit, Sichtweite, Ausweichchance, Waffenliste, optionaler Hangar.
**WeaponDef**: Art (Laser, Plasma, Flak, Rakete, Strahl), Schaden, Salve, Nachladezeit, Reichweite, Turmpositionen und Faktoren gegen kleine, mittlere, große Ziele und Stationen. Daraus entsteht das Kontersystem.
**UpgradeDef**: Kosten und Dauer je Stufe. Die Wirkung steht in `TeamState` und `BattleSim`.
**SectorDef**: Lage und Verbindungen auf der Galaxiekarte, Besitzer, Einkommen, Besonderheit, Verteidigung, dazu Größe, Erzfelder und Kontrollpunkte des Schlachtfelds.

Neue Schiffe: `.tres` anlegen, in `scripts/model/catalog.gd` eintragen, in `tools/build_art.py` als `b_<id>` und `r_<id>` zeichnen. Bauleiste, Feldzug und KI-Vorlieben sind auf acht Typen ausgelegt und müssen dann mitwachsen.

## KI-Schleife (`scripts/sim/ai_commander.gd`)

Alle 0,8 bis 2,6 Sekunden, je nach Schwierigkeit:

1. **Lage:** gesichtete Feinde zählen, deren Stärke und Mischung merken
2. **Wirtschaft:** Ausbau oder Schiff wählen, Schiffstypen gegen die gesehene Mischung gewichten
3. **Stoßtrupp:** kleine Schiffe nehmen Kontrollpunkte ein und jagen Drohnen
4. **Hauptflotte:** Sammeln, Angriff, Verteidigung, Rückzug
5. **Fähigkeiten** einsetzen, wenn sie sich lohnen (ab „Normal“)

Drei Charaktere: Schwarm, Linie, Belagerer. Die KI nutzt dieselben Befehle wie der Spieler und sieht nur, was ihre Sensoren sehen. Schwierigkeit ändert Einkommen, Denkpause und im Feldzug die Flottenstärke.

## Leistung

- Logik läuft mit festen 30 Schritten pro Sekunde, die Anzeige interpoliert auf 60 Bilder.
- Geschosse liegen in einem festen Feld mit 800 Plätzen, ohne Neuanlage im Gefecht.
- Alle Schiffe, Schüsse und Balken laufen über wenige `MultiMesh`-Aufrufe mit einem gemeinsamen Atlas.
- Partikel liegen in Ringpuffern (900 leuchtend, 260 Rauch) und werden im Shader animiert.
- Zielsuche und Sichtprüfung sind über mehrere Schritte verteilt.

## APK bauen

Voraussetzungen: Godot 4.7.2 mit Exportvorlagen, JDK 17 oder neuer, Android SDK mit `platform-tools` und `build-tools`.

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
godot --headless --path . -s test/campaign.gd -- 1       # ganzer Feldzug auf einer Stufe
godot --path . --resolution 1600x720 res://test/ui.tscn  # Bedienung mit künstlichen Berührungen
godot --path . res://test/perf.tscn                      # Rechenzeit einer Großschlacht
```

## Lizenzen

Grafik, Töne und Musik sind für dieses Spiel erzeugt (`tools/`). Schriften: Chakra Petch und Orbitron (SIL OFL 1.1, Texte in `assets/fonts/`). Godot Engine: MIT.
