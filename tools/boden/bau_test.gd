extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.clear_enemies()
	for entry in [["Pioniere","Graben"],["Schützen","Sandsäcke"]]:
		var base=Vector3(-70,0,-20 if entry[1]=="Graben" else -44)
		f.spawn(entry[0],base,4,false,false)
		var team=f.squads.back()
		f.deposit_supply(400)
		f.groups.choose(team.ids)
		f.works.begin(entry[1])
		assert(f.mode==entry[1])
		f.draft.append(base+Vector3(4,0,-5))
		f.drawing=true
		f.extend_line(base+Vector3(4,0,5))
		var n=f.plans.size()
		assert(n>=3)
		var before=f.lines.size()
		var money=f.supplies
		f.confirm_line()
		assert(f.supplies==money-n*f.works.COST[entry[1]])
		# Ein Abschnitt nach dem anderen, der erste schützt schon, bevor der letzte steht.
		var steps=[]
		for i in 1800:
			f.fight(.05)
			if f.lines.size()-before!=(steps[-1][0] if steps else 0): steps.append([f.lines.size()-before,f.battle.time])
			if f.works.sites.is_empty(): break
		assert(f.works.sites.is_empty() and f.lines.size()==before+n and steps.size()==n)
		assert(f.lines.back().deep==(entry[1]=="Graben"))
		assert(steps[-1][1]-steps[0][1]>3)
		for i in 100: f.fight(.05)
		assert(team.posts.values().any(func(p): return p.idx>=before))
		print(entry[1]," ",steps.map(func(s): return snappedf(s[1],.1)))
	# Jeder Soldat trägt zwei Säcke, zwei ergeben einen Abschnitt. Pioniere tragen fünf.
	f.spawn("Schützen",Vector3(-60,0,-80),4,false,false)
	var few=f.squads.back()
	f.groups.choose(few.ids)
	f.works.begin("Sandsäcke")
	assert(f.works.limit()==4)
	# Auf freiem Feld wäre Platz für fünfzehn Abschnitte.
	for z in range(-100,100,8):
		if range(16).any(func(i): return f.snap(Vector3(-56+i*2.4,0,z))>=0): continue
		f.draft.append(Vector3(-56,0,z))
		f.extend_line(Vector3(-20,0,z))
		break
	assert(f.plans.size()<=4 and f.plans.size()>0)
	f.works.take([few],8)
	f.clear_draft()
	f.mode=""
	f.works.begin("Sandsäcke")
	assert(f.mode=="")
	f.spawn("Pioniere",Vector3(-60,0,-90),4,false,false)
	f.groups.choose(f.squads.back().ids)
	f.works.begin("Sandsäcke")
	assert(f.works.limit()==10)
	f.mode=""
	var t=Time.get_ticks_usec()
	f.build(PackedVector3Array([Vector3(-64,0,-60),Vector3(-61.6,0,-60)]),false)
	print("Neuer Abschnitt %.1f ms"%((Time.get_ticks_usec()-t)/1000.0))
	var cells=f.roads.occupancy.duplicate()
	f.rebuild_routes()
	assert(cells==f.roads.occupancy)
	# Ein neuer Befehl bricht den Bau ab.
	var team=f.squads.back()
	for id in team.ids: f.groups.people[id].erase("bags")
	f.groups.choose(team.ids)
	f.works.begin("Sandsäcke")
	f.draft.append(Vector3(-60,0,-52))
	f.extend_line(Vector3(-60,0,-40))
	f.confirm_line()
	f.send(team,Vector3(-80,0,-44))
	f.fight(.05)
	assert(f.works.sites.is_empty())
	print("BAU OK")
	quit()
