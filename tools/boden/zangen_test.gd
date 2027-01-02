extends SceneTree
# Zwei Gegnerpanzer gegen einen eigenen: einer bindet, der andere fährt in die Flanke.

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	for v in f.vehicles.duplicate(): if v.owner<0: v.hp=0
	var p=Vector3(-60,0,60)
	for obj in f.sandbox.props:
		if obj.position.distance_to(p)<60: obj.solid=false
	f.rebuild_routes()
	var own=f.primary_armor
	own.hull.position=p
	own.hull.rotation.y=-PI/2
	own.set_goal(p)
	var pair=[]
	for z in [-5,6]:
		var v=f.spawn_vehicle(p+Vector3(44,0,z),-1,Color.RED)
		v.hull.rotation.y=PI/2
		v.set_goal(v.hull.position)
		pair.append(v)
	var brain=f.front.defense
	brain.lage.note(own,own.hull.position,f.battle.time,true)
	pair[0].hull.position.x+=6
	pair[0].set_goal(pair[0].hull.position)
	assert(brain.pincer(f,pair[0]),"Ein Panzer muss in die Flanke fahren")
	assert(not brain.pincer(f,pair[1]),"Der zweite bindet von vorn")
	var ahead=-own.hull.global_basis.z
	var way=p.direction_to(pair[0].goal)
	assert(ahead.dot(way)<.3 and pair[0].goal.distance_to(p)<31,"Das Ziel liegt seitlich oder hinten")
	# Ohne Partner gibt es keine Zange.
	brain.pincers.clear()
	pair[1].hp=0
	assert(not brain.pincer(f,pair[0]))
	print("ZANGE OK")
	quit()
