extends RefCounted
## Was aus Figuren Menschen macht: Namen, Erfahrung, Zurufe, Moral und das Gedenken an Gefallene.

const FIRST=["Jonas","Mila","Aron","Lena","Tarek","Nora","Emil","Yara","Finn","Ida","Marek","Sina","Bruno","Alma","Kian","Vera","Levi","Juna","Oskar","Tessa","Ravi","Hanna","Milo","Zoe","Anton","Malia","Dario","Frida","Ilja","Romy","Timo","Kaja","Samir","Elif","Viktor","Lou","Nils","Amira","Joris","Maja"]
const LAST=["Weber","Falk","Brandt","Osei","Kaya","Lindner","Novak","Hartmann","Reyes","Vogt","Sommer","Ivers","Kessler","Adler","Petrov","Lang","Marin","Stern","Okoro","Berger","Winter","Silva","Krause","Jansen","Roth","Haas","Demir","Wolf","Keller","Arendt","Busch","Ferro","Hagen","Morita","Pohl","Seidel","Thoma","Ulrich","Vance","Zorn"]
const RANKS=["Rekrut","Soldat","Veteran","Elite"]
const NEED=[0,12,40,90]
const LINES={
	"contact":["Kontakt!","Feind voraus!","Ich seh sie!"],
	"tank":["Panzer!","Achtung, Panzer!","Das Ding ist gepanzert!"],
	"pinned":["Wir liegen fest!","Ich komm hier nicht weg!","Gebt uns Feuerschutz!","Runter!"],
	"hit":["Mich hat's erwischt!","Ich bin getroffen!"],
	"medic":["Sani!","Sanitäter!","Hilfe!","Lasst mich nicht liegen!"],
	"kill":["Einer weniger!","Erwischt!","Getroffen!"],
	"rocket":["Rakete raus!","Köpfe runter!"],
	"order":["Verstanden!","Sind unterwegs!","Los, los!","Auf geht's!"],
	"flag":["Stellung genommen!","Die Flagge gehört uns!"],
	"break":["Zurück! Zurück!","Wir müssen hier raus!"],
	"rally":["Wir sind wieder da!","Weiter geht's!"],
	"saved":["Ich dachte, das war's.","Danke, Mann.","Ich kann weiter."],
	"grass":["Riecht ihr das? Echtes Gras.","Fast wie zu Hause.","Wenn das vorbei ist, schlaf ich eine Woche."],
	"orbit":["Da oben sterben sie auch.","War das eins von unseren?","Mein Bruder fliegt da oben.","Der Himmel fällt uns auf den Kopf."],
	"sand":["Überall Sand. Überall.","Wasser sparen, Leute.","Zu Hause glaubt mir das keiner."],
	"snow":["Ich spür meine Finger nicht mehr.","Bewegt euch, sonst friert ihr fest.","Wer hat den Kaffee?"],
	"air":["Luft! Ich brauch Luft!","Zurück ins Feld, schnell!","Anzeige ist rot!"],
	"void":["Man hört nur sich selbst atmen.","Schau auf deine Luft.","Kein Wind. Gar nichts."],
	"dark":["Irgendwas leuchtet da hinten.","Wird es hier nie hell?","Licht aus, sonst sehen sie uns.","Bleibt dicht zusammen."],
	"heat":["Mir schmelzen die Sohlen weg.","Nicht in die Risse treten!","Wer wollte hier bitte wohnen?"],
	"toxic":["Nichts anfassen.","Die Pilze bewegen sich doch.","Lasst bloß den Helm zu."],
	"odd":["Hört ihr das Summen auch?","Fast schön hier. Fast.","So was seh ich nie wieder."],
	"ruin":["Hier haben mal Leute gewohnt.","Ganze Straßen, alles leer.","Schaut in jedes Fenster."],
	"dusk":["Haltet die Augen offen.","Bei Licht gefiel's mir besser.","Da hinten war was."],
	"dig":["Tiefer! Noch tiefer!","Hört ihr das? Sie kommen.","Hier geht keiner durch.","Munition prüfen!"],
	"late":["Wir sind schon weit gekommen.","Für die, die nicht mehr da sind.","Bringen wir's zu Ende."],
	"enemy":["Granate!","Umgeht sie!","Nachladen!","Haltet die Linie!"],
}
var f
var calls=[]
var feed=[]
var lost=[]
var saved=0
var quiet=0.0
var clock=0.0
var rng=RandomNumberGenerator.new()

func enlist(person):
	if person.enemy: return
	rng.seed=person.id*7919+(f.rng.seed if f!=null else 0)
	person.name=FIRST[rng.randi()%FIRST.size()]+" "+LAST[rng.randi()%LAST.size()]
	person.xp=rng.randi_range(0,14)
	person.kills=0
	f.company.join(person)

func level(person):
	var xp=person.get("xp",0)
	return 3 if xp>=NEED[3] else 2 if xp>=NEED[2] else 1 if xp>=NEED[1] else 0

func skill(person):
	# Wer gerade seinen Kameraden verloren hat, kämpft eine Weile verbissener.
	return 1.0+level(person)*.14+(.2 if person.get("grief",-1.0)>f.battle.time else 0.0)

func title(person):
	return RANKS[level(person)]+" "+person.get("name",person.role)

func learn(person,amount):
	if person.enemy or not person.has("xp"): return
	var before=level(person)
	person.xp+=amount
	if level(person)>before: news(title(person)+" ist jetzt "+RANKS[level(person)],Color("62e3a7"))

func news(text,color):
	feed.push_front({"text":text,"color":color,"until":f.battle.time+14})
	if feed.size()>5: feed.pop_back()

func say(kind,p,name="",enemy=false,force=false):
	# Nicht alle auf einmal: wenige Zurufe bleiben besser hängen.
	var now=f.battle.time
	if not f.front.enabled or not force and (now<quiet or calls.size()>=4): return
	if enemy and (f.front.volk.kind!="dominat" or not f.vision.sees_ground(p,false)): return
	for c in calls: if c.p.distance_squared_to(p)<20: return
	quiet=now+1.1
	var lines=LINES[kind]
	var text=(name.get_slice(" ",0)+"!" if kind=="name" else lines[rng.randi()%lines.size()])
	calls.append({"p":p,"text":text,"until":now+2.3,"enemy":enemy})

func cry(name,p):
	calls.append({"p":p,"text":name.get_slice(" ",0)+"! Nein!","until":f.battle.time+2.8,"enemy":false})

func buddy(person):
	# Immer zwei eines Trupps gehören zusammen.
	for s in f.squads:
		if s.enemy or s.hp<=0: continue
		for id in s.ids:
			if id==person.id or not f.groups.people.has(id): continue
			var other=f.groups.people[id]
			if other.get("mate",-1)==person.id: return other
	return null

func pair(ids):
	for i in range(0,ids.size()-1,2):
		var a=f.groups.people[ids[i]]
		var b=f.groups.people[ids[i+1]]
		a.mate=b.id
		b.mate=a.id

func mourn(person):
	# Der Kamerad bleibt zurück: erst der Schock, dann die Wut.
	var mate=buddy(person)
	if mate==null or not mate.has("name") or not person.has("name"): return false
	mate.grief=f.battle.time+75
	mate.erase("mate")
	var words=["%s! Nein! Bleib bei mir!","%s! Steh auf! Bitte!","%s... Das zahlen sie mir heim!"][rng.randi()%3]%person.name.get_slice(" ",0)
	# Bei vielen Toten auf einmal reichen wenige Rufe.
	if calls.size()<4: calls.append({"p":mate.pos,"text":words,"until":f.battle.time+3.4,"enemy":false})
	news("%s hat %s verloren"%[mate.name,person.name.get_slice(" ",0)],Color("ffb54a"))
	return true

var talk=18.0
func chatter():
	# In ruhigen Momenten reden die Leute, und sie reden über das, was um sie ist.
	talk-=.5
	if talk>0: return
	talk=rng.randf_range(14,26)
	var calm=f.squads.filter(func(s): return not s.enemy and s.hp>0 and s.stress<.05 and not s.get("aiming",false) and not s.ids.is_empty() and not f.is_vehicle_rider(s) and s.pos.distance_to(f.focus)<45)
	if calm.is_empty(): return
	var kinds=[{"mond":"void","moon":"void","dunkel":"dark","lava":"heat","venus":"heat","ash":"ruin","gift":"toxic","jungle":"toxic","kristall":"odd","city":"ruin"}.get(f.planet.id,["grass","sand","snow"][f.terrain_plan.climate if f.terrain_plan else 0])]
	if f.weather.kind=="Dämmerung": kinds.append("dusk")
	if f.front.stand!=null and f.front.stand.wave==0: kinds=["dig"]
	elif lost.size()>=6: kinds.append("late")
	say(kinds[rng.randi()%kinds.size()],calm[rng.randi()%calm.size()].pos)

func credit(id):
	var person=f.groups.people.get(id)
	if person==null or person.enemy: return
	person.kills=person.get("kills",0)+1
	learn(person,8)
	if rng.randf()<.35: say("kill",person.pos)

func wounded(person,p):
	if person.enemy or not f.front.enabled: return
	news(title(person)+" ist verwundet",Color("ffca48"))
	say("medic",p,"",false,true)
	shake(p,false,.16)

func dead(person,p):
	if not f.front.enabled: return
	shake(p,person.enemy,.3)
	if person.enemy or person.get("mourned",false): return
	person.mourned=true
	lost.append({"name":title(person),"role":person.role,"kills":person.get("kills",0),"level":level(person)})
	var all=person.get("kills",0)+person.get("past",0)
	var honor="" if all==0 else " · %d Abschüsse"%all
	if person.get("battles",0)>0: honor+=" · %d. Schlacht"%(person.battles+1)
	news("†  "+title(person)+honor,Color("ff7a6b"))
	f.wucht.play("bell",p,-4 if level(person)<2 else 0)
	var friend=null
	for s in f.squads:
		if not s.enemy and s.hp>0 and s.pos.distance_to(p)<16 and not s.ids.is_empty(): friend=s
	if not mourn(person) and friend!=null: cry(person.name,friend.pos)
	marker(p)

func shake(p,enemy,amount):
	# Wer einen Kameraden fallen sieht, verliert Mut. Erfahrene halten die Gruppe zusammen.
	for s in f.squads:
		if s.enemy!=enemy or s.hp<=0 or s.get("wild",false) or s.pos.distance_to(p)>15: continue
		var best=0
		for id in s.ids: best=maxi(best,level(f.groups.people[id]))
		s.morale=s.get("morale",1.0)-amount*(1-best*.18)*(1.0 if s.pos.distance_to(p)<8 else .5)
		s.stress=minf(2,s.stress+amount)

func marker(p):
	# Gewehr und Helm erinnern daran, wer hier geblieben ist.
	if markers.size()>=40: markers.pop_front().queue_free()
	if cross==null:
		f.kit.begin()
		f.kit.box(Vector3(0,.55,0),Vector3(.07,1.1,.09),f.kit.DARK)
		f.kit.box(Vector3(0,.18,0),Vector3(.11,.34,.16),f.kit.EDGE)
		f.kit.box(Vector3(0,1.17,0),Vector3(.33,.27,.36),f.kit.WHITE)
		f.kit.box(Vector3(0,1.14,-.18),Vector3(.25,.09,.04),f.kit.BLUE)
		f.kit.box(Vector3(.16,.02,.1),Vector3(.5,.06,.4),f.kit.EDGE)
		cross=f.kit.finish()
	var node=f.body(cross)
	f.add_child(node)
	node.position=p+Vector3(.9,0,.4)
	node.position.y-=f.trenches.depth(node.position)
	node.rotation=Vector3(.07,rng.randf()*TAU,.05)
	markers.append(node)
var markers=[]
var cross=null

func tick(dt):
	var now=f.battle.time
	calls=calls.filter(func(c): return c.until>now)
	feed=feed.filter(func(n): return n.until>now)
	clock-=dt
	if clock>0: return
	clock=.5
	if f.front.enabled and not f.front.finished: chatter()
	for s in f.squads:
		if s.hp<=0 or s.ids.is_empty(): continue
		var morale=s.get("morale",1.0)
		if s.stress<.3: morale+=.02+(.03 if f.sectors.any(func(k): return k.owner==(-1 if s.enemy else 1) and k.pos.distance_to(s.pos)<k.radius) else 0.0)
		elif s.stress>=1: morale-=.008
		s.morale=clampf(morale,0,1)
		if s.enemy:
			if s.stress>.8 and rng.randf()<.03: say("enemy",s.pos,"",true)
			continue
		if f.is_vehicle_rider(s) or s.get("runner",false): continue
		if s.stress>=1:
			if rng.randf()<.08: say("pinned",s.pos)
			if s.stress<1.6:
				for id in s.ids: f.groups.people[id].xp=f.groups.people[id].get("xp",0)+.25
		if s.get("aiming",false) and not s.get("met",false): say("contact",s.pos)
		s.met=s.get("aiming",false)
		if s.get("broken",false):
			if s.morale>.5:
				s.broken=false
				say("rally",s.pos)
			continue
		if s.morale<.2 and s.stress>.4 and not f.busy(s): flee(s)
	for body in f.rescue.fallen:
		if body.wounded and not body.person.enemy and body.medic<0 and rng.randf()<.045: say("medic",body.point)

func flee(s):
	# Die Nerven versagen: der Trupp weicht von selbst in Deckung zurück.
	s.broken=true
	f.mouse.drop(s.ids)
	var back=s.pos.direction_to(f.headquarters_ramp())
	var q=f.roads.world(f.roads.free_cell(s.pos+back*15))
	for id in s.ids:
		f.groups.people[id].prone=false
		f.groups.people[id].sprint=true
	f.send(s,q)
	say("break",s.pos,"",false,true)
	news("%s weichen zurück"%s.title,Color("ffb54a"))

func heroes():
	# Die Besten, die es nach Hause geschafft haben.
	var list=[]
	for id in f.groups.ids():
		var person=f.groups.people[id]
		if person.get("kills",0)>0: list.append(person)
	list.sort_custom(func(a,b): return a.kills>b.kills)
	return list.slice(0,3)
