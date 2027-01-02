extends RefCounted
## Welten ohne Luft: An jedem Ort und am Schiff hält ein Luftwerk ein Atemfeld aufrecht.
## Draußen reicht der Anzug nur eine Weile. Wer ein Luftwerk sprengt, vertreibt die Garnison.
## Kugeln und Granaten fliegen durch das Feld hindurch. Der Schwarm braucht keine Luft.

const REACH=26.0
const TANK=200.0
const REFILL=9.0
const HARM=5.0
const REBUILD=45.0
var f
var on=false
var fields=[]
var clock=0.0
var warned=-99.0

static func spot(f,center,near,far,gap):
	# Der nächste freie Platz um einen Ort, abseits von Straßen, Häusern und Gewässern.
	for r in range(int(near),int(far)+1,2):
		for k in 16:
			var p=center+Vector3.RIGHT.rotated(Vector3.UP,k*TAU/16+r*.37)*r
			if p.length()>f.PLAY_RADIUS-6 or f.front.on_road(p,3.2+gap) or f.front.on_lane(p,1.5+gap) or f.front.lakes.blocked(p,gap): continue
			if f.buildings.any(func(b): return b.center.distance_to(p)<gap+6.4): continue
			if f.sandbox.props.any(func(o): return o.solid and o.position.distance_to(p)<o.radius+gap+.4): continue
			if f.lines.any(func(l): return not l.broken and l.curve.get_closest_point(p).distance_to(p)<gap+1.2): continue
			return p
	return null

func build(field):
	f=field
	on=not f.planet.breath()
	if not on: return
	for t in f.front.towns:
		var p=spot(f,t,10,24,2.2)
		if p==null: continue
		fields.append({"p":t,"r":REACH,"work":f.sandbox.make_prop("luftwerk",p,atan2(t.x-p.x,t.z-p.z)),"at":p,"down":-1.0})
	fields.append({"p":f.front.factory,"r":34.0,"work":f.front.plant,"at":f.front.factory,"down":-1.0})
	fields.append({"p":f.headquarters_ramp(),"r":32.0,"work":null,"at":f.headquarters.position,"down":-1.0})
	for a in fields: a.shell=shell(a)

func shell(a):
	# Über der Fabrik steht schon der große Schild.
	if DisplayServer.get_name()=="headless" or a.work==f.front.plant: return null
	var ball=SphereMesh.new()
	ball.radius=1
	ball.height=2
	ball.radial_segments=40
	ball.rings=20
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/kuppel.gdshader")
	mat.set_shader_parameter("tint",Color("8fd8ff"))
	mat.set_shader_parameter("power",.42)
	var node=f.body(ball)
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(node)
	node.position=a.p
	node.scale=Vector3(a.r,a.r*.52,a.r)
	return node

func works(a):
	if a.work==null: return not f.ship.dead and f.docked()
	return a.work.solid

func inside(p):
	for a in fields:
		if Vector2(p.x-a.p.x,p.z-a.p.z).length_squared()<a.r*a.r and works(a): return true
	return false

func nearest(p):
	var best=null
	for a in fields:
		if works(a) and (best==null or a.p.distance_squared_to(p)<best.p.distance_squared_to(p)): best=a
	return best

func share(ids):
	# Die knappste Luft im Trupp, von 0 bis 1.
	var least=1.0
	for id in ids: least=minf(least,f.groups.people[id].get("air",TANK)/TANK)
	return least

func tick(dt):
	if not on: return
	clock+=dt
	if clock<.5: return
	var step=clock
	clock=0
	for a in fields: watch(a)
	var gasp=false
	for s in f.squads.duplicate():
		if s.hp<=0 or s.ids.is_empty() or s.has("unload") or s.has("board"): continue
		if s.enemy and f.front.volk.kind=="schwarm": continue
		var riding=f.is_vehicle_rider(s)
		for i in range(s.ids.size()-1,-1,-1):
			var person=f.groups.people[s.ids[i]]
			var air=person.get("air",TANK)
			# Im Fahrzeug und im Feld füllt sich der Anzug wieder.
			if riding or inside(s.members[i]): person.air=minf(TANK,air+step*REFILL)
			else: person.air=maxf(0,air-step)
			if person.air<=0: f.groups.hurt(s,i,HARM*step)
		if s.hp<=0 or s.ids.is_empty() or riding: continue
		var left=share(s.ids)
		if left<.3 and not s.enemy: gasp=true
		if left<.2: shelter(s)
	if gasp and f.battle.time>warned+40:
		warned=f.battle.time
		f.life.news("Die Luft wird knapp! Zurück in ein Atemfeld",Color("ffb54a"))
		if f.klang!=null: f.klang.ui("deny",-10)

func shelter(s):
	# Niemand erstickt still: Wer nichts anderes zu tun hat, läuft ins nächste Atemfeld.
	if inside(s.pos) or inside(s.goal) or f.busy(s): return
	if not s.enemy and s.pos.distance_to(s.goal)>2: return
	var a=nearest(s.pos)
	if a==null: return
	var p=f.roads.world(f.roads.free_cell(a.p+a.p.direction_to(s.pos)*a.r*.55))
	if s.enemy:
		s.station=a.p
		if s.has("mission"): s.mission=p
		s.goal=p
		s.line=-1
		s.posts.clear()
		f.spread_team(s)
	else:
		f.send(s,p)
		f.life.say("air",s.pos,"",false,true)

func watch(a):
	var up=works(a)
	if a.shell!=null: a.shell.visible=up
	if a.work==null or a.work==f.front.plant: return
	if up:
		a.down=-1.0
		return
	if a.down<0:
		a.down=f.battle.time
		var site=f.sectors.filter(func(s): return s.pos==a.p)
		var title=site[0].title if not site.is_empty() else "?"
		f.life.news("Luftwerk bei %s zerstört · Dort hält es niemand lange aus"%title,Color("ffb54a"))
		f.wucht.puff(a.at+Vector3.UP,Vector3.UP*4,Color(.9,.96,1,.7),2.2,1,7,1)
		return
	# An einer eigenen Flagge setzt die Fregatte nach einer Weile ein neues Luftwerk ab.
	if not f.sectors.any(func(s): return s.pos==a.p and s.owner==1):
		a.down=maxf(a.down,f.battle.time-REBUILD+15)
		return
	if f.battle.time<a.down+REBUILD or not f.docked(): return
	if f.squads.any(func(s): return s.hp>0 and s.members.any(func(p): return p.distance_to(a.at)<3.4)) or f.vehicles.any(func(v): return v.hp>0 and v.hull.position.distance_to(a.at)<6): return
	a.work.node.hide()
	a.work=f.sandbox.make_prop("luftwerk",a.at,a.work.heading)
	a.down=-1.0
	f.life.news("Ein neues Luftwerk steht",Color("62e3a7"))
