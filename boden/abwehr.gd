extends RefCounted

var alarms={}
var next_think=0.0
var next_counter=0.0
var tank_moves={}
var throws=[]
var smoke_sites={}
var lage=preload("res://boden/lage.gd").new()

func closest_site(f,p):
	var site=null
	var best=29.0
	for center in f.front.towns+[f.front.factory]:
		var d=p.distance_to(center)
		if d<best:
			best=d
			site=center
	return site

func alarm(f,p):
	if not f.front.enabled or not f.enemy_deployed: return
	var site=closest_site(f,p)
	if site==null: return
	var now=f.battle.time
	var fresh=alarms.get(site,-1)<now
	alarms[site]=now+24
	for team in f.squads:
		if team.enemy and team.hp>0 and team.pos.distance_to(site)<29:
			team.alert_until=now+24
			team.delay=minf(team.delay,.12)
	for gun in f.guns.emplacements:
		if gun.side<0 and gun.position.distance_to(site)<29 and fresh: gun.reload=minf(gun.reload,1.0)
	if not fresh or now<next_counter or f.front.hive!=null: return
	var source=f.front.towns[3] if site!=f.front.towns[3] else f.front.towns[0]
	if f.sectors[f.front.towns.find(source)].owner==1 or alarms.get(source,-1)>now: return
	for team in f.squads:
		if not team.enemy or not team.get("sandbox_guard",false) or team.mg or team.hp<=0 or team.get("raid",false): continue
		if team.ids.size()<2 or team.get("withdraw",0)>now or team.pos.distance_to(source)>26 or team.stress>.1: continue
		team.raid=true
		team.mission=f.headquarters_ramp()
		move(f,team,team.mission)
		next_counter=now+100
		f.tell("Funkaufklärung · Entlastungsangriff auf die Fregatte")
		break

func move(f,s,p):
	s.posts.clear()
	s.follow.clear()
	s.line=-1
	s.cover=-1
	s.goal=f.roads.world(f.roads.free_cell(p))
	if s.ids.size()>1: f.spread_team(s)

func shelter(f,s,threat,retreat):
	var best=INF
	var dest=null
	var wall_axis=Vector3.ZERO
	var dug=-1
	for house in f.buildings:
		if not house.floor.visible: continue
		var d=house.center.distance_to(s.pos)
		if d>31 or retreat and house.center.distance_to(threat)<s.pos.distance_to(threat)+2: continue
		if f.squads.any(func(t): return t!=s and t.hp>0 and t.enemy and t.goal.distance_to(house.center)<5): continue
		var score=d+(-30 if s.mg else 12)
		if score<best:
			best=score
			dest=house.center
	for line in f.lines:
		if line.broken or line.get("house",false) or f.debris.weak(line): continue
		var center=line.curve.sample_baked(line.curve.get_baked_length()*.5)
		var d=center.distance_to(s.pos)
		if d>24 or d>=best or retreat and center.distance_to(threat)<s.pos.distance_to(threat)+2: continue
		var axis=(line.curve.sample_baked(line.curve.get_baked_length())-line.curve.sample_baked(0)).normalized()
		var normal=axis.cross(Vector3.UP)
		if normal.dot(center-threat)<0:
			# Ein Graben schützt nur nach vorn.
			if line.deep: continue
			normal=-normal
		var q=center+normal*(1.0 if line.deep else 1.25)
		if not f.Search.available(f,q,[]): continue
		if f.squads.any(func(t): return t!=s and t.enemy and t.hp>0 and t.goal.distance_to(q)<4): continue
		best=d
		wall_axis=axis
		dug=f.lines.find(line) if line.deep else -1
		dest=q
	if dest==null:
		if not retreat: return false
		dest=s.pos+threat.direction_to(s.pos)*9
		if dest.length()>f.PLAY_RADIUS: return false
	move(f,s,dest)
	if wall_axis!=Vector3.ZERO:
		for i in s.ids.size():
			var post=dest+wall_axis*(i-(s.ids.size()-1)*.5)*1.9
			if f.Search.available(f,post,[]):
				s.posts[i]={"goal":post,"idx":dug,"anchor":.5,"gap":1.25}
	s.shelter=true
	return true

func contact(f,origin,reach):
	var found=null
	for team in f.squads:
		if team.enemy or team.hp<=0: continue
		for i in f.vision.visible_members(team,true):
			var p=team.members[i]
			var d=origin.distance_to(p)
			if d<reach:
				reach=d
				found=p
	for v in f.vehicles:
		if v.owner!=1 or v.hp<=0 or origin.distance_to(v.hull.position)>=reach: continue
		if f.vision.sees_vehicle(v,true):
			reach=origin.distance_to(v.hull.position)
			found=v.hull.position
	return found

func grenade(f,s,target):
	if s.get("grenade_after",0)>f.battle.time: return
	for i in s.ids.size():
		var id=s.ids[i]
		var man=f.groups.people[id]
		var start=s.members[i]+Vector3.UP*1.35
		if man.inventory.grenades<1 or start.distance_to(target)>18 or start.distance_to(target)<5: continue
		var end=target+Vector3.UP*1.18
		if not f.vision.clear(start,end): continue
		if f.squads.any(func(t): return t.enemy and t.hp>0 and t.pos.distance_to(target)<5): return
		man.inventory.grenades-=1
		man.throw_at=f.battle.time
		f.vision.reveal(id,s.members[i])
		s.grenade_after=f.battle.time+12
		var node=f.body(SphereMesh.new())
		node.scale=Vector3.ONE*.32
		node.material_override=f.color_mat(f.GOLD)
		f.add_child(node)
		throws.append({"node":node,"start":start,"end":end,"t":0.0})
		return

func grenades(f,dt):
	for shot in throws.duplicate():
		shot.t=minf(1,shot.t+dt/1.6)
		var p=shot.start.lerp(shot.end,shot.t)
		shot.node.position=p
		if shot.t<1: continue
		shot.node.queue_free()
		throws.erase(shot)
		f.primary_armor.crater(p-Vector3.UP*1.18)
		f.wucht.explosion(p-Vector3.UP,.7)
		f.shock(p,7,1.2)
		f.damage_walls(p,45)
		f.sandbox.damage(p,50,3)
		for s in f.squads:
			if s.hp<=0 or f.is_vehicle_rider(s): continue
			for i in range(s.ids.size()-1,-1,-1):
				var q=s.members[i]+Vector3.UP
				if p.distance_to(q)<4 and f.wall_intercept(p,q)==null:
					s.stress=1.6
					f.groups.hurt(s,i,125*(1-p.distance_to(q)/4))

func patrol(f,s):
	if s.pos.distance_to(s.goal)>2 and s.get("retry",0)>f.battle.time: return
	if s.get("next_stop",0)>f.battle.time: return
	var step=s.get("step",0)
	var point=s.station+Vector3.LEFT.rotated(Vector3.UP,step*PI/3)*17
	s.step=(step+1)%6
	s.next_stop=f.battle.time+6
	s.retry=f.battle.time+18
	move(f,s,point)

func disengage(f,s,danger):
	s.raid=false
	s.erase("mission")
	s.erase("station")
	s.search_until=0
	s.withdraw=f.battle.time+30
	s.hidden_guard=true
	s.shelter=true
	var best=38.0
	var hideout=null
	for bush in f.abilities.bushes:
		var d=s.pos.distance_to(bush)
		if d>=best or bush.distance_to(danger)<=s.pos.distance_to(danger): continue
		if not f.Search.available(f,bush,[]): continue
		hideout=bush
		best=d
	if hideout!=null: move(f,s,hideout)
	else: shelter(f,s,danger,true)
	for id in s.ids:
		f.groups.people[id].hold_fire=true
		f.groups.people[id].crouched=true

func smoke(f,s,danger):
	var now=f.battle.time
	if s.get("smoke_after",0)>now: return
	for p in smoke_sites.keys():
		if smoke_sites[p]<=now: smoke_sites.erase(p)
		elif p.distance_to(s.pos)<28: return
	if f.fx.clouds.any(func(c): return c.kind=="smoke" and c.center.distance_to(s.pos)<20): return
	for id in s.ids:
		var man=f.groups.people[id]
		if man.inventory.smoke<1: continue
		man.inventory.smoke-=1
		f.fx.deploy(f,"smoke",s.pos+s.pos.direction_to(danger)*3)
		smoke_sites[s.pos]=now+38
		s.smoke_after=now+70
		break

func free_fire(f,s,on):
	for id in s.ids: f.groups.people[id].hold_fire=not on

func under_fire(f,s):
	# Im Laufen beschossen: runter von der Bahn und in Deckung, statt weiter ins Feuer.
	if s.pos.distance_to(s.goal)<3 or s.get("dodge_after",0)>f.battle.time: return false
	if s.stress<.7 and lage.heat(f,s.goal)<1.2: return false
	s.dodge_after=f.battle.time+7
	var q=lage.hide(f,s,16)
	if q==null: return false
	if s.stress>1: smoke(f,s,s.get("last_contact",f.headquarters.position))
	s.shelter=true
	s.pause_until=f.battle.time+5
	move(f,s,q)
	return true

func hunters(f,s):
	# Panzerjäger legen sich auf die Seite des Panzers und wechseln nach jedem Schuss den Platz.
	var now=f.battle.time
	var tanks=lage.near(s.pos,75,true)
	if tanks.is_empty() or s.ids.all(func(id): return f.groups.people[id].inventory.get("rockets",0)<1): return false
	if s.stress>=1:
		var q=lage.hide(f,s,18)
		if q!=null and s.get("hunt_after",0)<now:
			s.hunt_after=now+6
			move(f,s,q)
		return true
	if s.get("hunt_after",0)>now: return true
	var tank=tanks[0]
	s.last_contact=tank.p
	var fired=s.get("rocket_after",0)>now-2
	var ready=s.pos.distance_to(tank.p)<32 and f.vision.clear(s.pos+Vector3.UP*1.4,tank.p+Vector3.UP*1.3)
	if ready and not fired: return true
	s.hunt_after=now+(7 if fired else 4)
	var q=lage.hide(f,s,14) if fired else lage.behind(f,s,tank,18,29)
	if q==null: q=lage.step(f,s,tank.p,13) if s.pos.distance_to(tank.p)>30 else lage.hide(f,s,14)
	if q!=null: move(f,s,q)
	return true

func facing_tank(f,s):
	# Gewehre helfen nicht gegen Panzer: weg aus der Sicht, Rauch, Raketen rufen.
	var now=f.battle.time
	var tanks=lage.near(s.pos,40,true)
	if tanks.is_empty(): return false
	var tank=tanks[0]
	var sees=f.vision.clear(tank.p+Vector3.UP*2.2,s.pos+Vector3.UP)
	for helper in f.squads:
		if helper.enemy and helper.hp>0 and helper.title=="Panzerjäger" and helper.pos.distance_to(tank.p)<80: helper.alert_until=now+20
	var foot=lage.near(s.pos,24).filter(func(k): return not k.tank)
	if not sees:
		# Im Versteck warten und nur auf nahe Fußtruppen schießen, sonst verrät man sich.
		free_fire(f,s,not foot.is_empty())
		if not foot.is_empty(): return false
		return s.pos.distance_to(tank.p)<32
	if s.get("tank_after",0)>now: return true
	s.tank_after=now+6
	s.last_contact=tank.p
	var q=lage.hide(f,s,22)
	if q==null: return false
	if s.pos.distance_to(tank.p)<30 or s.stress>.4: smoke(f,s,tank.p)
	s.shelter=true
	s.raid=false
	move(f,s,q)
	return true

func stragglers(f):
	# Aufgeriebene Trupps laufen nach Hause und kommen mit der nächsten Welle als frische Leute wieder.
	for s in f.squads.duplicate():
		if not s.enemy or s.hp<=0 or not s.has("wave") or s.get("wild",false): continue
		var home=f.logistics.nearest_source(f,s.pos,true)
		if home==null: continue
		if s.get("homing",false):
			if s.pos.distance_to(home)<10:
				if f.vision.sees_ground(s.pos,false): continue
				f.front.reserve+=s.ids.size()
				f.squads.erase(s)
				s.node.queue_free()
				s.label.queue_free()
				for mark in s.marks: mark.queue_free()
			elif s.pos.distance_to(s.goal)<3: move(f,s,home)
			continue
		if s.ids.size()*2>s.n and s.ids.size()>1: s.erase("thin_since")
		elif not s.has("thin_since"): s.thin_since=f.battle.time
		elif f.battle.time-s.thin_since>12:
			s.homing=true
			s.raid=false
			s.erase("mission")
			s.erase("station")
			for id in s.ids: f.groups.people[id].hold_fire=false
			move(f,s,home)

func storm(f,s):
	# Im Sturm zählt der nächste Sprung: rennen, hinlegen, schießen, weiter. Die Trupps wechseln sich ab.
	var now=f.battle.time
	if not s.get("storm",false) or not s.has("mission") or s.ids.size()*2<s.n: return false
	if s.pos.distance_to(s.mission)<6: return false
	if s.stress>=1.2:
		if s.get("smoke_after",0)<now: smoke(f,s,s.mission)
		return true
	if s.pos.distance_to(s.goal)>1.5 or s.get("leap_at",0)>now: return true
	s.leap_at=now+5+s.get("duty",0)*1.5
	var q=lage.step(f,s,s.mission,13)
	if q==null:
		if s.get("smoke_after",0)<now: smoke(f,s,s.mission)
		return true
	if s.pos.distance_to(s.mission)<45 and s.get("duty",0)==0: smoke(f,s,s.mission)
	s.shelter=false
	move(f,s,q)
	for id in s.ids:
		f.groups.people[id].crouched=false
		f.groups.people[id].hold_fire=false
	return true

func infantry(f,s):
	# Den Kommandanten führt sein Auftrag, siehe jagd.gd
	if s.has("chief"): return
	if s.get("homing",false): return
	if s.get("wild",false): return f.front.volk.mind(s)
	var now=f.battle.time
	if s.ids.any(func(id): return f.rescue.jobs.has(id)): return
	if s.title=="Panzerjäger" and hunters(f,s): return
	if s.get("withdraw",0)>now: return
	if s.title=="Schildträger": return escort(f,s)
	if storm(f,s): return
	if s.title!="Panzerjäger" and facing_tank(f,s): return
	if under_fire(f,s) or s.get("pause_until",0)>now: return
	if s.get("hidden_guard",false):
		for id in s.ids: f.groups.people[id].hold_fire=false
		s.withdraw=0
		if s.ids.size()==1 and s.stress<1: return
		s.hidden_guard=false
		s.shelter=false
	if s.ids.size()==1 and s.n>1:
		disengage(f,s,s.get("last_contact",f.headquarters.position))
		return
	if f.docked() and s.get("raid",false) and s.pos.distance_to(f.headquarters_ramp())<6 and s.stress<.1 and s.get("sabotage",0)<=now:
		s.sabotage=now+8
		f.battle.spend(mini(15,f.supplies))
		f.tell("Fregatte unter Angriff · Nachschub gefährdet")
	var enemy=contact(f,s.pos,35)
	if s.get("raid",false) and s.pos.distance_to(f.headquarters_ramp())>15 and (enemy==null or enemy.distance_to(s.pos)>f.RIFLE_RANGE):
		enemy=null
	if enemy!=null:
		s.last_contact=enemy
		s.search_until=now+14
	var outmatched=false
	if enemy!=null:
		var allies=0
		var foes=0
		for other in f.squads:
			if other.hp<=0 or other.pos.distance_to(s.pos)>30: continue
			if other.enemy: allies+=other.ids.size()
			else: foes+=f.vision.visible_members(other,true).size()
		outmatched=foes>allies*2
	if outmatched or s.stress>=1.5 or s.ids.size()*2<s.n and s.stress>.6 or s.hp<s.ids.size()*42 and s.stress>.1:
		var danger=s.get("last_contact",f.headquarters.position)
		if s.stress>=1.5 or s.ids.size()*2<s.n: smoke(f,s,danger)
		if outmatched:
			disengage(f,s,danger)
			return
		shelter(f,s,danger,true)
		s.withdraw=now+12+s.get("duty",0)*2
		return
	if enemy!=null:
		if f.buildings.any(func(h): return h.floor.visible and h.center.distance_to(enemy)<6.5): grenade(f,s,enemy)
		if not s.mg and s.get("duty",1)!=0 and s.stress<.6 and now>=s.get("flank_after",0) and s.pos.distance_to(enemy)<29 and (s.n<4 or base_of_fire(f,s,enemy)):
			var side=s.pos.direction_to(enemy).cross(Vector3.UP)
			var way=1 if s.get("duty",1)==1 else -1
			var q=flank_spot(f,s,enemy,side*way)
			if lage.heat(f,q)>.8 or lage.heat(f,s.pos.lerp(q,.5))>1: q=flank_spot(f,s,enemy,-side*way)
			if q.length()<f.PLAY_RADIUS and lage.heat(f,q)<1.2:
				move(f,s,q)
				s.flank_after=now+17
				s.shelter=false
				return
	elif s.get("search_until",0)>now and not s.mg:
		# Nicht blind dorthin laufen, wo es knallt: ein Trupp späht von der Seite, die anderen sichern.
		if s.get("duty",0)==1 and not s.get("searching",false) and lage.heat(f,s.last_contact)<.5:
			var side=s.pos.direction_to(s.last_contact).cross(Vector3.UP)
			var q=lage.step(f,s,flank_spot(f,s,s.last_contact,side))
			if q!=null: move(f,s,q)
			s.searching=true
		return
	if enemy!=null: s.searching=false
	if s.has("mission") and enemy==null and s.pos.distance_to(s.mission)>6:
		# Sprungweise vor: der nächste Sprung beginnt erst, wenn der letzte zu Ende ist.
		if s.pos.distance_to(s.goal)<1.5 or s.goal.distance_to(s.mission)<2 and lage.heat(f,s.goal)>.6:
			var close=not lage.near(s.pos,60).is_empty() or not lage.hot.is_empty()
			var q=lage.step(f,s,s.mission) if close else s.mission
			if q!=null: move(f,s,q)
			elif s.get("smoke_after",0)<now: smoke(f,s,s.mission)
		elif not s.has("first_move") and s.goal.distance_to(s.mission)>2:
			move(f,s,s.mission)
		s.first_move=true
		return
	if enemy==null and s.has("station") and s.get("alert_until",0)<=now:
		s.erase("mission")
		if s.duty==2:
			patrol(f,s)
			return
		if s.duty==0:
			if s.goal.distance_to(s.station)>6: move(f,s,s.station+Vector3.LEFT*3)
			return
	if s.get("flank_after",0)>now+9: return
	if s.get("alert_until",0)>now and enemy!=null and s.get("respond_after",0)<now:
		s.respond_after=now+12
		s.shelter=false
	if s.get("raid",false) and s.has("mission") and s.pos.distance_to(s.mission)<6: return
	if not s.get("shelter",false) or s.get("withdraw",0)>0:
		s.withdraw=0
		shelter(f,s,enemy if enemy!=null else f.headquarters.position,false)
	if s.pos.distance_to(s.goal)<2:
		for id in s.ids: f.groups.people[id].crouched=true

func escort(f,s):
	# Der Schildträger bleibt beim bedrängtesten Trupp in der Nähe.
	if s.pos.distance_to(s.goal)>1.5: return
	var best=.25
	for other in f.squads:
		if is_same(other,s) or not other.enemy or other.hp<=0 or other.pos.distance_to(s.pos)>30: continue
		if other.stress>best and lage.heat(f,other.pos)<2.5:
			best=other.stress
			s.goal=f.roads.world(f.roads.free_cell(other.pos+other.pos.direction_to(s.get("last_contact",f.headquarters.position))*1.5))

func base_of_fire(f,s,enemy):
	# Erst niederhalten, dann umgehen.
	for other in f.squads:
		if other==s or not other.enemy or other.hp<=0 or not other.get("aiming",false): continue
		if other.pos.distance_to(s.pos)<30 and other.aim_point.distance_to(enemy)<12: return true
	return f.vehicles.any(func(v): return v.owner<0 and v.hp>0 and v.hull.position.distance_to(enemy)<40)

func flank_spot(f,s,enemy,side):
	# In der Flanke zählt ein Platz mit Deckung mehr als der genaue Winkel.
	var wanted=enemy+side*13
	var best=9.0
	var result=wanted
	for line in f.lines:
		if line.broken: continue
		var center=line.curve.sample_baked(line.curve.get_baked_length()*.5)
		var d=center.distance_to(wanted)
		if d>=best or center.distance_to(enemy)<7: continue
		best=d
		result=center+enemy.direction_to(center)*1.25
	for obj in f.sandbox.props:
		if not obj.solid or obj.kind not in ["rock","container","crate","sandbags"]: continue
		var d=obj.position.distance_to(wanted)
		if d>=best or obj.position.distance_to(enemy)<7: continue
		best=d
		result=obj.position+enemy.direction_to(obj.position)*(obj.radius+.7)
	return result

func fall_back(f):
	# Ist eine Stellung fast aufgerieben, sammelt sich der Rest in der nächsten.
	for site in f.front.towns:
		if alarms.get(site,-1)<f.battle.time: continue
		var left=f.squads.filter(func(s): return s.enemy and s.hp>0 and s.get("station")==site and s.pos.distance_to(site)<32)
		var men=0
		for s in left: men+=s.ids.size()
		if men==0 or men>5: continue
		var next=null
		for sector in f.sectors:
			if sector.pos==site or sector.owner==1: continue
			if next==null or sector.pos.distance_to(site)<next.distance_to(site): next=sector.pos
		if next==null: next=f.front.factory
		for s in left:
			s.station=next
			s.mission=next+next.direction_to(site)*6
			s.raid=false
			s.shelter=false
			s.hidden_guard=false
			s.withdraw=f.battle.time+45
			s.alert_until=0
			for id in s.ids:
				f.groups.people[id].hold_fire=false
				f.groups.people[id].crouched=false
			smoke(f,s,s.get("last_contact",f.headquarters.position))
			move(f,s,s.mission)
		f.front.timer=minf(f.front.timer,22)
		f.tell("Gegner zieht sich zurück und ruft Verstärkung")

var pincers={}
func pincer(f,v):
	# Zange: ein Panzer bindet von vorn, ein zweiter fährt unter Rauch in die Flanke.
	var now=f.battle.time
	var id=v.hull.get_instance_id()
	var p=v.hull.position
	if pincers.get(id,0)>now: return p.distance_to(v.goal)>2
	if not f.front.enabled or v.kind!="panzer" or v.hp<=70 or v.get_meta("retired",false) or pincers.get(id,-99)>now-25: return false
	var tanks=lage.near(p,62,true)
	if tanks.is_empty(): return false
	var foe=tanks[0]
	var front=-foe.unit.hull.global_basis.z
	front.y=0
	front=front.normalized()
	if front.dot(foe.p.direction_to(p))<.45: return false
	var holding=null
	for o in f.vehicles:
		if is_same(o,v) or o.owner>=0 or o.hp<=40 or o.kind=="art": continue
		if pincers.get(o.hull.get_instance_id(),0)>now: return false
		if o.hull.position.distance_to(foe.p)<58 and front.dot(foe.p.direction_to(o.hull.position))>.45 and (holding==null or o.hull.position.distance_to(foe.p)<holding.hull.position.distance_to(foe.p)): holding=o
	# Wer näher dran ist, hält dagegen. Der andere fährt.
	if holding==null or holding.hull.position.distance_to(foe.p)>p.distance_to(foe.p)+4: return false
	f.drive_grid.sync()
	var best=INF
	var dest=null
	for side in [-1,1]:
		for turn in [1.35,1.75,2.1]:
			for d in [23.0,29.0]:
				var q=foe.p+front.rotated(Vector3.UP,turn*side)*d
				if q.length()>f.PLAY_RADIUS-5 or f.drive_grid.grid.is_point_solid(f.drive_grid.cell(q)): continue
				if not f.vision.clear(q+Vector3.UP*2.2,foe.p+Vector3.UP*1.5): continue
				var others=lage.near(q,26,true).size()
				var score=q.distance_to(p)+lage.heat(f,q)*12+others*9
				if score<best:
					best=score
					dest=q
	if dest==null or best>75: return false
	pincers[id]=now+18
	# Der Rauch deckt den Weg des Fahrenden und darf dem Partner nicht die Sicht nehmen.
	var veil=p+p.direction_to(dest)*12+p.direction_to(foe.p)*5
	if Geometry3D.get_closest_point_to_segment(veil,holding.hull.position,foe.p).distance_to(veil)>9: f.fx.deploy(f,"smoke",veil)
	tank_moves[holding.hull.get_instance_id()]=now+16
	holding.set_goal(holding.hull.position)
	var look=holding.hull.position.direction_to(foe.p)
	holding.final_yaw=atan2(-look.x,-look.z)
	v.reverse=false
	v.set_goal(dest)
	var dir=dest.direction_to(foe.p)
	v.final_yaw=atan2(-dir.x,-dir.z)
	tank_moves[id]=now+18
	return true

func advance_tank(f,v):
	# Angriffspanzer: fahren, zum Schießen halten, angeschlagen zurücksetzen.
	var p=v.hull.position
	var now=f.battle.time
	if not v.can_drive(): return
	var threat=contact(f,p,f.CANNON_RANGE-4)
	var guns=lage.near(p,50,true).size()
	var friends=f.vehicles.filter(func(o): return o.owner<0 and o.hp>0 and o.hull.position.distance_to(p)<35).size()
	if threat!=null and (v.hp<=60 or guns>friends+1) and not v.get_meta("retired",false):
		v.set_meta("retired",true)
		for x in [-4,4]: f.fx.deploy(f,"smoke",p+p.direction_to(threat)*6+Vector3(0,0,x))
		v.reverse=true
		v.set_goal(f.drive_grid.world(f.drive_grid.closest_free(p-p.direction_to(threat)*22)))
		tank_moves[v.hull.get_instance_id()]=now+14
		return
	if tank_moves.get(v.hull.get_instance_id(),0)>now: return
	if v.reverse and p.distance_to(v.goal)<1: v.reverse=false
	if threat!=null and not v.get_meta("retired",false):
		if v.goal!=p:
			v.set_goal(p+(-v.hull.basis.z)*minf(1.5,absf(v.velocity)))
			# Die dicke Front zum gefährlichsten Ziel drehen.
			var tanks=lage.near(p,50,true)
			var dir=p.direction_to(tanks[0].p if not tanks.is_empty() else threat)
			v.final_yaw=atan2(-dir.x,-dir.z)
			tank_moves[v.hull.get_instance_id()]=now+5
			# Klebt er am Nachbarn, sucht er sich gleich einen eigenen Platz.
			if Posten.friends(f,v).any(func(o): return o.hull.position.distance_to(p)<10): Posten.shift(f,v,threat,20)
	elif v.mission!=null and not v.get_meta("retired",false) and v.goal.distance_to(v.mission)>9 and p.distance_to(v.mission)>10:
		v.set_goal(v.mission)

func mend(f,v):
	# Liegt ein Gegnerpanzer fest und niemand ist in der Nähe, flickt ihn die Besatzung in einer halben Minute.
	if v.can_drive() or contact(f,v.hull.position,42)!=null:
		v.remove_meta("mending")
		return
	if not v.has_meta("mending"): v.set_meta("mending",f.battle.time+30)
	elif v.get_meta("mending")<f.battle.time:
		v.remove_meta("mending")
		v.track=false
		v.engine=false
		v.gun=false

func reposition(f,v):
	var now=f.battle.time
	var p=v.hull.position
	if v.hp>0: mend(f,v)
	if v.beast and f.front.hive!=null and not (v.stalled>6 and p.distance_to(v.goal)>3): return f.front.hive.beast(v)
	if f.front.enabled and v.can_drive() and v.stalled>6 and p.distance_to(v.goal)>3:
		# Festgefahren: zur Seite rangieren, danach geht es neu zum Ziel.
		f.drive_grid.sync()
		for i in 12:
			var q=p+Vector3.RIGHT.rotated(Vector3.UP,f.rng.randf()*TAU)*f.rng.randf_range(7,15)
			if q.length()>f.PLAY_RADIUS-5 or f.drive_grid.grid.is_point_solid(f.drive_grid.cell(q)): continue
			if f.vehicles.any(func(o): return o!=v and o.hull.position.distance_to(q)<7): continue
			v.reverse=(-v.hull.basis.z).dot(p.direction_to(q))<-.3
			v.set_goal(q)
			tank_moves[v.hull.get_instance_id()]=now+7
			break
		return
	# Ein Konvoi fährt seinen Weg, siehe konvoi.gd
	if v.has_meta("konvoi"): return
	if (v.dry() or v.get_meta("retired",false) and tank_moves.get(v.hull.get_instance_id(),0)<f.battle.time) and v.can_drive():
		# Leergeschossen: zurück zur nächsten eigenen Flagge oder zur Fabrik.
		var spot=f.logistics.nearest_source(f,p,true)
		if spot!=null and spot.distance_to(p)>f.logistics.FLAG_REACH-3:
			v.reverse=false
			if p.distance_to(v.goal)<2: v.set_goal(f.drive_grid.world(f.drive_grid.closest_free(spot+spot.direction_to(p)*11)))
			return
	if v.kind=="art": return
	if v.can_drive() and pincer(f,v): return
	if v.mission!=null or v.hp<=60: return advance_tank(f,v)
	if not v.can_drive() or p.distance_to(v.goal)>1 and v.stalled<1: return
	var id=v.hull.get_instance_id()
	if tank_moves.get(id,4)>now: return
	var alert=alarms.get(closest_site(f,p),-1)>now
	if not alert and contact(f,p,55)==null: return
	# Wer gut steht, bleibt länger. Wer getroffen wird, wechselt bald.
	tank_moves[id]=now+(7 if now-v.hit_at<6 else 13+v.hull.get_instance_id()%5)
	Posten.shift(f,v,contact(f,p,62))

const Posten=preload("res://boden/panzerposten.gd")

func tick(f,dt):
	grenades(f,dt)
	if not f.enemy_deployed: return
	var now=f.battle.time
	for s in f.squads:
		if not s.enemy or s.hp<=0 or not s.get("sandbox_guard",false): continue
		if s.get("think_at",0)>now: continue
		s.think_at=now+(.85 if s.has("think_at") else .2+.03*(s.ids[0]%23))
		if s.get("last_fire",-10)>f.battle.time-1: alarm(f,s.pos)
		if not s.get("aiming",false) and s.pos.distance_to(s.goal)<.3:
			var watch=s.get("last_contact",f.headquarters.position)-s.pos
			s.yaw=atan2(-watch.x,-watch.z)
			for id in s.ids: f.groups.people[id].crouched=true
		infantry(f,s)
	if next_think>now: return
	next_think=now+.85
	lage.look(f)
	stragglers(f)
	fall_back(f)
	for v in f.vehicles:
		if v.owner<0: reposition(f,v)
	if f.front.enabled: Posten.own(f,now)
