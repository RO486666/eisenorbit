# Bilder der Oberfläche

Alles hier wird gerechnet, nichts ist von Hand gemalt. Python 3.13 mit `pip install bpy numpy scipy pillow`.

| Skript | macht |
|---|---|
| `plates.py` | `assets/ui.png`: sechs Platten (Glas, Stahl, gedrückter Stahl, helle Taste, Leuchtrand, Rille). `Kit.plate()` zeichnet sie in neun Teilen |
| `poster.py u` und `finish.py u` | `assets/fleet_u.webp`: Flotte einer Fraktion (`u`, `d`, `v`, `s` für den Schwarm) fürs Startbild, die Plakate und das Ergebnis, aus den Modellen in `tools/relief/` |
| `logo.py BarlowCondensed-Bold.ttf` | `assets/logo.webp`: der Schriftzug |

**Regeln für neue Teile:** Was nur anzeigt, liegt auf Glas (`Kit.glass`). Was man drücken kann, ist eine Stahltaste (`Kit.key`). Eislicht heißt gewählt, Bernstein heißt hier geht es weiter oder tippe jetzt auf die Karte, Grün heißt läuft, Rot heißt Gegner oder Gefahr. Je Seite höchstens eine helle Taste (`UiButton.lamp`). Im Gefecht lieber etwas zum Aufklappen als noch einen Knopf.
