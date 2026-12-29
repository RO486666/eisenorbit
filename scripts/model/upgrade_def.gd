class_name UpgradeDef
extends Resource
## Ausbau der Station. costs[i] und times[i] gelten für den Schritt von Stufe i+1 auf i+2.

@export var id := ""
@export var title := ""
@export var effect := ""
@export var icon := ""
@export var costs := PackedInt32Array()
@export var times := PackedFloat32Array()
## Rang, den der Schritt braucht. Leer: keiner.
@export var ranks := PackedInt32Array()
## Stufe des Labors, die er braucht.
@export var lab := 0

func max_level() -> int:
	return costs.size() + 1
