extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var s=load("res://gefecht.tscn").instantiate()
	root.add_child(s)
	s.set_process(false)
	await process_frame
	var a=s.squads[0]
	var path=PackedVector3Array()
	for i in 12: path.append(Vector3(-14+i*2.4,0,16))
	s.build(path,true)
	s.preview_at(path[0])
	assert(s.preview.filter(func(m): return m.visible).size()==8)
	var left=s.preview[0].position
	s.preview_at(path[-1])
	assert(s.preview[0].position.x>left.x+12)
	s.preview_at(Vector3(0,0,24))
	assert(s.preview.all(func(m): return not m.visible))
	var before=a.members.duplicate()
	assert(s.pick_soldier(s.cam.unproject_position(a.members[7]+Vector3.UP*.9)))
	assert(s.groups.chosen==[a.ids[7]])
	s.preview_at(path[2])
	assert(s.preview[0].visible and not s.preview[1].visible)
	var target=s.preview[0].position-Vector3.UP*.1
	s.move_selected(path[2])
	var single=s.solo
	assert(single.hp==100 and a.hp==700)
	for i in 400: s._process(.02)
	assert(single.members[0].distance_to(target)<.1)
	assert(s.cockpit.cards[0].visible and s.cockpit.cards[0].get_meta("ids").has(single.ids[0]))
	assert(a.node.material_override.get_shader_parameter("moving_mask")==0)
	s.move_selected(before[7])
	for i in 400: s._process(.02)
	s.rejoin()
	assert(a.hp==800 and s.squads.size()==3)
	for j in 7: assert(a.members[j].distance_to(before[j])<.01)
	s.select(0)
	s.move_selected(path[0])
	s.select(1)
	s.move_selected(path[-1])
	for i in 450: s._process(.02)
	assert(a.posts.is_empty() and a.cover==4 and s.squads[1].cover==4)
	assert(a.pos.distance_to(s.squads[1].pos)>10)
	s.damage_walls(s.walls[1],100)
	s.preview_at(s.walls[1])
	assert(s.preview.all(func(m): return not m.visible))
	s.sectors[0].owner=1
	s.depot_mode()
	s.start_depot(s.zone)
	for i in 1000: s._process(.02)
	assert(s.depots.size()==1)
	a.pos=s.zone
	s.groups.hurt(a,0,50)
	s.grenades=0
	s.armor.shells=0
	s.supply(5)
	assert(a.hp==800 and s.grenades==1 and s.armor.shells==1)
	print("STELLUNG OK")
	quit()
