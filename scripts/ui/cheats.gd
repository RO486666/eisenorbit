class_name Cheats
extends Control
## Testmenü im Gefecht: schaltet Regeln ab und ruft Flotten herbei. Nur zum Ausprobieren gedacht,
## fliegt vor der fertigen Fassung wieder raus. Solche Gefechte zählen nicht für die Bilanz.

const RULES := [["erz", "Erz ohne Ende"], ["bau", "Sofort fertig"], ["limit", "Kein Flottenlimit"], ["schutz", "Unverwundbar"],
	["sicht", "Alles sehen"], ["ruhe", "Gegner schläft"], ["module", "Module sofort bereit"]]
const FLEET := [3, 3, 4, 1, 3, 2, 1, 1, 1, 0]
const TILE := Vector2(184, 60)

var hud: Hud
var tiles := {}


func _init(h: Hud) -> void:
	hud = h
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var acts := [
		["Rang 5", _rank], ["Werft voll ausgebaut", _levels],
		["Eigene Flotte rufen", _call_fleet.bind(0)], ["Gegner rufen", _call_fleet.bind(1)],
		["Alle Planeten mir", func() -> void: hud.view.sim.grant_all(hud.view.sim.me)], ["Gegner im Bild weg", _blast],
		["Tempo 4×", _fast], ["Sofort gewinnen", _win]]
	var i := 0
	for e: Array in RULES:
		tiles[e[0]] = _tile(e[1], i, _rule.bind(e[0]), Kit.GREEN)
		i += 1
	i = 8   # neue Zeile
	for e: Array in acts:
		tiles[e[0]] = _tile(e[0], i, _act.bind(e[1]), Kit.GOLD)
		i += 1
	size = Vector2(4 * (TILE.x + 8) + 16, 44 + 4 * (TILE.y + 8) + 8)
	var shut := UiButton.new("Zu", -1, func() -> void: visible = false)
	shut.accent = Kit.LINE
	shut.position = Vector2(size.x - 84, 7)
	shut.size = Vector2(76, 34)
	add_child(shut)


func _tile(text: String, i: int, f: Callable, col: Color) -> UiButton:
	var b := UiButton.new(text, -1, f)
	b.accent = col
	b.position = Vector2(12 + (i % 4) * (TILE.x + 8), 48 + (i / 4) * (TILE.y + 8))
	b.size = TILE
	add_child(b)
	return b


func _draw() -> void:
	for i in 2:
		Kit.glass(self, Rect2(Vector2.ZERO, size), Kit.GOLD)
	Kit.text(self, "CHEATS", Vector2(16, 33), 26, Kit.GOLD, 0, Kit.TITLE)
	Kit.text(self, "Nur zum Testen. Dieses Gefecht zählt dann nicht.", Vector2(108, 31), 16, Kit.DIM)


func _act(f: Callable) -> void:
	hud.view.sim.cheated = true
	Sfx.buzz(15)
	f.call()
	hud.refresh()


func _rule(key: String) -> void:
	var sim := hud.view.sim
	sim.cheated = true
	var c: Dictionary = sim.teams[sim.me].cheats
	if c.has(key):
		c.erase(key)
		if key == "erz":
			sim.teams[sim.me].ore = minf(sim.teams[sim.me].ore, 2500.0)
	else:
		c[key] = true
	show_rules()


## Leuchtet, was gerade gilt.
func show_rules() -> void:
	var c: Dictionary = hud.view.sim.teams[hud.view.sim.me].cheats
	for e: Array in RULES:
		tiles[e[0]].active = c.has(e[0])
		tiles[e[0]].queue_redraw()
	tiles["Tempo 4×"].active = hud.view.speed == 4.0
	tiles["Tempo 4×"].queue_redraw()


func _rank() -> void:
	hud.view.sim.teams[hud.view.sim.me].rank = 5


func _levels() -> void:
	var sim := hud.view.sim
	var ts := sim.teams[sim.me]
	for i in ts.levels.size():
		while ts.levels[i] < ts.plan(i).max_level():
			sim._finish_upgrade(0, i)


## Beide Flotten kommen links und rechts der Bildmitte an und stehen sich gegenüber.
func _call_fleet(t: int) -> void:
	var v := hud.view
	var team := 0
	if t == 1:
		team = v.sim.teams.find(v.sim.rival(v.sim.me, v.cam_pos))
	if v.sim._wild(team):
		for i in 140 if v.sim.teams[v.sim.me].wide else 14:
			v.sim.swarm._born(v.sim, [1, 2, 4, 3, 0, 5, 6][i % 7], v.cam_pos + Vector2(620, 0) + Vector2.from_angle(i * 2.4) * sqrt(i) * 90.0)
		return
	var at := v.cam_pos + Vector2(-620.0 if t == 0 else 620.0, 0)
	var list := PackedInt32Array(FLEET.map(func(n: int) -> int: return n * (10 if v.sim.teams[v.sim.me].wide else 1)))
	if v.sim.teams[v.sim.me].wide and not v.sim.teams[v.sim.me].cheats.has("limit"):   # Die feste Sperre gilt auch hier.
		list = v.sim.fitting(team, list, TeamState.WIDE_MAX - v.sim.supply(team))
		if Array(list).max() == 0:
			hud.toast("Bei %d ist Schluss. „Kein Flottenlimit“ hebt die Sperre auf" % TeamState.WIDE_MAX, Kit.GOLD, 3.5)
			Sfx.play("deny", 0.7)
			return
	v.sim.conjure(team, at.clamp(v.sim.bounds.position, v.sim.bounds.end), list, 0.0 if t == 0 else PI)
	Sfx.play("ability", 0.6, 1.2)


func _blast() -> void:
	var v := hud.view
	for u: Unit in v.sim.foes[v.sim.eye].duplicate():
		if v._view_rect.has_point(u.pos) and u.def.role != ShipDef.Role.STATION:
			v.sim.destroy(u, 0)


func _fast() -> void:
	hud.view.speed = 1.0 if hud.view.speed == 4.0 else 4.0
	hud.speed_btn.queue_redraw()
	show_rules()


func _win() -> void:
	visible = false
	var v := hud.view
	for ts in v.sim.teams:
		if ts.side != hud.view.sim.eye and ts.alive:
			v.sim._fall(ts)
