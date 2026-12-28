class_name SectorLayer
extends Node2D
## Raster der Quadranten: Besitzerfarbe, Frontlinien und Namen. Zeichnet nur bei Änderungen neu.

var sim: BattleSim

func _draw() -> void:
	if sim == null:
		return
	var cell := sim.map.cell
	for c in sim.cells.size():
		var o := sim.cell_owner(c)
		var r := Rect2(Vector2(c % sim.map.cols, c / sim.map.cols) * cell, cell)
		var col := Kit.team_color(o)
		var linked := o >= 0 and sim.holds(o, c)
		if o >= 0:
			draw_rect(r.grow(-9), Color(col, 0.055 if linked else 0.02))
			if not linked:   # abgeschnitten: schraffiert
				for k in range(1, 12):
					var x := cell.x * k / 6.0
					var a := Vector2(minf(x, cell.x), maxf(0.0, x - cell.x) / cell.x * cell.y)
					var b := Vector2(maxf(0.0, x - cell.x), minf(x, cell.x) / cell.x * cell.y)
					draw_line(r.position + a, r.position + b, Color(col, 0.10), 5)
		var q := r.grow(-9)
		var corner := [q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]
		var next := {0: -sim.map.cols, 1: 1, 2: sim.map.cols, 3: -1}
		for side in 4:
			var inside := (side == 0 and c >= sim.map.cols) or (side == 2 and c + sim.map.cols < sim.cells.size()) \
				or (side == 1 and c % sim.map.cols < sim.map.cols - 1) or (side == 3 and c % sim.map.cols > 0)
			var front: bool = inside and o >= 0 and sim.cell_owner(c + next[side]) != o
			var a: Vector2 = corner[side]
			var b: Vector2 = corner[(side + 1) % 4]
			draw_line(a, b, Color(col, 0.55 if front else 0.10), 7.0 if front else 2.5)
			var d := (b - a).normalized() * 70.0
			draw_line(a, a + d, Color(col, 0.5 if o >= 0 else 0.3), 6)
			draw_line(b, b - d, Color(col, 0.5 if o >= 0 else 0.3), 6)
		Kit.text(self, sim.cell_name(c), q.position + Vector2(26, 66), 54, Color(col, 0.30), 0, Kit.TITLE)
