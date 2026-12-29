extends AiCommander
## Ersatzspieler für die Heimatverteidigung: baut Bergwerke, Geschütze, Ionenwälle und die Dyson-Sphäre, die Flotte steht dahinter.

var plan := []        ## was als Nächstes entsteht: [Bauplan, Ort] oder [Bauplan, Ort, Ort]
var sg: Siege
var bare := false
var turn := 0

func prepare() -> void:
	sg = sim.swarm
	var at := Siege.world(sim)
	var rocks := sim.rocks.duplicate()
	rocks.sort_custom(func(a: OreField, b: OreField) -> bool: return a.pos.distance_to(at) < b.pos.distance_to(at))
	var ways := [sim.system.front] if not sg.around else [sim.system.front, sim.system.front + PI, sim.system.front + PI * 0.5, sim.system.front - PI * 0.5]
	for i in 4:
		plan.append([5, rocks[i].pos])
	for w: float in ways:
		_bastion(at, w, 1650.0, 1)
	plan.append([3, at + Vector2.from_angle(sim.system.front + 0.8) * (Siege.PLANET + 120.0)])
	for i in range(4, 7):
		plan.append([5, rocks[i].pos])
	for w: float in ways:
		_bastion(at, w, 1650.0, 2)
	for i in Siege.PANELS:
		plan.append([7, sim.system.suns[0][0]])
	for w: float in ways:
		_bastion(at, w, 2300.0, 2)

func _bastion(at: Vector2, w: float, r: float, half: int) -> void:
	for k in ([0, 1, -1] if half == 1 else [2, -2]):
		plan.append([k & 1, at + Vector2.from_angle(w + k * 0.17) * (r - 260.0)])
	if not bare:
		for k in ([0, -1] if half == 1 else [1, -2]):
			plan.append([6, at + Vector2.from_angle(w + k * 0.28) * r, at + Vector2.from_angle(w + (k + 1) * 0.28) * r])

func _spend() -> void:
	var ts := sim.teams[team]
	# Was fehlt, kommt zuerst wieder dran, sonst im Wechsel mit Schiffen.
	if not plan.is_empty() and (sim.time < 60.0 or turn % 3 != 0):
		var e: Array = plan[0]
		var d: ShipDef = ts.towers[e[0]]
		if ts.ore >= d.cost * (2 if e.size() == 3 else 1):
			plan.pop_front()
			turn += 1
			var ok := sg.build_wall(sim, e[1], e[2]) > 0 if e.size() == 3 else sim.build_tower(team, e[0], e[1])
			if not ok and e.size() == 2:
				for i in 8:
					if sim.build_tower(team, e[0], e[1] + Vector2.from_angle(i) * 170.0):
						break
			return
		if sim.time < 90.0:
			return
	var had := ts.queue.size()
	super._spend()
	if ts.queue.size() > had:
		turn += 1

func _place_tower(_kind: int) -> void:
	pass

func _command() -> void:
	if order_t > 0.0:
		return
	order_t = 4.0
	var all := _main()
	if all.is_empty():
		return
	var at := Siege.world(sim)
	var near: Unit = null
	var bd := 2600.0
	for u in sim.warships(1):
		if u.pos.distance_to(at) < bd and u.seen_by(0):
			bd = u.pos.distance_to(at)
			near = u
	var post := at + sim.teams[0].front * 1250.0
	if near != null:
		post = at + (near.pos - at).normalized() * minf(bd, 1300.0 if not bare else 1700.0)
	sim.order_move(all, sim.system.off_sun(post), Formation.Type.RANKS)

func _raid() -> void:
	pass

func _tricks() -> void:
	pass
