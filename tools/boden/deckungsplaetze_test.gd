extends SceneTree
# Deckungsplätze an vielen Stellen der Karte: niemand steht im anderen, keiner auf der falschen Wandseite, keiner ohne Deckung.
const Search=preload("res://stellungssuche.gd")
func _init(): run.call_deferred()
func run():
	set_meta("wurf",12)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	await process_frame
	f.set_process(false)
	# Ein Teil der Häuser ist zerschossen, sonst fallen Lücken nicht auf.
	for h in f.buildings.slice(0,8):
		for k in [1,2]:
			var line=f.lines[h.edges[k]]
			for piece in line.pieces.slice(0,2): f.debris.walls(piece.position,300,line)
	var team=f.squads.filter(func(s): return not s.enemy and s.ids.size()==8)[0]
	f.groups.choose(team.ids)
	var spots=[]
	for o in f.sandbox.props:
		if o.solid and Search.SIZE.has(o.kind): spots.append([o.position+Vector3(.3,0,.9),o.kind])
	for h in f.buildings:
		spots.append([h.floor.to_global(Vector3(0,0,4.3)),"haus"])
		spots.append([h.floor.to_global(Vector3(5.3,0,0)),"haus"])
	for l in f.lines:
		if not l.get("house",false) and not l.broken: spots.append([l.curve.sample_baked(l.curve.get_baked_length()*.5)+Vector3(.3,0,.3),"wall"])
	var sum={}
	var clock=Time.get_ticks_usec()
	for i in spots.size():
		if i%3: continue
		var p=spots[i][0]
		var plan=Search.plan(f,p)
		if plan.is_empty(): continue
		var r=sum.get_or_add(spots[i][1],{"n":0,"liegt":0,"weit":0,"eng":0,"nackt":0,"stein":0,"men":0})
		r.n+=1
		for a in plan.size():
			var s=plan[a]
			r.men+=1
			if s.get("down",false): r.liegt+=1
			elif not s.get("bush",false) and f.ducken.height(s,s.goal)<=0: r.nackt+=1
			if s.goal.distance_to(p)>7.5: r.weit+=1
			for b in a:
				if plan[b].goal.distance_to(s.goal)<1.05: r.eng+=1
			for h in f.buildings:
				if h.id<8 and f.houses.inside(h,s.goal): r.stein+=1
	var all={"men":0,"eng":0,"nackt":0,"stein":0,"liegt":0}
	for k in sum:
		for key in all: all[key]+=sum[k][key]
	print("Plätze ",all,"  %.1f ms je Plan"%((Time.get_ticks_usec()-clock)/1000.0/maxf(1,spots.size()/3.0)))
	assert(all.men>500 and all.stein==0 and all.nackt==0)
	assert(all.eng<all.men*.01 and all.liegt<all.men*.45)
	print("DECKUNGSPLAETZE OK")
	quit()
