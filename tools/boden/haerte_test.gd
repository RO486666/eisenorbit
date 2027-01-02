extends SceneTree
## Schwierigkeit: wirkt auf Treffer, Angriffe und Nachschub und bleibt für die nächste Runde.

func _initialize():
	set_meta("haerte",2)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	assert(f.front.hard==2)
	if f.cinema!=null: f.cinema.finish()
	if not f.enemy_deployed: f.toggle_enemies()
	var foe=f.squads.filter(func(s): return s.enemy and not s.mg and s.title=="Feindschützen")[0]
	var own=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	var odds=func(a,b):
		var all=[]
		for level in 3:
			f.front.hard=level
			all.append(load("res://beschuss.gd").chance(f,a,0,b,0,1.0))
		return all
	var hits=odds.call(foe,own)
	assert(hits[0]<hits[1] and hits[1]<hits[2])
	var mine=odds.call(own,foe)
	assert(mine[0]==mine[1] and mine[1]==mine[2])
	var foes=f.vehicles.filter(func(v): return v.owner<0)
	assert(foes[0].pace()>1.0 and f.primary_armor.pace()==1.0)
	assert(f.front.hard==2 and f.front.level_up(f)=="Leicht")
	assert(get_meta("haerte")==0)
	print("HÄRTE OK")
	quit()
