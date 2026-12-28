class_name ShipDef
extends Resource
## Bauplan eines Schiffstyps. Alle Werte lassen sich im Godot-Inspektor ändern.

enum Tier { SMALL, MID, LARGE, STATION }
enum Role { WARSHIP, DRONE, STATION }

@export var id := ""
@export var title := ""
@export_multiline var hint := ""
@export var role := Role.WARSHIP
@export var tier := Tier.SMALL
## Reihe in der Formation: 0 ganz vorn, 4 ganz hinten.
@export_range(0, 4) var row := 0

@export_group("Bau")
@export var cost := 100
@export var build_time := 6.0
@export var supply := 1
## Schiffe je Bauauftrag (Jäger kommen als Staffel).
@export var count := 1
@export var yard_level := 1

@export_group("Werte")
@export var hull := 100.0
@export var shield := 0.0
@export var speed := 100.0
@export var turn := 2.0
@export var length := 40.0
@export var radius := 18.0
@export var sight := 500.0
## Chance, einem normalen Schuss auszuweichen.
@export_range(0, 1) var evasion := 0.0
@export var weapons: Array[WeaponDef] = []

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
