class_name ControlPoint
extends RefCounted
## Eroberbarer Planet. Wer ihn hält, dem gehört das Gebiet ringsum.

enum Kind { REFINERY, REACTOR, TURRET, DOCK }
const TITLES: Array[String] = ["Erzwelt", "Energiewelt", "Festungswelt", "Werftwelt"]
const EFFECTS: Array[String] = ["+6 Erz/s", "+1 Erz/s, +0,8 Energie/s", "+1 Erz/s, schwere Geschütze", "+1 Erz/s, +8 Flottenlimit, repariert"]
const ORE := 1.0             ## Erz pro Sekunde für jeden verbundenen Planeten
const ORE_REFINERY := 6.0
## Aussehen je Art, siehe assets/world_*.webp
const LOOKS: Array = [["lava", "rust"], ["gas", "storm"], ["moon", "ice"], ["terra", "ocean", "city"]]
const SIZES := {"lava": 165.0, "rust": 175.0, "gas": 240.0, "storm": 225.0, "moon": 150.0, "ice": 170.0, "terra": 185.0, "ocean": 190.0, "city": 180.0}

var kind := Kind.REFINERY
var cell := 0
var pos := Vector2.ZERO
var name := ""
var look := "lava"
var r := 180.0            ## Radius des Planeten
var ring := 310.0         ## so nah müssen Schiffe zum Erobern heran
var owner := -1
var linked := false       ## über eigene Planeten mit der Werft verbunden
var fresh := false        ## eben erst eingenommen
var progress := 0.0       ## -1 = ganz bei Team 1, +1 = ganz bei Team 0
var presence := PackedFloat32Array([0.0, 0.0])
var contested := false
var cd := 0.0
var burst := 0
var target: Unit

## Satelliten kreisen um eroberte Planeten, Festungswelten haben mehr davon.
func satellites() -> int:
	return 0 if owner < 0 else (4 if kind == Kind.TURRET else 2)

func satellite(k: int, time: float) -> Vector2:
	return pos + Vector2.from_angle(time * 0.12 + cell + k * TAU / satellites()) * (r + 62.0)
