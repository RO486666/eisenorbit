class_name Fog
extends RefCounted
## Kampfnebel: was die Seite des Spielers vom System kennt.
##
## Ein grobes Raster merkt sich je Feld, ob dort schon jemand war und wann zuletzt jemand hingesehen hat.
## Planeten und Werften gibt es für den Spieler erst, wenn er sie gefunden hat, und danach so, wie er sie
## zuletzt gesehen hat. Der Nebel gehört nur dem Spieler, die KI kennt die Karte.

const CELL := 100.0
const HOLD := 30             ## so viele Schritte gilt ein Feld nach dem letzten Blick noch als hell
const UNKNOWN := -9          ## Besitzer eines Planeten, den noch niemand gefunden hat

var off := false             ## Cheat: alles zu sehen
var cols := 0
var rows := 0
var stamp := PackedInt32Array()   ## Schritt des letzten Blicks, 0 heißt nie
var known := PackedByteArray()    ## je Feld zwei Bytes, 255 und schon erkundet (0 oder 255): so geht es als Bild an die Grafik
var owners := PackedInt32Array()  ## je Platz im System der zuletzt gesehene Besitzer
var bases := PackedByteArray()    ## je Mannschaft: Werft gefunden?
var rev := 0                 ## zählt hoch, wenn sich auf der Karte etwas ändert
var drawn := 0               ## und wenn neue Felder hell geworden sind

var _tick := 0
var _turn := 0


func setup(sim: BattleSim) -> void:
	cols = ceili(sim.size.x / CELL)
	rows = ceili(sim.size.y / CELL)
	stamp.resize(cols * rows)
	known.resize(cols * rows * 2)
	for i in cols * rows:
		known[i * 2] = 255
	owners.resize(sim.cells.size())
	owners.fill(UNKNOWN)
	bases.resize(sim.teams.size())
	_tick = sim.tick + HOLD
	for s: Array in sim.system.suns:   # Die Sonne sieht jeder.
		_learn(s[0], s[1] + 420.0)
	for t in sim.teams.size():
		if sim.teams[t].side == sim.eye:
			bases[t] = 1
	for cp in sim.points:
		if cp.owner >= 0 and sim.teams[cp.owner].side == sim.eye:
			_mark(cp.pos, BattleSim.PLANET_SIGHT)
	for u in sim.units:
		if u.side == sim.eye and u.alive:
			_mark(u.pos, u.def.sight)
	_look(sim, false)


## Deckt die ganze Karte auf, aber nicht, was gerade darauf passiert.
func reveal(sim: BattleSim) -> void:
	for i in cols * rows:
		known[i * 2 + 1] = 255
	for cp in sim.points:
		owners[cp.cell] = cp.owner
	bases.fill(1)
	rev += 1
	drawn += 1


## Eine alte Sternkarte: Der Umkreis ist bekannt, samt Planeten darin.
func chart(sim: BattleSim, p: Vector2, r: float) -> void:
	_learn(p, r)
	for cp in sim.points:
		if owners[cp.cell] == UNKNOWN and cp.pos.distance_to(p) < r:
			owners[cp.cell] = cp.owner
			_learn(cp.pos, cp.ring + 160.0)
			sim.ev(BattleSim.Ev.FOUND, cp.pos, cp.cell, cp.owner)
	rev += 1


func step(sim: BattleSim) -> void:
	_tick = sim.tick + HOLD
	var see: bool = sim.teams[sim.me].cheats.has("sicht")
	if see != off:
		off = see
		rev += 1
	if off:
		return
	var turn := sim.tick % 8
	for t in sim.teams.size() if sim.kern == null or not sim.kern.light(turn) else 0:
		if sim.teams[t].side != sim.eye:
			continue
		var list: Array = sim.team_units[t]
		for i in range(turn, list.size(), 8):   # jeder Schritt ein Achtel der Schiffe
			var u: Unit = list[i]
			if u.alive and u.warp <= 0.0 and u.home == null and u.building <= 0.0:
				_mark(u.pos, u.def.sight)
	if not sim.points.is_empty():
		_turn = (_turn + 1) % sim.points.size()
		var cp := sim.points[_turn]
		if cp.owner >= 0 and sim.teams[cp.owner].side == sim.eye:
			_mark(cp.pos, BattleSim.PLANET_SIGHT)
	if turn == 5:
		for b: Array in sim.probes:
			if b[2] == sim.eye and b[0] >= 0.0:
				_mark(b[1], b[3])
	if turn == 3:
		_look(sim, true)


## Sieht der Spieler diesen Ort gerade?
func clear(p: Vector2) -> bool:
	if off:
		return true
	var x := int(p.x / CELL)
	var y := int(p.y / CELL)
	return x >= 0 and y >= 0 and x < cols and y < rows and stamp[x + y * cols] > _tick - HOLD


## War dort schon einmal jemand?
func explored(p: Vector2) -> bool:
	if off:
		return true
	var x := clampi(int(p.x / CELL), 0, cols - 1)
	var y := clampi(int(p.y / CELL), 0, rows - 1)
	return known[(x + y * cols) * 2 + 1] != 0


## Kennt der Spieler diesen Planeten? Heimatwelten zählen mit.
func knows(sim: BattleSim, c: int) -> bool:
	return owner(sim, c) != UNKNOWN


## Wem gehört der Platz, soweit der Spieler weiß? UNKNOWN: Er weiß nicht einmal, dass es ihn gibt.
func owner(sim: BattleSim, c: int) -> int:
	if c < 0:   # wer keine Heimat hat
		return UNKNOWN
	if off:
		return sim.cell_owner(c)
	if sim.cells[c] != null:
		return owners[c]
	var t := sim.home.find(c)
	return sim.cell_owner(c) if t < 0 or bases[t] == 1 else UNKNOWN


## Planeten dieser Mannschaft, von denen der Spieler weiß.
func count(sim: BattleSim, t: int) -> int:
	if off or sim.teams[t].side == sim.eye:
		return sim.teams[t].held
	var n: int = bases[t]
	for o in owners:
		n += 1 if o == t else 0
	return n


func _mark(p: Vector2, r: float) -> void:
	_disc(p, r, true)


## Nur auf die Karte, ohne dass jemand hinsieht.
func _learn(p: Vector2, r: float) -> void:
	_disc(p, r, false)


func _disc(p: Vector2, r: float, look: bool) -> void:
	var cx := p.x / CELL - 0.5
	var cy := p.y / CELL - 0.5
	var rr := r / CELL
	var fresh := false
	for y in range(maxi(0, ceili(cy - rr)), mini(rows - 1, floori(cy + rr)) + 1):
		var w := sqrt(maxf(0.0, rr * rr - (y - cy) * (y - cy)))
		var row := y * cols
		for i in range(row + maxi(0, ceili(cx - w)), row + mini(cols - 1, floori(cx + w)) + 1):
			if look:
				stamp[i] = _tick
			if known[i * 2 + 1] == 0:
				known[i * 2 + 1] = 255
				fresh = true
	if fresh:
		drawn += 1


func _look(sim: BattleSim, tell: bool) -> void:
	for cp in sim.points:
		var have := owners[cp.cell]
		if have == cp.owner:
			continue
		var ours := cp.owner >= 0 and sim.teams[cp.owner].side == sim.eye or have >= 0 and sim.teams[have].side == sim.eye
		if ours or clear(cp.pos):
			owners[cp.cell] = cp.owner
			rev += 1
			if have == UNKNOWN:
				_learn(cp.pos, cp.ring + 160.0)   # sonst sähe man nur ein Stück von ihm
			if have == UNKNOWN and tell:
				sim.ev(BattleSim.Ev.FOUND, cp.pos, cp.cell, cp.owner)
	for t in sim.teams.size():
		var st := sim.teams[t].station
		if bases[t] == 0 and sim.teams[t].alive and st != null and clear(st.pos):
			bases[t] = 1
			st.seen |= 1 << sim.eye
			_learn(st.pos, 900.0)
			rev += 1
			if tell:
				sim.ev(BattleSim.Ev.FOUND, st.pos, -1, t)
