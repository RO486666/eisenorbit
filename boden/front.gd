extends RefCounted

var defense=preload('res://boden/abwehr.gd').new()
var enabled=false
var building=false
var factory=Vector3(115,0,0)
## So viel größer als das kleinste Feld ist diese Welt, in Metern je Seite, siehe ortsplan.gd
var more=0.0
func stretch(): return (112+more)/112
## Alles rund um die Landezone rückt mit dem Rand nach außen.
func home(): return Vector3(-more,0,0)

func measure(f):
	more=preload("res://boden/ortsplan.gd").SIZES[preload("res://boden/ortsplan.gd").size(f.get_tree())][1]
	factory.x=115+more
	f.PLAY_RADIUS=136+more
	f.roads.widen(more)
	f.drive_grid.widen(more)
	f.planet.more=more

var towns=[Vector3(-48,0,-66),Vector3(5,0,0),Vector3(66,0,-40),Vector3(68,0,48)]
var links=[]
## Ortsplan dieser Runde, siehe ortsplan.gd
var plan={}
var lanes=[]
var timer=45.0
var volk=preload('res://boden/volk.gd').new()
var flags=preload('res://boden/flaggen.gd').new()
var gefahren=preload('res://boden/gefahren.gd').new()
var owners=[]
var counters=[]
var rng=RandomNumberGenerator.new()
var plant
## Schwierigkeit 0 leicht, 1 normal, 2 hart. Das Hauptspiel kann sie über die Szene setzen: set_meta("haerte",2).
const LEVELS=["Leicht","Normal","Hart"]
const FOE_AIM=[.68,1.0,1.22]
const FOE_PAUSE=[1.4,1.0,.72]
const OWN_SUPPLY=[1.35,1.0,.85]
var hard=1
## Die Brut der Mutanten, sonst null, siehe brut.gd
var hive=null
## Auftrag „Verteidigen“, sonst null.
var stand=null
## Sabotage, Rettung oder Bergung, sonst null, siehe missionen.gd.
var job=null
var luft=preload("res://boden/atemluft.gd").new()

func level_up(f):
	# Gilt sofort und bleibt für die nächsten Runden.
	hard=(hard+1)%LEVELS.size()
	f.get_tree().set_meta("haerte",hard)
	return LEVELS[hard]

## So viel hält die Fabrik aus: rund dreißig Treffer aus Panzerkanonen.
const WORKS=3600.0
var wounds=0

func plant_hit(f):
	# Bei zwei Dritteln und bei einem Drittel bricht sichtbar etwas weg, und der Gegner wird verzweifelt.
	while wounds<2 and plant.hp<WORKS*[.67,.34][wounds]:
		wounds+=1
		preload("res://boden/fabrik.gd").crack(f,plant,wounds-1)
		if hive!=null and wounds==2:
			f.life.news("Die Brutmutter wird rasend!",Color("ffb54a"))
			hive.next_wave=0.0
		elif wounds==1: f.life.news("Die Brutmutter blutet! Weiter so" if volk.kind=="schwarm" else "Der erste Schlot fällt! Weiter so",Color("62e3a7"))
		else:
			f.life.news("%s wankt · Sie werfen sich euch entgegen!"%volk.goal_name(),Color("ffb54a"))
			assault(f,factory+Vector3(-16,0,0),false,[1,2,3][hard],hard>0)

var shell=null
var flare=0.0
var warned=-99.0
const KEYS=3

func shift():
	return Vector3(-108,0,-28)+home() if enabled else Vector3.ZERO

## Der Verlauf der Straßen und die Gewässer dieser Karte
var ways=preload("res://boden/strassen.gd").new()
var lakes=preload("res://boden/seen.gd").new()

func on_road(p,r): return ways.road(p)<r

func on_lane(p,r):
	if not ways.side_near.is_empty(): return ways.lane(p)<r
	return lanes.any(func(e): return Geometry3D.get_closest_point_to_segment(p,e[0],e[1]).distance_to(p)<r)

func district(f,center,plots):
	var count=0
	for i in 16:
		var axis=Vector3.RIGHT.rotated(Vector3.UP,i*PI/8)
		var side=axis.cross(Vector3.UP)
		var end=center+axis*30
		if end.length()>128+more or on_road(end,8): continue
		if plots.any(func(q): return Geometry3D.get_closest_point_to_segment(q,center,end).distance_to(q)<8): continue
		var added=false
		for signum in [-1,1]:
			var p=center+axis*26+side*signum*9
			if p.length()>129+more or on_road(p,9) or plots.any(func(q): return q.distance_to(p)<13): continue
			if f.buildings.any(func(h): return h.center.distance_to(p)<13): continue
			if on_lane(p,8): continue
			plots.append(p)
			var facing=-signum*side
			f.place_house(p,atan2(facing.x,facing.z))
			if count%5==0:
				var line=f.lines[f.buildings.back().edges[0]]
				f.damage_walls(line.curve.get_point_position(0),150,line)
			added=true
			count+=1
		if not added: continue
		lanes.append([center,end])
		if count>=maxi(plan.get("homes",3),f.planet.now.get("homes",0)): break

func trench(f,center):
	# Ein kurzer Graben vor jeder Flagge, am liebsten nach Westen, dort wo Platz ist.
	for parts in [4,3,2]:
		for r in [13,16,19,22]:
			for turn in [0,.35,-.35,.7,-.7,1.05,-1.05,1.4,-1.4]:
				var back=Vector3.RIGHT.rotated(Vector3.UP,turn)
				var p=center-back*r
				if not room(f,p,back,parts*1.2): continue
				var path=PackedVector3Array()
				for i in parts+1: path.append(p+Vector3.RIGHT.rotated(Vector3.UP,PI/2+turn)*(i-parts*.5)*f.STEP)
				f.build(path,true)
				return

func room(f,p,back,half):
	# Ein Graben braucht freien Boden, kein Gerät und keine Mauer darf darüber stehen.
	var along=back.cross(Vector3.UP)
	for i in range(-5,6):
		if absf(i*1.1)>half+.9: continue
		for x in [-.5,1.0,2.5]:
			var q=p+back*x+along*i*1.1
			if on_road(q,.8) or on_lane(q,.8): return false
			if f.sandbox.props.any(func(o): return o.position.distance_to(q)<o.radius+.6): return false
			if f.lines.any(func(l): return l.curve.get_closest_point(q).distance_to(q)<1.2): return false
			if f.buildings.any(func(h): return h.center.distance_to(q)<6.5): return false
	return true

func build(f):
	building=true
	f.deposit_supply(800)
	if f.company.supplies()!=null: f.supplies=int(f.company.supplies())
	var base=f.headquarters.position
	if volk.kind=="schwarm":
		hive=preload("res://boden/brut.gd").new()
		hive.setup(f)
	else: RenderingServer.global_shader_parameter_set("befall",0.0)
	plan=preload("res://boden/ortsplan.gd").pick(f)
	preload("res://boden/ortsplan.gd").apply(f,plan)
	ways.plan(self)
	var dice=RandomNumberGenerator.new()
	dice.seed=int(plan.get("wurf",0))*53+9
	lakes.plan(f,dice)
	# Brückenkopf vor der Rampe: Stellungen nach Osten, Lichter am Rand der Landezone.
	for z in [-26,-18,8,16]: f.wall(Vector3(-88,0,z)+home(),false,PI/2)
	for p in [Vector3(-106,0,24),Vector3(-102,0,24)]: f.sandbox.make_prop("container",p+home())
	for p in [Vector3(-104,0,-8),Vector3(-124,0,6),Vector3(-113,0,26)]: f.sandbox.make_prop("floodlight",p+home())
	for center in towns+[factory]:
		var plots=[]
		for j in 24:
			var spot=center+Vector3.RIGHT.rotated(Vector3.UP,(j*7+3)*PI/12)*19
			if spot.length()>130+more or on_road(spot,10.5) or plots.any(func(q): return q.distance_to(spot)<14): continue
			plots.append(spot)
			f.place_house(spot,.08*(j%4))
			if plots.size()==4: break
		if center!=factory:
			district(f,center,plots)
			if hive==null: flags.nests(f,center)
		for side in [-1,1] if hive==null else []:
			var store=center+Vector3(-side*9,0,side*8)
			if not on_road(store,5.5) and not plots.any(func(q): return q.distance_to(store)<8):
				f.sandbox.make_prop("container",store,side*.4)
				f.sandbox.make_prop("crate",store+Vector3.RIGHT*3)
			var post=center+Vector3(-6,0,side*8)
			# Auf einer Seite ein Graben nach Westen, auf der anderen Sandsäcke.
			if not on_road(post,6): f.wall(post,false,PI/2)
			for j in 18:
				var pos=center+Vector3.RIGHT.rotated(Vector3.UP,j*.35)*side*26
				if on_lane(pos,4): continue
				if pos.length()>133+more or on_road(pos,6) or plots.any(func(q): return q.distance_to(pos)<8): continue
				if j%3==0: f.abilities.plant_bush(pos)
				else: f.sandbox.make_prop("tree" if j%2 else "rock",pos)
		if hive!=null: continue
		if center!=factory: trench(f,center)
		f.sandbox.make_prop("barrel",center+Vector3(9,0,-13) if center==towns[0] else center+Vector3(6,0,10))
	ways.build(f)
	if f.planet.now.get("nacht",false) and DisplayServer.get_name()!="headless": preload("res://boden/scheinwerfer.gd").new().setup.call_deferred(f)
	lakes.build(f)
	plant=f.sandbox.make_prop("generator",factory+Vector3(2,0,-6))
	plant.hp=WORKS
	# Ein ganzes Werk: kein Panzer fährt es um, und niemand läuft hindurch.
	plant.kind="werk"
	plant.radius=3.0
	for i in 3 if hive==null else 0:
		f.sandbox.make_prop("fuel",factory+Vector3(7,0,-6+i*4),PI/2)
	preload("res://boden/fabrik.gd").build(f,plant)
	var label=Label3D.new()
	if hive!=null: hive.build()
	label.text=volk.goal_name().to_upper()
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y=15 if volk.kind=="schwarm" else 20
	label.pixel_size=.035
	label.modulate=f.RED
	plant.node.add_child(label)
	if hive==null: raise_shield(f)
	rng.seed=486+int(plan.get("wurf",0))*31
	var used=[]
	var rolled=plan.has("wurf")
	for i in int(plan.get("trees",430)*(f.planet.now.get("dichte",1.0) if rolled else 1.0)*pow(stretch(),1.5)):
		var p=Vector3(rng.randf_range(-129-more,129+more),0,rng.randf_range(-100-more,100+more))
		if p.length()>131+more or p.distance_to(base)<36 or (p.x<-66-more and p.z>=-58 and p.z<=0) or p.distance_to(factory)<24: continue
		if towns.any(func(t): return t.distance_to(p)<(25 if rolled and f.planet.now.get("dichte",1.0)>1 else 35)): continue
		if on_road(p,6.5) or on_lane(p,4) or lakes.blocked(p,2.5): continue
		if used.any(func(q): return q.distance_to(p)<5): continue
		used.append(p)
		if rolled:
			var pick=rng.randf()
			if pick<plan.bush: f.abilities.plant_bush(p)
			else: f.sandbox.make_prop("rock" if rng.randf()<plan.rock else "tree",p,rng.randf_range(0,TAU))
		elif i%4==0: f.abilities.plant_bush(p)
		else: f.sandbox.make_prop("rock" if i%3==0 else "tree",p,rng.randf_range(0,TAU))
	luft.build(f)
	f.sandbox.Kit.dress(f)
	f.sandbox.Kit.load_own(f)
	building=false
	f.rebuild_routes()
	rng.randomize()
	gefahren.prepare(f)

func deploy(f):
	for i in towns.size():
		f.add_sector("ABCD"[i],towns[i],9)
		f.sectors.back().progress=-10
		f.sectors.back().owner=-1
		if hive==null: flags.raise(f,f.sectors.back())
		else: f.sectors.back().marker.hide()
	if f.get_tree().get_meta("auftrag","angriff")=="halten":
		stand=preload("res://boden/halten.gd").new()
		stand.begin(f)
	guards(f)
	var order=str(f.get_tree().get_meta("auftrag","angriff"))
	# Mutanten haben keine Geschütze, keine Laster und keinen Kommandanten.
	if hive!=null and order in ["sabotage","konvoi","kopfgeld"]: order="angriff"
	var jobs={"sabotage":"res://boden/missionen.gd","rettung":"res://boden/missionen.gd","bergung":"res://boden/missionen.gd","konvoi":"res://boden/konvoi.gd","kopfgeld":"res://boden/jagd.gd"}
	if job==null and jobs.has(order):
		job=load(jobs[order]).new()
		job.begin(f,order)

func extras(f):
	# Je näher an der Fabrik, desto mehr Spezialisten.
	for entry in [[1,"Panzerjäger",2],[1,"Scharfschütze",1],[2,"Panzerjäger",2],[2,"Schildträger",1],[3,"Panzerjäger",2],[3,"Scharfschütze",1],[4,"Panzerjäger",2],[4,"Panzerjäger",2],[4,"Schildträger",1],[4,"Scharfschütze",1]]:
		var site=(towns+[factory])[entry[0]]
		if stand!=null and stand.safe(site): continue
		# Das Dominat trägt keine Schutzkuppel an die Flaggen. Die soll später von einem Gebäude kommen.
		if entry[1]=="Schildträger" and volk.human(): entry=[entry[0],"Feindschützen",3]
		var n=f.squads.size()
		f.spawn(entry[1],f.roads.world(f.roads.free_cell(site+Vector3(-10+n%3*3,0,9-n%4*6))),volk.size(entry[1],entry[2]),true,false)
		var team=f.squads.back()
		team.sandbox_guard=true
		team.yaw=PI/2
		team.duty=0
		team.station=site
	for entry in [[2,"flak"],[3,"flame"],[4,"flak"],[4,"art"]]:
		var site=(towns+[factory])[entry[0]]
		for offset in [Vector3(-13,0,1),Vector3(14,0,-4),Vector3(-14,0,8),Vector3(1,0,13),Vector3(-22,0,-2)]:
			if not f.sandbox.can_place("dominat_tank",site+offset): continue
			var car=f.spawn_vehicle(site+offset,-1,Color("df8569"),entry[1])
			car.hull.rotation.y=PI/2
			# Die Haubitze steht hinten, alle anderen zur Angriffsseite hin.
			Posten.garrison(f,car,site,watch(f,site)*(-1 if entry[1]=="art" else 1))
			break

func fireteam(f,p,mg,index,size=4):
	var title="Feind-MG" if mg else "Feindschützen"
	f.spawn(title,p,volk.size(title,size),true,mg and volk.kind!="schwarm")
	var team=f.squads.back()
	team.sandbox_guard=true
	team.yaw=PI/2
	team.duty=index
	return team

const Posten=preload("res://boden/panzerposten.gd")

func watch(f,site):
	# Aus welcher Richtung ist der Angriff zu erwarten? Entlang der Straße, die zur Landezone führt.
	var home=f.headquarters.position
	var best=null
	for e in links:
		for k in 2:
			if e[k].distance_to(site)<6 and (best==null or e[1-k].distance_to(home)<best.distance_to(home)): best=e[1-k]
	var dir=site.direction_to(home if best==null else best)
	dir.y=0
	return dir.normalized()

func guards(f):
	timer=45
	for shot in defense.throws: shot.node.queue_free()
	defense=preload('res://boden/abwehr.gd').new()
	for p in towns+[factory]:
		if stand!=null and stand.safe(p): continue
		for i in 5:
			var team=fireteam(f,p+Vector3(-7+i%2*6,0,-6+i*3),i>=3,i,3 if i>=3 else 4)
			team.station=p
			if i==1 and volk.kind!="schwarm":
				for k in f.lines.size():
					if f.lines[k].deep and f.lines[k].curve.get_point_position(1).distance_to(p)<28:
						f.trenches.garrison(team,k)
						break
		for i in (2 if p in [towns[1],towns[3],factory] or gefahren.strength>=1.25 else 1):
			f.sandbox.place_one("dominat_tank",p+Vector3(4+8*i,0,1+i),PI/2)
			Posten.garrison(f,f.vehicles.back(),p,watch(f,p))
		if volk.kind!="schwarm": f.sandbox.place_one("enemy_gun",p+Vector3(0,0,-9),PI/2)
	extras(f)

var hold=0.0
var finished=false
var sabotage=0.0

var despair=0.0

const LIMIT=3600.0
const CALLS=[600,300,60]
var called=0

func supply_rate(f):
	# Beim Verteidigen ist die Flotte fort, dann kommt nur halb so viel an.
	# Ohne Lufthoheit kommen die Landefähren kaum durch.
	return (2.0+f.held*2.0)*OWN_SUPPLY[hard]*(.5 if stand!=null else 1.0)*lerpf(.3,1.0,smoothstep(.25,.6,f.air))

func goal_text(f):
	if stand!=null: return stand.goal()
	if job!=null: return job.goal()
	if hive!=null: return hive.goal()
	return "%d Flaggen"%KEYS if sealed() else "%s %d %%"%[volk.goal_name(),ceili(100*maxf(0,plant.hp)/WORKS)]

func clock_text(f):
	var rest=ceili(stand.left()) if stand!=null else maxi(0,ceili(LIMIT-f.battle.time))
	if job!=null and job.deadline()!=null: rest=mini(rest,ceili(maxf(0,job.deadline())))
	return "%d:%02d"%[rest/60,rest%60]

func time_up(f):
	# Nach sechzig Minuten ist die Gegenflotte da, dann muss der Boden entschieden sein.
	var rest=LIMIT-f.battle.time
	while called<CALLS.size() and rest<=CALLS[called]:
		f.life.news("Noch %s, dann trifft die Gegenflotte ein"%["10 Minuten","5 Minuten","1 Minute"][called],Color("ffca48"))
		f.wucht.play("alarm",f.focus,-8)
		called+=1
	if rest>0: return
	finished=true
	f.finish_round("Zeit abgelaufen · Die Gegenflotte ist eingetroffen",false)

func lost(f,dt):
	# Niemand mehr da und niemand kommt mehr: die Runde ist verloren.
	if f.battle.time<5 or retreat!=null: return
	var alive=f.squads.any(func(s): return not s.enemy and s.hp>0) or f.vehicles.any(func(v): return v.owner==1 and v.hp>0 and not v.aboard.is_empty())
	despair=0.0 if alive or not f.ship.waiting.is_empty() or f.docked() and f.supplies>=25 else despair+dt
	if despair<8: return
	finished=true
	f.finish_round("Niemand ist zurückgekommen",false)

var retreat=null

func withdraw(f):
	# Der Rückzug läuft auf Zeit: Alle gehen an Bord, dann hebt die Fregatte ab.
	if finished or retreat!=null: return
	if not f.docked(): return f.tell("Keine Fregatte am Boden · Rückzug unmöglich")
	retreat=preload("res://boden/rueckzug.gd").new()
	retreat.begin(f)

func raise_shield(f):
	# Solange der Gegner die Flaggen hat, speisen sie den Schild über seinem Werk.
	var ball=SphereMesh.new()
	ball.radius=1
	ball.height=2
	ball.radial_segments=64
	ball.rings=32
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/kuppel.gdshader")
	mat.set_shader_parameter("grand",1.0)
	mat.set_shader_parameter("tint",{"union":Color("5aa8ff"),"dominat":Color("ff6a3a"),"vael":Color("58ffd0"),"schwarm":Color("b8f03c")}[volk.kind])
	shell=f.body(ball)
	shell.material_override=mat
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(shell)
	shell.position=factory
	shell.scale=DOME

## Der Schild spannt sich über das ganze Werksgelände. Zu Fuß kommt man hindurch, Geschosse nicht.
const DOME=Vector3(34,23,34)

func sealed(): return shell!=null

func under_dome(p):
	return Vector2(p.x-factory.x,p.z-factory.z).length_squared()<DOME.x*DOME.x

func walled(a,b):
	# Steht der Schild zwischen diesen beiden Punkten?
	return shell!=null and under_dome(a)!=under_dome(b)

func bounce(f,source,target,amount):
	# Das Geschoss zerplatzt an der Hülle, und dort laufen Wellen über den Schild.
	var a=(source-factory)/DOME
	var b=(target-factory)/DOME
	a.y=maxf(a.y,.04)
	b.y=maxf(b.y,.04)
	if a.length_squared()<b.length_squared():
		var swap=a
		a=b
		b=swap
	for i in 12:
		var mid=(a+b)*.5
		if mid.length_squared()>1: a=mid
		else: b=mid
	var spot=factory+b*DOME
	var big=amount>=40
	if big or flare<=.05:
		shell.material_override.set_shader_parameter("hit",b.normalized())
		flare=1.0 if big else maxf(flare,.45)
	if spot.distance_to(f.focus)>120: return
	f.wucht.flash(spot,5 if big else 2,shell.material_override.get_shader_parameter("tint"))
	if big:
		var tone=shell.material_override.get_shader_parameter("tint")
		for i in 9: f.wucht.puff(spot,b.normalized()*3+f.wucht.spray(4.5),tone,f.rng.randf_range(.2,.5),.5,1.7,2)
		f.wucht.play("blast",spot,-5)
		ricochet(f)

func ricochet(f):
	# Treffer auf den Schild: er flackert auf und sagt, was fehlt.
	flare=1.0
	if f.battle.time<warned+12: return
	warned=f.battle.time
	f.life.news("%s ist geschützt · Erst %d Flaggen nehmen"%[volk.goal_name(),KEYS],Color("ffb54a"))

func shield_tick(f,dt):
	if shell==null: return
	flare=maxf(0,flare-dt*1.4)
	shell.material_override.set_shader_parameter("flare",flare)
	shell.material_override.set_shader_parameter("power",1-f.held/float(KEYS+1))
	if f.held<KEYS: return
	var last=shell
	shell=null
	f.life.news("Der Schild fällt · Jetzt auf %s!"%("das Brutnest" if volk.kind=="schwarm" else "die Fabrik"),Color("62e3a7"))
	f.wucht.flash(plant.position+Vector3.UP*6,14,Color("ffffff"))
	f.wucht.play("alarm",plant.position,0)
	if f.klang!=null: f.klang.ui("shieldfall",-4)
	f.wucht.shake(plant.position,.8)
	# Der Gegner merkt es auch und wirft alles nach vorn.
	timer=minf(timer,12)
	var tween=last.create_tween()
	tween.tween_method(func(k): last.material_override.set_shader_parameter("flare",k),1.6,0.0,.9)
	tween.parallel().tween_method(func(k): last.material_override.set_shader_parameter("power",k),1.0,-.5,.9)
	tween.tween_callback(last.queue_free)

func goal_tick(f,dt):
	# Die Fabrik ist das Ziel der Runde: zerstören oder 15 Sekunden halten.
	if finished: return
	lost(f,dt)
	if retreat!=null: retreat.tick(dt)
	if finished: return
	if stand!=null: return stand.tick(dt)
	time_up(f)
	if finished: return
	shield_tick(f,dt)
	if job!=null:
		job.tick(dt)
		if finished: return
	var own=0
	var foes=0
	for s in f.squads:
		if s.hp<=0 or s.pos.distance_to(factory)>14: continue
		if s.enemy: foes+=s.ids.size()
		elif not f.is_vehicle_rider(s): own+=s.ids.size()
	hold=clampf(hold+dt*(1.0 if own>0 and hive==null and foes==0 and not sealed() else -.7),0,15)
	if plant.solid and hold<15: return
	finished=true
	var text=volk.goal_name()+(" zerstört" if not plant.solid else " erobert")
	if plant.solid or DisplayServer.get_name()=="headless": return f.finish_round(text)
	# Erst den Einsturz ansehen, dann die Abrechnung.
	f.get_tree().create_timer(4.5,false).timeout.connect(f.finish_round.bind(text))

var levy=false
func last_stand(f):
	# Das letzte Aufgebot: Wer der offenen Fabrik nahe kommt, trifft auf alles, was noch da ist.
	if levy or sealed(): return
	var close=func(p): return p.distance_squared_to(factory)<2300
	if not f.squads.any(func(s): return not s.enemy and s.hp>0 and close.call(s.pos)) and not f.vehicles.any(func(v): return v.owner==1 and v.hp>0 and close.call(v.hull.position)): return
	levy=true
	timer=maxf(timer,40)
	var gate=factory+Vector3(-16,0,0)
	assault(f,gate,false,[3,4,5][hard],false)
	for k in [1,2,3][hard]: armor_wave(f,gate+Vector3(-4,0,k*9-9),Vector3(-8*k,0,(k%2)*7),5)
	f.life.news({"schwarm":"Der Boden bebt · Das Nest wehrt sich!","vael":"Die letzte Garde der Vael erscheint!"}.get(volk.kind,"Das letzte Aufgebot kommt aus der Fabrik!"),Color("ff7a6b"))
	f.wucht.play("alarm",gate,0)
	f.wucht.shake(gate,.5)

func tick(f,dt):
	defense.tick(f,dt)
	luft.tick(dt)
	goal_tick(f,dt)
	if hive!=null:
		if stand==null: hive.tick(dt)
		return
	if not f.enemy_deployed or not plant.solid or finished or stand!=null: return
	counterattacks(f)
	last_stand(f)
	timer-=dt
	if timer>0: return
	# Jede verlorene Flagge kostet den Gegner Nachschub.
	timer=rng.randf_range(90,130)*(1+.25*f.held)*(.65 if volk.kind=="schwarm" else 1.0)*FOE_PAUSE[hard]
	var teams=f.squads.filter(func(s): return s.hp>0 and s.has("wave"))
	if teams.size()>=8: return
	var attack=rng.randi_range(1,4)==1
	var sites=f.sectors.filter(func(s): return s.owner!=1)
	# Ohne Flaggen verteidigt der Nachschub die Fabrik selbst.
	var dest=f.headquarters_ramp() if attack else factory+Vector3(-16,0,0) if sites.is_empty() else sites[rng.randi_range(0,sites.size()-1)].pos
	var origin=factory+Vector3(-11,0,0)
	if teams.any(func(s): return s.pos.distance_to(origin)<5): return
	if defense.lage.heat(f,origin)>1: return
	assault(f,dest,attack,mini(3,8-teams.size()),rng.randf()<.55)

func counterattacks(f):
	# Eine eroberte Flagge gehört dir erst richtig, wenn du den Gegenstoß überstehst.
	if owners.size()!=f.sectors.size():
		owners=f.sectors.map(func(s): return s.owner)
		return
	for i in owners.size():
		var s=f.sectors[i]
		if s.owner==owners[i]: continue
		var before=owners[i]
		owners[i]=s.owner
		if s.owner==1:
			f.life.say("flag",s.pos,"",false,true)
			if f.klang!=null: f.klang.ui("point",-8)
			f.life.news("Flagge %s erobert · Rechnet mit einem Gegenangriff!"%s.title,Color("62e3a7"))
			for team in f.squads:
				if team.enemy or team.hp<=0 or team.pos.distance_to(s.pos)>20: continue
				team.morale=1.0
				for id in team.ids: f.life.learn(f.groups.people[id],4)
			counters.append({"site":s,"at":f.battle.time+rng.randf_range(32,50)})
		elif before==1: f.life.news("Flagge %s verloren"%s.title,Color("ff7a6b"))
	for c in counters.duplicate():
		if f.battle.time<c.at: continue
		counters.erase(c)
		if c.site.owner!=1 or f.squads.filter(func(s): return s.hp>0 and s.has("wave")).size()>=8: continue
		assault(f,c.site.pos,false,3 if f.held>1 else 2,f.held>1)
		f.life.news("Gegenangriff auf Flagge %s!"%c.site.title,Color("ffb54a"))
		f.wucht.play("alarm",c.site.pos,-3)

## Heimgekehrte aus alten Wellen, sie verstärken die nächste.
var reserve=0

func assault(f,dest,attack,count,armored,from=null):
	# Ein Zug greift gemeinsam an: Schützentrupps, ein MG und oft ein Panzer.
	var origin=volk.arrival(dest) if from==null else from
	if armored: armor_wave(f,dest)
	volk.appear(origin)
	for i in count:
		var group=fireteam(f,origin+Vector3(0,0,3.5*i-4),i==0,i,3 if i==0 else 4)
		group.wave=true
		group.raid=attack
		group.goal=f.roads.world(f.roads.free_cell(dest+Vector3(0,0,(i-1)*5)))
		group.mission=group.goal
		f.spread_team(group)
		if not attack: group.station=dest
		group.duty=i%3
		if stand!=null and volk.kind!="schwarm": group.storm=true
	while reserve>=4 and count<9:
		reserve-=4
		count+=1
		var fresh=fireteam(f,origin+Vector3(-3,0,3.5*count-4),false,count,4)
		fresh.wave=true
		fresh.goal=f.roads.world(f.roads.free_cell(dest+Vector3(-4,0,(count-3)*5)))
		fresh.mission=fresh.goal
		fresh.station=dest
		f.spread_team(fresh)
		if stand!=null and volk.kind!="schwarm": fresh.storm=true

func hunter_wave(f,dest):
	# Raketen gegen eingegrabene Panzer.
	if volk.kind=="schwarm": return
	var origin=factory+Vector3(-14,0,9)
	f.spawn("Panzerjäger",f.roads.world(f.roads.free_cell(origin)),volk.size("Panzerjäger",2),true,false)
	var team=f.squads.back()
	team.sandbox_guard=true
	team.wave=true
	team.duty=1
	team.station=dest
	team.goal=f.roads.world(f.roads.free_cell(dest+Vector3(6,0,8)))
	team.mission=team.goal

func armor_wave(f,dest,aside=Vector3.ZERO,most=3):
	if f.vehicles.filter(func(v): return v.hp>0 and v.owner<0 and v.mission!=null and v.can_drive() and not v.get_meta("retired",false)).size()>=most: return
	var p=factory+Vector3(-20,0,2)+aside
	# Ein freier Platz, sonst stehen die Panzer einander schon beim Start im Weg.
	f.drive_grid.sync()
	for i in 16:
		var q=p+Vector3.LEFT.rotated(Vector3.UP,(i%5-2)*.6)*i*1.3
		q=f.drive_grid.world(f.drive_grid.closest_free(q))
		if f.vehicles.any(func(v): return v.hull.position.distance_to(q)<8.5): continue
		p=q
		break
	if not f.sandbox.can_place("dominat_tank",p): return
	f.sandbox.place_one("dominat_tank",p,PI/2)
	# Nebeneinander statt hintereinander: jeder Panzer bekommt seinen eigenen Streifen.
	var side=p.direction_to(dest).cross(Vector3.UP)
	var lane=[0,1,-1,2,-2][f.vehicles.filter(func(v): return v.owner<0 and v.hp>0 and v.mission!=null).size()%5]
	var goal=f.drive_grid.world(f.drive_grid.closest_free((dest+side*lane*14).limit_length(f.PLAY_RADIUS-8)))
	f.vehicles.back().mission=goal
	f.vehicles.back().set_goal(goal)

func allies(f):
	# Eigene Startstärke: ein verstärkter Zug mit drei Panzern.
	for entry in [["Schützen",Vector3(-106,0,-16),8],["Schützen",Vector3(-99,0,-16),8],["MG",Vector3(-92,0,-12),4]]:
		f.spawn(entry[0],entry[1]+home(),entry[2],false,entry[0]=="MG")
		f.squads.back().origin=0
		f.squads.back().yaw=-PI/2
	for p in [Vector3(-98,0,10)+home(),Vector3(-98,0,19)+home()]:
		f.abilities.destroy_bushes(p,5)
		var tank=f.spawn_vehicle(p,1,Color.WHITE)
		tank.hull.rotation.y=-PI/2

func recruit(f,kind,count):
	if kind not in ["Schützen","MG","Pioniere","Sanitäter","Aufklärer","union_tank","gun"]:
		return f.tell("Eigene Einheit auswählen")
	var placed=0
	for i in 30:
		var p=Vector3(-108+(i%5)*8,0,-12-(i/5)*8)+home()
		if not f.sandbox.can_place(kind,p) or f.squads.any(func(s): return s.hp>0 and s.pos.distance_to(p)<6): continue
		if f.vehicles.any(func(v): return v.hull.position.distance_to(p)<7): continue
		if not f.guns.near(p).is_empty(): continue
		if f.sandbox.props.any(func(obj): return obj.solid and obj.position.distance_to(p)<5): continue
		if f.buildings.any(func(b): return b.center.distance_to(p)<10): continue
		f.sandbox.place_one(kind,p,-PI/2)
		if placed==0: f.focus=p+Vector3.UP
		placed+=1
		if placed==count: break
	f.tell("%d / %d an der Basis bereit" % [placed,count])
