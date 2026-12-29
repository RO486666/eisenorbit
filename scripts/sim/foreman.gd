class_name Foreman
extends RefCounted
## Auto-Bau: setzt Anlagen von selbst, damit der Spieler kämpfen kann. Der Spieler wählt, welche.
##
## Jede Sorte hat ein Soll, das mit der Zeit wächst. Gebaut wird, was am weitesten zurückliegt. Verlorenes
## kommt so von selbst wieder dran, und was der Spieler setzt, zählt mit.

const PAUSE := 1.0           ## Sekunden zwischen zwei Überlegungen
const SITES := 3             ## mehr entsteht nie zugleich
const PATIENCE := 25.0       ## so lange spart er auf das Wichtigste, dann nimmt er etwas Günstigeres

var on := false
var skip := {}               ## Kennungen der Anlagen, die er nicht bauen soll
var team := 0
var saving := 0.0
var built := 0

var _t := 0.0


func step(sim: BattleSim) -> void:
	if not on or sim.winner >= 0:
		return
	_t -= BattleSim.STEP
	if _t > 0.0:
		return
	_t = PAUSE
	var ts := sim.teams[team]
	var have := {}
	var busy := 0
	for u: Unit in sim.team_units[team]:
		if u.def.role == ShipDef.Role.TOWER and u.alive:
			have[u.def.id] = have.get(u.def.id, 0) + 1
			busy += 1 if u.building > 0.0 else 0
	if busy >= SITES:
		return
	var mines := 0
	for f in sim.fields:
		mines += 1 if f.team == team else 0
	var wants := []
	for i in ts.towers.size():
		var d := ts.towers[i]
		if skip.has(d.id):
			continue
		var n: int = mines if d.duty == ShipDef.Duty.MINES else have.get(d.id, 0)
		var goal := _goal(sim, i)
		if n < goal[0]:
			wants.append([(n + 1.0) / goal[0] * goal[1], i])
	wants.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var first := true
	for w: Array in wants:
		var d := ts.towers[w[1]]
		if ts.ore < d.cost * 1.1 + 80.0:
			if first:
				saving += PAUSE
			first = false
			if saving < PATIENCE:   # auf das Wichtigste warten
				return
			continue
		if _raise(sim, w[1]):
			built += 1
			saving = 0.0
			return


## Soll und Gewicht einer Sorte. Kleineres Gewicht kommt früher.
func _goal(sim: BattleSim, i: int) -> Array:
	var ts := sim.teams[team]
	var d := ts.towers[i]
	if not ts.flat:
		var own := 1 + ts.sectors
		match d.duty:
			ShipDef.Duty.DIG:
				return [mini(14, own * 3), 0.5]
			ShipDef.Duty.SHIELD:
				return [own, 0.9]
			ShipDef.Duty.MINES:
				return [mini(6, own), 1.4]
		return [ceili(own * [1.0, 1.5, 0.5][mini(i, 2)]), [0.8, 0.85, 1.3][mini(i, 2)]]
	var sg := sim.swarm as Siege
	var w := sg.wave
	var wide := 2 if sg.around else 1
	match d.duty:
		ShipDef.Duty.DIG:
			return [12, 0.45]
		ShipDef.Duty.SHIELD:
			return [1 + sim.points.size(), 0.9]
		ShipDef.Duty.MINES:
			return [2 + w / 2, 1.6]
		ShipDef.Duty.WALL:
			return [(4 + mini(w, 6)) * wide, 0.8]
		ShipDef.Duty.DYSON:
			return [Siege.PANELS, 1.3]
		ShipDef.Duty.OUTPOST:
			return [1 if w < 3 else 2, 1.1]
	return [([3, 3, 1][mini(i, 2)] + [w, w, w / 2][mini(i, 2)]) * wide, [0.8, 0.9, 1.2][mini(i, 2)]]


func _raise(sim: BattleSim, i: int) -> bool:
	for p in _spots(sim, i):
		if sim.build_tower(team, i, p):
			return true
	return false


## Mögliche Plätze, die besten zuerst.
func _spots(sim: BattleSim, i: int) -> PackedVector2Array:
	var ts := sim.teams[team]
	var duty := ts.towers[i].duty
	var home := ts.station.pos
	var out := PackedVector2Array()
	if duty == ShipDef.Duty.DIG:
		var free := sim.free_rocks(team)
		free.sort_custom(func(a: OreField, b: OreField) -> bool: return a.pos.distance_squared_to(home) < b.pos.distance_squared_to(home))
		for f in free.slice(0, 8):
			out.append(f.pos)
		return out
	if not ts.flat:
		return _border(sim, i, duty, home)
	if duty == ShipDef.Duty.DYSON:
		out.append(sim.system.suns[0][0])
		return out
	var at := Siege.world(sim)
	if duty == ShipDef.Duty.SHIELD:
		for k in 6:
			out.append(at + Vector2.from_angle(sim.system.front + 0.8 + k * 0.5) * (Siege.PLANET + 130.0))
		for cp in sim.points:
			for k in 6:
				out.append(cp.pos + Vector2.from_angle(k * TAU / 6.0) * (cp.r + 100.0))
		return out
	var ways := [0.0]
	if (sim.swarm as Siege).around:
		ways = [0.0, PI, PI * 0.5, -PI * 0.5]
	var gun := mini(i, 2)
	for ring in 3:
		for k in 9:
			var turn := (k + 1) / 2 * (1 if k % 2 == 1 else -1)
			for w: float in ways:
				var a := sim.system.front + w
				match duty:
					ShipDef.Duty.WALL:
						if ring == 0:
							_post(sim, out, at + Vector2.from_angle(a + turn * 0.255) * 1820.0)
					ShipDef.Duty.MINES:
						out.append(at + Vector2.from_angle(a + turn * 0.20) * (2230.0 + ring * 330.0))
					ShipDef.Duty.OUTPOST:
						if ring == 0 and k < 6:
							out.append(at + Vector2.from_angle(a + (0.62 + k / 2 * 0.25) * (1 if k % 2 == 0 else -1)) * 2700.0)
					_:
						out.append(at + Vector2.from_angle(a + (turn + [0.0, 0.5, 0.25][gun]) * 0.17) * ([1560.0, 1390.0, 1200.0][gun] + ring * 480.0))
	return out


## Ein Pfeiler nur dort, wo noch keiner in der Nähe steht.
func _post(sim: BattleSim, out: PackedVector2Array, p: Vector2) -> void:
	for u: Unit in sim.team_units[team]:
		if u.def.duty == ShipDef.Duty.WALL and u.pos.distance_squared_to(p) < 260.0 * 260.0:
			return
	out.append(p)


## Gefecht: an den eigenen Planeten, zum Gegner hin. Die am schlechtesten geschützten zuerst.
func _border(sim: BattleSim, i: int, duty: ShipDef.Duty, home: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var foe := home + sim.teams[team].front * 4000.0
	var cells := []
	for cp in sim.points:
		if cp.owner == team and cp.linked:
			cells.append([sim.towers_in(team, cp.cell), cp.pos.distance_to(foe), cp.pos, cp.r + (90.0 if duty != ShipDef.Duty.MINES else 330.0)])
	if duty != ShipDef.Duty.SHIELD:
		cells.append([sim.towers_in(team, sim.cell_at(home)), home.distance_to(foe), home, 460.0 if duty != ShipDef.Duty.MINES else 760.0])
	cells.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for c: Array in cells:
		var dir: float = (foe - c[2]).angle()
		for k in 9:
			out.append(c[2] + Vector2.from_angle(dir + (k + 1) / 2 * (0.42 if k % 2 == 1 else -0.42) + i * 0.14) * (c[3] + (k % 3) * 45.0))
	return out
