extends SceneTree
# Dauerfeuer: schießt auf eine Stelle ohne Gegner, hält Gegner nieder, hört bei knapper Munition auf und endet mit neuem Befehl.

func _initialize(): call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.clear_enemies()
	f.front.timer=9999
	var team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	f.select(f.squads.find(team))
	f.groups.choose(team.ids)
	var ammo=func(): return team.ids.reduce(func(n,id): return n+f.groups.people[id].inventory.ammo,0)
	var full=ammo.call()
	for i in 40: f.fight(.05)
	assert(ammo.call()==full)
	# Erst der Knopf, dann die Stelle.
	f.barrage.begin()
	assert(f.mode==f.barrage.MODE)
	var spot=team.pos+Vector3(0,0,-22)
	for o in range(0,24):
		var q=team.pos+Vector3.FORWARD.rotated(Vector3.UP,o*TAU/24)*22
		if f.wall_intercept(team.pos+Vector3.UP*1.2,q+Vector3.UP)==null and q.length()<f.PLAY_RADIUS:
			spot=q
			break
	f.barrage.order(spot)
	assert(team.has("barrage") and f.mode=="")
	for i in 100: f.fight(.05)
	assert(ammo.call()<full-30)
	# Wer an der Stelle liegt, kommt unter Druck.
	f.spawn("Feindschützen",spot,4,true,false)
	var foe=f.squads.back()
	foe.hp=4000
	var worst=0.0
	for i in 60:
		f.fight(.05)
		worst=maxf(worst,foe.stress)
	assert(worst>.5 or foe.ids.size()<4)
	# Noch einmal drücken heißt normales Feuer.
	f.barrage.begin()
	assert(not team.has("barrage"))
	# Ein Rest Munition bleibt.
	f.clear_enemies()
	f.groups.choose(team.ids)
	f.barrage.order(spot)
	for id in team.ids: f.groups.people[id].inventory.ammo=33
	for i in 200: f.fight(.05)
	assert(not team.has("barrage") and team.ids.all(func(id): return f.groups.people[id].inventory.ammo>=29))
	# Ein Laufbefehl beendet es.
	for id in team.ids: f.groups.people[id].inventory.ammo=120
	f.barrage.order(spot)
	f.mouse.drop(team.ids)
	assert(not team.has("barrage"))
	# Panzer: eine Granate nach der anderen.
	var v=f.vehicles.filter(func(o): return o.owner==1 and o.kind=="panzer")[0]
	f.select_vehicle(v)
	var target=null
	for o in 24:
		var q=v.hull.position+Vector3.FORWARD.rotated(Vector3.UP,o*TAU/24)*28
		if q.length()<f.PLAY_RADIUS and f.vision.clear(v.gun_node.global_position+Vector3.UP*.62,q+Vector3.UP*.85) and not f.squads.any(func(s): return s.hp>0 and s.pos.distance_to(q)<9):
			target=q
			break
	assert(target!=null)
	var shells=v.inventory.cannon
	f.barrage.order(target)
	for i in 500: f.fight(.05)
	print("Granaten ",shells-v.inventory.cannon," MG ",v.inventory.mg)
	assert(shells-v.inventory.cannon>=3)
	f.barrage.begin()
	assert(v.barrage==null and v.fire_order==null)
	print("DAUERFEUER OK")
	quit()
