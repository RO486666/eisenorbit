extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var tank=f.primary_armor
	var enemy=f.vehicles[1]
	var a=f.front.towns[0]
	# Hier geht es nur um die Sichtweite, deshalb steht der Wachpanzer fest an der Flagge.
	enemy.hull.position=a+Vector3(0,0,4)
	tank.hull.position=a+Vector3(-47,0,8)
	tank.set_goal(tank.hull.position)
	tank.hull.rotation.y=-PI/2
	f.vision.update()
	var count=0
	for s in f.squads:
		if s.enemy and s.pos.distance_to(a)<15: count+=f.vision.visible_members(s,false).size()
	assert(count>0 and f.vision.sees_vehicle(enemy,false) and f.vision.sees_vehicle(tank,true))
	print("A ",count," infantry, tanks ",f.vision.sees_vehicle(enemy,false)," / ",f.vision.sees_vehicle(tank,true))
	var b=f.vehicles[2]
	var base=f.headquarters.position
	print("B to base ",b.hull.position.distance_to(base)," ",f.vision.detected(base,true,false,false,false))
	var from=Vector3(-20,0,85)
	var to=Vector3(20,0,85)
	f.vision.observers=[[{"pos":from,"scout":false,"forward":Vector3.RIGHT}],[{"pos":to,"scout":false,"forward":Vector3.LEFT}]]
	for obj in f.sandbox.props:
		if absf(obj.position.z-85)<4: obj.solid=false
	f.rebuild_routes()
	assert(not f.vision.detected(from+Vector3.RIGHT*46,false,false,false,false))
	assert(not f.vision.detected(from+Vector3.LEFT*26,false,false,false,false))
	assert(f.vision.detected(from+Vector3.LEFT*24,false,false,false,false))
	assert(f.vision.detected(to,false,false,false,false))
	assert(f.vision.detected(from,true,false,false,false))
	assert(not f.vision.detected(to,false,true,true,false))
	assert(f.vision.detected(to,false,true,true,true))
	f.sandbox.make_prop("container",(from+to)*.5)
	assert(not f.vision.detected(to,false,false,false,false))
	assert(not f.vision.detected(from,true,false,false,false))
	print("FERNSICHT OK")
	quit()
