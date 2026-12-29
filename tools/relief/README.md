# Modelle und Himmel im Kinofilm-Look

Alle Schiffe, Stationen, Türme, Minen und Felsen entstehen hier aus Programmcode, danach auch Feuer, Nebel und Wolken.
Im Spiel zeichnet `scripts/view/hull.gdshader` daraus mit einem einzigen Aufruf beleuchtete Körper mit Schatten.

```
python3.13 -m venv v && v/bin/pip install bpy numpy scipy pillow OpenEXR
cat modelle.txt | T=1 xargs -P4 -n1 v/bin/python bake.py   # senkrecht von oben: Farbe, Höhe, Normale, Lichter (rund 40 Minuten)
v/bin/python pack.py                                       # assets/hull_a.png, assets/hull_b.png, scripts/view/hulls.gd
v/bin/python guns.py                                       # scripts/model/guns.gd
v/bin/python fire.py 0; v/bin/python fire.py 1; v/bin/python firepack.py   # assets/fire.webp
v/bin/python nebula.py; v/bin/python clouds.py             # assets/nebula.webp, stars_*.png, clouds.webp
```

Zwischenstände liegen in `/tmp/relief/`, mit der Umgebungsvariable `WERK` auch woanders (mit Schrägstrich am Ende).

- `models.py` beschreibt jedes Modell: `u_` Union (Speere), `d_` Dominat (Sicheln), `v_` Vael (Gleiter), `n_` Türme und Kleinteile, `r_` Felsen.
- `flotte.py` baut die Schiffe der drei Flotten (Maße in `MASS`), `ships.py` und `special.py` den Rest.
- `guns.py` verteilt die Waffen auf die Drehtürme und schreibt `scripts/model/guns.gd`, damit Schüsse dort herauskommen, wo die Rohre sind. Danach einmal `godot --headless --path . --import`.
- Drehtürme sind nicht auf den Rumpf gebacken: `ships.py` merkt sich nur ihre Plätze, die Türme selbst sind eigene Modelle (`n_turm0` Kugel, `n_turm1` bis `3` nach Zahl der Rohre). `pack.py` schreibt die Plätze nach `Hulls.TURRETS`, `HullBatch.sprite()` und `tools/kern/paint.cpp` setzen sie darauf und drehen sie zum Ziel.
- Von Hand geändert: `eigen/<name>.blend` ersetzt die Form dieses Modells (ein oder mehrere Körper, Bug nach +X, dieselben Materialien). Maßstab, Triebwerke und Turmplätze kommen weiter aus dem Code. Danach `bake.py <name>` und `pack.py`.
- `PROBEN=24` vor `bake.py` backt schnell und rauschig, zum Ausprobieren.
- `hull_a.png` enthält Farbe und im Alphakanal die Höhe, `hull_b.png` Normale, Lichter und Teamfläche.
- `sheet.py u` zeigt alle fertigen Union-Modelle nebeneinander.
- Ein neues Modell braucht seinen Namen in `modelle.txt` und bei neuer Reihenfolge ein höheres `LOOK` in `battle_view.gd`.
