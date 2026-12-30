# Eisenorbit – Bodenprobe für Windows

Bodenprobe.bat im Stammordner doppelklicken. Bei einer frischen Kopie die Standardversion Godot_v4.7.2-stable_win64.exe vorher unter build ablegen. Alternativ tools/boden/project.godot mit Godot 4.7.2 öffnen und F5 drücken. Die Szene verwendet den Compatibility-Renderer.

Nach dem ersten automatischen Schuss kannst du selbst testen.

- 1 wählt den Trupp, 2 den Panzer. Rechtsklick gibt das Bewegungsziel vor.
- Linksklick auf den Boden markiert das Ziel. F oder Leertaste feuert.
- WASD verschiebt die Kamera. Mit gedrücktem Mausrad drehen, durch Scrollen zoomen. R setzt die Kamera zurück.
- P oder Escape pausiert, F11 wechselt das Vollbild.
- Die Zahlenknöpfe wechseln zwischen 8, 100, 300, 600 und 1.000 Soldaten.

Die Masse testet ausschließlich die Darstellung. Es gibt noch keine Einzelwegfindung, Kollisionen oder Kampf-KI. Die FPS sind keine Prognose für fertige Gefechte.

Alle 3D-Modelle entstehen per Code in dieser Probe. Feuer und Ton stammen aus dem vorhandenen Eisenorbit-Ordner assets. Für den Test die Verzeichnisstruktur beibehalten.

Automatischer Grafiktest aus dem Stammordner mit Godot im Suchpfad

    godot --path tools/boden --disable-vsync -s probe.gd

Prüft Treffer, Anzahl der dargestellten Soldaten und Panzerbewegung. Die Bilder probe.png und masse.png liegen danach unter user:// im Godot-Benutzerdatenordner der Bodenprobe.

## PC-Gefecht – Brückenkopf

Bodengefecht.bat startet die eigene Szene gefecht.tscn. Der bisherige Grafiktest bleibt unter Bodenprobe.bat verfügbar.

Halte C mit Infanterie. Zehn Sekunden Vorsprung gewinnen, bei beidseitiger Besetzung stoppt der Fortschritt. Der Verlust beider eigenen Trupps beendet die Runde.

1 Schützen, 2 MG, 3 Panzer. Rechtsklick bewegt. Ziele auf die Mitte einer Mauer, um die Platzvorschau zu sehen. MG-Feuer verlangsamt und schwächt Trupps. E baut im Stand eine von zwei festen Stellungen, Beschuss kann den Bau unterbrechen. G und Linksklick werfen eine Granate bis 16 m weit. F und Linksklick feuern die Kanone ab 7 m. Explosionen treffen auch Verbündete. P pausiert, R setzt die Kamera zurück, N startet neu.

Die erste Testkarte verwendet Truppbewegung ohne individuelle Wegfindung, feste KI-Vorstöße und einen unverwundbaren Unterstützungspanzer. Freie Grabenlinien und Fahrzeugschäden sind noch offen.

    godot --path tools/boden -s gefecht_test.gd
