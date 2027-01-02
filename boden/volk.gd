extends RefCounted
## Die Seiten der Runde. Eigene Fraktion (own) und Gegner (kind) sind frei wählbar:
## Union und Dominat kämpfen mit Soldaten und Panzern, Vael heilen im Kampf und springen nah heran,
## der Schwarm der Mutanten kennt keine Deckung und kommt in Masse aus dem Boden.
## Das Hauptspiel setzt die Fraktion über die Szene: get_tree().set_meta("volk","vael").

const Shape=preload("res://boden/volk_fahrzeuge.gd")
const NAMES={"union":"Union","dominat":"Dominat","vael":"Vael","schwarm":"Mutanten"}
const GOAL={"union":"Fabrik","dominat":"Fabrik","vael":"Fabrik","schwarm":"Brutmutter"}
const ABOUT={
	"union":"Gut gepanzert und geordnet: Deckung, Umgehen, Panzer.",
	"dominat":"Soldaten mit Taktik: Deckung, Umgehen, Panzer.",
	"vael":"Heilen sich im Kampf und springen nah heran. Schnell nachsetzen!",
	"schwarm":"Keine Deckung, keine Angst, nur Masse. Verbrennt Eier und Sporen!"}
# Mesh, Lebenspunkte, Tempo, Faktor für die Truppgröße
const VAEL={"Feindschützen":["waechter",90,1.2,1.0],"Feind-MG":["strahler",90,1.1,1.0],"Panzerjäger":["lanze",90,1.2,1.0],"Scharfschütze":["fernauge",80,1.15,1.0],"Schildträger":["weber",110,1.2,1.0]}
const BROOD={"Feindschützen":["beisser",35,1.55,2.75],"Ei":["ei",80,0.0,1.0],"Feind-MG":["speier",70,.95,1.0],"Panzerjäger":["sprenger",55,1.35,1.5],"Scharfschütze":["speier",70,.95,1.0],"Schildträger":["beisser",32,1.55,5.0]}
const SHOTS={"union":Color("8fc4ff"),"dominat":Color("ff8a5c"),"vael":Color("c58cff"),"schwarm":Color("b6ff4a")}
var f
var kind="dominat"
## Die Fraktion des Spielers
var own="union"
## Was die eigenen Leute besonders können: Trefferquote, erlittener Schaden, Tempo, Heilung je Sekunde
const TRAITS={"union":[1.0,1.0,1.0,0.0],"dominat":[1.12,1.08,1.0,0.0],"vael":[1.0,1.12,1.1,1.5]}
var meshes={}
var clips={}
var clock=0.0
var beams=[]

func begin(field):
	f=field
	# Netze und Haltungen müssen vor dem Grafikserver verschwinden, sonst stürzt das Beenden ab.
	var home=f.get_tree().root
	preload("res://boden/soldat.gd").prepare()
	clips=home.get_meta("folgen")
	f.tree_exiting.connect(func():
		meshes.clear()
		for key in ["haltungen","haltungsbild","folgen"]: if home.has_meta(key): home.remove_meta(key))
	kind=str(f.get_tree().get_meta("volk","dominat"))
	if not NAMES.has(kind): kind="dominat"
	own=preload("res://boden/landeschiff.gd").crew(f.get_tree())
	f.front.hard=clampi(int(f.get_tree().get_meta("haerte",1)),0,2)

func next_round(id):
	f.get_tree().set_meta("volk",id)
	f.restart()

## Menschen in Rüstung, mit Deckung, Panzern und Geschützen
func human(): return kind in ["union","dominat"]
func trait_(n): return TRAITS[own][n]

func table(): return VAEL if kind=="vael" else BROOD if kind=="schwarm" else {}
func shot(): return SHOTS[kind]
func goal_name(): return GOAL[kind]

func size(title,n):
	# Wie stark die Besatzung ist, sagt das Hauptspiel je Planet.
	if n>1: n=maxi(1,roundi(n*f.front.gefahren.strength))
	return roundi(n*table()[title][3]) if table().has(title) else n

func mesh(name):
	if not meshes.has(name): meshes[name]=Shape.new().call(name)
	return meshes[name]

func dress(team):
	if not team.enemy:
		if own!="union": team.pace=trait_(2)
		return
	if human(): return
	var entry=table().get(team.title,table()["Feindschützen"])
	team.kin=entry[0]
	team.pace=entry[2]
	if kind=="schwarm":
		team.erase("rig")
		team.node.multimesh.mesh=mesh(entry[0])
		team.node.material_override=ShaderMaterial.new()
		team.node.material_override.shader=preload("res://boden/trupp.gdshader")
	for id in team.ids:
		var man=f.groups.people[id]
		man.hp=float(entry[1])
		man.top=man.hp
		man.skin=entry[0]
	team.hp=float(entry[1])*team.ids.size()
	if kind=="schwarm":
		team.wild=true
		team.bite=entry[0] not in ["speier","ei"]
		if entry[0]=="ei": team.egg=true

func figure(role,enemy):
	# Die Rüstung gehört zur Seite, die Ausrüstung zur Aufgabe.
	var side=own if not enemy else kind if kind!="schwarm" else "dominat"
	if side=="vael" and role=="Schildträger": role="Weber"
	var twin=enemy and side==own
	var key=side+role+("2" if twin else "")
	if not meshes.has(key): meshes[key]=preload("res://boden/soldat.gd").new().build(side,role,(Color("f2a52c") if side=="dominat" else Color("e5452c")) if twin else null)
	return meshes[key]

func look(person): return figure(person.role,true) if kind=="vael" and person.has("skin") else mesh(person.skin) if person.has("skin") else null

const HOVERS={"panzer":["gleiter","zinken"],"apc":["traeger","strahler_kopf"],"flak":["gleiter","nadeln"],"art":["gleiter","stern"],"flame":["laeufer","strahler_kopf"]}
const BEASTS={"panzer":["reisser","reisser_kopf"],"apc":["mutter","stacheln"],"flak":["mutter","stacheln"],"art":["mutter","sack"],"flame":["reisser","schlund"]}
var walkers=[]

func stride(dt):
	# Beine bewegen sich nur so schnell, wie das Wesen wirklich vorankommt.
	for w in walkers.duplicate():
		if w.v.hp<=0 or not is_instance_valid(w.v.hull):
			walkers.erase(w)
			continue
		var step=w.v.hull.position.distance_to(w.at)+absf(w.v.spin)*dt*2.2
		w.at=w.v.hull.position
		w.way=fposmod(w.way+step/3.4,1.0)
		w.pace=move_toward(w.pace,1.0 if step>dt*.15 else 0.0,dt*3)
		if not w.v.hull.visible: continue
		w.mat.set_shader_parameter("walk",w.way)
		w.mat.set_shader_parameter("stride",w.pace)

func worm(p):
	# Das Grabwesen bricht durch, brüllt und verschwindet wieder.
	var body=f.body(mesh("wurm"))
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/wesen.gdshader")
	body.material_override=mat
	f.add_child(body)
	var target=f.headquarters.position-p
	body.position=p+Vector3.DOWN*11
	body.rotation.y=atan2(-target.x,-target.z)
	var tween=body.create_tween()
	tween.tween_property(body,"position:y",-.2,.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(body,"rotation:x",-.22,.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(body,"rotation:x",.1,.9).set_trans(Tween.TRANS_SINE)
	tween.tween_property(body,"rotation:x",-.16,.8).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func(): f.debris.throw(p+Vector3.UP*.3,Vector3.UP,Color("5a4030"),10,.4,5))
	tween.tween_property(body,"position:y",-12.0,1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(body.queue_free)

func dress_vehicle(v):
	var side=kind if v.owner<0 else own if v.owner>0 else "union"
	if side=="union":
		if v.owner>=0 or own!="union" or not f.front.enabled: return
		# Zwei Flotten der Union: Die fremde trägt rote Platten.
		for node in [v.hull.get_child(0),v.gun_node.get_child(0),v.barrel]: if node!=null: node.mesh=repaint(node.mesh)
		return
	if side=="dominat":
		if not f.front.enabled: return
		var steel=f.steel_paint()
		steel.set_shader_parameter("wear",1.35)
		for node in [v.hull.get_child(0),v.gun_node.get_child(0),v.barrel]:
			if node==null: continue
			node.mesh=rust(node.mesh,node==v.hull.get_child(0))
			node.material_override=steel
		return
	v.beast=side=="schwarm"
	v.hover=side=="vael"
	var body=v.hull.get_child(0)
	var head=v.gun_node.get_child(0)
	var look_=(BEASTS if v.beast else HOVERS)[v.kind]
	var paint=ShaderMaterial.new()
	paint.shader=preload("res://boden/wesen.gdshader")
	paint.set_shader_parameter("pulse",walkers.size()*1.7)
	paint.set_shader_parameter("hover",1.0 if v.hover and v.kind!="flame" else 0.0)
	body.mesh=mesh(look_[0])
	head.mesh=mesh(look_[1])
	for part in [body,head]: part.material_override=paint
	if v.barrel!=null:
		v.barrel.mesh=mesh("reisser_maul" if v.beast else "zinken_rohr")
		v.barrel.material_override=paint
	walkers.append({"v":v,"mat":paint,"at":v.hull.position,"way":0.0,"pace":0.0})
	v.haste=1.15 if v.beast else 1.25 if v.owner<0 else 1.1

func vehicle_look(kind_):
	# Wanne und Turm der eigenen Fraktion für die Bilder im Menü.
	var body=f.tank_mesh("transporter" if kind_=="apc" else "tank")
	var head=f.tank_mesh({"apc":"turret_apc","flak":"turret_flak","art":"turret_art","flame":"turret_flame"}.get(kind_,"turret"))
	if own=="dominat": return [rust(body,true),rust(head,false)]
	if own=="vael": return [mesh(HOVERS[kind_][0]),mesh(HOVERS[kind_][1])]
	return [body,head]

func repaint(source):
	var key="rot%d"%source.get_instance_id()
	if meshes.has(key): return meshes[key]
	var a=source.surface_get_arrays(0)
	var colors=a[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var c=colors[i]
		if c.b>c.r*2.0 and c.b>.08 and not (c.g>.4 and c.b>c.r*1.5): colors[i]=Color(.58,.06,.03,c.a)
	a[Mesh.ARRAY_COLOR]=colors
	var steel=ArrayMesh.new()
	steel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	meshes[key]=steel
	return steel

func rust(source,spikes):
	# Gleiche Bauteile, aber rostiger Stahl, rote Platten, glühende Scheinwerfer und Rammdornen.
	var key="rost%d"%source.get_instance_id()
	if meshes.has(key): return meshes[key]
	var a=source.surface_get_arrays(0)
	var colors=a[Mesh.ARRAY_COLOR]
	var points=a[Mesh.ARRAY_VERTEX]
	for i in colors.size():
		var c=colors[i]
		var light=c.get_luminance()
		if c.g>.4 and c.b>c.r*1.5: colors[i]=Color(1.0,.30,.07,.2)
		elif c.b>c.r*2.0 and c.b>.08: colors[i]=Color(.58,.05,.022)
		else:
			var stain=.5+.5*sin(points[i].x*2.1+points[i].z*3.3+points[i].y*5.0)
			var base=clampf(light,.012,.42)
			colors[i]=Color(.60,.55,.52).lerp(Color(.62,.36,.22),stain*.55)*(base*.95)
			colors[i].a=1
	a[Mesh.ARRAY_COLOR]=colors
	var steel=ArrayMesh.new()
	steel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if spikes:
		f.kit.begin()
		for i in 5:
			var x=(i-2)*.72
			f.kit.tube(Vector3(x,.78,-3.75),.13,1.25,Color("8d8580"),Vector3(-PI/2-.18,0,x*.12),.04,6)
		f.kit.box(Vector3(0,.82,-3.22),Vector3(3.5,.30,.22),Color("5d5653"))
		var horns=f.kit.finish().surface_get_arrays(0)
		var tool=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.append_from(steel,0,Transform3D.IDENTITY)
		var extra=ArrayMesh.new()
		extra.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,horns)
		tool.append_from(extra,0,Transform3D.IDENTITY)
		steel=tool.commit()
	meshes[key]=steel
	return steel

# ---- Ankunft ----

func arrival(dest):
	# Soldaten kommen von der Fabrik, Vael springen nah heran, der Schwarm gräbt sich hoch.
	var home=f.front.factory+Vector3(-11,0,0)
	if human(): return home
	for i in 14:
		var way=dest.direction_to(home).rotated(Vector3.UP,f.rng.randf_range(-1.1,1.1))
		var p=(dest+way*f.rng.randf_range(34,46)).limit_length(f.PLAY_RADIUS-9)
		p=f.roads.world(f.roads.free_cell(p))
		if p.length()>f.PLAY_RADIUS-8 or f.buildings.any(func(h): return h.center.distance_to(p)<9): continue
		if f.squads.any(func(s): return not s.enemy and s.hp>0 and s.pos.distance_to(p)<24): continue
		return p
	return home

func appear(p):
	if kind=="vael":
		for i in 5:
			var q=p+Vector3(f.rng.randf_range(-5,5),0,f.rng.randf_range(-5,5))
			var column=f.body(mesh("strahl"))
			column.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat=StandardMaterial3D.new()
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED
			mat.albedo_color=Color(.45,.95,.85)
			column.material_override=mat
			f.add_child(column)
			column.position=q
			beams.append({"node":column,"mat":mat,"left":1.6+i*.15})
		f.wucht.flash(p+Vector3.UP*2,7,Color("9dffdc"))
		f.wucht.play("jump" if f.wucht.clips.has("jump") else "alarm",p,-4)
	elif kind=="schwarm":
		worm(p)
		f.wucht.play("roar",p,6,.8)
		f.debris.throw(p+Vector3.UP*.3,Vector3.UP*2,Color("5a4030"),14,.5,7)
		for i in 16: f.wucht.puff(p+Vector3(f.rng.randf_range(-4,4),0,f.rng.randf_range(-4,4)),Vector3(0,f.rng.randf_range(2,6),0)+f.wucht.spray(1.5),Color(.36,.27,.2,.75),f.rng.randf_range(1.2,2.4),.6,3.2,1.8)
		f.primary_armor.crater(p)
		f.wucht.shake(p,.5)

# ---- Kampf ----

func tick(dt):
	stride(dt)
	for b in beams.duplicate():
		b.left-=dt
		b.mat.albedo_color=Color(.45,.95,.85)*clampf(b.left,0,1)
		b.node.scale=Vector3(clampf(b.left,.05,1),1,clampf(b.left,.05,1))
		if b.left<=0:
			b.node.queue_free()
			beams.erase(b)
	clock-=dt
	if clock>0: return
	clock=.25
	if own=="vael": recover(.25)
	if human(): return
	if kind=="vael": mend(.25)
	else: gnaw()

func recover(dt):
	for s in f.squads:
		if s.enemy or s.hp<=0: continue
		for id in s.ids:
			var man=f.groups.people[id]
			var gain=minf(trait_(3)*dt,man.get("top",100.0)-man.hp)
			if gain<=0: continue
			man.hp+=gain
			s.hp+=gain

func mend(dt):
	var weavers=f.squads.filter(func(s): return s.enemy and s.hp>0 and s.get("kin","")=="weber")
	for s in f.squads:
		if not s.enemy or s.hp<=0 or not s.has("kin"): continue
		var rate=2.2+(7.0 if weavers.any(func(w): return w.pos.distance_squared_to(s.pos)<144) else 0.0)
		for id in s.ids:
			var man=f.groups.people[id]
			var gain=minf(rate*dt,man.get("top",100.0)-man.hp)
			if gain<=0: continue
			man.hp+=gain
			s.hp+=gain
	for v in f.vehicles:
		if v.owner<0 and v.hp>0 and v.hp<75 and f.battle.time-v.hit_at>7:
			v.knit+=dt*1.6
			if v.knit>=1:
				v.knit=0.0
				v.hp+=1

func prey(p,reach):
	# Der Schwarm riecht seine Beute, er braucht keine Sichtlinie.
	var best=reach*reach
	var found=null
	for s in f.squads:
		if s.enemy or s.hp<=0 or s.has("unload") or f.is_vehicle_rider(s): continue
		if s.pos.distance_squared_to(p)>pow(reach+12,2): continue
		for i in s.ids.size():
			var d=s.members[i].distance_squared_to(p)
			if d<best:
				best=d
				found={"point":s.members[i],"team":s,"id":s.ids[i],"d":sqrt(d)}
	for v in f.vehicles:
		if v.owner!=1 or v.hp<=0 or v.unload!=null: continue
		var d=pow(maxf(0,v.hull.position.distance_to(p)-2.5),2)*1.3
		if d<best:
			best=d
			found={"point":v.hull.position,"vehicle":v,"d":sqrt(d)}
	return found

func mind(s):
	# Denkt für eine Meute. Sie sammelt sich nicht und weicht nie.
	s.stress=0.0
	s.morale=1.0
	if s.has("egg"): return
	var alert=s.get("alert_until",0)>f.battle.time or s.has("wave") or s.has("hunting")
	var goal=prey(s.pos,62.0 if alert else 36.0)
	if goal==null:
		s.erase("prey")
		if s.has("mission") and s.pos.distance_to(s.mission)>5:
			if s.goal.distance_to(s.mission)>3: f.front.defense.move(f,s,s.mission)
		return
	if not s.bite and goal.d<19:
		if s.pos.distance_to(s.goal)>1: f.front.defense.move(f,s,s.pos)
		return
	s.prey=goal
	var q=goal.point
	if s.goal.distance_to(q)<1.2: return
	s.follow.clear()
	s.line=-1
	s.cover=-1
	s.goal=f.roads.world(f.roads.free_cell(q)) if goal.has("vehicle") else q
	s.posts.clear()
	var wide=2.9 if goal.has("vehicle") else .8
	for i in s.ids.size():
		var spot=q+Vector3.RIGHT.rotated(Vector3.UP,i*2.4+s.ids[0])*(wide+i*.16)
		s.posts[i]={"goal":spot,"idx":-1,"anchor":.5,"gap":1.1}

func gnaw():
	for s in f.squads.duplicate():
		if not s.enemy or s.hp<=0 or not s.get("bite",false) or not s.has("prey"): continue
		s.stress=0.0
		# Was im Weg steht, wird zerrissen: Sandsäcke halten die Meute nur kurz auf.
		if f.rng.randf()<.25: f.damage_walls(s.pos+s.pos.direction_to(s.prey.point)*.8,16)
		var goal=s.prey
		if goal.point.distance_squared_to(s.pos)>500: continue
		for i in range(s.ids.size()-1,-1,-1):
			if i>=s.ids.size(): continue
			var man=f.groups.people[s.ids[i]]
			if man.get("bite_at",0)>f.battle.time: continue
			var p=s.members[i]
			if goal.has("vehicle"):
				var v=goal.vehicle
				if v.hp<=0 or v.hull.position.distance_to(p)>4.4: continue
				if s.kin=="sprenger":
					burst(s,i,p)
					continue
				man.bite_at=f.battle.time+.6
				if f.rng.randf()<.045: v.hit(p,200,"Flammen")
				f.wucht.impact(p+p.direction_to(v.hull.position)*1.2+Vector3.UP,true)
				continue
			var best=3.4
			var team=null
			var at=-1
			for other in f.squads:
				if other.enemy or other.hp<=0 or other.pos.distance_squared_to(p)>200 or f.is_vehicle_rider(other): continue
				for j in other.ids.size():
					var d=other.members[j].distance_squared_to(p)
					if d<best:
						best=d
						team=other
						at=j
			if team==null: continue
			if s.kin=="sprenger":
				burst(s,i,p)
				continue
			man.bite_at=f.battle.time+f.rng.randf_range(.7,1.1)
			s.kick=.12
			team.stress=minf(2,team.stress+.12)
			f.wucht.puff(team.members[at]+Vector3.UP,f.wucht.spray(1.2),Color(.5,.08,.06,.8),.4,.1,.5,2.0,5.0)
			f.groups.hurt(team,at,f.rng.randf_range(11,20)*f.front.FOE_AIM[f.front.hard])

func burst(s,i,p):
	f.wucht.explosion(p,.7)
	for j in 10: f.wucht.puff(p+Vector3.UP,f.wucht.spray(5),Color(.6,.95,.2,.8),.8,.3,1.6,2.0,4.0)
	f.groups.hurt(s,i,999)
	f.shock(p,7,.9)
	f.damage_walls(p,70)
	for other in f.squads.duplicate():
		if other.enemy or other.hp<=0 or f.is_vehicle_rider(other): continue
		for j in range(other.ids.size()-1,-1,-1):
			var d=other.members[j].distance_to(p)
			if d<3.4: f.groups.hurt(other,j,75*(1.15-d/3.4)*f.front.FOE_AIM[f.front.hard])
	for v in f.vehicles:
		if v.owner==1 and v.hp>0 and v.hull.position.distance_to(p)<5: v.hit(p,135,"Rakete")
