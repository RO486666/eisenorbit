class_name ControlPoint
extends RefCounted
## Einnehmbare Relaisstation.

enum Kind { REFINERY, REACTOR, TURRET, DOCK }
const TITLES: Array[String] = ["Raffinerie", "Reaktor", "Geschützplattform", "Dock"]
const EFFECTS: Array[String] = ["+8 Erz/s", "+1,2 Energie/s", "schwere Türme", "+14 Flottenlimit, repariert"]
const RADIUS := 250.0

var kind := Kind.REFINERY
var pos := Vector2.ZERO
var owner := -1
var progress := 0.0       ## -1 = ganz bei Team 1, +1 = ganz bei Team 0
var presence := PackedFloat32Array([0.0, 0.0])
var contested := false
var cd := 0.0
var burst := 0
var target: Unit
