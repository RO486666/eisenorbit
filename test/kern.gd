extends SceneTree
## Vergleicht den Rechenkern der PC-Engine mit den Regeln in GDScript: zwei gleiche Gefechte, Schiff für Schiff.
## Braucht eine Engine mit tools/kern.
##   godot --headless --path . -s res://test/kern.gd -- [Schritte] [gucken]

const FIELDS := ["pos", "rot", "vel", "order", "goal", "seen", "zone", "hidden", "moored", "cruise", "shield", "hull", "wish", "dodge", "room", "lane", "slip", "push", "asleep", "swift", "shield_wait", "engage", "pace", "passing", "target", "target2", "scan", "fuel"]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var steps := int(a[0]) if a.size() > 0 else 150
	if not BattleSim.has_kern():
		print("Diese Engine hat keinen Rechenkern.")
		quit(1)
		return
	var bad := 0
	for how: String in ["Fahren", "Rückzug", "Angriff", "Begegnung"]:
		for ship in [1, 4, 6]:   # ohne Jäger, die verstärken jede Kleinigkeit
			bad += _run(how, ship, steps)
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


func _make(how: String, ship: int, native: bool) -> BattleSim:
	seed(5)
	var sim := BattleSim.new()
	var f := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	f[ship] = 4
	f[2] = 2
	sim.setup({"map": Catalog.map("helion"), "seed": 2, "first_wave": 1.0, "fleets": [f, PackedInt32Array([1, 2, 2, 1, 1, 0, 0, 0, 0, 0])], "wide": false})
	if not native:
		sim._kern_asked = true
	for t in 2:
		sim.teams[t].cheats = {"sicht": true}
	var mine := sim.warships(0)
	var foes := sim.warships(1)
	var c := sim.size * 0.5 + Vector2(300, 1500)
	for i in mine.size():
		mine[i].pos = c + Vector2(-60 - 40 * (i % 3), i * 45)
		mine[i].goal = mine[i].pos
	for i in foes.size():
		foes[i].pos = c + Vector2(320 if how != "Fahren" else 9000, i * 45)
		foes[i].goal = foes[i].pos
	for u in sim.units:   # Ohne Treffer: Zufall träfe beide Gefechte verschieden.
		for i in u.cds.size():
			u.cds[i] = 1e9
		u.prev_pos = u.pos
	match how:
		"Fahren":
			sim.order_move(mine, c + Vector2(-900, 500), Formation.Type.RANKS, true)
		"Rückzug":
			sim.order_retreat(mine, Formation.Type.RANKS)
		"Angriff":
			sim.order_attack(mine, foes[0])
		_:
			sim.order_move(mine, c + Vector2(900, 0), Formation.Type.RANKS, true)
			sim.order_move(foes, c - Vector2(900, 0), Formation.Type.RANKS, true)
	return sim


func _run(how: String, ship: int, steps: int) -> int:
	var one := _make(how, ship, true)
	var two := _make(how, ship, false)
	var told := {}
	var worst := 0.0
	for s in steps:
		seed(s)
		one.step()
		seed(s)
		two.step()
		for i in mini(one.units.size(), two.units.size()):
			var u := one.units[i]
			var o := two.units[i]
			for n: String in FIELDS:
				if told.has(n):
					continue
				var x: Variant = u.get(n)
				var y: Variant = o.get(n)
				if n.begins_with("target") or n == "home":
					x = x.id if x != null else -1
					y = y.id if y != null else -1
				var off := 0.0
				if x is Vector2:
					off = x.distance_to(y)
				elif x is float:
					off = 0.0 if x == y else absf(x - y)
				else:
					off = 0.0 if x == y else 1e9
				if off > 0.02:
					told[n] = "%s ab Schritt %d (%s %d: %s statt %s)" % [n, s, u.def.id, i, x, y]
			if u.def.row != 0:   # Jäger wirbeln, da genügt eine Kleinigkeit
				worst = maxf(worst, u.pos.distance_to(o.pos))
	var ok := worst < 12.0
	print("  %s %s %s: Abstand höchstens %.2f" % ["ok    " if ok else "FEHLER", how, Catalog.SHIPS[ship].title, worst])
	if not ok or OS.get_cmdline_user_args().has("gucken"):
		for n: String in told:
			print("           ", told[n])
	one.dispose()
	two.dispose()
	return 0 if ok else 1
