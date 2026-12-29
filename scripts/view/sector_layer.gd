class_name SectorLayer
extends Node2D
## Sternkarte unter den Schiffen: Umlaufbahnen, Hyperraumrouten und Einflussgebiete.
## Zeichnet nur neu, wenn ein Planet den Besitzer wechselt. k verkleinert für Vorschau und Minikarte.

var sim: BattleSim

func _draw() -> void:
	paint(self, sim, 1.0, Vector2.ZERO, true)


static func ellipse(axes: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 121:
		out.append(Vector2.from_angle(k * TAU / 120.0) * axes)
	return out


static func paint(on: CanvasItem, sim: BattleSim, k: float, o: Vector2, full: bool, cols: Array[Color] = Kit.TEAM) -> void:
	if sim.map.lone > 0:   # Hier gibt es keine Gebiete, gebaut wird überall.
		return
	var sys := sim.system
	var shapes := sys.shapes
	on.draw_set_transform(o, 0.0, Vector2(k, k))
	var thin := 3.0 if full else 1.2 / k
	for a in sys.tracks if sim.fog.off else []:   # Umlaufbahnen würden verraten, wo man suchen muss.
		var line := ellipse(a)
		for i in line.size():
			line[i] += sys.center
		on.draw_polyline(line, Color(0.55, 0.75, 0.95, 0.09 if full else 0.13), thin, full)
	for c in sim.cells.size():
		var own := sim.fog.owner(sim, c)
		if own < 0:
			continue
		var col: Color = cols[own]
		var linked := sim.holds(own, c) or sim.cell_owner(c) != own   # so, wie man ihn zuletzt sah
		on.draw_colored_polygon(shapes[c], Color(col, (0.085 if full else 0.20) if linked else 0.03))
		var rim := shapes[c].duplicate()
		rim.append(rim[0])
		if linked:
			if full:
				on.draw_polyline(rim, Color(col, 0.10), 26.0, true)
			on.draw_polyline(rim, Color(col, 0.55), thin * 1.6, full)
		else:   # abgeschnitten: gestrichelter Rand
			for i in range(0, rim.size() - 2, 3):
				on.draw_line(rim[i], rim[i + 1], Color(col, 0.55), thin * 1.6)
	# Routen: gestrichelt, zwischen eigenen Planeten durchgezogen
	for a in sim.cells.size():
		for b in sys.lanes[a]:
			var own := sim.fog.owner(sim, a)
			if b < a or own == Fog.UNKNOWN or not sim.fog.knows(sim, b):
				continue
			var ours := own >= 0 and own == sim.fog.owner(sim, b)
			var col := Color(cols[own], 0.42) if ours else Color(0.6, 0.8, 1.0, 0.17)
			var p := sys.spots[a]
			var q := sys.spots[b]
			var u := (q - p).normalized()
			p += u * _pad(sim, a)
			q -= u * _pad(sim, b)
			var shut: int = sim.closed.get(BattleSim.lane_key(a, b), 0)
			if shut != 0:   # gesperrt: rot, wenn es die Seite des Spielers trifft, sonst gold
				on.draw_dashed_line(p, q, Color(Kit.RED if shut & 1 == 1 else Kit.GOLD, 0.8), thin * 2.2, 60.0 if full else 260.0)
				continue
			if ours or not full:
				on.draw_line(p, q, col, thin * (1.6 if ours else 1.0), full)
			else:
				on.draw_dashed_line(p, q, col, thin * 1.3, 34.0)
	on.draw_set_transform(Vector2.ZERO)


static func _pad(sim: BattleSim, c: int) -> float:
	return 460.0 if sim.cells[c] == null else sim.cells[c].r + 40.0
