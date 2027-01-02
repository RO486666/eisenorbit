extends RefCounted
## Die Brücke zwischen den Schlachten und zum Hauptspiel.
##
## Eingang: get_tree().set_meta("einsatz",{"volk":"vael","haerte":1,"welt":0 Grasland, 1 Wüste oder 2 Eis,"karte":0 bis 2 (ortsplan.gd),"auftrag":"angriff" oder "halten","nachschub":900,"leute":[...]})
##   Dazu je Planet: "name", "aussehen" (Bild assets/world_*.webp), "wurf" (Zahl der Zufallskarte), "gefahren" und "staerke" (gefahren.gd).
##   Steht set_meta("orbit",true), läuft der Bodenkampf im Hauptspiel: Statt Neustart und Beenden kommen die Signale land_again und go_home.
##   Alles darf fehlen. "leute" sind Soldaten aus einem früheren Bericht.
## Ausgang: get_tree().get_meta("bericht") und das Signal round_over(bericht) am Gefecht:
##   {"sieg","grund","zeit","volk","leute":[{name,rolle,erfahrung,abschuesse,schlachten}],"gefallen":[{name,rolle,abschuesse}]}
## Ohne Hauptspiel merkt sich das Bodengefecht die Kompanie selbst in user://kompanie.json.

const STORE="user://kompanie.json"
const MOST=140
var f
var roster=[]
var fallen=[]
var battles=0
var given=false
var joined=0
var report={}

func setup(field):
	f=field
	var tree=f.get_tree()
	if tree.has_meta("einsatz"):
		var order=tree.get_meta("einsatz")
		if order.has("volk"): tree.set_meta("volk",order.volk)
		if order.has("welt"): tree.set_meta("welt",order.welt)
		if order.has("karte"): tree.set_meta("karte",order.karte)
		if order.has("haerte"): tree.set_meta("haerte",order.haerte)
		if order.has("auftrag"): tree.set_meta("auftrag",order.auftrag)
		if order.has("leute"):
			given=true
			roster=order.leute.duplicate(true)
	if not given and DisplayServer.get_name()!="headless" and FileAccess.file_exists(STORE):
		var data=JSON.parse_string(FileAccess.get_file_as_string(STORE))
		if data is Dictionary:
			roster=data.get("leute",[])
			fallen=data.get("gefallen",[])
			battles=int(data.get("schlachten",0))

func place():
	# Wie der Planet heißt, auf dem gekämpft wird.
	return str(f.get_tree().get_meta("einsatz",{}).get("name","Korrun"))

func supplies():
	# Wie viel Nachschub die Flotte mitgibt, falls das Hauptspiel etwas dazu sagt.
	return f.get_tree().get_meta("einsatz",{}).get("nachschub",null)

func join(person):
	# Wer schon einmal dabei war, tritt mit Namen und Erfahrung wieder an.
	for i in roster.size():
		var old=roster[i]
		if old.get("rolle","")!=person.role: continue
		roster.remove_at(i)
		person.name=str(old.name)
		person.xp=float(old.get("erfahrung",0))
		person.past=int(old.get("abschuesse",0))
		person.battles=int(old.get("schlachten",0))
		joined+=1
		return

func greet():
	if joined>0: f.life.news("Kompanie 486 · %d Kameraden aus früheren Schlachten sind dabei"%joined,Color("62e3a7"))
	if not fallen.is_empty(): f.life.news("Gedenktafel · %d %s"%[fallen.size(),"Name" if fallen.size()==1 else "Namen"],Color("ff9c8d"))

func entry(person):
	return {"name":person.get("name",person.role),"rolle":person.role,"erfahrung":person.get("xp",0),"abschuesse":person.get("past",0)+person.get("kills",0),"schlachten":person.get("battles",0)+1}

func close(title,won,home=null):
	# Wer lebt, kommt zurück in die Kompanie. Wer nicht, auf die Gedenktafel.
	if not report.is_empty(): return report
	if not won and home==null:
		# Ohne Sieg und ohne Schiff kommt niemand heim.
		for id in f.groups.ids():
			var person=f.groups.people[id]
			if person.has("name"): f.life.lost.append({"name":f.life.title(person)+" (vermisst)","role":person.role,"kills":person.get("kills",0),"level":0})
	var alive=[]
	var saved=[]
	var left=home if home!=null else f.groups.ids() if won else []
	for id in left:
		var person=f.groups.people.get(id)
		if person!=null and not person.enemy and person.has("name"):
			alive.append(entry(person))
			saved.append(id)
	if won:
		# Nach dem Sieg werden auch die Verwundeten auf dem Feld geborgen.
		for body in f.rescue.fallen:
			if body.wounded and not body.person.enemy and not saved.has(body.person.id) and body.person.has("name"): alive.append(entry(body.person))
	var dead=f.life.lost.map(func(n): return {"name":n.name,"rolle":n.role,"abschuesse":n.kills})
	report={"sieg":won,"grund":title,"zeit":f.battle.time,"volk":f.front.volk.kind,"leute":alive,"gefallen":dead}
	f.get_tree().set_meta("bericht",report)
	battles+=1
	fallen=(dead+fallen).slice(0,400)
	# Wer diesmal nicht gerufen wurde, wartet im Schiff.
	roster=(alive+roster)
	roster.sort_custom(func(a,b): return a.erfahrung>b.erfahrung)
	roster=roster.slice(0,MOST)
	store()
	f.round_over.emit(report)
	return report

func store():
	# Nur das echte Spiel schreibt, Bilder und Proben nicht. Mit Hauptspiel verwaltet dieses die Leute.
	if given or DisplayServer.get_name()=="headless" or not preload("res://boden/quelle.gd").real(f): return
	var file=FileAccess.open(STORE,FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify({"schlachten":battles,"leute":roster,"gefallen":fallen}))

func summary():
	return "Kompanie 486   ·   Schlachten %d   ·   Überlebende %d   ·   Gefallene %d"%[battles,muster().size(),fallen.size()]

func muster():
	# Alle Lebenden: wer gerade kämpft und wer im Schiff wartet, die Erfahrensten zuerst.
	var all=roster.duplicate()
	if report.is_empty():
		for id in f.groups.ids():
			var person=f.groups.people[id]
			if person.get("battles",0)>0:
				var now=entry(person)
				now.schlachten-=1
				all.append(now)
	all.sort_custom(func(a,b): return a.erfahrung>b.erfahrung)
	return all.map(func(p): return "%s %s · %s · %s · %s"%[f.life.RANKS[f.life.level({"xp":p.erfahrung})],p.name,p.rolle,count(p.abschuesse,"Abschuss","Abschüsse"),count(p.schlachten,"Schlacht","Schlachten")])

func memorial():
	return fallen.map(func(p): return "†  %s%s"%[p.name,"" if int(p.abschuesse)==0 else " · "+count(p.abschuesse,"Abschuss","Abschüsse")])

func count(n,one,many): return "%d %s"%[int(n),one if int(n)==1 else many]

func reset():
	roster=[]
	fallen=[]
	battles=0
	store()
