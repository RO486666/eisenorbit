extends SceneTree
## Prüft, dass Schiffe im Gefecht auf Bewegungsbefehl und Rückzug wirklich weggehen.
##   godot --headless --path . -s test/escape.gd

func _init() -> void:
	var bad := 0
	for ship in [0, 1, 2]:
		for how in ["Bewegen", "Rückzug"]:
			var alive := 0
			var total := 0
			var away := true
			var least := INF   ## kürzester Weg eines Überlebenden
			for run in 6:
				var sim := BattleSim.new()
				var f := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
				f[ship] = 3
				sim.setup({"map": Catalog.map("helion"), "seed": run, "first_wave": 1.0, "fleets": [f, PackedInt32Array([2, 2, 2, 0, 0, 0, 0, 0, 0, 0])]})
				var mine := sim.warships(0)
				var foes := sim.warships(1)
				var c := sim.size * 0.5 + Vector2(300, 1500)   # weit weg von der Sonne
				for i in mine.size():
					mine[i].pos = c + Vector2(-60, i * 30)
					mine[i].goal = mine[i].pos
				for i in foes.size():
					foes[i].pos = c + Vector2(120, i * 30)
				sim.order_attack(mine, foes[0])
				sim.order_move(foes, c, Formation.Type.RANKS)
				for i in 45:
					sim.step()
				mine = sim.warships(0)
				total += mine.size()
				var goal := c - Vector2(1100, 0)
				if how == "Bewegen":
					sim.order_move(mine, goal, Formation.Type.RANKS, false)
				else:
					sim.order_retreat(mine, Formation.Type.RANKS)
				var enemy := Vector2.ZERO
				for u in foes:
					enemy += u.pos / foes.size()
				var d0 := {}
				for u in mine:
					d0[u.id] = u.pos.distance_to(enemy)
				sim.order_hold(foes)
				for i in 30 * 5:
					sim.step()
				for u in sim.warships(0):
					alive += 1
					var far: float = u.pos.distance_to(enemy) - d0[u.id]   # die Sonne liegt im Weg, manche fliegen außen herum
					least = minf(least, far)
					if far < 170.0:   # der eine oder andere hat einen Volltreffer im Antrieb
						away = false
				sim.dispose()
			var ok := away and alive >= total * 0.6
			print("  %s  %s %s: %d von %d entkommen, mindestens %.0f weit" % ["ok    " if ok else "FEHLER", Catalog.SHIPS[ship].title, how, alive, total, least])
			bad += 0 if ok else 1
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)
