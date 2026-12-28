class_name MapDef
extends Resource
## Eine Gefechtskarte: ein Raster aus Quadranten. Die Werften stehen links und rechts
## in der mittleren Reihe, in jedem anderen Quadranten steht eine Relaisstation.

@export var id := ""
@export var title := ""
@export var size_name := "Mittel"
@export_multiline var about := ""
## Bestimmt Relaisarten, Erz, Nebel und Asteroiden: jede Karte sieht immer gleich aus.
@export var field_seed := 1
@export var cols := 5
@export var rows := 3
@export var cell := Vector2(1300, 950)
## Art der Relaisstation in der Mitte, siehe ControlPoint.Kind.
@export var center := 2
@export var ore_fields := 10
@export var ore_amount := 2600
## Paare von Nebeln (verbergen Schiffe) und Asteroidenfeldern (bremsen große Schiffe).
@export var nebulas := 1
@export var belts := 1
@export var planet := "terra"
## Lage des Planeten im Hintergrund, 0..1 über die Karte.
@export var planet_at := Vector2(0.5, 0.2)
@export var tint := Color.WHITE

func size() -> Vector2:
	return Vector2(cols * cell.x, rows * cell.y)

## Quadranten (samt Werft), die für einen Rang 1..5 nötig sind.
func need(rank: int) -> int:
	return roundi(1.0 + [0.0, 0.13, 0.25, 0.36, 0.47][clampi(rank, 1, 5) - 1] * cols * rows)
