extends RefCounted
## Punkte und Flächen der Grundformen. Ein fertiges Mesh danach zu fragen holt alles von der Grafikkarte zurück,
## und auf dem Handy wartet das Spiel jedes Mal darauf. Hier fragt es nur einmal je Form.

static func store():
	# Hängt am Fenster statt an der Klasse, damit beim Beenden nichts übrig bleibt.
	var home=Engine.get_main_loop().root
	if not home.has_meta("formen"): home.set_meta("formen",{})
	return home.get_meta("formen")

static func of(m):
	if m is BoxMesh:
		# Jeder Kasten ist der Einheitswürfel in anderer Größe.
		var cube=keep([0,m.subdivide_width,m.subdivide_height,m.subdivide_depth],func():
			var unit=BoxMesh.new()
			unit.subdivide_width=m.subdivide_width
			unit.subdivide_height=m.subdivide_height
			unit.subdivide_depth=m.subdivide_depth
			return unit)
		var result=cube.duplicate()
		result[Mesh.ARRAY_VERTEX]=Transform3D(Basis.from_scale(m.size),Vector3.ZERO)*cube[Mesh.ARRAY_VERTEX]
		return result
	if m is CylinderMesh: return keep([1,m.top_radius,m.bottom_radius,m.height,m.radial_segments,m.rings,m.cap_top,m.cap_bottom],func(): return m)
	if m is SphereMesh: return keep([2,m.radius,m.height,m.radial_segments,m.rings,m.is_hemisphere],func(): return m)
	return m.get_mesh_arrays()

static func keep(key,make):
	var kept=store()
	if not kept.has(key): kept[key]=make.call().get_mesh_arrays()
	return kept[key]
