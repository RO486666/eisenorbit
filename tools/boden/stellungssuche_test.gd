extends SceneTree

const Search=preload("res://stellungssuche.gd")

func _initialize():
	set_meta("practice",true)
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var team=f.squads[1]
	f.groups.choose(team.ids)
	var p=Vector3(0,0,-29)
	f.sandbox.make_prop("crate",p)
	var plans=Search.plan(f,p)
	assert(plans.size()==4)
	assert(plans.filter(func(a): return a.has("prop")).size()==2)
	assert(plans.filter(func(a): return a.has("down")).size()==2)
	f.move_selected(p)
	for i in 4: team.members[i]=plans[i].goal
	f.advance_members(team,.05)
	assert(f.groups.people[team.ids[2]].prone)
	assert(f.groups.people[team.ids[0]].crouched)
	var container=Vector3(-19,0,20)
	var mixed=f.squads[0].ids.duplicate()
	mixed.append(f.engineer.ids[0])
	f.groups.choose(mixed)
	plans=Search.plan(f,container)
	assert(plans.size()==9)
	assert(plans.filter(func(a): return a.get("prop")==container).size()==4)
	assert(f.roads.grid.is_point_solid(f.roads.cell(container)))
	f.move_selected(container)
	for i in 9:
		var s=f.groups.find_unit(mixed[i])
		assert(f.member_plan(s,s.ids.find(mixed[i])).goal==plans[i].goal)
	for step in 480:
		for s in f.squads:
			if s.ids.any(func(id): return mixed.has(id)): f.advance_members(s,.05)
	for i in 9:
		assert(f.groups.people[mixed[i]].pos.distance_to(plans[i].goal)<.25)
	var wall=Vector3(10,0,-23)
	f.wall(wall)
	var idx=f.lines.size()-1
	f.upgrade_test_wall(f.lines[idx])
	var end=f.post(idx,.95)
	team.members[0]=end
	team.posts[0]={"idx":idx,"goal":end,"anchor":.95}
	var aim=end+Vector3(0,.8,-7)
	assert(f.wall_intercept(f.rifle_point(team,0),aim)!=null)
	assert(f.firing_origin(team,0,aim)!=null)
	team.members[0]=f.post(idx,.5)
	team.posts[0].goal=team.members[0]
	assert(f.firing_origin(team,0,team.members[0]+Vector3(0,.8,-7))==null)
	f.primary_armor.hull.position=wall+Vector3(8,0,0)
	f.primary_armor.hull.rotation.y=0
	f.groups.choose(f.squads[0].ids)
	plans=Search.plan(f,end)
	assert(plans.any(func(a): return a.has("tank")) and plans.any(func(a): return a.idx==idx))
	print("STELLUNGSSUCHE OK")
	quit()
