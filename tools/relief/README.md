# Modelle und Himmel im Kinofilm-Look

Alle Schiffe, Stationen, Türme, Minen und Felsen entstehen hier aus Programmcode, danach auch Feuer, Nebel und Wolken.
Im Spiel zeichnet `scripts/view/hull.gdshader` daraus mit einem einzigen Aufruf beleuchtete Körper mit Schatten.

```
python3.13 -m venv v && v/bin/pip install bpy numpy scipy pillow OpenEXR
cat modelle.txt | T=1 xargs -P4 -n1 v/bin/python bake.py   # senkrecht von oben: Farbe, Höhe, Normale, Lichter (rund 40 Minuten)
v/bin/python pack.py                                       # assets/hull_a.png, assets/hull_b.png, scripts/view/hulls.gd
v/bin/python fire.py 0; v/bin/python fire.py 1; v/bin/python firepack.py   # assets/fire.webp
v/bin/python nebula.py; v/bin/python clouds.py             # assets/nebula.webp, stars_*.png, clouds.webp
```

Zwischenstände liegen in `/tmp/relief/`, mit der Umgebungsvariable `WERK` auch woanders (mit Schrägstrich am Ende).

- `models.py` beschreibt jedes Modell: `u_` Union (Speere), `d_` Dominat (Sicheln), `v_` Vael (Gleiter), `n_` Türme und Kleinteile, `r_` Felsen.
- `hull_a.png` enthält Farbe und im Alphakanal die Höhe, `hull_b.png` Normale, Lichter und Teamfläche.
- `sheet.py u` zeigt alle fertigen Union-Modelle nebeneinander.
- Ein neues Modell braucht seinen Namen in `modelle.txt` und bei neuer Reihenfolge ein höheres `LOOK` in `battle_view.gd`.
