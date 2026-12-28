class_name MapDef
extends Resource
## Eine Gefechtskarte: Größe, Erzfelder und Kontrollpunkte.

@export var id := ""
@export var title := ""
@export var size_name := "Mittel"
@export_multiline var about := ""
## Bestimmt die Lage der Asteroiden, jede Karte sieht dadurch immer gleich aus.
@export var field_seed := 1
@export var field_size := Vector2(4600, 2400)
@export var ore_fields := 8
@export var ore_amount := 2600
## Art der Kontrollpunkte von oben nach unten, siehe ControlPoint.Kind.
@export var points := PackedInt32Array([0, 1, 0])
@export var tint := Color.WHITE
