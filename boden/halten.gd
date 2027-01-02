extends RefCounted
## Auftrag „Verteidigen“: Flagge B halten, bis die eigene Flotte zurück ist.
## Erst Zeit zum Eingraben, dann Wellen, die größer werden und auch von den Seiten kommen.
## Einschalten: get_tree().set_meta("auftrag","halten")

const READY=150.0
const LENGTH=720.0
const GRACE=60.0
var f
var post
var wave=0
var next=READY
var rest=GRACE
var last=false
var warned=false

func begin(field):
	f=field
	post=f.sectors[1]
	for i in [0,1]:
		f.sectors[i].owner=1
		f.sectors[i].progress=10
	f.deposit_supply(200)
	fortress()

func open(p,gap):
	# Frei von Straßen, Häusern, Mauern und allem, was schon dasteht.
	if p.length()>f.PLAY_RADIUS-6 or f.front.on_road(p,3+gap): return false
	if f.front.lanes.any(func(e): return Geometry3D.get_closest_point_to_segment(p,e[0],e[1]).distance_to(p)<2+gap): return false
	if f.buildings.any(func(b):
		var q=b.floor.to_local(p).abs()
		return q.x<4.9+gap and q.z<3.7+gap): return false
	if f.sandbox.props.any(func(o): return o.solid and o.position.distance_to(p)<o.radius+gap): return false
	return not f.lines.any(func(l): return not l.broken and l.curve.get_closest_point(p).distance_to(p)<1.4+gap)

func fortress():
	# Die Vorhut hat B schon befestigt: ein Bogen nach Osten, die Straßen bleiben frei.
	f.front.building=true
	var count=0
	for turn in [0,.5,-.5,1,-1,.25,-.25,.75,-.75,1.25,-1.25]:
		var axis=Vector3.RIGHT.rotated(Vector3.UP,turn)
		for r in [22,25,19,16]:
			var mid=post.pos+axis*r
			if not open(mid,3.2): continue
			f.abilities.build_nest(mid,turn-PI/2)
			count+=1
			break
		if count==2: break
	count=0
	for i in 15:
		var turn=(i-7)*.24
		var axis=Vector3.RIGHT.rotated(Vector3.UP,turn)
		var side=axis.cross(Vector3.UP)
		for r in [18,21,15,24]:
			for n in [5,3]:
				var path=PackedVector3Array()
				# Von Süden nach Norden gebaut, damit der Graben auf unserer Seite liegt.
				for k in n: path.append(post.pos+axis*r-side*(k-(n-1)*.5)*f.STEP)
				if not Array(path).all(func(q): return open(q,.9)): continue
				f.build(path,count%2==1)
				count+=1
				break
			if count>0 and f.lines.back().curve.get_closest_point(post.pos+axis*r).distance_to(post.pos+axis*r)<.5: break
	# Straßensperren: links und rechts der Fahrbahn, in der Mitte bleibt Platz für Panzer.
	for link in f.front.links:
		if not link.any(func(q): return q.distance_to(post.pos)<1): continue
		var away=link[1] if link[0].distance_to(post.pos)<1 else link[0]
		var axis=post.pos.direction_to(away)
		if axis.x<.05: continue
		var side=axis.cross(Vector3.UP)
		for s in [-1,1]:
			for r in [17,20,14,23,26]:
				var path=PackedVector3Array()
				for k in 3: path.append(post.pos+axis*r+side*s*(4.6+k*f.STEP))
				if not Array(path).all(func(q): return open(q,.5)): continue
				f.build(path,false)
				break
	for i in 22:
		var turn=(i-10.5)*.13
		var axis=Vector3.RIGHT.rotated(Vector3.UP,turn)
		for r in [33,30,36]:
			var p=post.pos+axis*r
			if not open(p,.8 if i%5 else 1.6): continue
			f.sandbox.make_prop("barrier" if i%5 else "blast",p,turn+(PI/2 if i%5==0 else .3*(i%3)))
			break
	for turn in [2.5,-2.5,2.0,-2.0,PI,1.6,-1.6]:
		var p=post.pos+Vector3.RIGHT.rotated(Vector3.UP,turn)*14
		if not open(p,2.6): continue
		f.sandbox.make_prop("bunker",p,PI/2)
		break
	f.front.building=false
	f.rebuild_routes()

func safe(p):
	# In diesen Orten stehen am Anfang keine Gegner.
	return p in [f.front.towns[0],f.front.towns[1]]

func left(): return maxf(0,READY+LENGTH-f.battle.time)

func goal():
	if post.owner!=1: return "B zurückholen! %d s"%ceili(rest)
	if f.battle.time<next and wave==0: return "B befestigen, Angriff in %d s"%ceili(next-f.battle.time)
	return "Flagge B halten"

func tick(dt):
	var front=f.front
	if post.owner==1: rest=minf(GRACE,rest+dt*.5)
	else:
		if not warned: f.life.news("Flagge B ist verloren! Holt sie in %d Sekunden zurück"%ceili(rest),Color("ff7a6b"))
		rest-=dt
	warned=post.owner!=1
	if rest<=0:
		front.finished=true
		return f.finish_round("Flagge B ist gefallen",false)
	# Gewonnen ist erst, wenn B am Ende wirklich uns gehört.
	if left()<=0 and post.owner==1:
		front.finished=true
		f.life.news("Die Flotte ist zurück! Der Gegner zieht ab",Color("62e3a7"))
		return f.finish_round("Flagge B gehalten · %d Wellen abgewehrt"%wave)
	if f.battle.time<next or left()<25: return
	var busy=f.squads.filter(func(s): return s.hp>0 and s.has("wave")).size()
	if busy>=15:
		next=f.battle.time+5
		return
	wave+=1
	var late=clampf((f.battle.time-READY)/LENGTH,0,1)
	next=f.battle.time+lerpf(82,50,late)*front.FOE_PAUSE[front.hard]
	# Auf hart wächst die Welle am schnellsten.
	var size=mini(3+int(late*[2.5,3.5,4.5][front.hard]),16-busy)
	front.assault(f,post.pos,false,size,false)
	# Erst ein Panzer, am Ende drei nebeneinander.
	for k in 1+int(late*[1.5,2.0,2.5][front.hard]): front.armor_wave(f,post.pos,Vector3(-9*k,0,(k%2)*6),6)
	if wave>=2 and wave%2==0: front.hunter_wave(f,post.pos)
	var side=""
	if wave%3==0 and busy+size<14:
		# Die Zange: ein zweiter Zug kommt über einen der Nachbarorte.
		# Aus einem Ort, den wir selbst genommen haben, kommt niemand mehr.
		for k in [2,3] if wave%2 else [3,2]:
			if f.sectors[k].owner==1: continue
			var town=front.towns[k]
			front.assault(f,post.pos,false,2+int(late*2),false,town+Vector3(-9,0,0))
			side=" und aus dem "+("Norden" if town.z<0 else "Süden")
			break
	if not last and left()<150:
		last=true
		f.life.news("Der letzte Ansturm! Haltet durch",Color("ffb54a"))
	else: f.life.news("Welle %d kommt aus dem Osten%s"%[wave,side],Color("ffb54a"))
	f.wucht.play("alarm",post.pos,-3)
