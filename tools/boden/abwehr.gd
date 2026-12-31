extends RefCounted

var alarms={}
var next_think=0.0
var next_counter=0.0
var tank_moves={}
var throws=[]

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
	if not fresh or now<next_counter: return
	var source=f.front.towns[3] if site!=f.front.towns[3] else f.front.towns[0]
	if f.sectors[f.front.towns.find(source)].owner==1 or alarms.get(source,-1)>now: return
	for team in f.squads:
		if not team.enemy or not team.get("sandbox_guard",false) or team.mg or team.hp<=0 or team.get("raid",false): continue
		if team.pos.distance_to(source)>26 or team.stress>.1: continue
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

func shelter(f,s,threat,retreat):
	var best=INF
	var dest=null
	for house in f.buildings:
		if not house.floor.visible: continue
		var d=house.center.distance_to(s.pos)
		if d>31 or retreat and house.center.distance_to(threat)<s.pos.distance_to(threat)+2: continue
		if f.squads.any(func(t): return t!=s and t.hp>0 and t.enemy and t.goal.distance_to(house.center)<5): continue
		var score=d+(0 if s.mg else 5)
		if score<best:
			best=score
			dest=house.center
	for line in f.lines:
		if line.broken or line.get("house",false): continue
		var center=line.curve.sample_baked(line.curve.get_baked_length()*.5)
		var d=center.distance_to(s.pos)
		if d>24 or d>=best or retreat and center.distance_to(threat)<s.pos.distance_to(threat)+2: continue
		var q=center+threat.direction_to(center)*1.25
		if not f.Search.available(f,q,[]): continue
		best=d
		dest=q
	if dest==null:
		if not retreat: return false
		dest=s.pos+threat.direction_to(s.pos)*9
		if dest.length()>f.PLAY_RADIUS: return false
	move(f,s,dest)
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
		f.damage_walls(p,45)
		f.sandbox.damage(p,50,3)
		for s in f.squads:
			if s.hp<=0 or f.is_vehicle_rider(s): continue
			for i in range(s.ids.size()-1,-1,-1):
				var q=s.members[i]+Vector3.UP
				if p.distance_to(q)<4 and f.wall_intercept(p,q)==null:
					s.stress=1.6
					f.groups.hurt(s,i,125*(1-p.distance_to(q)/4))

func infantry(f,s):
	var now=f.battle.time
	if s.ids.any(func(id): return f.rescue.jobs.has(id)): return
	if s.get("withdraw",0)>now: return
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
	if s.stress>=1 or s.hp<s.n*42 and s.stress>.1:
		var danger=s.get("last_contact",f.headquarters.position)
		for id in s.ids:
			var man=f.groups.people[id]
			if man.inventory.smoke>0:
				man.inventory.smoke-=1
				f.fx.deploy(f,"smoke",s.pos+s.pos.direction_to(danger)*3)
				break
		shelter(f,s,danger,true)
		s.withdraw=now+10
		return
	if enemy!=null:
		if f.buildings.any(func(h): return h.floor.visible and h.center.distance_to(enemy)<6.5): grenade(f,s,enemy)
		if not s.mg and now>=s.get("flank_after",0) and s.pos.distance_to(enemy)<29:
			var side=s.pos.direction_to(enemy).cross(Vector3.UP)
			var q=enemy+side*11
			if q.length()<f.PLAY_RADIUS:
				move(f,s,q)
				s.flank_after=now+17
				s.shelter=false
				return
	elif s.get("search_until",0)>now and not s.mg:
		if not s.get("searching",false):
			move(f,s,s.last_contact)
			s.searching=true
		return
	if enemy!=null: s.searching=false
	if s.has("mission") and enemy==null and s.pos.distance_to(s.mission)>6:
		if s.goal.distance_to(s.mission)>2: move(f,s,s.mission)
		return
	if s.get("flank_after",0)>now+9: return
	if s.get("alert_until",0)>now and enemy!=null and s.get("respond_after",0)<now:
		s.respond_after=now+12
		s.shelter=false
	if s.get("raid",false) and s.pos.distance_to(s.mission)<6: return
	if not s.get("shelter",false) or s.get("withdraw",0)>0:
		s.withdraw=0
		shelter(f,s,enemy if enemy!=null else f.headquarters.position,false)
	if s.pos.distance_to(s.goal)<2:
		for id in s.ids: f.groups.people[id].crouched=true

func reposition(f,v):
	var now=f.battle.time
	var p=v.hull.position
	if not v.can_drive() or p.distance_to(v.goal)>1 and v.stalled<1: return
	var id=v.hull.get_instance_id()
	if tank_moves.get(id,4)>now: return
	var alert=alarms.get(closest_site(f,p),-1)>now
	tank_moves[id]=now+(8 if alert else 22)
	var best=INF
	var dest=null
	f.drive_grid.sync()
	for house in f.buildings:
		if not house.floor.visible or p.distance_to(house.center)>32: continue
		for x in [-8,8]:
			for z in [-6,6]:
				var q=house.floor.to_global(Vector3(x,0,z))
				var d=q.distance_to(p)
				if d<5 or d>=best or q.length()>f.PLAY_RADIUS or f.front.on_road(q,5): continue
				if f.front.lanes.any(func(e): return Geometry3D.get_closest_point_to_segment(q,e[0],e[1]).distance_to(q)<3): continue
				if f.drive_grid.grid.is_point_solid(f.drive_grid.cell(q)): continue
				if f.vehicles.any(func(other): return other!=v and other.hull.position.distance_to(q)<7): continue
				dest=q
				best=d
	if dest!=null:
		v.set_goal(dest)
		var threat=contact(f,p,55)
		var direction=dest.direction_to(threat if threat!=null else f.headquarters.position)
		v.final_yaw=atan2(-direction.x,-direction.z)

func tick(f,dt):
	grenades(f,dt)
	if not f.enemy_deployed or next_think>f.battle.time: return
	next_think=f.battle.time+.85
	for s in f.squads:
		if not s.enemy or s.hp<=0 or not s.get("sandbox_guard",false): continue
		if s.get("last_fire",-10)>f.battle.time-1: alarm(f,s.pos)
		infantry(f,s)
	for v in f.vehicles:
		if v.owner<0: reposition(f,v)
