class_name Modules
## Schiffsmodule: Sonderfähigkeiten, die der Spieler auslöst oder die Mannschaft von selbst.
##
## Jedes Schiff führt in Unit.mod_cd und Unit.mod_on die Ladezeit und die Restdauer je Modul.
## Wo der Spieler die Automatik abgeschaltet hat, steht in TeamState.manual. Die Zahlen stehen in
## data/modules, was ein Modul bewirkt, steht hier.

const LOOK := 14             ## alle so viele Schritte überlegt die Mannschaft, ob es sich lohnt
const FUEL := 42.0           ## Sekunden im Kampf, bis ein Jäger zum Auftanken muss
const LAND := 2.2            ## Sekunden, bis ein gelandeter Jäger wieder starten kann
const PROBE_SPEED := 1500.0
const SHELLS := 0.36         ## Sekunden zwischen zwei Einschlägen des Orbitalschlags
const SHELL := 430.0         ## Schaden je Einschlag
const CHARGE := 1.6          ## Sekunden, die eine Lanze auflädt


## Platz dieses Moduls am Schiff, sonst -1.
static func slot(d: ShipDef, m: ModuleDef) -> int:
	return d.modules.find(m)


## Warum es gerade nicht geht. Leer heißt: bereit.
static func problem(sim: BattleSim, u: Unit, i: int) -> String:
	var m := u.def.modules[i]
	if not u.alive or u.warp > 0.0:
		return "Noch nicht da"
	if u.stun > sim.time:
		return "Vom Ionenstoß gelähmt"
	if u.mod_cd[i] > 0.0:
		return "%s lädt noch %d s" % [m.title, ceili(u.mod_cd[i])]
	match m.kind:
		ModuleDef.Kind.HANGAR:
			if u.bay <= 0 and u.wing_n <= 0:
				return "Die Jäger werden gerade betankt"
		ModuleDef.Kind.SALVO:
			if _prey(u, u.def.reach() + 60.0) == null:
				return "Kein Gegner in Reichweite"
		ModuleDef.Kind.TRACTOR:
			if _catch(sim, u, m) == null:
				return "Kein kleines oder mittleres Schiff in Reichweite"
	return ""


## Warum das Ziel nicht geht.
static func bad_spot(sim: BattleSim, u: Unit, i: int, at: Vector2) -> String:
	var m := u.def.modules[i]
	if at.distance_to(u.pos) > m.reach:
		return "Zu weit weg"
	if m.kind == ModuleDef.Kind.JUMP:
		return sim.warp_problem(u.team, at, u.def.radius)
	return ""


## Löst ein Modul aus. at nur für Module mit Ziel auf der Karte.
static func fire(sim: BattleSim, u: Unit, i: int, at := Vector2.INF) -> bool:
	if sim.winner >= 0 or problem(sim, u, i) != "":
		return false
	var m := u.def.modules[i]
	if m.aimed() and (at == Vector2.INF or bad_spot(sim, u, i, at) != ""):
		return false
	u.mod_on[i] = m.time
	u.mod_cd[i] = m.cooldown + m.time
	match m.kind:
		ModuleDef.Kind.HANGAR:
			u.mod_on[i] = 0.0
			if u.wing_n > 0:
				recall(sim, u)
			else:
				u.launching = u.bay
				u.wing_t = 0.0
		ModuleDef.Kind.PROBE:
			sim.probes.append([-at.distance_to(u.pos) / PROBE_SPEED, at, u.side, m.power, m.time, u.pos])
		ModuleDef.Kind.STRIKE:
			for k in int(m.power):
				var off := Vector2.ZERO if k == 0 else Vector2.from_angle(sim.rng.randf() * TAU) * sim.rng.randf_range(70.0, 190.0)
				sim.strikes.append([1.6 + k * SHELLS, at + off, u.team, SHELL])
			sim.ev(BattleSim.Ev.STRIKE_WARN, at, u.team)
		ModuleDef.Kind.SHIELD:
			for o in _around(sim, u, m.reach):
				if o.broke != Unit.Broke.SHIELD:
					o.shield = minf(o.shield_max, o.shield + o.shield_max * m.power)
		ModuleDef.Kind.TRACTOR:
			u.grip = _catch(sim, u, m)
			u.grip.held = 0.3   # gleich vergeben, damit ein zweiter Zerstörer ein anderes nimmt
		ModuleDef.Kind.EMP:
			for o: Unit in sim.foes[u.side]:
				if o.alive and o.warp <= 0.0 and o.def.role != ShipDef.Role.STATION and o.pos.distance_to(u.pos) - o.def.radius < m.reach:
					o.stun = sim.time + m.time * (0.5 if o.def.mega else 1.0)
					o.shield = maxf(0.0, o.shield - o.shield_max * m.power)
					o.shield_wait = 4.0
			u.reveal = 2.5
		ModuleDef.Kind.LANCE:
			u.aim = (at - u.pos).angle()
			u.reveal = m.time + 1.0
		ModuleDef.Kind.JUMP:
			var home := (at - u.pos).angle()
			sim.ev(BattleSim.Ev.LEAVE, u.pos, u.def.length, u.team, home if u.shown() else 99.0)
			sim._quit([u] as Array[Unit])
			sim._warp_to(u, at, home, 0.5)
			u.goal = at
			u.goal_rot = home
			u.order = Unit.Order.IDLE
			u.engage = true
			u.reveal = 0.0
			u.pace = INF
	sim.ev(BattleSim.Ev.MODULE, u.pos, m.kind, u.team, m.reach)
	return true


static func recall(sim: BattleSim, u: Unit) -> void:
	u.launching = 0
	for o: Unit in sim.team_units[u.team]:
		if o.home == u:
			o.fuel = 0.0


# ------------------------------------------------------------------ Befehle des Spielers

## Schiffe dieser Liste, die das Modul haben.
static func bearers(list: Array[Unit], m: ModuleDef) -> Array[Unit]:
	return list.filter(func(u: Unit) -> bool: return u.alive and u.mod_cd.size() == u.def.modules.size() and u.def.modules.has(m))


## Löst das Modul bei allen Schiffen der Liste aus. Liefert, bei wie vielen es geklappt hat.
static func use(sim: BattleSim, list: Array[Unit], m: ModuleDef) -> int:
	var n := 0
	for u in bearers(list, m):
		if m.kind == ModuleDef.Kind.COVER and u.covered > 0.0:
			continue
		if fire(sim, u, slot(u.def, m)):
			n += 1
			if m.kind == ModuleDef.Kind.COVER:   # eine Kuppel reicht für alle darunter
				for o in _around(sim, u, m.reach):
					o.covered = 0.3
	return n


## Bei wie vielen Schiffen es jetzt ginge.
static func ready(sim: BattleSim, list: Array[Unit], m: ModuleDef, at := Vector2.INF) -> int:
	if at != Vector2.INF:
		return takers(sim, list, m, at).size()
	return bearers(list, m).filter(func(u: Unit) -> bool: return problem(sim, u, slot(u.def, m)) == "").size()


## Wer das Modul an diesem Ort einsetzen würde: beim Sprung alle, sonst das nächste bereite Schiff.
static func takers(sim: BattleSim, list: Array[Unit], m: ModuleDef, at: Vector2) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in bearers(list, m):
		if problem(sim, u, slot(u.def, m)) == "" and u.pos.distance_to(at) <= m.reach:
			out.append(u)
	if m.kind != ModuleDef.Kind.JUMP and out.size() > 1:
		out.sort_custom(func(a: Unit, b: Unit) -> bool: return a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
		out.resize(1)
	return out


## Warum es an diesem Ort nicht geht, sonst leer.
static func why_not(sim: BattleSim, list: Array[Unit], m: ModuleDef, at: Vector2) -> String:
	var all := bearers(list, m)
	if all.is_empty():
		return "Kein Schiff mit diesem Modul"
	var go := takers(sim, all, m, at)
	if go.is_empty():
		for u in all:
			if problem(sim, u, slot(u.def, m)) == "":
				return "Zu weit weg"
		return problem(sim, all[0], slot(all[0].def, m))
	if m.kind == ModuleDef.Kind.JUMP:
		return bad_spot(sim, go[0], slot(go[0].def, m), at)
	return ""


## Setzt ein Modul mit Ziel ein. Springen mehrere, verteilen sie sich um den Ort.
static func use_at(sim: BattleSim, list: Array[Unit], m: ModuleDef, at: Vector2) -> int:
	if why_not(sim, list, m, at) != "":
		return 0
	var go := takers(sim, list, m, at)
	var n := 0
	var spots := Formation.plan(go, at, Vector2.from_angle(sim.move_facing(go, at)), Formation.Type.LINE) if go.size() > 1 else [[go[0], at]]
	for g: Array in spots:
		var u: Unit = g[0]
		for k in 9:   # ist der Platz schlecht, geht es ein Stück daneben
			var p: Vector2 = g[1] if k == 0 else g[1] + Vector2.from_angle(k * TAU / 8.0) * (u.def.radius * 2.0 + 60.0)
			if fire(sim, u, slot(u.def, m), p):
				n += 1
				break
	return n


# ------------------------------------------------------------------ Ablauf

## Ein Schritt für ein Schiff mit Modulen.
static func step(sim: BattleSim, u: Unit) -> void:
	var n := u.def.modules.size()
	if u.mod_cd.size() != n:   # aus einem älteren Spielstand
		u.mod_cd.resize(n)
		u.mod_on.resize(n)
		u.bay = maxi(0, u.def.wing_max - u.wing_n)
	var charge := sim.teams[u.team].charge if not sim.teams[u.team].cheats.has("module") else 40.0
	u.swift = 1.0
	u.rapid = 1.0
	u.armor = 0.0
	for i in n:
		var m := u.def.modules[i]
		if u.mod_cd[i] > 0.0:
			u.mod_cd[i] -= BattleSim.STEP * charge
		if u.mod_on[i] > 0.0:
			u.mod_on[i] -= BattleSim.STEP
			_act(sim, u, m, u.mod_on[i])
		if m.kind == ModuleDef.Kind.HANGAR:
			_hangar(sim, u)
	if (sim.tick + u.id) % LOOK == 0:
		for i in n:
			if u.mod_cd[i] <= 0.0 and not u.def.modules[i].aimed() and not sim.teams[u.team].manual.has(u.def.modules[i].id) and wants(sim, u, i):
				fire(sim, u, i)


## Was ein laufendes Modul in diesem Schritt tut.
static func _act(sim: BattleSim, u: Unit, m: ModuleDef, left: float) -> void:
	match m.kind:
		ModuleDef.Kind.BOOST:
			u.swift = m.power
			u.armor = m.armor
		ModuleDef.Kind.BARRAGE:
			u.rapid = m.power
		ModuleDef.Kind.SALVO:
			var gap := m.time / m.power
			if floori(left / gap) != floori((left + BattleSim.STEP) / gap):
				var t := _prey(u, u.def.reach() + 200.0)
				if t != null:
					var w := u.def.weapons[0]
					var at := w.mounts[floori(left / gap) % w.mounts.size()] * u.def.length
					sim._shoot(u.pos + at.rotated(u.rot), t, w, u.team, sim.teams[u.team].damage_factor() * u.skill(), u)
					u.reveal = 2.5
		ModuleDef.Kind.TRACTOR:
			var t := u.grip
			if t == null or not t.alive or t.warp > 0.0 or t.pos.distance_to(u.pos) > m.reach * 1.25:
				u.grip = null
			else:
				t.held = 0.2
				t.push += (u.pos - t.pos).limit_length(1.0) * 1.2
				if left <= 0.0:
					u.grip = null
		ModuleDef.Kind.COVER:
			if sim.tick % 5 == 0:
				for o in _around(sim, u, m.reach):
					o.covered = 0.3
		ModuleDef.Kind.LANCE:
			if left <= 0.0:
				u.aim = NAN
			elif left > m.time - CHARGE and absf(wrapf(u.aim - u.rot, -PI, PI)) > 0.03:
				u.mod_on[slot(u.def, m)] = minf(m.time, left + BattleSim.STEP)   # erst drehen, dann laden
			elif left < m.time - CHARGE and sim.tick % 5 == 0:
				_burn(sim, u, m)
		ModuleDef.Kind.REPAIR:
			if sim.tick % 10 == 0:
				for o in _around(sim, u, m.reach):
					o.hull = minf(o.hull_max, o.hull + o.hull_max * m.power / 3.0)


## Die Lanze brennt: Alles in ihrer Linie nimmt Schaden, nicht nur das Erste.
static func _burn(sim: BattleSim, u: Unit, m: ModuleDef) -> void:
	var dir := Vector2.from_angle(u.rot)
	var from := u.pos + dir * u.def.length * 0.45
	var hurt := m.power * 5.0 * BattleSim.STEP * sim.teams[u.team].damage_factor() * u.skill()
	for o: Unit in sim.foes[u.side].duplicate():
		if not o.alive or o.warp > 0.0:
			continue
		var q := o.pos - from
		var along := q.dot(dir)
		if along < 0.0 or along > m.reach + o.def.radius or absf(q.cross(dir)) > m.width + o.reach_own * 0.6:
			continue
		sim._damage(o, hurt * (0.5 if o.def.role == ShipDef.Role.STATION else 1.0), u.team, from, u)


## Startet Jäger in Dreiergruppen, tankt gelandete auf und baut verlorene nach.
static func _hangar(sim: BattleSim, u: Unit) -> void:
	if u.lost >> Unit.Part.HANGAR & 1:   # zerschossen: Es startet und landet nichts mehr nach
		return
	u.wing_t -= BattleSim.STEP
	if u.launching > 0:
		if u.wing_t > 0.0:
			return
		u.wing_t = 0.45
		var row := mini(3, u.launching)
		for k in row:
			var f := sim._add(u.def.wing, u.team, u.pos + Vector2.from_angle(u.rot + PI * 0.5) * (k - (row - 1) * 0.5) * 40.0, u.rot)
			f.home = u
			f.fuel = FUEL
			f.vel = Vector2.from_angle(u.rot) * 160.0
			u.wing_n += 1
			u.bay -= 1
		u.launching = u.launching - row if u.bay > 0 else 0
		if u.launching <= 0:
			u.wing_t = u.def.wing_interval / 3.0
		sim.ev(BattleSim.Ev.SPAWN, u.pos, u.team)
		return
	if u.wing_t > 0.0 or u.bay + u.wing_n >= u.def.wing_max:
		return
	u.bay += 1
	u.landed = maxi(0, u.landed - 1)
	u.wing_t = LAND if u.landed > 0 else u.def.wing_interval / 3.0


## Jäger ist wieder am Mutterschiff.
static func land(sim: BattleSim, f: Unit) -> void:
	if sim.echo:
		return
	if sim.link != null:
		sim.link.gone(f, -1)
	var u := f.home
	f.alive = false
	u.wing_n -= 1
	u.landed += 1
	u.wing_t = minf(u.wing_t, LAND)
	sim.ev(BattleSim.Ev.LAND, f.pos, f.team)


## Verwaiste Jäger suchen sich ein anderes Mutterschiff in der Nähe, sonst gehören sie zur Flotte.
static func adopt(sim: BattleSim, f: Unit) -> void:
	f.home = null
	var bd := 1800.0 * 1800.0
	for o: Unit in sim.team_units[f.team]:
		if o.def.wing != null and o.alive and o.warp <= 0.0 and o.bay + o.wing_n < o.def.wing_max + 3:
			var d := o.pos.distance_squared_to(f.pos)
			if d < bd:
				bd = d
				f.home = o
	if f.home != null:
		f.home.wing_n += 1


# ------------------------------------------------------------------ Automatik

## Lohnt es sich jetzt? So entscheidet die Mannschaft, beim Spieler wie bei der KI.
static func wants(sim: BattleSim, u: Unit, i: int) -> bool:
	if sim.teams[u.team].wit < 1.0 and sim.rng.randf() > sim.teams[u.team].wit:
		return false
	var m := u.def.modules[i]
	var t := u.target
	var far := t.pos.distance_to(u.pos) if t != null else INF
	match m.kind:
		ModuleDef.Kind.BOOST:
			if u.escaping():
				return true
			return t != null and t.def.speed > 0.0 and u.order != Unit.Order.HOLD and u.mission == null and far > u.def.reach() * 1.15 and far < u.def.reach() + 650.0
		ModuleDef.Kind.BARRAGE:
			return t != null and far < u.def.reach() and (t.def.tier > ShipDef.Tier.SMALL or u.def.tier == ShipDef.Tier.SMALL)
		ModuleDef.Kind.SALVO:
			return t != null and far < u.def.reach() and t.def.tier > ShipDef.Tier.SMALL
		ModuleDef.Kind.TRACTOR:
			var o := _catch(sim, u, m)
			return o != null and (o.escaping() or o.def.tier == ShipDef.Tier.MID)
		ModuleDef.Kind.SHIELD:
			var gap := 0.0
			for o in _around(sim, u, m.reach):
				if o.broke != Unit.Broke.SHIELD and o.shield_wait > 0.0:
					gap += minf(o.shield_max - o.shield, o.shield_max * m.power)
			return gap > u.shield_max * m.power * 0.9
		ModuleDef.Kind.COVER:
			if u.covered > 0.0:   # steht schon unter einer anderen Kuppel
				return false
			var hit := 0
			for o in _around(sim, u, m.reach):
				if o.shield_wait > 3.4:
					hit += 1 + o.def.tier
			return hit >= 4
		ModuleDef.Kind.REPAIR:
			var gap := 0.0
			for o in _around(sim, u, m.reach):
				gap += minf(o.hull_max - o.hull, o.hull_max * m.power * m.time)
			return gap > 500.0
		ModuleDef.Kind.EMP:
			var many := 0
			for o: Unit in sim.foes[u.side]:
				if o.def.role != ShipDef.Role.WARSHIP or not o.alive or o.stun > sim.time or not o.seen_by(u.side):
					continue
				if o.pos.distance_squared_to(u.pos) < m.reach * m.reach:
					many += o.def.supply
			return many >= 9
		ModuleDef.Kind.HANGAR:
			if u.wing_n > 0 or u.launching > 0 or u.bay < mini(3, u.def.wing_max) or u.order == Unit.Order.RETREAT:
				return false
			return t != null or _spots(sim, u, m.reach)
	return false


static func _spots(sim: BattleSim, u: Unit, r: float) -> bool:
	for o: Unit in sim.foes[u.side]:
		if o.seen >> u.side & 1 == 1 and o.alive and o.def.role != ShipDef.Role.DRONE and o.pos.distance_squared_to(u.pos) < r * r:
			return true
	return false


## Eigene Schiffe und Anlagen im Umkreis, das Schiff selbst eingeschlossen.
static func _around(sim: BattleSim, u: Unit, r: float) -> Array[Unit]:
	if sim.kern != null:
		return sim.kern.around(u, r)
	var out: Array[Unit] = []
	for o: Unit in sim.team_units[u.team]:
		if o.alive and o.warp <= 0.0 and o.def.role == ShipDef.Role.WARSHIP and o.pos.distance_squared_to(u.pos) < r * r:
			out.append(o)
	return out


static func _prey(u: Unit, r: float) -> Unit:
	for t: Unit in [u.target, u.target2]:
		if t != null and t.alive and t.seen_by(u.side) and t.pos.distance_to(u.pos) - t.def.radius < r:
			return t
	return null


## Lohnendstes Schiff für den Traktorstrahl: erst das Ziel, dann das stärkste in Reichweite.
static func _catch(sim: BattleSim, u: Unit, m: ModuleDef) -> Unit:
	var best: Unit = null
	var bs := 0.0
	for o: Unit in sim.foes[u.side]:
		if o.def.role != ShipDef.Role.WARSHIP or o.def.tier > ShipDef.Tier.MID or o.held > 0.0 or not o.alive or not o.seen_by(u.side):
			continue
		if o.pos.distance_squared_to(u.pos) > m.reach * m.reach:
			continue
		var s := o.strength() * (2.0 if o == u.target else 1.0) * (1.8 if o.escaping() else 1.0)
		if s > bs:
			bs = s
			best = o
	return best
