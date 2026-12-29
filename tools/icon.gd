extends Node
## Rechnet das App-Symbol aus den Modellen des Spiels: Schlachtschiff vor einem Planeten.
##   xvfb-run godot --path . --rendering-driver opengl3 res://tools/icon.tscn

const N := 432

func _ready() -> void:
	var back := _stage(false)
	var sky := ColorRect.new()
	sky.color = Color(0.006, 0.012, 0.03)
	sky.size = Vector2(N, N)
	back.add_child(sky)
	var haze := TextureRect.new()
	haze.texture = preload("res://assets/nebula.webp")
	haze.position = Vector2(-150, -330)
	haze.modulate = Color(0.35, 0.55, 0.75, 0.35)
	back.add_child(haze)
	var sun := Vector2(4000, -2600)
	var g := Globe.planet("terra", 250.0, Vector2(120, 380), sun, "gelb", 5)
	g.turn(90.0)
	back.add_child(g)
	var glow := FxPool.new(1)
	back.add_child(glow)
	var front := _stage(true)
	var ships := HullBatch.new(8)
	ships.shine([[sun]], Color(1.2, 1.0, 0.78))
	front.add_child(ships)
	ships.begin()
	ships.sprite(HullBatch.model("u_battleship"), Vector2(214, 222), -0.62, 300.0)
	ships.end()
	for i in 4:
		await RenderingServer.frame_post_draw
	var b := back.get_texture().get_image()
	var f := front.get_texture().get_image()
	b.convert(Image.FORMAT_RGBA8)
	f.convert(Image.FORMAT_RGBA8)
	for y in N:
		for x in N:   # der leere Grund steckt noch in den Farben
			var c := f.get_pixel(x, y)
			if c.a > 0.0:
				f.set_pixel(x, y, Color(minf(c.r / c.a, 1), minf(c.g / c.a, 1), minf(c.b / c.a, 1), c.a))
	b.save_png("res://assets/icon_bg.png")
	f.save_png("res://assets/icon_fg.png")
	b.blend_rect(f, Rect2i(0, 0, N, N), Vector2i.ZERO)
	var all := b.get_region(Rect2i(48, 48, 336, 336))
	all.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	all.save_png("res://assets/icon.png")
	get_tree().quit()


func _stage(clear: bool) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(N, N)
	v.transparent_bg = clear
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	return v
