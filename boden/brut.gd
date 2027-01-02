extends RefCounted
## Die Mutanten haben keine Flaggen, keine Fabrik und keinen Schild. Ihre Welt ist befallen:
## Vier Sporenschlote brüten Meuten aus und heilen die Brutmutter. Sie legt Eier und spuckt Säure.
## Die Meuten lauern still, bis eine etwas riecht. Dann greifen alle an, und niemand weicht zurück.
## Gewonnen ist, wenn die Brutmutter tot ist.

const SPORE=1100.0
## So viel heilt jede lebende Spore die Brutmutter in der Sekunde.
const MEND=4.0
## Fläche des Befalls um eine Spore und um die Brutmutter
const SPREAD=34.0
const NEST=52.0
## Eier: höchstens so viele gleichzeitig, und so lange brauchen sie bis zum Schlüpfen.
const EGGS=9
const HATCH=24.0
const LAY=11.0
## Säure der Brutmutter
const SPIT=52.0
const POOL=4.6
const FLY=2.3
## So viele Meuten dürfen gleichzeitig stürmen.
const HORDE=8
const BULLET=4.0
var f
var spores=[]
var eggs=[]
var spits=[]
var head
var dead=false
var nest=NEST
var next_wave=40.0
var next_egg=6.0
var next_spit=5.0
var clock=0.0
var breath=0.0
var nagged=-99.0

func setup(field):
	f=field
	RenderingServer.global_shader_parameter_set("befall",.62)

func skin(pulse,deep=.05):
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/wesen.gdshader")
	mat.set_shader_parameter("pulse",pulse)
	mat.set_shader_parameter("atem",deep)
	return mat

func build():
	# Wo sonst Flaggen stehen, wachsen Sporenschlote.
	var rng=RandomNumberGenerator.new()
	rng.seed=977+int(f.front.plan.get("wurf",0))*13
	for t in f.front.towns:
		var prop=f.sandbox.make_prop("spore",t,rng.randf()*TAU)
		prop.hp=SPORE
		prop.node.material_override=skin(t.x,.10)
		spores.append({"p":t,"prop":prop,"reach":SPREAD,"egg":rng.randf_range(20,45)})
	var mother=f.front.plant
	mother.radius=5.2
	mother.node.mesh=f.front.volk.mesh("brutmutter")
	mother.node.material_override=skin(0.0,.13)
	mother.node.rotation.y=PI/2
	head=f.body(f.front.volk.mesh("brutkopf"))
	head.material_override=skin(1.0,.04)
	mother.node.add_child(head)
	head.position=Vector3(0,4.2,-5.6)
	for entry in [[f.front.factory,NEST,26]]+f.front.towns.map(func(t): return [t,SPREAD,13]):
		for i in entry[2]:
			var p=entry[0]+Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*rng.randf_range(7,entry[1]*.85)
			grow("ranke" if i%5<3 else "beulen",p,rng)
	for i in 46: grow("ranke" if i%3 else "beulen",Vector3(rng.randf_range(-70,125),0,rng.randf_range(-90,90))*f.front.stretch(),rng)
	paint()

func grow(kind,p,rng):
	var r=f.sandbox.Kit.PARTS[kind][2]
	if p.length()>f.PLAY_RADIUS-5 or p.distance_to(f.headquarters.position)<44 or p.distance_to(f.front.plant.position)<9: return
	if f.front.on_road(p,r+3.2) or f.front.on_lane(p,r+1.2) or f.front.lakes.blocked(p,r+1): return
	if f.buildings.any(func(b): return b.center.distance_to(p)<r+6.2): return
	if f.sandbox.props.any(func(o): return o.position.distance_to(p)<o.radius+r+.8): return
	var prop=f.sandbox.make_prop(kind,p,rng.randf()*TAU)
	prop.node.scale=Vector3.ONE*rng.randf_range(.8,1.35)
	prop.node.material_override=skin(rng.randf()*6,.05)

func alive(): return spores.filter(func(s): return s.prop.solid)

func goal(): return "%s %d %%"%[f.front.volk.goal_name(),ceili(100*maxf(0,f.front.plant.hp)/f.front.WORKS)]

func paint():
	# Der Boden zeigt, wo die Brut lebt. Stirbt eine Spore, weicht der Befall.
	var spots=[Vector4(f.front.factory.x,f.front.factory.z,maxf(nest,.1),0)]
	for s in spores: spots.append(Vector4(s.p.x,s.p.z,maxf(s.reach,.1),0))
	for mat in [f.planet.skin]+f.front.ways.skins: if mat!=null: mat.set_shader_parameter("herde",spots)

# ---- Jede Viertelsekunde ----

func tick(dt):
	breathe(dt)
	acid(dt)
	wither(dt)
	if dead or f.front.finished or not f.enemy_deployed: return
	var mother=f.front.plant
	if not alive().is_empty(): mother.hp=minf(f.front.WORKS,mother.hp+MEND*alive().size()*dt)
	brood(dt)
	spit(dt)
	storm(dt)
	clock-=dt
	if clock>0: return
	clock=.5
	wake()
	gunners()

func breathe(dt):
	if DisplayServer.get_name()=="headless": return
	breath+=dt
	if not dead: head.rotation=Vector3(.10*sin(breath*.9),.34*sin(breath*.43),.06*sin(breath*.7))
	if f.rng.randf()>dt*9: return
	for s in alive():
		if s.p.distance_to(f.focus)>95: continue
		f.wucht.puff(s.p+Vector3(f.rng.randf_range(-.7,.7),6.4,f.rng.randf_range(-.7,.7)),Vector3(1.2*f.weather.goal.wind,f.rng.randf_range(1.5,3.2),.3),Color(.70,.92,.32,.34),f.rng.randf_range(3,5.5),.5,3.4,.12)

func wither(dt):
	var moved=false
	if dead and nest>0:
		# Mit der Brutmutter vergeht der ganze Befall.
		nest=maxf(0,nest-dt*9)
		for s in spores: s.reach=maxf(0,s.reach-dt*6)
		moved=true
	for s in spores:
		if s.prop.solid or s.reach<=0: continue
		s.reach=maxf(0,s.reach-dt*4)
		moved=true
	if not moved: return
	paint()
	RenderingServer.global_shader_parameter_set("befall",.62*(nest/NEST if dead else 1.0)*spores.reduce(func(sum,s): return sum+s.reach/SPREAD,0.0)/spores.size())

# ---- Eier ----

func lay(p):
	p=f.roads.world(f.roads.free_cell(p))
	if eggs.any(func(e): return e.p.distance_to(p)<2): return
	f.spawn("Ei",p,1,true,false)
	var team=f.squads.back()
	eggs.append({"team":team,"p":p,"at":f.battle.time+HATCH*f.front.FOE_PAUSE[f.front.hard]})
	for i in 5: f.wucht.puff(p+Vector3.UP*.4,f.wucht.spray(1.6),Color(.72,.9,.35,.6),.8,.3,1.2,1.5)

func brood(dt):
	for e in eggs.duplicate():
		if e.team.hp<=0: eggs.erase(e)
		elif f.battle.time>=e.at: hatch(e)
	next_egg-=dt
	if next_egg<=0:
		next_egg=LAY*f.front.FOE_PAUSE[f.front.hard]
		if eggs.size()<EGGS: lay(f.front.plant.position+Vector3.RIGHT.rotated(Vector3.UP,f.rng.randf()*TAU)*f.rng.randf_range(8.5,15))
	for s in alive():
		s.egg-=dt
		if s.egg>0: continue
		s.egg=f.rng.randf_range(35,55)*f.front.FOE_PAUSE[f.front.hard]
		if eggs.size()<EGGS and eggs.filter(func(e): return e.p.distance_to(s.p)<18).size()<2: lay(s.p+Vector3.RIGHT.rotated(Vector3.UP,f.rng.randf()*TAU)*f.rng.randf_range(6,11))

func hatch(e):
	eggs.erase(e)
	# Das Ei ist leer, aber niemand hat es besiegt: keine Leiche, keine Abschüsse.
	remove(e.team)
	for i in 9: f.wucht.puff(e.p+Vector3.UP*.7,f.wucht.spray(3),Color(.66,.9,.3,.8),.6,.25,1.1,2,5)
	f.wucht.play("roar",e.p,-8,1.7)
	if count()>HORDE*14: return
	var pack=f.front.fireteam(f,e.p,false,eggs.size()%3,2)
	pack.station=e.p

func remove(team):
	f.squads.erase(team)
	team.hp=0
	team.node.queue_free()
	team.label.queue_free()
	for mark in team.marks: mark.queue_free()

func count():
	var n=0
	for s in f.squads: if s.enemy and s.hp>0 and not s.has("egg"): n+=s.ids.size()
	return n

# ---- Brutmutter ----

func spit(dt):
	next_spit-=dt
	if next_spit>0: return
	next_spit=6.5*f.front.FOE_PAUSE[f.front.hard]
	var goal=f.front.volk.prey(f.front.factory,SPIT)
	if goal==null: return
	var p=goal.point
	p.y=0
	var circle=f.ring(POOL,f.RED)
	circle.position=Vector3(p.x,.14,p.z)
	var drop=f.body(f.front.volk.mesh("tropfen"))
	drop.material_override=skin(0,0)
	f.add_child(drop)
	spits.append({"p":p,"from":f.front.plant.position+Vector3(-7,6.5,0),"t":FLY,"ring":circle,"drop":drop})
	drop.position=spits.back().from
	f.wucht.play("spit" if f.wucht.clips.has("spit") else "roar",f.front.plant.position,3,.6)

func acid(dt):
	for a in spits.duplicate():
		a.t-=dt
		var k=1-maxf(0,a.t)/FLY
		a.drop.position=a.from.lerp(a.p,k)+Vector3.UP*sin(k*PI)*13
		if a.t>0: continue
		spits.erase(a)
		a.ring.queue_free()
		a.drop.queue_free()
		for i in 16: f.wucht.puff(a.p+Vector3.UP*.3,f.wucht.spray(5)+Vector3.UP*2,Color(.66,.95,.22,.8),.9,.4,2.2,1.8,6)
		f.wucht.play("blast",a.p,-5,1.3)
		f.shock(a.p,9,.8)
		f.damage_walls(a.p,60)
		for s in f.squads.duplicate():
			if s.enemy or s.hp<=0 or f.is_vehicle_rider(s) or s.pos.distance_to(a.p)>POOL+14: continue
			for i in range(s.ids.size()-1,-1,-1):
				var d=s.members[i].distance_to(a.p)
				if d<POOL: f.groups.hurt(s,i,95*(1.15-d/POOL)*f.front.FOE_AIM[f.front.hard])
		for v in f.vehicles:
			if v.owner==1 and v.hp>0 and v.unload==null and v.hull.position.distance_to(a.p)<POOL+1: v.hit(a.p+Vector3.UP*3,120,"Flammen")

func lost(prop):
	# Ein Teil der Brut ist zerstört. Gibt true zurück, wenn es hier schon gezeigt wird.
	if prop==f.front.plant:
		die()
		return true
	for s in spores:
		if s.prop!=prop: continue
		wound(prop,8,1.4)
		var tween=prop.node.create_tween()
		tween.tween_property(prop.node,"scale",Vector3(1.35,.14,1.35),1.1).set_trans(Tween.TRANS_BACK)
		var site=f.sectors.filter(func(k): return k.pos==s.p)
		for k in site:
			k.owner=1
			k.progress=10
		var n=alive().size()
		f.life.news("Spore zerstört, noch %d · Die Brut tobt!"%n if n>0 else "Alle Sporen sind tot · Die Brutmutter heilt sich nicht mehr!",Color("62e3a7"))
		next_wave=minf(next_wave,9)
		# Die Umgebung atmet auf, und die Fregatte kann hier Nachschub abwerfen.
		for team in f.squads:
			if not team.enemy and team.hp>0 and team.pos.distance_to(s.p)<40: team.morale=1.0
		return true
	if prop.kind in ["ranke","beulen"]:
		wound(prop,2,.6)
		prop.node.scale.y*=.15
		return true
	return false

func wound(prop,n,size):
	for i in n*4: f.wucht.puff(prop.position+Vector3.UP*f.rng.randf_range(.5,3.5)*size,f.wucht.spray(5*size)+Vector3.UP*2,Color(.5,.10,.16,.85) if i%2 else Color(.66,.92,.28,.8),f.rng.randf_range(.5,1.2),.4*size,1.8*size,1.8,7)
	f.debris.throw(prop.position+Vector3.UP,Vector3.UP,Color("7a3a50"),n,.35*size,5)
	f.wucht.play("roar",prop.position,4,1.2)
	f.wucht.shake(prop.position,.4*size)

func crack(step):
	wound(f.front.plant,7,1.6)
	# Vor Schmerz wirft sie auf einen Schlag mehrere Eier aus.
	for i in 2+step: lay(f.front.plant.position+Vector3.RIGHT.rotated(Vector3.UP,i*1.3+1.9)*10)

func die():
	dead=true
	var mother=f.front.plant
	wound(mother,14,2.2)
	f.wucht.play("roar",mother.position,10,.5)
	f.wucht.shake(mother.position,1.6)
	var tween=mother.node.create_tween()
	tween.tween_property(mother.node,"rotation:z",.16,.7).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(wound.bind(mother,10,2.0))
	tween.tween_property(mother.node,"scale",Vector3(1.22,.40,1.15),1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(head,"rotation",Vector3(.7,.3,.5),1.3)
	tween.tween_callback(wound.bind(mother,12,2.4))
	# Ohne sie stirbt die Brut: erst die Eier, dann alles, was noch kriecht.
	for e in eggs: if e.team.hp>0: f.groups.hurt(e.team,0,999)
	eggs.clear()
	for s in f.squads.duplicate():
		if not s.enemy or s.hp<=0: continue
		for i in range(s.ids.size()-1,-1,-1): f.groups.hurt(s,i,999)
	paint()

# ---- Verhalten der Meuten ----

func target(p):
	# Die nächste Beute auf der ganzen Karte. Sie riechen alles.
	var found=f.front.volk.prey(p,400.0)
	return null if found==null else found.point

func wake():
	# Riecht eine Meute Beute, steht die ganze Umgebung auf.
	var roused=[]
	for s in f.squads:
		if s.enemy and s.hp>0 and s.has("prey") and not s.has("egg"): roused.append(s.pos)
	for s in f.squads:
		if not s.enemy or s.hp<=0 or s.has("egg") or s.has("hunting"): continue
		if s.has("wave") or roused.any(func(p): return p.distance_squared_to(s.pos)<1300): s.hunting=true
	for s in f.squads:
		if not s.enemy or s.hp<=0 or not s.has("hunting") or s.has("prey"): continue
		# Kein Warten, kein Rückzug: immer zur nächsten Beute.
		var goal=target(s.pos)
		if goal!=null: s.mission=goal

func storm(dt):
	next_wave-=dt
	if next_wave>0: return
	var n=alive().size()
	next_wave=f.rng.randf_range(48,72)*f.front.FOE_PAUSE[f.front.hard]*(1+.12*(spores.size()-n))
	var room=HORDE-f.squads.filter(func(s): return s.hp>0 and s.has("wave")).size()
	if room<=0: return
	# Mit der Zeit werden es immer mehr.
	var packs=mini(room,2+mini(f.front.hard,1)+int(f.battle.time/300))
	var goal=target(f.front.factory)
	if goal==null: return
	f.front.assault(f,goal,true,packs,f.rng.randf()<.35+.15*f.front.hard)
	if f.battle.time>nagged+80:
		nagged=f.battle.time
		f.life.news("Der Boden bebt · Ein Schwarm kommt!",Color("ffb54a"))

func beast(v):
	# Große Bestien kennen keine Stellung und keinen Rückzug. Sie rennen hin und reißen alles nieder.
	if not v.can_drive(): return
	for key in v.inventory: v.inventory[key]=maxi(v.inventory[key],8)
	v.reverse=false
	var p=v.hull.position
	var goal=f.front.volk.prey(p,400.0 if v.mission!=null or v.has_meta("hunting") or f.battle.time-v.hit_at<10 else 52.0)
	if goal==null: return
	v.set_meta("hunting",true)
	var near=16.0 if v.kind=="art" else 7.0
	var d=p.distance_to(goal.point)
	if d<=near+1:
		v.set_goal(p)
		return
	if v.goal.distance_to(goal.point)<near+5 and p.distance_to(v.goal)>2: return
	f.drive_grid.sync()
	v.set_goal(f.drive_grid.world(f.drive_grid.closest_free(goal.point+goal.point.direction_to(p)*near)))

# ---- Eigene Leute feuern von selbst auf Sporen und Brutmutter ----

func marks():
	var out=[]
	for s in alive(): out.append({"p":s.p,"r":2.4,"prop":s.prop})
	if not dead: out.append({"p":f.front.plant.position,"r":5.2,"prop":f.front.plant})
	return out

func at(p,slack=0.0):
	# Was von der Brut steht an dieser Stelle?
	for m in marks(): if Vector2(m.p.x-p.x,m.p.z-p.z).length()<m.r+slack: return m
	return null

func nearest(p,reach):
	var best=reach
	var found=null
	for m in marks():
		var q=m.p+m.p.direction_to(p)*(m.r+.8)
		var d=q.distance_to(p)
		if d<best and f.vision.clear(p+Vector3.UP*1.5,q+Vector3.UP*1.4):
			best=d
			found=q
	return found

func contact(p,reach):
	for s in f.squads:
		if s.enemy and s.hp>0 and s.pos.distance_squared_to(p)<pow(reach+8,2) and not f.vision.visible_members(s,false).is_empty(): return true
	return f.vehicles.any(func(v): return v.owner<0 and v.hp>0 and v.hull.visible and v.hull.position.distance_to(p)<reach)

func gunners():
	for s in f.squads:
		if s.enemy or s.hp<=0 or s.ids.is_empty() or s.has("unload"): continue
		if s.has("barrage") and not s.has("brut"): continue
		var reach=f.weapon_reach(s)*.95
		var q=null
		if not f.busy(s) and not f.is_vehicle_rider(s) and not s.ids.all(func(id): return f.groups.people[id].hold_fire or f.barrage.low(f.groups.people[id],s.mg)):
			if not contact(s.pos,reach): q=nearest(s.pos,reach)
		if q!=null:
			s.barrage=q
			s.barrage_idle=0.0
			s.brut=true
		elif s.has("brut"):
			s.erase("barrage")
			s.erase("brut")
	for v in f.vehicles:
		if v.owner!=1 or v.hp<=0 or v.kind!="panzer" or v.fire_order!=null or v.barrage!=null or v.hunt!=null: continue
		if v.gun or not v.staffed(2) or v.repairing or v.boarding or v.inventory.cannon<10 or not v.ready_weapon("HE"): continue
		if contact(v.hull.position,v.spec.reach): continue
		var q=nearest(v.hull.position,v.spec.reach*.95)
		if q==null or not f.vision.clear(v.gun_node.global_position+Vector3.UP*.62,q+Vector3.UP*.85): continue
		v.load_round("HE")
		v.pending="HE"
		v.fire_order=q

func bullet(end,mg):
	# Gewehrkugeln tun der Brut nur wenig, aber viele Kugeln reichen.
	var m=at(end,1.9)
	if m==null: return
	f.wucht.puff(end,f.wucht.spray(1.5),Color(.5,.10,.16,.7),.35,.1,.5,2,5)
	f.sandbox.damage(m.prop.position,BULLET*(.8 if mg else 1.0)*(.5 if m.prop==f.front.plant else 1.0),.1,m.prop)
