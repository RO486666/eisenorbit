extends SceneTree
# Gräben: wirklich tiefer, aus ihnen kann man schießen, sie schützen, Pioniere heben sie aus, schwere Treffer verschütten sie.

func _initialize(): call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	f.set_meta("graben_pruefen",true)
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.clear_enemies()
	f.front.timer=9999
	# Freies Feld suchen
	var c=null
	for x in range(-80,80,6):
		for z in range(-80,80,6):
			if c==null and range(-7,8).all(func(i): return range(-7,8).all(func(j): return f.snap(Vector3(x+i*1.5,0,z+j*1.5))<0)): c=Vector3(x,0,z)
	assert(c!=null)
	var path=PackedVector3Array()
	for i in 5: path.append(c+Vector3(-4.8+i*2.4,0,0))
	f.build(path,true)
	var line=f.lines.size()-1
	var spot=f.post(line,.4)
	assert(f.trenches.depth(spot)>.85 and f.trenches.depth(c+Vector3(0,0,6))==0)
	assert(f.trenches.tiles.values().any(func(n): return n.mesh!=null))
	# Wer drin steht, sinkt ein, schießt aber noch hinaus.
	var team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	for i in team.ids.size():
		var t=(i+.5)/team.ids.size()
		team.posts[i]={"goal":f.post(line,t),"idx":line,"anchor":t}
		team.members[i]=team.posts[i].goal
	team.pos=c+Vector3(0,0,1)
	team.goal=team.pos
	f.spawn("Feindschützen",c+Vector3(0,0,-20),4,true,false)
	var foe=f.squads.back()
	foe.hp=9000
	for i in 30:
		f.fight(.05)
		f.formation(team)
		team.drawn=f.battle.time-.1
	assert(team.ids.all(func(id): return f.trenches.inside(f.groups.people[id])))
	assert(f.firing_origin(team,3,foe.members[0]+Vector3.UP)!=null)
	assert(f.Beschuss.cover_factor(f,foe,team,3,team.members[3])<=.1)
	assert(f.Beschuss.cover_factor(f,{"pos":c+Vector3(0,0,20)},team,3,team.members[3])==1.0)
	# Leichtes macht nichts, ein schwerer Treffer verschüttet nur das eine Stück.
	f.damage_walls(c+Vector3(-3.6,0,.5),60)
	assert(f.trenches.depth(f.post(line,.12))>.85)
	f.damage_walls(c+Vector3(-3.6,0,.5),150)
	assert(f.trenches.depth(f.post(line,.12))<.45 and f.trenches.depth(f.post(line,.9))>.85)
	assert(not f.lines[line].broken)
	# Pioniere graben Stück für Stück, ein Abbruch schüttet das halbe Stück wieder zu.
	f.clear_enemies()
	f.spawn("Pioniere",c+Vector3(0,0,8),4,false,false)
	var crew=f.squads.back()
	f.groups.choose(crew.ids)
	f.supplies=900
	f.works.begin("Graben")
	f.draft.append(c+Vector3(-5,0,6))
	f.extend_line(c+Vector3(5,0,6))
	assert(f.plans.size()>=3)
	f.works.confirm()
	var site=f.works.sites.back()
	var seen=0.0
	for i in 2000:
		f.fight(.05)
		for part in site.parts: if part.piece!=null and not part.ready: seen=maxf(seen,f.trenches.depth(part.piece.position+part.piece.basis.z.normalized()))
		if site.parts.any(func(p): return p.ready) and seen>.3: break
	assert(seen>.3 and site.parts.any(func(p): return p.ready))
	var made=f.trenches.digs.size()
	for i in 60: f.fight(.05)
	var half=site.parts.filter(func(p): return p.piece!=null and not p.ready)
	f.works.stop(site)
	for p in half: assert(f.trenches.digs.size()<=made+1 and not f.trenches.digs.has(f.trenches.key((p.a+p.b)*.5)))
	var t=Time.get_ticks_usec()
	f.build(PackedVector3Array([c+Vector3(-4.8,0,-6),c+Vector3(-2.4,0,-6)]),true)
	print("Ein Stück kostet %.1f ms"%((Time.get_ticks_usec()-t)*.001))
	print("GRABEN OK")
	quit()
