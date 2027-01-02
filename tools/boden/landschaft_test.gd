extends SceneTree
## Grasland, Wüste und Eis: jede Landschaft startet, hat eigenes Wetter und ist wegen der Wege gleich spielbar.

func _initialize():
	call_deferred("run")

func run():
	var spots=[]
	for land in 3:
		set_meta("welt",land)
		var f=load("res://gefecht.tscn").instantiate()
		root.add_child(f)
		f.set_process(false)
		await process_frame
		if f.cinema!=null: f.cinema.finish()
		if not f.enemy_deployed: f.toggle_enemies()
		assert(f.terrain_plan.climate==land and f.weather.land==land)
		# Gleiche Karte, gleiche Deckung: nur das Aussehen und das Wetter ändern sich.
		spots.append([f.sandbox.props.size(),f.abilities.bushes.size()])
		assert(spots[0]==spots[land])
		for title in f.weather.SKIES[land]:
			f.weather.change(title,true)
			assert(f.weather.sight<1 and f.weather.goal==f.weather.KINDS[title])
			for i in 10: f.fight(.05)
		f.weather.change("Klar",true)
		assert(f.weather.sight==1.0 and f.weather.pace==1.0)
		f.weather.next=0
		f.weather.tick(.05)
		assert(f.weather.kind in f.weather.SKIES[land])
		f.queue_free()
		await process_frame
	# Das Hauptspiel darf die Landschaft vorgeben.
	set_meta("welt",0)
	set_meta("einsatz",{"welt":2})
	var g=load("res://gefecht.tscn").instantiate()
	root.add_child(g)
	await process_frame
	assert(g.terrain_plan.climate==2 and int(get_meta("welt"))==2)
	print("LANDSCHAFT OK")
	quit()
