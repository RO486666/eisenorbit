extends SceneTree
# Spielt eine ganze Runde bis zur Fabrik: fordert am Schiff an, nimmt Flaggen, greift an.
# godot --headless --path . -s runde_test.gd -- seed=3 zeit=1200
var f
var log_next=0.0

func _initialize(): call_deferred("run")

func arg(key,fallback):
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="): return int(a.get_slice("=",1))
	return fallback

func men(enemy):
	var n=0
	for s in f.squads: if s.enemy==enemy and s.hp>0: n+=s.ids.size()
	return n

var going=false

func plan_attack(target):
	# So spielt ein ruhiger Mensch: an der letzten Flagge sammeln, dann gemeinsam vor.
	var ready=[]
	for s in f.squads:
		if s.enemy or s.hp<=0 or s.has("unload") or s.get("runner",false) or f.busy(s) or f.is_vehicle_rider(s) or s.title=="Nachschub" or s.title=="Besatzung": continue
		if s.stress<1: ready.append(s)
	var rally=Vector3(-84,0,2)+f.front.home()
	for k in f.sectors:
		if k.owner==1 and k.pos.distance_to(target)<rally.distance_to(target): rally=k.pos
	var near=0
	for s in ready: if s.pos.distance_to(rally)<26 or s.pos.distance_to(target)<30: near+=s.ids.size()
	# Genug Männer oder genug Panzer: los.
	var armor=f.vehicles.filter(func(v): return v.owner==1 and v.hp>50 and not v.dry() and (v.hull.position.distance_to(rally)<30 or v.hull.position.distance_to(target)<40)).size()
	if near>=26 or near>=14 and armor>=6: going=true
	elif near<11: going=false
	var i=0
	for s in ready:
		var support=s.title in ["Scharfschütze","Aufklärer","Sanitäter","Pioniere"]
		var goal=target if going else rally
		var slot=Vector3((i%3-1)*5-(14 if support else 0),0,((i/3)%5-2)*5)
		i+=1
		if s.get("aiming",false) and s.pos.distance_to(target)>10: continue
		var d=s.pos.distance_to(goal)
		var q=goal+slot if d<32 else s.pos.lerp(goal,26/d)+slot*.5
		# Wer nicht vorankommt (See, Haus), bekommt gleich das ganze Ziel, die Wegsuche führt ihn herum.
		if d>32 and s.get("bot_at",Vector3.INF).distance_to(s.pos)<3: q=goal+slot
		s.bot_at=s.pos
		q=f.roads.world(f.roads.free_cell(q))
		if s.pos.distance_to(s.goal)<2 and s.pos.distance_to(q)>4 or q.distance_to(goal)<12 and s.goal.distance_to(goal)>30: f.send(s,q)
	i=0
	for v in f.vehicles:
		if v.owner!=1 or v.hp<=0 or v.unload!=null: continue
		i+=1
		if v.repairing: continue
		if v.hp<60 and v.inventory.get("kits",0)>0 and f.Specials.nearest_foe(f,v,45,true)==null:
			f.select_vehicle(v)
			v.repair()
			continue
		if not v.can_drive(): continue
		var goal=target if going else rally
		var p=v.hull.position
		if v.dry():
			if p.distance_to(rally)>12 and p.distance_to(v.goal)<2: v.set_goal(f.drive_grid.world(f.drive_grid.closest_free(rally+rally.direction_to(p)*9)))
			continue
		if p.distance_to(goal)<(50.0 if v.kind=="art" else 14.0): continue
		if p.distance_to(v.goal)<2 and f.Specials.nearest_foe(f,v,minf(44,v.spec.reach),true)==null:
			var q=p.lerp(goal,minf(1,18/p.distance_to(goal)))+Vector3(0,0,(i%4-1.5)*7)
			v.set_goal(f.drive_grid.world(f.drive_grid.closest_free(q)))

func run():
	set_meta("volk",["dominat","vael","schwarm"][arg("volk",0)])
	set_meta("haerte",arg("haerte",1))
	set_meta("karte",arg("karte",0))
	set_meta("wurf",arg("wurf",0))
	set_meta("welt",arg("welt",0))
	if arg("halten",0)==1: set_meta("auftrag","halten")
	f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.rng.seed=arg("seed",1)
	f.front.rng.seed=arg("seed",1)
	if not f.enemy_deployed: f.toggle_enemies()
	var limit=arg("zeit",1500)
	var order=[0,1,2,3]
	var wish=[9,0,2,0,1,9,2,0,7,10,0,1,11,2,5]
	var wi=0
	var clock=Time.get_ticks_msec()
	var next=0.0
	print("START eigene ",men(false)," gegner ",men(true)," Panzer ",f.vehicles.filter(func(v): return v.owner<0).size())
	while f.battle.time<limit and not f.front.finished and Time.get_ticks_msec()-clock<arg("echt",100)*1000:
		f.fight(.1)
		if f.battle.time>next:
			next=f.battle.time+3
			var entry=f.Units.LIST[wish[wi%wish.size()]]
			if f.docked() and f.supplies>=entry.cost+30 and f.ship.waiting.size()<3 and men(false)<(110 if f.front.more>0 else 90):
				f.ship.request(entry)
				wi+=1
			var target=f.front.factory
			for k in order:
				if f.sectors[k].owner!=1:
					target=f.sectors[k].pos
					break
			if f.front.stand!=null:
				target=f.sectors[1].pos
				going=true
			plan_attack(target)
		if f.battle.time>log_next:
			log_next=f.battle.time+(60 if f.front.sealed() else 20)
			print("t=%4d  eigene %3d/%d  gegner %3d/%d  Flaggen %s  Nachschub %d  Fabrik %s"%[f.battle.time,men(false),f.vehicles.filter(func(v): return v.owner==1 and v.hp>0).size(),men(true),f.vehicles.filter(func(v): return v.owner<0 and v.hp>0).size(),f.sectors.map(func(s): return s.owner),f.supplies,f.front.plant.get("hp","?")])
	print("ENDE t=%d gewonnen=%s  %s  real %.0fs"%[f.battle.time,f.front.finished,f.notice+" "+str(f.squads.filter(func(q): return q.hp>0 and not q.enemy).map(func(q): return q.title)),(Time.get_ticks_msec()-clock)*.001])
	assert(f.front.finished)
	print("RUNDE OK")
	quit()
