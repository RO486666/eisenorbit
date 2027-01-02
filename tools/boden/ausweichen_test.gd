extends SceneTree
## Eigene Soldaten machen einem fahrenden Panzer Platz. Vor besetztem Ziel gilt er als angekommen.

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	var v=f.primary_armor
	var p=Vector3(-60,0,70)
	for obj in f.sandbox.props:
		if obj.position.distance_to(p)<45: obj.solid=false
	f.rebuild_routes()
	v.unload=null
	v.held=false
	v.hull.position=p
	v.hull.rotation.y=-PI/2
	f.spawn("Schützen",p+Vector3.RIGHT*10,8,false,false)
	var team=f.squads.back()
	for i in 8:
		team.members[i]=p+Vector3(9+i%4*1.1,0,(i/4-.5)*1.3)
		f.groups.people[team.ids[i]].pos=team.members[i]
		team.posts[i]={"goal":team.members[i],"idx":-1,"anchor":.5,"gap":1.0}
	team.pos=p+Vector3.RIGHT*10
	team.goal=team.pos
	v.set_goal(p+Vector3.RIGHT*24)
	for i in 400:
		f.fight(.05)
		if v.hull.position.distance_to(v.goal)<1: break
	assert(v.hull.position.distance_to(p+Vector3.RIGHT*24)<4,"Panzer bleibt hängen")
	assert(team.hp>0 and team.ids.size()==8,"Eigene Leute überrollt")
	# Zweiter Panzer will auf denselben Platz und wartet nicht ewig davor.
	var other=f.spawn_vehicle(p,1,Color.BLUE)
	other.hull.rotation.y=-PI/2
	if other.aboard.is_empty(): other.aboard=v.aboard.duplicate()
	other.set_goal(v.hull.position)
	for i in 500: f.fight(.05)
	# Im Stand rücken eigene Panzer von selbst auseinander, der Weg muss nur zu Ende gehen.
	for i in 200:
		if other.hull.position.distance_to(other.goal)<1: break
		f.fight(.05)
	assert(other.hull.position.distance_to(other.goal)<1)
	assert(other.hull.position.distance_to(v.hull.position)>5)
	print("AUSWEICHEN OK")
	quit()
