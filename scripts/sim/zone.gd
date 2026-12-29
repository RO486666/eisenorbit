class_name Zone
extends RefCounted
## Gelände: Nebel verbirgt Schiffe, Asteroiden bremsen große und schützen kleine.
## Ein Asteroidengürtel ist eine Kette solcher Kreise.

enum Kind { NEBULA, BELT }
const TITLES: Array[String] = ["Nebel", "Asteroidenfeld"]
const EFFECTS: Array[String] = ["Schiffe darin sieht man erst aus der Nähe", "bremst große Schiffe, kleine weichen besser aus"]

var kind := Kind.NEBULA
var pos := Vector2.ZERO
var r := 400.0
var r2 := 160000.0
var look := 0

func _init(k := 0, p := Vector2.ZERO, radius := 400.0, l := 0) -> void:
	kind = k as Kind
	pos = p
	r = radius
	r2 = r * r
	look = l
