class_name ControlPoint
extends RefCounted
## Eroberbarer Planet. Wer ihn hält, dem gehört das Gebiet ringsum.

enum Kind { REFINERY, REACTOR, TURRET, DOCK }
const TITLES: Array[String] = ["Erzwelt", "Energiewelt", "Festungswelt", "Werftwelt"]
const EFFECTS: Array[String] = ["+9 Erz/s", "+2 Erz/s, Schilde laden 15 % schneller", "+2 Erz/s, schwere Geschütze", "+2 Erz/s, +10 Flottenlimit, repariert"]
const ORE := 2.0             ## Erz pro Sekunde für jeden verbundenen Planeten
const ORE_REFINERY := 9.0
const ORE_DIG := 4.0         ## je Bergwerk
## Aussehen je Art, siehe assets/world_*.webp
const LOOKS: Array = [["lava", "rust"], ["gas", "storm"], ["moon", "ice"], ["terra", "ocean", "city"]]
const SIZES := {"lava": 200.0, "rust": 215.0, "gas": 290.0, "storm": 275.0, "moon": 180.0, "ice": 205.0, "terra": 230.0, "ocean": 235.0, "city": 220.0, "jungle": 230.0, "ash": 210.0}

var kind := Kind.REFINERY
var cell := 0
var pos := Vector2.ZERO
var name := ""
var look := "lava"
var r := 220.0            ## Radius des Planeten
var ring := 370.0         ## so nah müssen Schiffe zum Erobern heran
var owner := -1
var linked := false       ## über eigene Planeten mit der Werft verbunden
var fresh := false        ## eben erst eingenommen
var by := -1              ## Mannschaft, die ihn gerade einnimmt oder hält
var progress := 0.0       ## wie weit sie ist, 1 heißt: ganz erobert
var presence := PackedFloat32Array()   ## Stärke je Mannschaft im Ring
var contested := false
var dome := false         ## Ein Generator schirmt den Planeten ab, er ist nicht zu erobern.
var eaten := 0.0          ## so viel hat der Schwarm schon gefressen
var dead := false         ## ganz leer gefressen, niemand kann ihn mehr nutzen
var site := false         ## Säuberung: Hier schwebt eine alte Station, aus der eine Werft werden kann.
var works := 0.0          ## wie weit die Bautrupps damit sind
var hives := 0            ## Säuberung: Brutstöcke, solange welche leben, ist er nicht zu nehmen
var guard := -1           ## Gefecht mit Bodenkampf: Wessen Truppen stehen unten? Erst wer sie schlägt, darf hier bauen.
var cd := 0.0
var burst := 0
var target: Unit

## Satelliten kreisen um eroberte Planeten, Festungswelten haben mehr davon.
func satellites() -> int:
	return 0 if owner < 0 else (4 if kind == Kind.TURRET else 2)

func satellite(k: int, time: float) -> Vector2:
	return pos + Vector2.from_angle(time * 0.12 + cell + k * TAU / satellites()) * (r + 62.0)
