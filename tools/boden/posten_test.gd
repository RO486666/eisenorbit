extends SceneTree
## Panzer stehen verteilt, der Schild deckt das ganze Werksgelände, eigene Panzer rücken auseinander.

func _initialize(): call_deferred("run")

func run():
	set_meta("gelandet",true)
	for karte in 3:
		set_meta("karte",karte)
		var f=load("res://gefecht.tscn").instantiate()
		root.add_child(f)
		await process_frame
		f.set_process(false)
		if not f.enemy_deployed: f.toggle_enemies()
		var foes=f.vehicles.filter(func(v): return v.owner<0)
		var tight=INF
		for v in foes:
			assert(not f.drive_grid.grid.is_point_solid(f.drive_grid.cell(v.hull.position)))
			for o in foes: if o!=v: tight=minf(tight,o.hull.position.distance_to(v.hull.position))
		print("Karte ",karte," Panzer ",foes.size()," engster Abstand ",snappedf(tight,.1))
		assert(foes.size()>=9 and tight>=7.4)
		# Geschosse kommen nicht durch den Schild, weder hinein noch hinaus.
		var F=f.front
		var out=F.factory+Vector3(-60,0,0)
		assert(F.walled(out,F.factory) and F.walled(F.factory,out) and not F.walled(out,out+Vector3.LEFT*5))
		var near=foes.filter(func(v): return F.under_dome(v.hull.position))
		assert(near.size()>=3)
		var target=near[0]
		var hp=target.hp
		f.primary_armor.impact_round("HE",out,target.hull.position)
		f.primary_armor.impact_round("AT",out,target.hull.position)
		assert(target.hp==hp and F.flare>0)
		F.shell.free()
		F.shell=null
		f.primary_armor.impact_round("AT",out,target.hull.position)
		assert(target.hp<hp)
		# Zwei eigene Panzer auf einem Fleck rücken von selbst auseinander.
		if karte==0:
			for v in foes: v.hull.position.x+=0
			var own=f.vehicles.filter(func(v): return v.owner==1).slice(0,2)
			for v in own: v.unload=null
			f.ship.cancel()
			own[0].hull.position=Vector3(-60,0,10)
			own[1].hull.position=Vector3(-60,0,17)
			for v in own: v.set_goal(v.hull.position)
			f.select(0)
			for i in 400: f.fight(.05)
			var d=own[0].hull.position.distance_to(own[1].hull.position)
			print("eigene danach ",snappedf(d,.1))
			assert(d>8.5)
		f.queue_free()
		await process_frame
	print("POSTEN OK")
	quit()
