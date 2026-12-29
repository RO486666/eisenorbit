class_name ShipDef
extends Resource
## Bauplan eines Schiffstyps. Alle Werte lassen sich im Godot-Inspektor ändern.

enum Tier { SMALL, MID, LARGE, STATION }
enum Role { WARSHIP, DRONE, STATION, TOWER, FREIGHT }
## Aufgabe einer Anlage: Geschütz, Schildgenerator, Minenfeld, Bergwerk, Ionenpfeiler, Segment der Dyson-Sphäre oder Vorposten.
enum Duty { GUN, SHIELD, MINES, DIG, WALL, DYSON, OUTPOST }

@export var id := ""
@export var title := ""
@export_multiline var hint := ""
## Name im Atlas. Schiffe bekommen ihn von Catalog.fleet(), Türme haben einen eigenen.
@export var sprite := ""
@export var role := Role.WARSHIP
@export var duty := Duty.GUN
@export var tier := Tier.SMALL
## Reihe in der Formation: 0 ganz vorn, 4 ganz hinten.
@export_range(0, 4) var row := 0

@export_group("Bau")
@export var cost := 100
@export var build_time := 6.0
@export var supply := 1
## Schiffe je Bauauftrag (Jäger kommen als Staffel).
@export var count := 1
## Rang 1..5, der durch eroberte Planeten frei wird, siehe MapDef.need().
@export var rank := 1
## Stufe des Labors, die es braucht. 0: keine Forschung nötig.
@export var lab := 0
## Megaschiff: braucht die Megawerft, und jede Seite hat höchstens eines.
@export var tempo := true          ## hat einen Reiseantrieb für lange Strecken
@export var mega := false

@export_group("Werte")
@export var hull := 100.0
@export var shield := 0.0
@export var speed := 100.0
@export var turn := 2.0
@export var length := 40.0
## Platz in der Formation und Trefferkreis.
@export var radius := 18.0
## Halbe Breite des Rumpfs, damit weichen sich Schiffe aus.
@export var beam := 9.0
@export var sight := 500.0
## Chance, einem normalen Schuss auszuweichen.
@export_range(0, 1) var evasion := 0.0
## Anteil der Hülle, der pro Sekunde nachwächst.
@export var regen := 0.0
## Repariert nebenbei Schiffe dicht daneben.
@export var mends := false
## Lädt Schilde der Nachbarn auf, Anteil pro Sekunde.
@export var aura := 0.0
## Unsichtbar für den Gegner, solange es nicht feuert.
@export var stealth := false
@export var weapons: Array[WeaponDef] = []

@export var modules: Array[ModuleDef] = []

@export_group("Hangar")
@export var wing: ShipDef
@export var wing_max := 0
@export var wing_interval := 12.0

## Größte Reichweite der Hauptwaffen.
func reach() -> float:
	var r := 0.0
	for w in weapons:
		if not w.secondary:
			r = maxf(r, w.reach)
	return r

## Abstand, den das Schiff im Kampf sucht: alle Hauptwaffen sollen treffen.
func fight_distance() -> float:
	var r := INF
	for w in weapons:
		if not w.secondary:
			r = minf(r, w.reach)
	return r * 0.88 if r < INF else 300.0

## Schaden pro Sekunde aller Waffen eines Bauauftrags.
func dps() -> float:
	var s := 0.0
	for w in weapons:
		s += w.damage * w.burst / (w.cooldown + w.burst_gap * (w.burst - 1))
	return s * count
