class_name Formation
## Verteilt ein Rudel Schiffe auf Plätze rund um einen Zielpunkt.

enum Type { LINE, WEDGE, BLOCK }
const TITLES: Array[String] = ["Linie", "Keil", "Block"]
const WIDTH: Array[float] = [1150.0, 1250.0, 560.0]
const GAP := 30.0      ## Luft zwischen zwei Schiffen nebeneinander
const GAP_BACK := 44.0 ## und hintereinander

## Setzt goal und goal_rot aller Schiffe. dir zeigt zum Gegner.
static func assign(units: Array[Unit], center: Vector2, dir: Vector2, type: Type, bounds: Rect2) -> void:
	for g: Array in plan(units, center, dir, type):
		g[0].goal = g[1].clamp(bounds.position, bounds.end)
		g[0].goal_rot = dir.angle()


## Wer welchen Platz bekommt: Liste aus [Schiff, Ort].
static func plan(units: Array[Unit], center: Vector2, dir: Vector2, type: Type) -> Array:
	var out := []
	if units.is_empty():
		return out
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	# Wer schon rechts steht, bleibt rechts: die Wege kreuzen sich nicht.
	var side := dir.normalized().orthogonal()
	var list := units.duplicate()
	list.sort_custom(func(a: Unit, b: Unit) -> bool: return a.pos.dot(side) < b.pos.dot(side))
	var defs: Array[ShipDef] = []
	for u: Unit in list:
		defs.append(u.def)
	var spots := layout(defs, center, dir, type)
	for i in list.size():
		out.append([list[i], spots[i]])
	return out


## Plätze für diese Baupläne, in derselben Reihenfolge. Vorn die kleinen, hinten die Träger.
static func layout(defs: Array[ShipDef], center: Vector2, dir: Vector2, type: Type) -> PackedVector2Array:
	dir = dir.normalized()
	var side := dir.orthogonal()
	var width := WIDTH[type]
	var rows: Array = [[], [], [], [], []]
	for i in defs.size():
		rows[defs[i].row].append(i)
	var out := PackedVector2Array()
	out.resize(defs.size())
	var depth := 0.0
	for row: Array in rows:
		var i := 0
		while i < row.size():
			var lane: Array = []
			var w := 0.0
			var long := 0.0
			while i < row.size():
				var d := defs[row[i]]
				var need := d.radius * 2.0 + GAP
				if w + need > width and not lane.is_empty():
					break
				lane.append(row[i])
				w += need
				long = maxf(long, d.length)
				i += 1
			var x := -w * 0.5
			for k: int in lane:
				var need := defs[k].radius * 2.0 + GAP
				var lat := x + need * 0.5
				var back := absf(lat) * 0.6 if type == Type.WEDGE else 0.0
				out[k] = Vector2(-(depth + long * 0.5 + back), lat)
				x += need
			depth += long + GAP_BACK
	for i in out.size():
		out[i] = center + dir * (out[i].x + depth * 0.5) + side * out[i].y
	return out
