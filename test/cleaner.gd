extends AiCommander
## Ersatzspieler für die Säuberung: erkundet, baut die Werft auf und räumt Planet für Planet ab.

func _command() -> void:
	if order_t > 0.0:
		return
	order_t = 4.0
	var p := sim.swarm as Purge
	_scouts(p)
	var ts: TeamState = sim.teams[0]
	var crews: int = sim.team_units[0].filter(func(u: Unit) -> bool: return u.def.id == "builder").size()
	if p.base == null and crews + int(ts.pool[ts.pool.size() - 1]) < 1 and ts.queue.is_empty():
		sim.build(0, ts.ships.size() - 1)
	elif p.base == null and ts.ore > 1100.0 and ts.queue.is_empty():
		sim.build(0, 2)
	var all := _main().filter(func(u: Unit) -> bool: return u.def.id != "corvette" and u.def.id != "builder")
	if all.is_empty():
		return
	var mid := Vector2.ZERO
	for u in all:
		mid += u.pos / all.size()
	for u in sim.warships(1):   # Die Werft geht vor.
		if u.seen_by(0) and u.def.id != "spore" and u.pos.distance_to(sim.teams[0].station.pos) < 1500.0:
			sim.order_move(all, sim.teams[0].station.pos + (u.pos - sim.teams[0].station.pos).limit_length(450.0), Formation.Type.RANKS)
			return
	var best := Vector2.INF
	var bd := INF
	for cp in sim.points:
		if sim.fog.owner(sim, cp.cell) == 1 or (cp.site and p.base == null and sim.fog.knows(sim, cp.cell)):
			var d := cp.pos.distance_to(mid) * (0.2 if cp.site and p.base == null else 1.0)
			if d < bd:
				bd = d
				best = cp.pos + (mid - cp.pos).limit_length(cp.r + 70.0)
	if p.base == null and best == Vector2.INF:
		best = look(all[0], mid)
	elif best == Vector2.INF and not p.dead_heart and sim.fog.knows(sim, p.heart):
		best = sim.center_of(p.heart) + (mid - sim.center_of(p.heart)).limit_length(420.0)
	elif best == Vector2.INF:   # nur noch Sporen oder Unbekanntes
		best = look(all[0], mid)
		for id: int in p.spores:
			if sim.by_id.has(id):
				best = sim.by_id[id].pos
			break
	if p.base != null and _strength(all) < 9000.0 + 500.0 * sim.time / 60.0 and sim.teams[0].ore < 6000.0:
		best = sim.teams[0].station.pos + sim.teams[0].front * 500.0
	sim.order_move(all, sim.system.off_sun(best), Formation.Type.RANKS)


func _strength(list: Array) -> float:
	var s := 0.0
	for u: Unit in list:
		s += u.strength()
	return s


## Der nächste Fleck, an dem noch niemand war.
func look(u: Unit, from: Vector2) -> Vector2:
	var best := from
	var bd := INF
	for y in range(400, int(sim.size.y), 700):
		for x in range(400, int(sim.size.x), 700):
			var q := Vector2(x, y)
			if not sim.fog.explored(q) and sim.system.off_sun(q) == q:
				var d := q.distance_to(from) + ((u.id * 7919 + x * 3 + y) % 900)
				if d < bd:
					bd = d
					best = q
	return best


func _scouts(p: Purge) -> void:
	for u in sim.warships(0):
		if u.warp > 0.0:
			continue
		if u.def.id == "corvette" and (u.order == Unit.Order.IDLE or u.goal.distance_to(u.pos) < 60.0):
			sim.order_move([u] as Array[Unit], look(u, u.pos), Formation.Type.RANKS)
		elif u.def.id == "builder" and p.base == null:
			for cp in sim.points:
				if cp.site and sim.fog.knows(sim, cp.cell) and cp.owner != 1 and not sim._foe_near(0, cp.pos, 1000.0):
					var y := Purge.yard(sim, cp)
					if u.goal.distance_to(y) > 400.0:
						sim.order_move([u] as Array[Unit], y + (u.pos - y).limit_length(260.0), Formation.Type.RANKS)
					break


func _tricks() -> void:
	pass
