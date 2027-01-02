extends SceneTree
# Häuser: oben zu, gehen nur auf, wenn jemand drin ist, hingezeigt wird oder Ausgewählte dahinter stehen. Ohne Wand fällt das Dach.

func _initialize(): call_deferred("run")

func open(house): return house.seen.any(func(q): return q.w>1.5)

func wait(f,n=40,cursor=null):
	for i in n: f.houses.tick(.05,cursor)

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.clear_enemies()
	f.front.timer=9999
	var whole=f.buildings.filter(func(b): return b.get("shell")!=null)
	print("Ganze Häuser ",whole.size()," von ",f.buildings.size())
	assert(whole.size()>=f.buildings.size()*.7)
	var house=whole[0]
	f.groups.choose([])
	wait(f)
	assert(not open(house) and house.open==0)
	# Jemand geht hinein und wieder heraus.
	f.spawn("Schützen",house.center,4,false,false)
	var team=f.squads.back()
	for i in 4: team.members[i]=house.floor.to_global(Vector3(-2+i,0,1))
	wait(f)
	assert(open(house) and whole.filter(open).size()==1)
	assert(house.open==1 and whole.filter(func(h): return h.open>0).size()==1)
	for i in 4: team.members[i]=house.center+Vector3(0,0,60)
	team.pos=team.members[0]
	wait(f)
	assert(house.seen.is_empty() and house.open==0)
	# Gegner verraten sich nur, wenn sie gesehen werden.
	f.spawn("Feindschützen",house.center,4,true,false)
	var foe=f.squads.back()
	for i in 4: foe.members[i]=house.floor.to_global(Vector3(-2+i,0,1))
	f.reveal_map=false
	for id in foe.ids: assert(not f.vision.sees(id,false))
	wait(f)
	assert(not open(house))
	f.reveal_map=true
	wait(f)
	assert(open(house))
	foe.hp=0
	# Der Zeiger öffnet es, Ausgewählte dahinter auch.
	wait(f)
	wait(f,40,house.center)
	assert(open(house) and house.open==0)
	wait(f)
	assert(not open(house))
	f.focus=house.center
	f.distance=40
	f.update_camera()
	var behind=house.center+(house.center-f.cam.position)*Vector3(1,0,1)*.16
	f.groups.choose(team.ids)
	for i in 4: team.members[i]=behind+Vector3(i*.4,0,0)
	wait(f)
	assert(open(house))
	# Angeschlagen bleibt das Stück stehen, erst wenn eine Seite nachgibt, fällt das Dach. Die Ruine bleibt begehbar.
	var side=f.lines[house.edges[1]]
	f.debris.walls(side.pieces[0].position,80,side)
	assert(house.wounds.size()>0 and house.wounds[0].w>.5)
	# An der Wand entsteht kein Erdkrater, auf freiem Feld schon.
	var holes=f.primary_armor.holes.size()
	f.primary_armor.crater(side.pieces[0].position)
	assert(f.primary_armor.holes.size()==holes)
	assert(side.pieces[0].scale.y==1 and f.debris.half(side,side.pieces[0].position) and house.shell!=null)
	for piece in side.pieces: f.debris.walls(piece.position,300,side)
	assert(house.shell==null and house.upper.visible)
	assert(absf(side.pieces[0].get_child(1).global_basis.y.length()-1)<.01)
	wait(f)
	var back=f.lines[house.edges[0]]
	f.debris.walls(back.pieces[0].position,300,back)
	assert(not house.deco.visible)
	for piece in back.pieces: f.debris.walls(piece.position,300,back)
	assert(not house.upper.visible)
	# Ein Panzer bricht die Wand mit dem Bug, nicht erst mit der Mitte, und reißt den Zwischenboden mit.
	var next=f.buildings.filter(func(b): return b.get("shell")!=null)[0]
	var tank=f.vehicles.filter(func(v): return v.owner==1 and v.kind=="panzer")[0]
	var way=next.floor.global_basis.z.normalized()
	tank.hull.rotation.y=atan2(way.x,way.z)
	tank.hull.position=next.center+way*9
	f.drive_grid.ram(tank,tank.hull.position-way*.1)
	assert(next.shell!=null)
	tank.hull.position=next.center+way*7
	f.drive_grid.ram(tank,tank.hull.position-way*.1)
	assert(next.shell==null and next.upper.visible)
	tank.hull.position=next.center+way*1
	f.drive_grid.ram(tank,tank.hull.position-way*.1)
	assert(not next.upper.visible)
	var t=Time.get_ticks_usec()
	for i in 200: f.houses.tick(.016,house.center)
	print("Je Bild %.3f ms"%((Time.get_ticks_usec()-t)/200000.0))
	print("HAUS OK")
	quit()
