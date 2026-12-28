class_name Formation
## Verteilt ein Rudel Schiffe auf Plätze rund um einen Zielpunkt.

enum Type { LINE, WEDGE, BLOCK }
const TITLES: Array[String] = ["Linie", "Keil", "Block"]

## Setzt goal und goal_rot aller Schiffe. dir zeigt zum Gegner.
static func assign(units: Array[Unit], center: Vector2, dir: Vector2, type: Type, bounds: Rect2) -> void:
	if units.is_empty():
		return
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var side := dir.orthogonal()
	var width := 880.0
	if type == Type.BLOCK:
		width = 430.0
	elif type == Type.WEDGE:
		width = 1000.0
	var rows: Array = [[], [], [], [], []]
	for u in units:
		rows[u.def.row].append(u)
	var depth := 0.0
	var placed: Array = []   # [Unit, längs, quer]
	for row: Array in rows:
		if row.is_empty():
			continue
		# Wer schon rechts steht, bleibt rechts: die Wege kreuzen sich nicht.
		row.sort_custom(func(a: Unit, b: Unit) -> bool: return a.pos.dot(side) < b.pos.dot(side))
		var i := 0
		while i < row.size():
			var lane: Array = []
			var w := 0.0
			var long := 0.0
			while i < row.size():
				var u: Unit = row[i]
				var need := u.def.radius * 2.0 + 16.0
				if w + need > width and not lane.is_empty():
					break
				lane.append(u)
				w += need
				long = maxf(long, u.def.length)
				i += 1
			var x := -w * 0.5
			for u: Unit in lane:
				var need := u.def.radius * 2.0 + 16.0
				var lat := x + need * 0.5
				var back := absf(lat) * 0.6 if type == Type.WEDGE else 0.0
				placed.append([u, -(depth + long * 0.5 + back), lat])
				x += need
			depth += long + 26.0
	var shift := depth * 0.5
	var ang := dir.angle()
	for p: Array in placed:
		var u: Unit = p[0]
		var g: Vector2 = center + dir * (p[1] + shift) + side * p[2]
		u.goal = g.clamp(bounds.position, bounds.end)
		u.goal_rot = ang
