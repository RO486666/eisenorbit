extends RefCounted
## Feuergefecht an der Front: jeder Schuss wird einzeln gewürfelt.
## Entfernung, Haltung, Bewegung, Deckung und Druck entscheiden, nicht nur die Anzahl der Gewehre.

const RIFLE=.085
const MG=.034
const PINNED=1.0
const SHAKEN=.5

static func cover_factor(f,s,v,victim,hit_point):
	var spot=f.member_plan(v,victim)
	var settled=hit_point.distance_to(spot.goal)<.3
	var direction=s.pos-hit_point
	if settled and spot.has("upper"): return .38
	if settled and spot.idx>=0 and f.debris.standing(f.lines[spot.idx],hit_point):
		var line=f.lines[spot.idx]
		var curve=line.curve
		var normal=curve.sample_baked(curve.get_baked_length()*spot.anchor)-spot.goal
		if direction.length()>2 and normal.dot(direction.normalized())>.49*normal.length():
			return .10 if line.deep else (.16 if line.get("nest",false) else .5 if f.debris.half(line,hit_point) else .26)
	if settled and spot.has("prop"):
		if (spot.prop-hit_point).normalized().dot(direction.normalized())>.35:
			if not f.front.enabled: return .30
			# Hohe Deckung schützt besser als ein Baumstamm.
			var tall=f.ducken.shelter(f.groups.people[v.ids[victim]],spot,hit_point)
			return .24 if tall>=f.ducken.TALL else .30 if tall>=f.ducken.LOW else .42
	if f.vehicles.any(func(vehicle): return vehicle.blocks_fire(s.pos,hit_point)): return .15
	if f.primary_armor.sheltered(hit_point): return .5
	return 1.0

static func chance(f,s,i,v,victim,cover):
	var man=f.groups.people[s.ids[i]]
	var target=f.groups.people[v.ids[victim]]
	var reach=f.weapon_reach(s)
	var d=s.members[i].distance_to(v.members[victim])
	var sniper=s.title=="Scharfschütze"
	if sniper: cover=sqrt(cover)
	var value=f.weather.aim*f.life.skill(man)*(MG if s.mg else RIFLE)*lerpf(1.7,.55,clampf(d/reach,0,1))*cover
	if sniper: value=minf(.95,.85*f.life.skill(man))*cover
	if target.prone: value*=.45
	elif target.crouched: value*=.72
	if v.motion.size()>victim and v.motion[victim].length()>.01: value*=.75
	if s.pos.distance_to(s.goal)>.3: value*=.4
	elif man.prone: value*=1.2
	if s.stress>=PINNED: value*=.3
	elif s.stress>=SHAKEN: value*=.65
	if f.front.enabled: value=minf(.95,value*(f.front.FOE_AIM[f.front.hard] if s.enemy else f.front.volk.trait_(0)))
	return value

static func pressure(f,p,enemy_shooter,amount):
	if not enemy_shooter: f.front.defense.lage.mark(f,p,amount*.8)
	for team in f.squads:
		if team.enemy==enemy_shooter or team.hp<=0 or team.pos.distance_squared_to(p)>20: continue
		team.stress=minf(2,team.stress+amount*(.5 if team.cover>=0 or team.posts.size()>0 else 1.0))
		team.last_fire=f.battle.time

static func fire(f,s,v,victim,shooters,origins,aim):
	var hit_point=v.members[victim]
	var target_id=v.ids[victim]
	var cover=1.0 if f.is_vehicle_rider(v) else cover_factor(f,s,v,victim,hit_point)
	v.flank=cover>.9
	# Wer gerade hinter der Deckung nachlädt, ist kaum zu treffen.
	if cover<.9 and f.ducken.hidden(f.groups.people[target_id]): cover*=.55
	var hits=0
	for id in shooters:
		var i=s.ids.find(id)
		var from=origins[id]
		var hit=f.rng.randf()<chance(f,s,i,v,victim,cover)
		var end=aim
		if f.Specials.absorb(f,hit_point,from,4 if s.mg else 8,s.enemy):
			var near=minf(f.Specials.DOME,from.distance_to(aim))
			f.wucht.bolt(from,aim-from.direction_to(aim)*near,f.front.volk.shot() if s.enemy else Color("8fe4ff"),0)
			continue
		if hit: hits+=1
		else:
			# Fehlschüsse gehen daneben und lassen Erde spritzen.
			var side=from.direction_to(aim).cross(Vector3.UP)*f.rng.randf_range(-1.5,1.5)
			end=aim+side+Vector3(0,f.rng.randf_range(-1.1,.7),0)
			if cover<.9:
				end=aim.lerp(from,minf(.06,.9/maxf(1,from.distance_to(aim))))+side*.5-Vector3.UP*.35
				f.wucht.impact(end,true)
			elif end.y<hit_point.y+.25:
				end.y=hit_point.y+.05
				f.wucht.impact(end)
			else: end+=from.direction_to(end)*7
		f.wucht.bolt(from,end,f.front.volk.shot() if s.enemy else Color("8fe4ff"),f.rng.randf()*(.07 if s.mg else .3))
	f.wucht.muzzle(origins[shooters[0]],origins[shooters[0]].direction_to(aim),s.mg,s.enemy)
	pressure(f,hit_point,s.enemy,shooters.size()*(.034 if s.mg else .042))
	s.kick=.12
	for i in hits:
		var index=v.ids.find(target_id)
		if index<0: break
		var before=v.ids.size()
		f.groups.bullet(v,index,f.rng.randf_range(70,120) if s.title=="Scharfschütze" else f.rng.randf_range(20,38))
		if v.ids.size()<before and not s.enemy: f.life.credit(shooters[i%shooters.size()])

static func reactions(f,s,dt):
	# Menschen reagieren selbst: ducken, hinwerfen, wieder aufstehen.
	if s.get("wild",false): return
	var moving=s.pos.distance_to(s.goal)>.3
	s.stress=maxf(0,s.stress-dt*(.16 if s.stress>=PINNED else .24))
	for i in s.ids.size():
		var man=f.groups.people[s.ids[i]]
		if man.has("level") or f.rescue.jobs.has(man.id) or f.logistics.carrying(man.id): continue
		var covered=i<s.members.size() and (s.cover>=0 or s.posts.has(i) and (s.posts[i].get("idx",-1)>=0 or s.posts[i].has("prop") or s.posts[i].has("tank")))
		if not man.get("ducked",false):
			var limit=1.35 if moving else .6
			if s.stress<limit or man.prone or man.get("sprint",false) or covered and s.stress<PINNED: continue
			man.ducked=true
			man.was_crouched=man.crouched
			man.prone=not covered
			man.crouched=covered
		elif s.stress<(.85 if moving else .2) or man.get("sprint",false):
			man.ducked=false
			man.prone=false
			man.crouched=man.get("was_crouched",false)
