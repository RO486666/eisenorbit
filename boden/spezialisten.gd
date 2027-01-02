extends RefCounted
## Besondere Fähigkeiten: Raketen der Panzerjäger, Schutzkuppel der Schildträger,
## dazu die Waffen von Transporter, Flak, Haubitze und Flammenpanzer.

const ROCKET_RANGE=38.0
const DOME=4.6
const DOME_POWER=260.0

static func tick(f,dt):
	for s in f.squads:
		if s.hp<=0 or s.has("unload"): continue
		if s.title=="Schildträger" and not s.has("kin") and not (s.enemy and f.front.enabled): dome(f,s,dt)
		elif s.title=="Panzerjäger": rockets(f,s)

# ---- Raketen ----

static func rocket_target(f,s,p):
	var ordered=s.get("rocket_target")
	if ordered!=null and ordered.hp>0 and p.distance_to(ordered.hull.position)<=ROCKET_RANGE and f.vision.sees_vehicle(ordered,s.enemy): return ordered
	var best=ROCKET_RANGE
	var found=null
	for v in f.vehicles:
		if v.hp<=0 or v.owner==0 or (v.owner<0)==s.enemy: continue
		var d=p.distance_to(v.hull.position)
		if d<best and f.vision.sees_vehicle(v,s.enemy):
			best=d
			found=v
	return found

static func rockets(f,s):
	if s.stress>=1 or f.is_vehicle_rider(s) or s.pos.distance_to(s.goal)>.4 or s.get("rocket_after",0)>f.battle.time: return
	for i in s.ids.size():
		var man=f.groups.people[s.ids[i]]
		if man.hold_fire or man.inventory.get("rockets",0)<1 or man.get("next_rocket",0)>f.battle.time: continue
		var v=rocket_target(f,s,s.members[i])
		if v==null: continue
		var start=s.members[i]+Vector3.UP*(.55 if man.prone else 1.5)
		var end=v.hull.position+Vector3.UP*1.3
		if not f.vision.clear(start,end): continue
		man.inventory.rockets-=1
		man.next_rocket=f.battle.time+8.5
		s.rocket_after=f.battle.time+1.2
		var dir=start.direction_to(end)
		s.yaw=atan2(-dir.x,-dir.z)
		f.vision.reveal(man.id,man.pos)
		# Fahrende Ziele werden eher verfehlt.
		if f.rng.randf()<clampf(absf(v.velocity)*.09+start.distance_to(end)*.005,0,.55):
			end+=dir.cross(Vector3.UP)*f.rng.randf_range(-4.5,4.5)-Vector3.UP
		f.fx.launch(f,start,end,true,0,rocket_hit.bind(f,s.enemy,start,end))
		f.fx.rounds.back().duration=start.distance_to(end)/34.0
		f.fx.rounds.back().smoke=true
		for j in 7: f.wucht.puff(start-dir*.9,-dir*f.rng.randf_range(2,7)+f.wucht.spray(.7),Color(.72,.7,.66,.55),f.rng.randf_range(.6,1.3),.25,1.3,2.6)
		f.wucht.flash(start,4,Color("ffb765"))
		f.wucht.play("rocket",start,-2)
		return

static func rocket_hit(f,enemy,source,p):
	f.wucht.explosion(p,.65)
	f.shock(p,5,.7)
	for v in f.vehicles:
		if v.hp<=0 or v.hull.position.distance_to(p)>3: continue
		if absorb(f,v.hull.position,source,90,enemy): return
		v.hit(source,135,"Rakete")
		return
	f.damage_walls(p,60)
	f.sandbox.damage(p,70,2)
	hurt_around(f,p,2.2,90)

static func hurt_around(f,p,radius,power):
	for s in f.squads:
		if s.hp<=0 or f.is_vehicle_rider(s): continue
		for i in range(s.ids.size()-1,-1,-1):
			var d=s.members[i].distance_to(p)
			if d<radius and not absorb(f,s.members[i],p,power*.5,not s.enemy): f.groups.hurt(s,i,power*(1.15-d/radius))

# ---- Schutzkuppel ----

static func dome(f,s,dt):
	if not s.has("shield"):
		s.shield=DOME_POWER
		s.shield_hit=-10.0
		var ball=SphereMesh.new()
		ball.radius=DOME
		ball.height=DOME*2
		ball.radial_segments=28
		ball.rings=14
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://boden/kuppel.gdshader")
		mat.set_shader_parameter("tint",Color("ff7a52") if s.enemy else Color("6fd8ff"))
		s.dome=f.body(ball)
		s.dome.material_override=mat
		s.dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(s.dome)
		s.node.tree_exiting.connect(s.dome.queue_free)
	if f.battle.time-s.shield_hit>5: s.shield=minf(DOME_POWER,s.shield+dt*26)
	var up=s.shield>0 and not f.is_vehicle_rider(s)
	s.dome.visible=up and (not s.enemy or f.reveal_map or f.vision.sees(s.ids[0],false))
	s.dome.position=s.pos
	s.dome.material_override.set_shader_parameter("power",clampf(s.shield/DOME_POWER,0,1))
	s.dome.material_override.set_shader_parameter("flare",clampf(1-(f.battle.time-s.shield_hit)*2.5,0,1))

static func absorb(f,target,source,amount,attacker_enemy):
	if f.front.walled(target,source):
		f.front.bounce(f,source,target,amount)
		return true
	for s in f.squads:
		if s.title!="Schildträger" or s.hp<=0 or s.enemy==attacker_enemy or s.get("shield",0)<=0 or f.is_vehicle_rider(s): continue
		if s.pos.distance_to(target)>DOME or s.pos.distance_to(source)<DOME: continue
		s.shield=maxf(-60,s.shield-amount)
		s.shield_hit=f.battle.time
		return true
	return false

# ---- Fahrzeuge ohne Panzerkanone ----

static func nearest_foe(f,v,reach,vehicles_too):
	var start=v.gun_node.global_position+Vector3.UP*.8
	var best=reach
	var found=null
	for s in f.squads:
		if s.hp<=0 or s.enemy==(v.owner<0) or f.is_vehicle_rider(s) or s.pos.distance_to(v.hull.position)>reach+6: continue
		for i in f.vision.visible_members(s,v.owner<0):
			var d=s.members[i].distance_to(v.hull.position)
			if d<best and not f.front.walled(v.hull.position,s.members[i]) and f.vision.clear(start,s.members[i]+Vector3.UP*.8):
				best=d
				found={"point":s.members[i],"team":s,"id":s.ids[i]}
	if vehicles_too:
		for other in f.vehicles:
			if other.hp<=0 or other.owner*v.owner>=0: continue
			var d=other.hull.position.distance_to(v.hull.position)*.8
			if d<best and not f.front.walled(v.hull.position,other.hull.position) and f.vision.sees_vehicle(other,v.owner<0) and f.vision.clear(start,other.hull.position+Vector3.UP*1.5):
				best=d
				found={"point":other.hull.position,"vehicle":other}
	return found

static func engage(f,v,dt):
	if v.repairing or v.boarding or v.unload!=null: return
	v.duel_time=maxf(0,v.duel_time-dt)
	v.coax_time=maxf(0,v.coax_time-dt)
	match v.kind:
		"apc": rapid(f,v,dt,30,.34,.06,.10)
		"flak": rapid(f,v,dt,40,.17,.11,.16)
		"art": howitzer(f,v,dt)
		"flame": flames(f,v,dt)

static func rapid(f,v,dt,reach,pause,chance,pressure):
	if v.inventory.mg<2 or not v.staffed(2) or v.gun or v.mg_hold_fire: return
	v.track_delay-=dt
	if v.track_delay<=0:
		v.track_delay=.15
		v.tracking=nearest_foe(f,v,reach,v.kind=="flak")
		if v.fire_order!=null and v.fire_order.distance_to(v.hull.position)<=reach:
			if v.tracking==null or v.tracking.point.distance_to(v.fire_order)>4: v.tracking={"point":v.fire_order}
	if v.tracking==null: return
	var aligned=v.track_turret(v.tracking.point,dt*1.5)
	if not aligned or v.coax_time>0: return
	v.coax_time=pause
	v.inventory.mg-=2
	if v.fire_order!=null:
		v.charge+=pause
		if v.charge>4:
			v.charge=0
			v.fire_order=null
	v.disclosed_until=f.battle.time+3
	var wide=1.45 if v.kind=="flak" else .13
	v.burst_side=-v.burst_side
	var start=v.gun_node.to_global(Vector3(wide*v.burst_side,1.15 if v.kind=="flak" else .68,-3.0 if v.kind=="flak" else -2.2))
	var target=v.tracking.point+Vector3.UP*(1.4 if v.tracking.has("vehicle") else .9)
	var spread=Vector3(f.rng.randf_range(-1,1),f.rng.randf_range(-.5,.6),f.rng.randf_range(-1,1))*(1.1 if v.kind=="flak" else .8)
	f.wucht.bolt(start,target+spread,Color("ffdf8a"),0,150,4.5 if v.kind=="flak" else 3.0)
	f.wucht.muzzle(start,start.direction_to(target),true)
	if v.kind=="flak": f.wucht.impact(target+spread,true)
	if v.tracking.has("vehicle"):
		var other=v.tracking.vehicle
		v.duel_hits+=1
		if v.duel_hits>=9:
			v.duel_hits=0
			other.hit(v.hull.position,50,"Flak")
		return
	f.Beschuss.pressure(f,v.tracking.point,v.owner<0,pressure)
	if v.kind=="flak": f.damage_walls(v.tracking.point,3)
	if not v.tracking.has("team"): return
	var index=v.tracking.team.ids.find(v.tracking.id)
	if index<0: return
	if absorb(f,v.tracking.point,start,9,v.owner<0): return
	var cover=f.Beschuss.cover_factor(f,{"pos":v.hull.position},v.tracking.team,index,v.tracking.point)
	if f.groups.people[v.tracking.id].prone: cover*=.5
	if f.rng.randf()<chance*cover: f.groups.bullet(v.tracking.team,index,f.rng.randf_range(24,55))

static func howitzer_target(f,v):
	# Die Haubitze schießt auf alles, was irgendein Kamerad sieht.
	var best=null
	var score=0.0
	for s in f.squads:
		if s.hp<=0 or s.enemy==(v.owner<0) or f.is_vehicle_rider(s): continue
		var d=s.pos.distance_to(v.hull.position)
		if d<28 or d>110 or f.front.walled(v.hull.position,s.pos): continue
		var seen=f.vision.visible_members(s,v.owner<0)
		if seen.is_empty(): continue
		if f.squads.any(func(o): return o.hp>0 and o.enemy!=s.enemy and o.pos.distance_to(s.pos)<11): continue
		var value=seen.size()+(3 if s.pos.distance_to(s.goal)<1 else 0)
		if value>score:
			score=value
			best=s.pos
	for g in f.guns.emplacements:
		if g.hp>0 and g.side*v.owner<0 and g.node.visible and g.position.distance_to(v.hull.position)<110 and score<6: best=g.position
	return best

static func howitzer(f,v,dt):
	if v.inventory.cannon<1 or v.gun or not v.staffed(2): return
	v.track_delay-=dt
	if v.track_delay<=0:
		v.track_delay=.5
		v.tracking=v.fire_order if v.fire_order!=null else (null if v.mg_hold_fire else howitzer_target(f,v))
	if v.tracking==null: return
	if not v.track_turret(v.tracking,dt) or v.duel_time>0 or absf(v.velocity)>.1: return
	v.duel_time=9.5
	v.inventory.cannon-=1
	v.disclosed_until=f.battle.time+3
	var muzzle=v.gun_node.to_global(Vector3(0,4.5,-5.0))
	var d=muzzle.distance_to(v.tracking)
	var roll=f.rng.randf()*TAU
	var end=v.tracking+Vector3(cos(roll),0,sin(roll))*sqrt(f.rng.randf())*(1.6+d*.028)
	lob(f,muzzle,end,1.6+d*.018,9+d*.22,v)
	f.wucht.cannon(muzzle,v.gun_node.global_basis*Vector3(0,.64,-.77))
	v.kick(-v.gun_node.global_basis.z)
	if v.fire_order!=null and v.owner==1: f.tell("Haubitze feuert · Einschlag in %d s"%ceili(1.6+d*.018))
	v.shots_left-=1
	if v.shots_left<=0: v.fire_order=null

static func lob(f,start,end,seconds,height,v):
	f.fx.launch(f,start,end,true,0,shell.bind(f,end,v))
	var shot=f.fx.rounds.back()
	shot.duration=seconds
	shot.arc=height
	shot.ring=f.ring(4.2,f.RED if v.owner<0 else f.GOLD)
	shot.ring.position=end+Vector3.UP*.1

static func shell(f,p,v):
	if f.front.walled(v.hull.position,p): return f.front.bounce(f,v.hull.position+Vector3.UP*30,p,150)
	f.wucht.explosion(p,1.25)
	f.shock(p,11,1.6)
	f.primary_armor.crater(p)
	f.damage_walls(p,130)
	f.abilities.destroy_bushes(p,4.5)
	f.sandbox.damage(p,150,4.4)
	f.guns.damage_at(p,80)
	hurt_around(f,p,4.6,150)
	for other in f.vehicles:
		if other!=v and other.hull.position.distance_to(p)<3.6 and other.hp>0: other.hit(p+Vector3.UP*8,68,"Artillerie")

static func flames(f,v,dt):
	if v.inventory.mg<5 or v.gun or not v.staffed(2): return
	v.track_delay-=dt
	if v.track_delay<=0:
		v.track_delay=.2
		v.tracking=nearest_foe(f,v,17,true)
	if v.tracking==null: return
	if not v.track_turret(v.tracking.point,dt*1.4) or v.coax_time>0: return
	v.coax_time=.09
	v.disclosed_until=f.battle.time+3
	var start=v.gun_node.to_global(Vector3(.35*v.burst_side,.55,-3.4))
	v.burst_side=-v.burst_side
	var dir=start.direction_to(v.tracking.point+Vector3.UP*.6)
	f.wucht.puff(start,dir*26+f.wucht.spray(1.2),f.wucht.FLAME,.6,.25,1.5,1.2)
	f.wucht.puff(start+dir*2,dir*20+f.wucht.spray(1.6),Color(.9,.3,.06,.8),.75,.3,1.9,1.2)
	f.wucht.flash(start+dir*3,3,Color("ff8a3c"))
	if v.duel_time>0: return
	v.duel_time=.8
	v.inventory.mg-=5
	var p=v.tracking.point
	f.shock(p,4.5,.8)
	f.abilities.destroy_bushes(p,3)
	if not v.tracking.has("vehicle"): hurt_around(f,p,2.4,38)
	else: v.tracking.vehicle.hit(v.hull.position,40,"Flammen")
	if f.rng.randf()<.28 and f.fx.clouds.size()<10: f.fx.deploy(f,"fire",p)
