extends RefCounted
## Der obere Teil der Häuser: zweites Stockwerk und Dach über dem begehbaren Erdgeschoss aus ruine.gd.
## Ein Haus ist von außen ganz zu. Ist jemand drin, geht alles auf, was den Blick auf den Boden verdeckt. Zeigt der
## Spieler mit Leuten darauf oder stehen sie dahinter, geht nur ein kleines Stück zur Kamera hin auf. Bricht eine Wand unten weg, stürzt das Dach ein und die Ruine bleibt stehen.

const Ruin=preload("res://boden/ruine.gd")
const H=Ruin.H
const TOP=2.55
const HALF_X=4.95
const HALF_Z=3.78
const WHO=6
const WOUNDS=5
const BOX=AABB(Vector3(-HALF_X,0,-HALF_Z),Vector3(HALF_X*2,H+TOP+.6,HALF_Z*2))
## Halbe Öffnung in Metern
const HOLE=2.1

var f
var shells={}
var code=""
var shader
var hurt={}
var clock=0.0

func setup(field): f=field

func material():
	# Gleiche Oberfläche wie alles Gebaute, dazu das Loch zur Kamera hin.
	if shader==null:
		code=preload("res://boden/leuchtend.gdshader").code
		code=code.replace("varying vec3 place;","uniform vec4 wer[%d];\nuniform vec4 wunde[%d];\nuniform float offen=0.0;\nuniform float ebene=0.0;\nvarying vec3 welt_ort;\nvarying vec3 haus_ort;\nvarying vec3 haus_auge;\nvarying vec3 place;"%[WHO,WOUNDS])
		code=code.replace("	ground=w.y;","	ground=w.y;\n	welt_ort=w;\n	haus_ort=VERTEX;\n	haus_auge=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz;")
		code=code.replace("void fragment() {","""void fragment() {
	// Einschüsse: ein Loch mit zackigem Rand aus Steinen, ringsum Ruß.
	float russ=0.0;
	for(int i=0;i<%d;i++){
		if(wunde[i].w<=0.0) continue;
		float weit=length(welt_ort-wunde[i].xyz)/wunde[i].w;
		if(weit<.68+.42*hash(floor(place*3.1)+2.0)) discard;
		russ=max(russ,1.0-smoothstep(1.0,2.1,weit+.55*soft(place*4.0)-.1));
	}
	// Jemand ist drin: Dach und obere Wände lassen die Sonne herein.
	if(IN_SHADOW_PASS && offen>.5 && haus_ort.y>ebene+2.3) discard;
	if(!IN_SHADOW_PASS){
		float korn=fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		// Alles weg, was von der Kamera aus vor dem Innenraum liegt, vom Boden bis in Kopfhöhe.
		if(offen>korn && haus_auge.y>haus_ort.y){
			vec3 blick=haus_ort-haus_auge;
			for(int i=0;i<3;i++){
				float hoch=ebene+.06+.9*float(i);
				if(haus_ort.y<hoch+.06) continue;
				vec3 ziel=haus_auge+blick*((hoch-haus_auge.y)/blick.y);
				if(abs(ziel.x)<4.6 && abs(ziel.z)<3.42) discard;
			}
		}
		for(int i=0;i<%d;i++){
			if(wer[i].w<=0.0) continue;
			vec3 strahl=normalize(CAMERA_POSITION_WORLD-wer[i].xyz);
			vec3 weg=welt_ort-wer[i].xyz;
			float vor=dot(weg,strahl);
			if(vor<.25) continue;
			float ab=length(weg-strahl*vor)/wer[i].w;
			if(ab<.86+.14*korn) discard;
		}
	}"""%[WOUNDS,WHO])
		code=code.replace("ALBEDO=mix(tone,c,lamp);","ALBEDO=mix(tone,c,lamp)*(1.0-.82*russ);")
		code=code.replace("EMISSION=c*lamp*1.5","EMISSION=c*lamp*1.5*(1.0-russ)")
		shader=Shader.new()
		shader.code=code
	var mat=ShaderMaterial.new()
	mat.shader=shader
	return mat

func wall(kit,c,a,b,style,long):
	# Eine Außenwand im Obergeschoss: Sockel, Pfeiler, Fenster mit Rahmen und Licht.
	var length=a.distance_to(b)
	var mid=(a+b)*.5
	var turn=atan2(a.z-b.z,b.x-a.x)
	var at=func(x,y,z): return mid+Vector3(x,y,z).rotated(Vector3.UP,turn)
	var spin=Vector3(0,turn,0)
	var n=5 if long else 4
	var step=length/n
	kit.box(at.call(0,H+.10,0),Vector3(length+.1,.34,.56),c.steel,spin)
	kit.box(at.call(0,H+.55,0),Vector3(length,.58,.42),c.wall,spin)
	kit.box(at.call(0,H+TOP-.24,0),Vector3(length,.50,.42),c.wall.darkened(.05),spin)
	for i in n+1:
		var x=-length*.5+i*step
		var edge=step*.24 if i==0 else -step*.24 if i==n else 0.0
		kit.box(at.call(x+edge*.5,H+TOP*.5,0),Vector3(step*.42 if edge==0 else step*.24,TOP-.3,.42),c.wall.darkened(.04*((i*3+style)%3)),spin)
		if i>0 and i<n and style in [0,3,6]: kit.box(at.call(x,H+TOP*.5,.25),Vector3(.13,TOP,.10),c.steel,spin)
	for i in n:
		var x=-length*.5+(i+.5)*step
		# Scheiben: einige leuchten, andere sind dunkel.
		var lit=(i*5+style*3+(2 if long else 0))%4==0
		kit.box(at.call(x,H+1.42,.02),Vector3(step*.60,1.22,.10),Color(c.light,.3) if lit else Color("18222c"),spin)
		kit.box(at.call(x,H+.84,.20),Vector3(step*.66,.09,.20),c.steel,spin)
		kit.box(at.call(x,H+1.42,.10),Vector3(.06,1.2,.06),c.steel,spin)
		kit.box(at.call(x,H+1.62,.10),Vector3(step*.58,.05,.06),c.steel,spin)

func shell(style):
	if shells.has(style): return shells[style]
	var kit=f.kit
	var c=Ruin.LOOKS[style]
	kit.begin()
	var w=HALF_X-.16
	var d=HALF_Z-.16
	wall(kit,c,Vector3(-w,0,d),Vector3(w,0,d),style,true)
	wall(kit,c,Vector3(w,0,-d),Vector3(-w,0,-d),style,true)
	wall(kit,c,Vector3(w,0,d),Vector3(w,0,-d),style,false)
	wall(kit,c,Vector3(-w,0,-d),Vector3(-w,0,d),style,false)
	roof(kit,c,style)
	shells[style]=kit.finish()
	return shells[style]

func flat(kit,c,tone):
	# Flachdach mit umlaufender Brüstung
	var y=H+TOP
	kit.box(Vector3(0,y+.05,0),Vector3(HALF_X*2,.18,HALF_Z*2),tone)
	for s in [-1,1]:
		kit.box(Vector3(0,y+.30,s*(HALF_Z-.10)),Vector3(HALF_X*2+.1,.42,.26),c.wall.darkened(.08))
		kit.box(Vector3(s*(HALF_X-.10),y+.30,0),Vector3(.26,.42,HALF_Z*2+.1),c.wall.darkened(.08))
		kit.box(Vector3(0,y+.54,s*(HALF_Z-.10)),Vector3(HALF_X*2+.2,.07,.36),c.steel)
		kit.box(Vector3(s*(HALF_X-.10),y+.54,0),Vector3(.36,.07,HALF_Z*2+.2),c.steel)

func gable(kit,c,tone,rise):
	# Satteldach: zwei schräge Flächen aus Bahnen, Giebel aus Stufen dahinter
	var y=H+TOP
	var run=HALF_Z+.45
	var slope=atan2(rise,run)
	var size=Vector2(run,rise).length()
	for s in [-1,1]:
		for i in 11:
			kit.box(Vector3((i-5)*.95,y+rise*.5+.06,s*run*.5),Vector3(.93,.14,size+.1),tone.darkened(.05*((i*3)%4)),Vector3(s*slope,0,0))
		kit.box(Vector3(0,y+.02,s*(run-.02)),Vector3(10.5,.12,.14),c.steel)
	kit.box(Vector3(0,y+rise+.10,0),Vector3(10.5,.14,.34),c.steel)
	for i in 7:
		var k=(i+.5)/7.0
		for s in [-1,1]: kit.box(Vector3(s*(HALF_X-.2),y+rise*k,0),Vector3(.30,rise/7.0+.01,2*HALF_Z*(1-k)),c.wall.darkened(.03*(i%3)))

func roof(kit,c,style):
	var y=H+TOP+.14
	match style:
		0:
			flat(kit,c,Color("4a535c"))
			for p in [Vector3(-2.6,0,-1.2),Vector3(1.7,0,1.0)]:
				kit.box(p+Vector3(0,y+.42,0),Vector3(1.5,.75,1.1),c.steel.lightened(.18))
				kit.tube(p+Vector3(0,y+.84,0),.40,.10,c.steel.darkened(.3),Vector3.ZERO,1.0,12)
			kit.tube(Vector3(3.9,y+1.2,-2.7),.05,2.4,c.steel,Vector3.ZERO,.5,6)
			kit.tube(Vector3(3.9,y+2.45,-2.7),.10,.13,Color(1,.25,.16,.3),Vector3.ZERO,1.0,7)
		1:
			gable(kit,c,Color("5b4038"),2.0)
			kit.box(Vector3(2.9,y+1.55,-1.5),Vector3(.7,2.0,.7),c.wall.darkened(.25))
			kit.box(Vector3(2.9,y+2.58,-1.5),Vector3(.86,.12,.86),c.steel)
		2:
			flat(kit,c,Color("8a7c61"))
			kit.tube(Vector3(-3.1,y+.5,-1.9),.07,1.0,c.steel,Vector3.ZERO,1.0,6)
			kit.tube(Vector3(-3.1,y+1.15,-1.75),.22,.30,c.wall.lightened(.25),Vector3(.8,.4,0),4.2,14)
			for i in 3: kit.box(Vector3(1.2+i*1.2,y+.45,1.5),Vector3(1.1,.06,1.7),Color("23364a"),Vector3(.38,0,0))
		3:
			flat(kit,c,Color("8d9a9c"))
			kit.tube(Vector3(0,y+.5,0),1.9,1.0,c.wall,Vector3.ZERO,.78,18)
			kit.tube(Vector3(0,y+1.04,0),1.42,.12,c.light,Vector3.ZERO,.9,18)
			kit.tube(Vector3(-4.1,y+1.3,-2.9),.05,2.6,c.steel,Vector3.ZERO,.5,6)
			kit.tube(Vector3(-4.1,y+2.65,-2.9),.10,.13,Color(1,.25,.16,.3),Vector3.ZERO,1.0,7)
		4:
			flat(kit,c,c.floor.lightened(.1))
			kit.box(Vector3(-2.7,y+.62,-1.8),Vector3(2.5,1.1,2.1),c.wall.lightened(.05))
			kit.box(Vector3(-2.7,y+1.2,-1.8),Vector3(2.7,.12,2.3),c.steel)
			for x in [.8,3.6]: for z in [-.6,2.2]: kit.tube(Vector3(x,y+.8,z),.05,1.6,c.steel,Vector3.ZERO,1.0,5)
			kit.box(Vector3(2.2,y+1.62,.8),Vector3(3.1,.05,3.1),Color("c8563a"),Vector3(.05,0,0))
		5:
			flat(kit,c,Color("a8987a"))
			kit.tube(Vector3(2.9,y+.95,-1.6),.95,1.5,Color("8f9a9c"),Vector3.ZERO,1.0,14)
			kit.tube(Vector3(2.9,y+1.85,-1.6),.98,.30,c.steel,Vector3.ZERO,.3,14)
			for i in 4: kit.box(Vector3(-3.4+i*1.15,y+.45,.9),Vector3(1.05,.06,2.1),Color("23364a"),Vector3(.34,0,0))
		6:
			gable(kit,c,Color("7f2f29"),1.25)
			kit.tube(Vector3(-3.6,y+2.3,-1.0),.05,3.2,c.steel,Vector3.ZERO,.5,6)
			for i in 3: kit.box(Vector3(-3.6,y+2.5+i*.5,-1.0),Vector3(1.1-.25*i,.04,.04),c.steel)
		7:
			gable(kit,c,Color("4d3b2e"),2.3)
			kit.box(Vector3(-2.9,y+1.7,1.3),Vector3(.85,2.2,.85),Color("7d7a76"))
			kit.box(Vector3(-2.9,y+2.84,1.3),Vector3(1.0,.12,1.0),Color("5c5a57"))

func scarred(style,stage):
	# Getroffene Wandstücke: 1 angeschlagen mit Löchern und Ruß, 2 nur noch ein gezackter Stumpf mit Schutt.
	var key=style*10+stage
	if hurt.has(key): return hurt[key]
	var c=Ruin.LOOKS[style]
	var kit=f.kit
	var dice=RandomNumberGenerator.new()
	dice.seed=key+5
	kit.begin()
	var tops=[3,1,2,4] if stage==2 else [8,6,7,8]
	for col in 4:
		for row in tops[col]:
			if stage==1 and row>=3 and row<=5 and col in [1,2]: continue
			if stage==1 and dice.randf()<.13: continue
			var soot=c.wall.darkened(.12+.30*dice.randf()) if row<7 else c.steel
			kit.box(Vector3((col-1.5)*.6+dice.randf_range(-.02,.02),.16+row*.32,dice.randf_range(-.04,.04)),Vector3(.58,.305,.45),soot,Vector3(0,dice.randf_range(-.05,.05),0))
	kit.box(Vector3(-1.12,1.3 if stage==1 else .55,0),Vector3(.16,2.6 if stage==1 else 1.1,.56),c.steel.darkened(.2),Vector3(0,0,0 if stage==1 else .12))
	if stage==1:
		kit.box(Vector3(-.1,.94,0),Vector3(1.1,.1,.6),c.steel.darkened(.2),Vector3(0,0,-.06))
	else:
		# Schutt zu beiden Seiten, dazu verbogener Stahl
		for i in 26:
			var s=dice.randf_range(.14,.42)
			var z=dice.randf_range(-1.25,1.25)
			kit.box(Vector3(dice.randf_range(-1.2,1.2),s*.28+maxf(0,.34-absf(z)*.3)*dice.randf(),z),Vector3(s*1.3,s*.7,s),(c.wall if i%5 else c.steel).darkened(dice.randf()*.3),Vector3(dice.randf_range(-.4,.4),dice.randf()*TAU,dice.randf_range(-.4,.4)))
		for x in [-.5,.1,.7]: kit.tube(Vector3(x,1.0,0),.025,1.1,c.steel.darkened(.3),Vector3(dice.randf_range(-.5,.5),0,dice.randf_range(-.5,.5)),1.0,5)
	hurt[key]=kit.finish()
	return hurt[key]

func wound(line,piece,force):
	# Ein Treffer unten reißt auch die Wand darüber auf.
	var idx=f.lines.find(line)
	for house in f.buildings:
		if not house.edges.has(idx): continue
		if house.get("shell")==null: return
		var p=piece.to_global(Vector3.ZERO)
		p.y=H+f.rng.randf_range(.5,1.5)
		house.wounds.append(Vector4(p.x,p.y,p.z,.6+.75*force))
		if house.wounds.size()>WOUNDS: house.wounds.pop_front()
		var full=house.wounds.duplicate()
		while full.size()<WOUNDS: full.append(Vector4.ZERO)
		house.coat.set_shader_parameter("wunde",full)
		if f.front.building: return
		var out=house.center.direction_to(Vector3(p.x,0,p.z))
		f.debris.throw(p,out,Ruin.LOOKS[house.style].wall.darkened(.45),7,.42,4)
		f.wucht.puff(p,out*1.5,Color(Ruin.LOOKS[house.style].wall.darkened(.3),.55),2.4,.9,3.4,1.2)
		return

func damage(line,piece,stage):
	# Das Stück behält seinen Platz, nur das Aussehen wechselt. Die flache Höhe zählt für Schüsse, das Modell gleicht sie aus.
	var model=piece.get_child(1)
	model.mesh=scarred(line.get("style",0),stage)
	piece.rotation.x=0
	if stage==2: model.scale.y=1.0/piece.scale.y

func build(house,style):
	var node=f.body(shell(style))
	var mat=material()
	node.material_override=mat
	house.floor.add_child(node)
	f.kit.begin()
	f.kit.box(Vector3(0,2.57,-3.9),Vector3(9.2,.06,.14),Ruin.LOOKS[style].steel)
	Ruin.extras(f.kit,style)
	house.deco=f.body(f.kit.finish())
	house.floor.add_child(house.deco)
	# Auch der Zwischenboden geht auf, wenn jemand darunter steht.
	house.upper.material_override=mat
	house.shell=node
	house.coat=mat
	house.style=style
	house.seen=[]
	house.crowd=[]
	house.open=0.0
	house.wounds=[]

func inside(house,p):
	var q=house.floor.to_local(p)
	return absf(q.x)<HALF_X and absf(q.z)<HALF_Z

func refresh():
	# Wer ist gerade in welchem Haus? Nur eigene und gesehene Leute öffnen es.
	var guests={}
	for s in f.squads:
		if s.hp<=0 or s.get("inside",false) or f.is_vehicle_rider(s): continue
		for i in s.ids.size():
			var p=s.members[i]
			var house=at(p)
			if house==null or s.enemy and not f.reveal_map and not f.vision.sees(s.ids[i],false): continue
			if not guests.has(house.id): guests[house.id]=[]
			guests[house.id].append(p+Vector3.UP*.9)
	for v in f.vehicles:
		if v.hull.visible and v.hp>0:
			var house=at(v.hull.position)
			if house!=null: guests[house.id]=guests.get(house.id,[])+[v.hull.position+Vector3.UP*1.4]
	# Auch wer ausgewählt ist und hinter einem Haus steht, soll zu sehen sein.
	var mine=[]
	if f.selected==2: mine.append(f.armor.hull.position+Vector3.UP*1.4)
	elif f.groups.chosen.size()<60:
		for s in f.mouse.chosen_teams():
			if s.enemy or s.hp<=0 or s.get("inside",false): continue
			for p in s.members: mine.append(p+Vector3.UP*.9)
		mine=merge(mine,2.4)
	var eye=f.cam.position
	for house in f.buildings:
		if house.get("shell")==null: continue
		var list=guests.get(house.id,[])
		house.crowd=list.duplicate()
		for p in mine:
			if house.center.distance_squared_to(p)<400 and BOX.intersects_segment(house.floor.to_local(p),house.floor.to_local(eye))!=null: list.append(p)
		house.guests=merge(list)

var grid={}
var known=0
func at(p):
	if known!=f.buildings.size():
		known=f.buildings.size()
		grid.clear()
		for h in f.buildings:
			for x in [-6,0,6]: for z in [-6,0,6]:
				var key=Vector2i(floori((h.center.x+x)/12),floori((h.center.z+z)/12))
				if not grid.has(key): grid[key]=[]
				if not grid[key].has(h.id): grid[key].append(h.id)
	for id in grid.get(Vector2i(floori(p.x/12),floori(p.z/12)),[]):
		if inside(f.buildings[id],p): return f.buildings[id]
	return null

func merge(list,gap=1.5):
	# Dicht stehende Leute teilen sich ein Loch.
	var out=[]
	for p in list:
		if out.size()>=WHO: break
		if not out.any(func(q): return q.distance_to(p)<gap): out.append(p)
	return out

func tick(dt,cursor):
	clock-=dt
	if clock<=0:
		clock=.15
		refresh()
	var aimed=at(cursor) if cursor!=null else null
	for house in f.buildings:
		if house.get("shell")==null: continue
		var wanted=house.get("guests",[])
		if aimed!=null and aimed.id==house.id: wanted=[Vector3(cursor.x,maxf(cursor.y,0)+.9,cursor.z)]+wanted
		var full_open=not house.crowd.is_empty()
		if full_open!=(house.open>=1.0) or house.open>0 and not full_open:
			house.open=move_toward(house.open,1.0 if full_open else 0.0,dt*3.5)
			house.coat.set_shader_parameter("offen",house.open)
		# Steht jemand oben, bleibt der Zwischenboden unter seinen Füßen.
		if full_open: house.coat.set_shader_parameter("ebene",H if house.crowd.any(func(p): return p.y>H) else 0.0)
		if wanted.is_empty() and house.seen.is_empty(): continue
		# Löcher wandern mit und öffnen sich weich.
		var next=[]
		for p in wanted:
			if next.size()>=WHO: break
			var old=null
			for q in house.seen:
				if Vector3(q.x,q.y,q.z).distance_to(p)<1.6 and not next.has(q):
					old=q
					break
			next.append(Vector4(p.x,p.y,p.z,move_toward(old.w if old!=null else .05,HOLE,dt*7)))
		for q in house.seen:
			if next.size()>=WHO: break
			if next.any(func(k): return Vector3(k.x,k.y,k.z).distance_to(Vector3(q.x,q.y,q.z))<1.6): continue
			var rest=q.w-dt*7
			if rest>.05: next.append(Vector4(q.x,q.y,q.z,rest))
		house.seen=next
		var full=next.duplicate()
		while full.size()<WHO: full.append(Vector4.ZERO)
		house.coat.set_shader_parameter("wer",full)

func check(house,intact):
	# Was an der Rückwand hängt, fällt mit dem ersten zerstörten Stück. Das Dach fällt, sobald eine Seite nachgibt.
	if house.get("coat")==null: return
	var back=f.lines[house.edges[0]]
	if house.deco.visible and (back.broken or back.has("state") and back.state.any(func(v): return v<=0)):
		house.deco.hide()
		if not f.front.building: f.debris.throw(house.floor.to_global(Vector3(0,1.5,-3.9)),-house.floor.global_basis.z,Ruin.LOOKS[house.style].steel,6,.4,3)
	if intact.size()<5 or house.get("crushed",false): fall(house,f.front.building)

func fall(house,quiet=false):
	# Das Dach kommt herunter, übrig bleibt die Ruine.
	if house.get("shell")==null: return
	house.shell.queue_free()
	house.shell=null
	house.open=0.0
	house.coat.set_shader_parameter("offen",0.0)
	house.coat.set_shader_parameter("wer",[Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO])
	house.coat.set_shader_parameter("wunde",[Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO])
	if quiet: return
	var c=Ruin.LOOKS[house.style]
	for i in 7:
		var p=house.floor.to_global(Vector3(f.rng.randf_range(-4,4),H+1.4,f.rng.randf_range(-3,3)))
		f.debris.throw(p,house.center.direction_to(Vector3(p.x,0,p.z)),c.wall.darkened(.45) if i%3 else c.steel.darkened(.35),7,.62,3.2)
		f.wucht.puff(p,Vector3(f.rng.randf_range(-1,1),.8,f.rng.randf_range(-1,1)),Color(c.wall.darkened(.2),.6),3.2,1.6,5.5,1.0)
	for i in 14:
		var ray=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/14)
		f.wucht.puff(house.center+ray*4.5+Vector3.UP*.5,ray*4.5,Color(f.wucht.DUST,.5),2.4,1.2,3.8,1.6)
	f.wucht.shake(house.center,.5)
	f.wucht.play("blast",house.center,-2)
