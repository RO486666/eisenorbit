extends RefCounted
## Würfelt ein Schlachtfeld. Dieselbe Zahl ergibt immer dieselbe Karte, so hat jeder Planet seine eigene.
## Ergebnis ist ein Ortsplan wie in ortsplan.gd, dazu Charakter, Bewuchs und Häuser.

const KINDS=[
	{"art":"Waldland","trees":620,"rock":.22,"bush":.30,"homes":2,"hint":"Dichter Wald: wenig Sicht, viel Deckung für Fußtruppen"},
	{"art":"Felsland","trees":520,"rock":.75,"bush":.12,"homes":2,"hint":"Viele Felsen: Panzer haben es eng, Trupps gut"},
	{"art":"Offenes Land","trees":190,"rock":.35,"bush":.35,"homes":2,"hint":"Kaum Deckung: Panzer und Rauch entscheiden"},
	{"art":"Vorstadt","trees":330,"rock":.25,"bush":.25,"homes":5,"hint":"Viele Häuser: Kampf von Mauer zu Mauer"},
	{"art":"Hügelland","trees":430,"rock":.45,"bush":.25,"homes":3,"hint":"Von allem etwas"},
]
const NAMES=["Senke","Kreuzfeld","Nadelpass","Graue Furt","Ostwacht","Trichterfeld","Alte Trasse","Brandmark","Kaltenweg","Dreistein","Sturmeck","Rostgrund","Splitterfeld","Hohe Wacht","Lange Gasse","Eisenfurt"]
const BASE=Vector3(-108,0,2)
## Halbe Strecke zwischen Landezone und Werk auf dem kleinsten Feld
const HALF=112.0

static func flat(p,a,b): return Geometry3D.get_closest_point_to_segment(p,a,b).distance_to(p)

static func roll(number,start=BASE,more=0.0):
	# Auf großen Welten liegt alles weiter auseinander, die Orte selbst bleiben gleich groß.
	var wide=(HALF+more)/HALF
	var factory=Vector3(115+more,0,0)
	var dice=RandomNumberGenerator.new()
	dice.seed=number*7919+486
	var kind=KINDS[dice.randi()%KINDS.size()]
	var towns=[]
	var roads=[]
	for attempt in 600:
		towns=[]
		for i in 4:
			# Von West nach Ost gestaffelt, damit es immer eine Front gibt.
			towns.append(Vector3(lerpf(-46,70,(i+dice.randf())*.25),0,dice.randf_range(-76,76))*wide)
		if not fits(towns,start,factory,wide,more): continue
		roads=connect_all(towns,start,factory)
		if not roads.is_empty(): break
	if roads.is_empty(): return {}
	var plan={"name":NAMES[dice.randi()%NAMES.size()],"towns":towns,"roads":roads,"wurf":number}
	var near=0
	for i in 4: if towns[i].distance_to(start)<towns[near].distance_to(start): near=i
	plan.first="ABCD"[near]
	plan.merge(kind)
	return plan

static func fits(towns,start,factory,wide,more):
	for i in 4:
		var t=towns[i]
		if t.length()>98*wide or t.distance_to(start)<58*wide or t.distance_to(factory)<50*wide: return false
		# Landezone und ihr Aufmarschplatz bleiben frei.
		if t.x<-38-more and t.z>-36 and t.z<36: return false
		for j in i: if t.distance_to(towns[j])<54*wide: return false
	return true

static func connect_all(towns,start,factory):
	# Nachbarn verbinden, wenn nichts dazwischenliegt. Danach müssen alle Wege zusammenhängen.
	var spots=[start]+towns+[factory]
	var keys=["S",0,1,2,3,"F"]
	var pairs=[]
	for i in 6:
		for j in range(i+1,6):
			if i==0 and j==5: continue
			pairs.append([spots[i].distance_to(spots[j]),i,j])
	pairs.sort_custom(func(a,b): return a[0]<b[0])
	var out=[]
	var used=[0,0,0,0,0,0]
	for e in pairs:
		var a=spots[e[1]]
		var b=spots[e[2]]
		if used[e[1]]>=(2 if e[1]==0 else 4) or used[e[2]]>=(2 if e[2]==5 else 4): continue
		var good=true
		for k in 6:
			if k!=e[1] and k!=e[2] and flat(spots[k],a,b)<27: good=false
		for r in out:
			var c=spots[r[0]]
			var d=spots[r[1]]
			var shared=[e[1],e[2]].filter(func(n): return n in r)
			if shared.is_empty():
				if Geometry2D.segment_intersects_segment(Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z),Vector2(d.x,d.z))!=null: good=false
			else:
				# Zu spitze Abzweigungen sehen schlecht aus und lassen keinen Platz für Häuser.
				var at=spots[shared[0]]
				var one=at.direction_to(spots[e[1] if e[2]==shared[0] else e[2]])
				var two=at.direction_to(spots[r[0] if r[1]==shared[0] else r[1]])
				if one.angle_to(two)<.52: good=false
		if not good: continue
		out.append([e[1],e[2]])
		used[e[1]]+=1
		used[e[2]]+=1
	var open=[0]
	var seen={0:true}
	while not open.is_empty():
		var n=open.pop_back()
		for r in out:
			if n in r:
				var o=r[0] if r[1]==n else r[1]
				if not seen.has(o):
					seen[o]=true
					open.append(o)
	if seen.size()<6: return []
	# Mindestens ein Ort braucht mehr als einen Weg, sonst gibt es nichts zu entscheiden.
	if out.size()<6: return []
	return out.map(func(r): return [keys[r[0]],keys[r[1]]])
