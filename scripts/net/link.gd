class_name Link
extends RefCounted
## Hält ein Gefecht auf mehreren Geräten gleich.
##
## Ein Gerät ist der Gastgeber, bei ihm läuft das echte Gefecht samt KI. Die anderen rechnen dasselbe
## Gefecht mit, damit alles flüssig aussieht. Je Schritt schickt der Gastgeber ein Paket: die Befehle aller
## Spieler, was entstanden und was zerstört ist, dazu reihum den genauen Zustand einiger Objekte. Damit
## gleicht sich aus, dass Handy und PC nicht aufs letzte Bit gleich rechnen: Nach gut einer Sekunde stimmt
## jedes Schiff wieder. Mitspieler schicken nur ihre Befehle.

const CYCLE := 30            ## in so vielen Schritten kommt jedes Objekt einmal dran
const LAG := 45              ## so viele Schritte läuft der Gastgeber höchstens voraus
const CUSHION := 3           ## so viele Pakete hält ein Mitspieler als Polster

## Befehle, die über die Leitung gehen: [Platz der Mannschaft, Platz der Schiffsliste], -1 heißt: gibt es nicht.
const CALLS := {"order_move": [-1, 0], "order_attack": [-1, 0], "order_hold": [-1, 0], "order_retreat": [-1, 0], "order_mission": [-1, 2], "deploy": [0, -1],
	"build_tower": [0, -1], "set_rally": [0, -1], "build": [0, -1], "cancel_build": [0, -1], "upgrade": [0, -1], "use_module": [-1, 0], "recall": [-1, 0],
	"enlist": [-1, 0], "option": [0, -1], "resign": [0, -1]}

var sim: BattleSim
var host := true
var mirror := Mirror.new()
var send := Callable()       ## Gastgeber: ein Paket an alle. Mitspieler: ein Befehl an den Gastgeber.
var lag := Callable()        ## Gastgeber: Schritt, bei dem der langsamste Mitspieler ist
var inbox: Array = []        ## Mitspieler: Pakete, die noch nicht dran waren
var stall := 0.0             ## so lange geht es schon nicht weiter
var repaint := false         ## Der Abgleich hat an den Planeten etwas geändert.
var size := 0                ## Einträge im letzten Paket, für Tests

var _calls: Array = []
var _born: Array = []
var _gone: Array = []
var _falls: Array = []
var _ring: Array = []        ## was in dieser Runde noch abzugleichen ist
var _quota := 1
var _winner := -1
var _now: Array = []


# ------------------------------------------------------------------ Befehle

func tell(what: StringName, args: Array) -> Variant:
	if host:
		_calls.append([what, mirror.pack(args)])
		return sim.callv(what, args)
	send.call([what, mirror.pack(args)])
	match what:   # Der Befehl wirkt erst, wenn er vom Gastgeber zurückkommt. Die Anzeige will gleich wissen, ob er klappt.
		&"build":
			return sim.can_build(args[0], args[1])
		&"cancel_build":
			return sim.teams[args[0]].queue.any(func(j: TeamState.Job) -> bool: return j.ship == args[1])
		&"build_tower":
			return sim.tower_problem(args[0], args[1], args[2]) == ""
		&"upgrade":
			return sim.can_upgrade(args[0], args[1])
		&"deploy":
			return not args[1].is_empty()
		&"order_mission":
			return true if args[1].why == "" else null
		&"use_module":
			return Modules.ready(sim, args[0], args[1], args[2])
		&"enlist", &"option":
			sim.callv(what, args)
	return null


## Gastgeber: Ein Mitspieler will etwas. Er darf nur seine eigenen Schiffe befehligen.
func order(team: int, call: Array) -> void:
	if call.size() != 2 or not CALLS.has(call[0]) or not call[1] is Array:
		return
	var args: Array = mirror.unpack(call[1])
	if not _ready_args(call[0], args):
		return
	var spec: Array = CALLS[call[0]]
	if spec[0] >= 0:
		args[spec[0]] = team
	if call[0] == &"order_mission":
		args[1].spots = args[1].spots.filter(func(s: Array) -> bool: return s[0].team == team)
		if args[1].spots.is_empty():
			return
	elif spec[1] >= 0:
		args[spec[1]] = args[spec[1]].filter(func(u: Unit) -> bool: return u.team == team)
		if args[spec[1]].is_empty():
			return
	tell(call[0], args)


## Macht aus übertragenen Listen wieder Schiffslisten. Falsch: Es ist niemand mehr da, der den Befehl ausführen könnte.
func _ready_args(what: StringName, args: Array) -> bool:
	if args.is_empty():
		return false
	if what == &"fire_module":
		return args[0] != null
	var at: int = CALLS[what][1]
	if at >= 0 and args.size() > at:
		var list: Array[Unit] = []
		for u: Variant in args[at]:
			if u is Unit and u.alive:
				list.append(u)
		args[at] = list
		if list.is_empty() and what != &"order_mission":
			return false
	if what == &"order_mission":
		args[1].spots = args[1].spots.filter(func(s: Array) -> bool: return s[0] is Unit and s[0].alive)
		return not args[1].spots.is_empty()
	return what != &"order_attack" or args[1] != null


# ------------------------------------------------------------------ Meldungen aus dem Gefecht (Gastgeber)

func born(u: Unit) -> void:
	_born.append(u)


func gone(u: Unit, by: int) -> void:
	if mirror.ids.has(u):
		_gone.append([mirror.ids[u], by])


func fell(t: int) -> void:
	_falls.append(t)


# ------------------------------------------------------------------ Takt

func may_step() -> bool:
	if host:
		return sim.tick - int(lag.call()) < LAG
	return not inbox.is_empty()


## So viel schneller oder langsamer läuft ein Mitspieler, damit sein Polster gleich dick bleibt.
func tempo() -> float:
	return 1.0 if host else 1.0 + clampf((inbox.size() - CUSHION) * 0.03, -0.08, 1.5)


func before() -> void:
	if host:
		return
	_now = inbox.pop_front()
	for c: Array in _now[1]:
		var args: Array = mirror.unpack(c[1])
		if _ready_args(c[0], args):
			sim.callv(c[0], args)


func after() -> void:
	if host:
		var p := _packet()
		send.call(p)
	else:
		_settle(_now)


func _packet() -> Array:
	var beat := sim.tick % 10 == 0 or sim.winner != _winner or not _falls.is_empty()
	_winner = sim.winner
	var fresh := PackedInt32Array()
	for u: Unit in _born:
		if u.alive:
			mirror.describe(u)
			fresh.append(mirror.ids[u])
	var list := PackedInt32Array()   # alle, die es gibt, die eben entstandenen eingeschlossen
	if sim.tick % CYCLE == 0:
		_new_round()
		for u in sim.units:
			if u.alive:
				mirror.pack(u)
				list.append(mirror.ids[u])
	if beat:
		mirror.describe(sim, true)
		for ts in sim.teams:
			mirror.describe(ts)
	for i in mini(_quota, _ring.size()):
		var o: Object = _ring.pop_back()
		if not (o is Unit and not o.alive):
			mirror.describe(o)
	var p := [sim.tick, _calls, _gone, _falls, mirror.flush(), fresh, list]
	size = p[4].size()
	_calls = []
	_gone = []
	_falls = []
	_born.clear()
	return p


func _new_round() -> void:
	var rest: Array = sim.points + sim.rocks + sim.fields + sim.missions
	for ts in sim.teams:
		rest.append_array(ts.queue)
		if ts.foreman != null:
			rest.append(ts.foreman)
	var keep := {}
	for o: Object in rest:
		keep[o] = true
	mirror.tidy(keep)
	rest.append_array(sim.units)
	_ring = rest
	_quota = ceili(rest.size() / float(CYCLE - 1))


## Mitspieler: nach dem eigenen Schritt der Abgleich mit dem Gastgeber.
func _settle(p: Array) -> void:
	sim.sure = true
	for k: Array in p[2]:
		var u: Unit = mirror.objs.get(k[0])
		if u == null or not u.alive:
			continue
		if k[1] >= 0:
			sim._kill(u, k[1])
		else:   # Jäger ist gelandet
			u.alive = false
			sim.ev(BattleSim.Ev.LAND, u.pos, u.team)
	for t: int in p[3]:
		if sim.teams[t].alive:
			sim._fall(sim.teams[t])
	sim.sure = false
	var owners := sim.points.map(func(cp: ControlPoint) -> int: return cp.owner)
	mirror.apply(p[4])
	repaint = repaint or owners != sim.points.map(func(cp: ControlPoint) -> int: return cp.owner)
	for nr: int in p[5]:
		_join(mirror.objs[nr])
	if not p[6].is_empty():
		var there := {}
		for nr: int in p[6]:
			there[nr] = true
			var u: Unit = mirror.objs.get(nr)
			if u != null and not sim.by_id.has(u.id):
				_join(u)
		for u in sim.units:
			if u.alive and not there.has(mirror.ids.get(u, -1)):
				u.alive = false
		mirror.tidy({})
	sim.tick = p[0]


func _join(u: Unit) -> void:
	if sim.by_id.has(u.id):
		return
	sim.enroll(u)
	u.warp_seen = u.side == sim.eye or sim.lit(sim.me, u.goal)


# ------------------------------------------------------------------ Einstieg

## Gastgeber: das ganze Gefecht für einen Mitspieler.
func picture(cfg: Dictionary) -> Array:
	return mirror.whole({"sim": sim, "cfg": cfg})


## Mitspieler: baut das Gefecht aus dem Bild des Gastgebers auf. Liefert die Einstellungen des Gefechts.
func build(pic: Array, team: int) -> Dictionary:
	host = false
	mirror.apply(pic[1])
	var root: Dictionary = mirror.unpack(pic[0])
	sim = root.sim
	var space := sim.system
	sim.map = root.cfg.map
	sim.rebuild()
	sim.system = space   # genau das des Gastgebers
	sim.link = self
	sim.echo = true
	sim._kern_asked = true
	sim.look_from(team)
	sim.units.assign(sim.units.filter(func(u: Variant) -> bool: return u != null))
	for list: Array in sim.team_units + sim.foes:
		list.assign(list.filter(func(u: Variant) -> bool: return u != null))
	for u in sim.units:
		u.seers.resize(sim.sides)
		u.prev_pos = u.pos
		u.warp_seen = u.side == sim.eye
		if u.def.role == ShipDef.Role.STATION:
			u.seen = -1 if u.side == sim.eye else ~(1 << sim.eye)
	sim.fog = Fog.new()
	sim._update_sight()
	sim.fog.setup(sim)
	return root.cfg
