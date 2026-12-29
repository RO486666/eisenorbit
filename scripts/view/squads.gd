class_name Squads
extends RefCounted
## Verbände des Spielers: bis zu sechs feste Gruppen, die sich mit einem Tipp auswählen lassen.
## Die Nummer steht in Unit.group (1..MAX, 0 = frei) und wird damit auch eingefroren.

const MAX := 6
const TINT: Array[Color] = [Color("ffd35a"), Color("b99bff"), Color("5cf2c0"), Color("ff9ad0"), Color("8fd6ff"), Color("ffa866")]

class Info:
	var n := 0                ## Schiffe
	var pos := Vector2.ZERO   ## Mitte
	var top := 0.0            ## oberster Rand, dort steht das Schildchen
	var lead: ShipDef         ## größtes Schiff
	var life := 0.0           ## Hülle und Schild, 0..1
	var picked := 0           ## davon ausgewählt
	var hot := false          ## wird gerade beschossen
	var job := -1             ## Dauerauftrag, siehe Mission.Kind

var infos: Array[Info] = []


func _init() -> void:
	for i in MAX:
		infos.append(Info.new())


## Einmal je Bild: Lage aller Verbände.
func scan(sim: BattleSim) -> void:
	for f in infos:
		f.n = 0
		f.pos = Vector2.ZERO
		f.top = INF
		f.lead = null
		f.life = 0.0
		f.picked = 0
		f.hot = false
		f.job = -1
	if sim.kern != null:
		var all: Array = sim.kern.tally(MAX)
		for i in MAX:
			var a: Array = all[i]
			if not a.is_empty():
				var f := infos[i]
				f.n = a[0]
				f.pos = a[1] / a[0]
				f.top = a[2]
				f.lead = a[3]
				f.life = a[4] / a[0]
				f.picked = a[5]
				f.job = a[6].kind if a[6] != null else -1
				f.hot = a[7]
		return
	for u: Unit in sim.team_units[0]:
		if u.group < 1 or u.group > MAX or not u.alive:
			continue
		var f := infos[u.group - 1]
		f.n += 1
		f.pos += u.pos
		f.top = minf(f.top, u.pos.y - u.def.radius)
		if f.lead == null or u.def.length > f.lead.length:
			f.lead = u.def
		f.life += (u.hull + u.shield) / (u.hull_max + u.shield_max)
		if u.selected:
			f.picked += 1
		if u.mission != null:
			f.job = u.mission.kind
		if u.flash > 0.0 or u.shield_wait > 2.5:
			f.hot = true
	for f in infos:
		if f.n > 0:
			f.pos /= f.n
			f.life /= f.n


static func members(sim: BattleSim, i: int) -> Array[Unit]:
	return sim.warships(0).filter(func(u: Unit) -> bool: return u.group == i + 1)


## Welcher Verband genau diese Schiffe umfasst, sonst -1.
static func exactly(sim: BattleSim, list: Array[Unit]) -> int:
	if list.is_empty() or list[0].group < 1:
		return -1
	var g := list[0].group
	for u in list:
		if u.group != g:
			return -1
	return g - 1 if members(sim, g - 1).size() == list.size() else -1


## Nummer, die ein neuer Verband aus der Auswahl bekäme. -1: nichts zu tun oder alles belegt.
static func free_for(sim: BattleSim, list: Array[Unit]) -> int:
	if list.is_empty() or exactly(sim, list) >= 0:
		return -1
	var used := PackedInt32Array()
	used.resize(MAX + 1)
	for u in sim.warships(0):
		if not u.selected:   # Verbände, die ganz im neuen aufgehen, geben ihre Nummer frei
			used[u.group] += 1
	for i in MAX:
		if used[i + 1] == 0:
			return i
	return -1


static func assign(list: Array[Unit], i: int) -> void:
	for u in list:
		u.group = i + 1
