class_name ControlPoint
extends RefCounted
## Relaisstation eines Quadranten. Wer sie hält, dem gehört der Quadrant.

enum Kind { REFINERY, REACTOR, TURRET, DOCK }
const TITLES: Array[String] = ["Raffinerie", "Reaktor", "Geschützplattform", "Dock"]
const EFFECTS: Array[String] = ["+6 Erz/s", "+1 Erz/s, +0,8 Energie/s", "+1 Erz/s, schwere Geschütze", "+1 Erz/s, +8 Flottenlimit, repariert"]
const ORE := 1.0             ## Erz pro Sekunde für jeden verbundenen Quadranten
const ORE_REFINERY := 6.0
const RADIUS := 250.0

var kind := Kind.REFINERY
var cell := 0
var pos := Vector2.ZERO
var owner := -1
var linked := false       ## über eigene Quadranten mit der Werft verbunden
var fresh := false        ## eben erst eingenommen
var progress := 0.0       ## -1 = ganz bei Team 1, +1 = ganz bei Team 0
var presence := PackedFloat32Array([0.0, 0.0])
var contested := false
var cd := 0.0
var burst := 0
var target: Unit
