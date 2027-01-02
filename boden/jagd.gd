extends "res://boden/missionen.gd"
## Auftrag „Kopfgeld“: Der Kommandant des Gegners zieht mit Leibwache von Flagge zu Flagge.
## Sein Funk verrät alle halbe Minute ungefähr, wo er steckt. Wird es eng, nebelt er sich ein und flieht.

const HEALTH=340.0
const AWAY=[1500.0,1200.0,960.0]
const STAY=110.0
var boss
var guard=[]
var site=Vector3.ZERO
var known=Vector3.ZERO
var ping=0.0
var leave=STAY
var flee_after=0.0
var calls_after=0.0
var think=0.0
var left=1200.0
var told=0
var tag

func begin(field,title):
	f=field
	kind=title
	left=AWAY[f.front.hard]
	site=f.front.towns[2]
	var p=f.roads.world(f.roads.free_cell(site+Vector3(3,0,6)))
	f.spawn("Feindschützen",p,1,true,false)
	boss=f.squads.back()
	boss.sandbox_guard=true
	boss.chief=true
	boss.yaw=PI/2
	var man=f.groups.people[boss.ids[0]]
	man.hp=HEALTH
	man.top=HEALTH
	boss.hp=HEALTH
	if DisplayServer.get_name()!="headless": boss.node.multimesh.mesh=preload("res://boden/soldat.gd").new().build(f.front.volk.kind,"Feindschützen",Color("ffc21a"))
	for i in [2,3,4][f.front.hard]:
		var team=f.front.fireteam(f,f.roads.world(f.roads.free_cell(p+Vector3(-4+i*3,0,4-i*3))),i==0,1,3 if i==0 else 4)
		team.station=site
		guard.append(team)
	tag=Label3D.new()
	tag.text="KOMMANDANT"
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size=.02
	tag.modulate=Color("ffca48")
	f.add_child(tag)
	tag.hide()
	locate()

func letter(p):
	for i in f.front.towns.size(): if f.front.towns[i].distance_to(p)<1: return "Flagge "+"ABCD"[i]
	return "der Fabrik"

func locate():
	# Der Funk verrät nur die Gegend.
	ping=32.0
	known=boss.pos+Vector3(f.rng.randf_range(-9,9),0,f.rng.randf_range(-9,9))

func seen(): return f.reveal_map or not f.vision.visible_members(boss,false).is_empty()

func marks(): return [known]

func goal():
	return "Kommandant, "+letter(site).replace("der ","")

## Die Uhr oben zählt bis zu seiner Abholung.
func deadline(): return left

func choose(away=null):
	# Die nächste Flagge, die noch dem Gegner gehört. Auf der Flucht möglichst weg vom Feuer.
	var list=f.sectors.filter(func(s): return s.owner!=1 and s.pos!=site).map(func(s): return s.pos)
	list.append(f.front.factory)
	list.erase(site)
	if list.is_empty(): return site
	if away==null: return list[f.rng.randi()%list.size()]
	list.sort_custom(func(a,b): return a.distance_to(away)-a.distance_to(boss.pos)>b.distance_to(away)-b.distance_to(boss.pos))
	return list[0]

func post(): return site+(Vector3(-15,0,6) if site==f.front.factory else Vector3(3,0,6))

func travel(to):
	site=to
	leave=STAY*f.rng.randf_range(.8,1.3)
	f.front.defense.move(f,boss,post())
	for id in boss.ids: f.groups.people[id].crouched=false
	for i in guard.size():
		var team=guard[i]
		if team.hp<=0: continue
		team.station=site
		team.shelter=false
		team.alert_until=0
		f.front.defense.move(f,team,post()+Vector3(-4+i*3,0,4-i*3))
		team.mission=team.goal

func command(danger):
	# Entscheidungen des Kommandanten, alle knappe Sekunde.
	var now=f.battle.time
	if danger!=null and now>=flee_after and (boss.stress>.8 or boss.hp<HEALTH and boss.pos.distance_to(danger)<32 or boss.pos.distance_to(danger)<20):
		flee_after=now+26
		f.fx.deploy(f,"smoke",boss.pos+boss.pos.direction_to(danger)*3)
		travel(choose(danger))
		f.life.news("Der Kommandant flieht zu %s!"%letter(site).replace("der Fabrik","zur Fabrik").replace("zu zur","zur"),Color("ffb54a"))
		if now>=calls_after:
			calls_after=now+100*f.front.FOE_PAUSE[f.front.hard]
			if f.squads.filter(func(s): return s.hp>0 and s.has("wave")).size()<7: f.front.assault(f,post(),false,2,f.front.hard>0)
		return
	if boss.pos.distance_to(boss.goal)<1.5:
		for id in boss.ids: f.groups.people[id].crouched=danger!=null
		if danger!=null and f.front.defense.lage.heat(f,boss.pos)>.5:
			var q=f.front.defense.lage.hide(f,boss,14)
			if q!=null: f.front.defense.move(f,boss,q)

func tick(dt):
	if boss.hp<=0 or boss.ids.is_empty():
		tag.queue_free()
		return win("Der Kommandant ist ausgeschaltet")
	left-=dt
	while told<3 and left<=[600,300,60][told]:
		if AWAY[f.front.hard]>[600,300,60][told]+60: f.life.news("Noch %s, dann wird der Kommandant abgeholt"%["10 Minuten","5 Minuten","1 Minute"][told],Color("ffca48"))
		told+=1
	if left<=0: return lose("Der Kommandant ist entkommen")
	tag.position=boss.members[0]+Vector3.UP*3.1
	tag.visible=seen()
	ping-=dt
	if tag.visible: known=boss.members[0]
	elif ping<=0: locate()
	think-=dt
	if think>0: return
	var danger=f.front.defense.contact(f,boss.pos,38)
	command(danger)
	think=.8
	if danger==null: leave-=.8
	# Verliert er seine Flagge, muss er weiter.
	if leave<=0 or f.sectors.any(func(s): return s.pos==site and s.owner==1):
		travel(choose())
		f.life.news("Funkspruch abgefangen: Der Kommandant zieht weiter",Color("ffca48"))
