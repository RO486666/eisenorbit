extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	set_meta("legacy_scenes",true)
	var s=load("res://gefecht.tscn").instantiate()
	root.add_child(s)
	current_scene=s
	s.set_process(false)
	await process_frame
	assert(s.enemies.is_empty() and s.squads.size()==5)
	var start=Vector3(7,0,4)
	var finish=Vector3(7,0,-6)
	var pos=start
	var route={}
	var detour=0.0
	for i in 400:
		pos=s.roads.advance(route,pos,finish,.06)
		detour=maxf(detour,absf(pos.x-7))
		assert(s.lines[1].curve.get_closest_point(pos).distance_to(pos)>.4)
	assert(pos==finish and detour>4.8)
	s.damage_walls(s.walls[1],50)
	assert(not s.lines[1].broken)
	s.damage_walls(s.walls[1],50)
	assert(s.lines[1].broken and s.snap(s.walls[1])<0)
	pos=start
	for i in 200:
		pos=s.roads.advance(route,pos,finish,.06)
		assert(absf(pos.x-7)<.01)
	assert(pos==finish)
	print("WEGE OK ",detour)
	var a=s.squads[0]
	s.send(a,s.zone)
	for i in 1800: s.fight(.02)
	assert(s.gauge==10 and a.hp==800 and a.pos==s.zone)
	s.supplies=120
	s.income=0
	s.sectors[0].owner=0
	s.sectors[0].progress=0
	a.pos=Vector3(-6,0,9)
	a.goal=a.pos
	for i in a.ids.size(): a.members[i]=s.member_plan(a,i).goal
	s.advance_members(a,0)
	s.toggle_enemies(true)
	assert(s.enemies.size()==3 and s.elapsed_battle==0)
	s.send(a,s.walls[0])
	for i in 225: s._process(.016)
	assert(a.cover==0)
	assert(s.protected_by_wall(a,a.pos+Vector3.FORWARD*10))
	assert(not s.protected_by_wall(a,a.pos+Vector3.RIGHT*10))
	s.command("Kanone")
	s.target_order(s.enemies[0].pos)
	for i in 85: s._process(.016)
	assert(s.enemies[0].hp<500 and s.lines[2].broken)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://kampf.png")
	s.command("Granate")
	s.target_order(s.zone)
	for i in 110: s._process(.016)
	assert(s.scorch.size()==2)
	s.select(1)
	s.dig()
	s.draft.append(Vector3(-16,0,9))
	s.extend_line(Vector3(-9,0,9))
	s.extend_line(Vector3(-3,0,13))
	assert(s.plans.size()>=4)
	s.confirm_line()
	assert(s.job.size()>0 and s.supplies<120)
	s.engineer.stress=1
	s.excavate(.5)
	assert(s.job.progress==0)
	s.engineer.stress=0
	s.select(0)
	for i in 530: s._process(.016)
	assert(s.job.is_empty() and s.lines.size()==5)
	assert(s.engineer.cover==4)
	assert(s.engineer.members[0].distance_to(s.place(4,0,4))<.2)
	assert(s.protected_by_wall(s.engineer,s.walls[4]+(s.walls[4]-s.engineer.pos)*8))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://graben.png")
	s.send(a,s.walls[4])
	assert(s.engineer.line==-1 and a.line==4)
	s.send(a,s.zone)
	for i in 2400: s._process(.016)
	if s.enemies.is_empty(): s.toggle_enemies(true)
	s.gauge=-10
	a.hp=0
	s.squads[1].hp=0
	s.tank_goal=s.tank.position+Vector3.FORWARD*2
	for i in 80: s._process(.02)
	assert(s.tank.position.distance_to(s.tank_goal)<.11)
	s.toggle_enemies(true)
	assert(s.enemies.is_empty() and s.squads.size()==5 and s.lines.size()==5)
	s.toggle_enemies(true)
	for team in s.enemies: team.hp=0
	s.fight(.02)
	assert(s.enemies.is_empty())
	s.restart()
	await process_frame
	await process_frame
	await process_frame
	assert(current_scene!=null and current_scene.enemies.is_empty())
	print("BATTLE OK")
	await create_timer(.3).timeout
	quit()
