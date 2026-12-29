class_name Formation
## Verteilt ein Rudel Schiffe auf Plätze rund um einen Zielpunkt.

enum Type { LINE, COLUMN, WEDGE, RANKS, BLOCK }
const TITLES: Array[String] = ["Linie", "Kolonne", "Keil", "Reihen", "Block"]
const HINTS: Array[String] = [
	"Alle nebeneinander: jedes Schiff kann nach vorn feuern",
	"Alle hintereinander: schmal, gut für enge Wege",
	"Spitze voran, zum Durchbrechen",
	"Kleine vorn, große dahinter, Träger ganz hinten",
	"Dicht beieinander, schützt sich gegenseitig",
]
const WIDTH: Array[float] = [0.0, 0.0, 1250.0, 1150.0, 560.0]
const LONG := 2400.0   ## Länge einer Linie oder Kolonne, danach kommt eine zweite daneben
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
	# In der Kolonne fliegt vorn, wer schon vorn ist.
	var side := dir.normalized().orthogonal() if type != Type.COLUMN else -dir.normalized()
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
	if type == Type.LINE:
		return _file(defs, center, dir.orthogonal(), -dir, false)
	if type == Type.COLUMN:
		return _file(defs, center, -dir, dir.orthogonal(), true)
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


## Schiffe entlang einer Geraden, nebeneinander oder hintereinander. Zu lange Geraden teilen sich
## in gleich lange auf: in der Linie rücken die größten in die hintere.
static func _file(defs: Array[ShipDef], center: Vector2, along: Vector2, next: Vector2, behind: bool) -> PackedVector2Array:
	var need := PackedFloat32Array()
	var total := 0.0
	for d in defs:
		need.append(d.length + GAP_BACK if behind else d.radius * 2.0 + GAP + 6.0)
		total += need[-1]
	var files := maxi(1, ceili(total / LONG))
	var order := range(defs.size())
	if files > 1 and not behind:
		order.sort_custom(func(a: int, b: int) -> bool: return defs[a].row < defs[b].row or (defs[a].row == defs[b].row and a < b))
	var rows: Array = [[]]
	var x := 0.0
	for i: int in order:
		if x + need[i] * 0.5 > total / files * rows.size() and not rows[-1].is_empty():
			rows.append([])
		rows[-1].append(i)
		x += need[i]
	var out := PackedVector2Array()
	out.resize(defs.size())
	var off := 0.0
	var last := 0.0
	for row: Array in rows:
		row.sort()   # wer schon links steht, bleibt links
		var long := 0.0
		var thick := 0.0
		for i: int in row:
			long += need[i]
			thick = maxf(thick, defs[i].radius * 2.0 if behind else defs[i].length)
		if last > 0.0:
			off += last * 0.5 + thick * 0.5 + 60.0
		last = thick
		var at := -long * 0.5
		for i: int in row:
			out[i] = center + along * (at + need[i] * 0.5) + next * off
			at += need[i]
	for i in out.size():
		out[i] -= next * off * 0.5
	return out
