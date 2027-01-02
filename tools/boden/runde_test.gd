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

func plan_attack(target):
	# So spielt ein ruhiger Mensch: sammeln, Panzer vorn, Schützen dahinter.
	var ready=[]
	for s in f.squads:
		if s.enemy or s.hp<=0 or s.has("unload") or s.get("runner",false) or f.busy(s) or f.is_vehicle_rider(s) or s.title=="Nachschub": continue
		if s.stress>1: continue
		ready.append(s)
	var i=0
	for s in ready:
		if s.has("attack"): continue
		var foe=f.front.defense.contact(f,s.pos,1) # Lage auffrischen
		var gap=16.0 if s.title in ["Scharfschütze","Aufklärer","Sanitäter","Pioniere"] else 0.0
		var d=s.pos.distance_to(target)
		var q=target+target.direction_to(f.headquarters.position)*gap+Vector3((i%3-1)*5,0,((i/3)%5-2)*5)
		if d>45: q=s.pos.lerp(target,22/d)+Vector3(0,0,(i%5-2)*3)
		if s.pos.distance_to(s.goal)<2 and not s.get("aiming",false) and s.pos.distance_to(q)>4: f.send(s,q)
		i+=1
	i=0
	for v in f.vehicles:
		if v.owner!=1 or v.hp<=0 or v.unload!=null or not v.can_drive(): continue
		i+=1
		if v.hp<45 and v.inventory.get("kits",0)>0:
			if not v.repairing: v.repair()
			continue
		var p=v.hull.position
		var busy=v.last_target_time if false else false
		var gap=45.0 if v.kind=="art" else 13.0
		if p.distance_to(target)<gap+4: continue
		if p.distance_to(v.goal)<2 and f.Specials.nearest_foe(f,v,v.spec.reach-3,true)==null:
			var q=p.lerp(target,minf(1,22/p.distance_to(target)))+Vector3(0,0,(i%4-1.5)*7)
			v.set_goal(f.drive_grid.world(f.drive_grid.closest_free(q)))

func run():
	f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.rng.seed=arg("seed",1)
	f.front.rng.seed=arg("seed",1)
	if not f.enemy_deployed: f.toggle_enemies()
	var limit=arg("zeit",1200)
	var order=[0,1,2,3]
	var wish=[9,0,2,0,1,9,2,0,7,10,0,1,11,2,5]
	var wi=0
	var clock=Time.get_ticks_msec()
	var next=0.0
	print("START eigene ",men(false)," gegner ",men(true)," Panzer ",f.vehicles.filter(func(v): return v.owner<0).size())
	while f.battle.time<limit and not f.front.finished and Time.get_ticks_msec()-clock<arg("echt",170)*1000:
		f.fight(.1)
		if f.battle.time>next:
			next=f.battle.time+3
			var entry=f.Units.LIST[wish[wi%wish.size()]]
			if f.docked() and f.supplies>=entry.cost+30 and f.ship.waiting.size()<3 and men(false)<90:
				f.ship.request(entry)
				wi+=1
			var target=f.front.factory
			for k in order:
				if f.sectors[k].owner!=1:
					target=f.sectors[k].pos
					break
			plan_attack(target)
		if f.battle.time>log_next:
			log_next=f.battle.time+60
			print("t=%4d  eigene %3d/%d  gegner %3d/%d  Flaggen %s  Nachschub %d  Fabrik %s"%[f.battle.time,men(false),f.vehicles.filter(func(v): return v.owner==1 and v.hp>0).size(),men(true),f.vehicles.filter(func(v): return v.owner<0 and v.hp>0).size(),f.sectors.map(func(s): return s.owner),f.supplies,f.front.plant.get("hp","?")])
	print("ENDE t=%d gewonnen=%s  %s  real %.0fs"%[f.battle.time,f.front.finished,f.notice,(Time.get_ticks_msec()-clock)*.001])
	assert(f.front.finished)
	print("RUNDE OK")
	quit()
