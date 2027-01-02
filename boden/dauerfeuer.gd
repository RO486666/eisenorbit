extends RefCounted
## Dauerfeuer: Die Auswahl schießt ohne Pause auf eine Stelle, bis der Spieler etwas anderes befiehlt oder die Munition knapp wird.
## Das hält Gegner unten und zerlegt Deckung, kostet aber viel Munition. Normales Feuer heißt: Jeder sucht sich selbst seine Ziele.

const MODE="Dauerfeuer"
## Nähere Gegner gehen vor, sonst lässt sich der Trupp überrennen.
const CLOSE=12.0
## Dieser Anteil der Munition bleibt für den Notfall.
const RESERVE=.25
var f

func units():
	if f.selected==2: return [f.armor] if f.armor.owner==1 and f.armor.hp>0 else []
	return f.mouse.chosen_teams().filter(func(t): return not t.enemy and t.hp>0)

## Selbst gewähltes Feuer auf die Brut zählt nicht als Befehl, siehe brut.gd.
func firing(u): return u.get("barrage")!=null and not u.has("brut") if u is Dictionary else u.barrage!=null

func begin():
	if f.paused: return
	var list=units()
	if list.is_empty(): return f.tell("Trupp oder Panzer auswählen")
	if list.all(firing):
		for u in list: stop(u)
		f.mode=""
		return f.tell("Normales Feuer · jeder sucht selbst sein Ziel")
	f.clear_draft()
	f.mode="" if f.mode==MODE else MODE
	if f.mode!="": f.tell("Dauerfeuer · Stelle anklicken")

func stop(u):
	if u is Dictionary:
		u.erase("barrage")
		u.erase("brut")
	else:
		u.barrage=null
		u.fire_order=null

func order(p):
	f.mode=""
	var far=0
	var list=units()
	for u in list:
		if u is Dictionary:
			if f.busy(u): continue
			u.erase("attack")
			u.erase("rocket_target")
			u.erase("brut")
			u.barrage=p
			u.barrage_idle=0.0
			for id in u.ids: f.groups.people[id].hold_fire=false
			var d=u.pos.distance_to(p)
			var reach=f.weapon_reach(u)
			if d>reach*.95:
				f.send(u,f.roads.world(f.roads.free_cell(p.lerp(u.pos,clampf(reach*.85/d,0,1)))))
				far+=1
		else:
			if u.kind=="flame" or p.distance_to(u.hull.position)>u.spec.reach: return f.tell("Außer Reichweite · %d m"%u.spec.reach)
			u.hunt=null
			u.fire_order=null
			u.barrage=p
	if not list.is_empty(): f.tell("Dauerfeuer"+(" · rückt erst auf Schussweite vor" if far>0 else ""))

func low(man,mg): return man.inventory.ammo<=(400 if mg else 120 if man.role=="Schützen" else 60)*RESERVE

func shoot(s):
	# Eine Salve eines Trupps. Gezielt wird auf die Stelle, getroffen wird, was dort steht oder davor.
	var p=s.barrage
	var reach=f.weapon_reach(s)*1.1
	var shooters=0
	var empty=0
	for i in s.ids.size():
		var man=f.groups.people[s.ids[i]]
		if low(man,s.mg):
			empty+=1
			continue
		if man.hold_fire or man.get("sprint",false) or man.get("next_round",0.0)>f.battle.time or s.members[i].distance_to(p)>reach: continue
		if f.rescue.jobs.has(man.id) or f.logistics.carrying(man.id): continue
		var aim=p+Vector3(f.rng.randf_range(-1.6,1.6),f.rng.randf_range(.35,1.35),f.rng.randf_range(-1.6,1.6))
		var start=f.rifle_point(s,i)
		var wall=f.wall_intercept(start,aim)
		if wall!=null and wall.distance_to(p)>6:
			# Über die eigene Deckung hinweg oder daneben vorbei
			start=f.firing_origin(s,i,aim)
			if start==null: continue
			wall=null
		var end=aim if wall==null else wall
		shooters+=1
		man.inventory.ammo-=1
		man.next_round=f.battle.time+(.13 if s.mg else 2.2 if s.title=="Scharfschütze" else .46)
		man.peek=start-f.rifle_point(s,i)
		f.vision.reveal(man.id,s.members[i])
		f.ducken.shot(man,man.role,s.members[i],f.member_plan(s,i))
		f.wucht.bolt(start,end,Color("8fe4ff"),f.rng.randf()*(.07 if s.mg else .3))
		if shooters==1: f.wucht.muzzle(start,start.direction_to(end),s.mg,false)
		if f.rng.randf()<.5: f.wucht.impact(end,wall!=null)
		if wall!=null: f.damage_walls(end,.4 if s.mg else .8)
		if f.front.hive!=null: f.front.hive.bullet(end,s.mg)
		graze(s,i,end)
	if shooters==0:
		if s.has("brut"): stop(s)
		elif empty==s.ids.size():
			stop(s)
			f.tell("%s: Munition knapp · Dauerfeuer endet"%s.title)
		elif s.pos.distance_to(s.goal)<.3:
			s.barrage_idle=s.get("barrage_idle",0.0)+.16
			if s.barrage_idle>5:
				stop(s)
				f.tell("%s: Kein freies Schussfeld"%s.title)
		s.delay=.16
		return
	s.barrage_idle=0.0
	s.kick=.12
	s.delay=.13 if s.mg else .3
	f.Beschuss.pressure(f,p,false,shooters*(.045 if s.mg else .05))

func graze(s,i,end):
	for v in f.squads:
		if not v.enemy or v.hp<=0 or v.pos.distance_squared_to(end)>300: continue
		for k in v.ids.size():
			if Vector2(v.members[k].x-end.x,v.members[k].z-end.z).length()>1.5: continue
			if f.rng.randf()<f.Beschuss.chance(f,s,i,v,k,f.Beschuss.cover_factor(f,s,v,k,v.members[k]))*.8:
				var before=v.ids.size()
				f.groups.bullet(v,k,f.rng.randf_range(20,38))
				if v.ids.size()<before: f.life.credit(s.ids[i])
			return

func tick():
	# Fahrzeuge: Sobald ein Schuss draußen ist, kommt der nächste Befehl.
	for v in f.vehicles:
		if v.barrage==null: continue
		if v.owner!=1 or v.hp<=0 or v.gun or not v.staffed(2):
			stop(v)
			continue
		if v.repairing or v.boarding or v.fire_order!=null: continue
		if v.barrage.distance_to(v.hull.position)>v.spec.reach: continue
		var foe=f.Specials.nearest_foe(f,v,minf(40,v.spec.reach),true) if v.kind=="panzer" else null
		if foe!=null and foe.has("vehicle"): continue
		if v.kind=="panzer":
			var kind="HE" if v.inventory.cannon>5 and v.ready_weapon("HE") else "Koax" if v.inventory.mg>150 and v.barrage.distance_to(v.hull.position)<=f.TANK_MG_RANGE else ""
			if kind=="" or not f.vision.clear(v.gun_node.global_position+Vector3.UP*.62,v.gun_node.global_position.lerp(v.barrage+Vector3.UP*.85,.9)):
				stop(v)
				f.tell("%s: %s"%[v.spec.name,"Munition knapp · Dauerfeuer endet" if kind=="" else "Schussbahn blockiert"])
				continue
			if kind=="HE": v.load_round("HE")
			v.pending=kind
			# Zwischen den Granaten rattert das MG weiter.
			if v.duel_time>.5 and v.inventory.mg>150 and v.coax_time<=0 and v.barrage.distance_to(v.hull.position)<=f.TANK_MG_RANGE and -v.gun_node.global_basis.z.dot(v.hull.position.direction_to(v.barrage))>.98:
				v.coax_time=.4
				v.burst(v.gun_node.to_global(Vector3(.5,.63,-2.68)),v.barrage+Vector3.UP*.85,v.barrage)
			v.fire_order=v.barrage
		elif v.kind=="art" and v.inventory.cannon<=3 or v.kind!="art" and v.inventory.mg<=100:
			stop(v)
			f.tell("%s: Munition knapp · Dauerfeuer endet"%v.spec.name)
		else:
			v.shots_left=3
			v.charge=0
			v.fire_order=v.barrage

func marks():
	var out=[]
	for s in f.squads: if s.hp>0 and firing(s): out.append([s.pos,s.barrage])
	for v in f.vehicles: if v.hp>0 and v.barrage!=null: out.append([v.hull.position,v.barrage])
	return out
