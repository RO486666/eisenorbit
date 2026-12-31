extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.toggle_enemies()
	var l=f.logistics
	assert(l.boxes.size()==3)
	f.select(2)
	f.cockpit.update_commands()
	f.cockpit.command_buttons.cargo.pressed.emit()
	var base_box=l.selected_box(f)
	for i in 100: f.fight(.1)
	print("Abholung ",base_box.node.position," ",f.armor.hull.position," ",f.armor.stop_reason())
	assert(base_box.moving and f.armor.stop_reason()=="")
	l.command(f)
	var b=l.boxes[0]
	var p=Vector3(-27,0,95)
	for obj in f.sandbox.props:
		if absf(obj.position.z-p.z)<15: obj.solid=false
	f.rebuild_routes()
	l.drop(b,p)
	f.spawn("Schützen",p+Vector3.RIGHT*7,2,false,false)
	var squad=f.squads.back()
	squad.origin=0
	var ids=squad.ids.duplicate()
	f.groups.choose(ids)
	l.command(f)
	for i in 45: f.fight(.1)
	assert(b.moving and b.ids.size()==2 and not b.circle.visible)
	f.groups.move(p+Vector3.BACK*7)
	for i in 50: f.fight(.1)
	assert(b.node.position.distance_to(p)>5 and b.moving)
	var man=f.groups.people[ids[0]]
	man.inventory.ammo=0
	l.tick(f,1)
	assert(man.inventory.ammo==0)
	l.command(f)
	l.tick(f,1)
	assert(man.inventory.ammo==120 and b.stock==480 and b.circle.visible)
	f.select(2)
	var v=f.primary_armor
	v.hull.position=p+Vector3.LEFT*6
	v.set_goal(v.hull.position)
	l.command(f)
	for i in 65: f.fight(.1)
	assert(b.tank==v and b.moving)
	l.command(f)
	v.inventory.cannon=18
	v.inventory.mg=570
	l.tick(f,1)
	assert(v.inventory.cannon==20 and v.inventory.mg==600 and b.stock==410)
	b.stock=5
	v.inventory.mg=500
	l.tick(f,1)
	assert(not l.boxes.has(b) and v.inventory.mg==505)
	f.sandbox.damage(l.boxes[0].node.position,99,1)
	l.tick(f,1)
	assert(l.boxes.size()==1)
	v.hull.position=p+Vector3.LEFT*13
	v.hull.rotation.y=0
	v.set_goal(v.hull.position)
	v.hit(v.hull.position+Vector3.LEFT*10,120)
	assert(v.track)
	v.toggle_crew()
	assert(v.repairing and not v.tools_ready)
	var saw_tools=false
	for i in 160:
		f.fight(.1)
		if v.tools_ready and v.repair_time==0: saw_tools=true
	assert(saw_tools and v.hp==100 and v.inventory.kits==1 and v.owner==1)
	f.spawn("Schützen",p,1,false,false)
	var patient=f.squads.back()
	patient.origin=0
	var id=patient.ids[0]
	f.groups.hurt(patient,0,100)
	var carried=false
	for i in 180:
		f.fight(.1)
		for j in f.rescue.jobs.values():
			if j.phase==1: carried=true
	assert(carried and f.groups.people[id].hp>=55 and not f.groups.find_unit(id).is_empty())
	print("LOGISTIK OK")
	quit()
