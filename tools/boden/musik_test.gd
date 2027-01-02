extends SceneTree
## Die drei Spuren sind gleich lang, laufen im Takt und hören auf den Kampf.

func _initialize(): call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	f.set_process(false)
	if f.cinema!=null: f.cinema.finish()
	var k=preload("res://klang.gd").new() if f.klang==null else f.klang
	if f.klang==null:
		# Ohne Bildschirm baut das Gefecht keinen Ton auf.
		f.klang=k
		k.setup(f)
	assert(k!=null and k.band.size()==3)
	for p in k.band: assert(p.playing and p.stream.loop and absf(p.stream.get_length()-57.6)<.05,str(p.stream.get_length()))
	k.set_process(false)
	var level=func(i): return k.band[i].volume_db
	k.heat=0
	for i in 200: k.music(.1)
	assert(level.call(0)>-12 and level.call(1)<-50 and level.call(2)<-50,"Ohne Kampf nur die ruhige Spur")
	k.heat=.4
	for i in 60: k.music(.1)
	assert(level.call(1)>-14 and level.call(2)<-50)
	k.heat=1
	for i in 60: k.music(.1)
	assert(level.call(2)>-14)
	k.heat=0
	k.music(1)
	assert(level.call(1)>-16,"Nach dem Gefecht klingt es langsam aus")
	k.loudness=0
	for i in 200: k.music(.1)
	assert(level.call(0)<-50,"Musik aus heißt aus")
	print("MUSIK OK")
	quit()
