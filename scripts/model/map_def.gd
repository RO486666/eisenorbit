class_name MapDef
extends Resource
## Eine Gefechtskarte: ein Sonnensystem. Die Planeten liegen auf Umlaufbahnen,
## ganz außen links und rechts die Heimatwelten mit den Werften.

@export var id := ""
@export var title := ""
@export var size_name := "Mittel"
@export_multiline var about := ""
## Bestimmt Plätze, Planetenarten, Erz und Nebel: jede Karte sieht immer gleich aus.
@export var field_seed := 1
@export var extent := Vector2(6000, 3600)
## Planeten je Umlaufbahn von innen nach außen, immer gerade. Außen zählen die Heimatwelten mit.
@export var rings := PackedInt32Array([2, 6])
## Sonnenart: gelb, rot, blau, loch
@export var sun := "gelb"
@export var sun_size := 320.0
## Zwei Sonnen, dazwischen ein Planet.
@export var twin := false
@export var ore_fields := 10
@export var ore_amount := 2600
## Paare von Nebeln (verbergen Schiffe) und Asteroidenfeldern (bremsen große Schiffe).
@export var nebulas := 1
@export var belts := 1
@export var tint := Color.WHITE

func size() -> Vector2:
	return extent

func planets() -> int:
	var n := 1 if twin else 0
	for r in rings:
		n += r
	return n

## Planeten (samt Heimatwelt), die für einen Rang 1..5 nötig sind.
func need(rank: int) -> int:
	return roundi(1.0 + [0.0, 0.13, 0.25, 0.36, 0.47][clampi(rank, 1, 5) - 1] * planets())
