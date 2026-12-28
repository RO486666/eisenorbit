class_name SectorDef
extends Resource
## Ein Sternsystem der Galaxiekarte samt Aufbau des Schlachtfelds.

enum Bonus { NONE, MINE, SHIPYARD, RESEARCH, FORTRESS }

@export var id := ""
@export var title := ""
## Lage auf der Galaxiekarte, 0..1.
@export var place := Vector2.ZERO
@export var links := PackedStringArray()
## 0 = Spieler, 1 = Gegner, -1 = frei (von Piraten besetzt).
@export var start_owner := -1
@export var capital := false
@export var income := 100
@export var bonus := Bonus.NONE
@export var defense := 1

@export_group("Schlachtfeld")
@export var field_seed := 1
@export var field_size := Vector2(4600, 2400)
@export var ore_fields := 8
@export var ore_amount := 2600
## Art der Kontrollpunkte, siehe ControlPoint.Kind.
@export var points := PackedInt32Array([0, 1, 0])
@export var tint := Color.WHITE
