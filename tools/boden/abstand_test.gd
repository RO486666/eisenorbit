extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var center=Vector3(-32,0,45)
	for enemy in [false,true]:
		var points=[]
		for i in 3:
			f.spawn("Reserve",center+Vector3.BACK*10,6,enemy,false)
			var s=f.squads.back()
			if enemy: f.front.defense.move(f,s,center)
			else: f.send(s,center)
			for j in s.ids.size():
				var p=f.member_plan(s,j).goal
				assert(not points.any(func(q): return q.distance_to(p)<1.69))
				points.append(p)
		assert(points.size()==18)
	# Compare the spatial index with the full traversal across the town.
	var rng=RandomNumberGenerator.new()
	rng.seed=83
	for i in 256:
		var a=f.sectors[0].pos+Vector3(rng.randf_range(-32,32),rng.randf_range(.4,2),rng.randf_range(-32,32))
		var b=f.sectors[0].pos+Vector3(rng.randf_range(-32,32),rng.randf_range(.4,2),rng.randf_range(-32,32))
		var fast=f.wall_intercept(a,b)
		f.front.enabled=false
		var full=f.wall_intercept(a,b)
		f.front.enabled=true
		assert(fast==full or (fast!=null and full!=null and fast.is_equal_approx(full)))
	print("ABSTAND OK")
	quit()
