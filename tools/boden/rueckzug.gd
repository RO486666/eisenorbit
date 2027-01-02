extends RefCounted
## Der Rückzug: Alle laufen zur Fregatte und gehen an Bord, solange die Uhr läuft.
## Der Kommandant kann länger warten, sofort abfliegen oder alles abblasen.

const MORE=30.0
var f
var left=0.0
var total=0
var clock=0.0
var gone=false
var called=99

func begin(field):
	f=field
	total=everyone()
	var far=0.0
	for s in teams(): far=maxf(far,s.pos.distance_to(f.headquarters_ramp()))
	for v in cars(): far=maxf(far,v.hull.position.distance_to(f.headquarters_ramp())*1.3)
	left=clampf(25+far/3.1,45,150)
	called=ceili(left/10)
	for v in cars():
		v.fire_order=null
		v.hunt=null
		# Was nicht mehr fährt, bleibt stehen, die Besatzung läuft.
		if not v.can_drive() and v.unload==null and not v.repairing and not v.boarding: v.exit_tank()
	for s in teams(): call_home(s)
	f.life.news("Rückzug! Alle Mann zur Fregatte",Color("ffca48"))
	f.wucht.play("alarm",f.headquarters.position,-4)
	f.groups.choose([])
	f.focus=f.headquarters_ramp()+Vector3.UP

func teams(): return f.squads.filter(func(s): return not s.enemy and s.hp>0 and not s.title=="Nachschub" and not s.get("inside",false))

func cars(): return f.vehicles.filter(func(v): return v.owner==1 and v.hp>0 and not v.held)

func count():
	# Noch draußen: Trupps und die Besatzungen in ihren Fahrzeugen.
	var n=0
	for s in teams(): n+=s.ids.size()
	for v in cars(): n+=v.aboard.size()
	return n

func inside():
	# Wer schon im Laderaum ist.
	var ids=[]
	for s in f.squads: if s.hp>0 and not s.enemy and s.get("inside",false): ids.append_array(s.ids)
	for v in f.vehicles:
		if v.owner!=1 or v.hp<=0 or not v.held or v.embark==null: continue
		ids.append_array(v.aboard)
		ids.append_array(v.deck.riders.keys())
	return ids

func everyone(): return count()+inside().size()

func call_home(s):
	if s.has("unload") or s.has("board") or f.is_vehicle_rider(s): return
	s.erase("attack")
	s.erase("rocket_target")
	f.send(s,f.headquarters_ramp())
	s.homeward=s.goal
	for id in s.ids:
		var man=f.groups.people[id]
		man.erase("auto_pose")
		man.erase("ducked")
		man.prone=false
		man.crouched=false
		man.sprint=true

func cancel():
	for s in teams(): s.erase("homeward")
	f.front.retreat=null
	f.life.news("Rückzug abgeblasen · Es geht weiter",Color("62e3a7"))
	f.ship.come_back()

func wait():
	left+=MORE
	called=ceili(left/10)
	f.tell("Die Fregatte wartet %d Sekunden länger"%MORE)

func tick(dt):
	if gone: return
	if not f.docked():
		# Ohne Schiff kein Rückzug.
		f.front.retreat=null
		for s in teams(): s.erase("homeward")
		return f.life.news("Die Fregatte ist fort · Rückzug unmöglich",Color("ff505d"))
	left-=dt
	if left<=30 and ceili(left/10)<called:
		called=ceili(left/10)
		if called>0: f.life.news("Abflug in %d Sekunden"%(called*10),Color("ffca48"))
	clock-=dt
	if clock<=0:
		clock=.5
		step()
	if count()==0: left=minf(left,2.0)
	if left<=0: depart()

func step():
	var ramp=f.headquarters_ramp()
	for s in teams():
		if s.has("unload") or s.has("board") or f.is_vehicle_rider(s): continue
		if not s.has("homeward"):
			# Ausgestiegene Besatzungen und neue Trupps laufen mit.
			if not s.get("stays",false): call_home(s)
			continue
		if s.goal.distance_to(s.homeward)>6:
			# Der Spieler hat diesem Trupp etwas anderes befohlen, etwa Deckung zu geben.
			s.erase("homeward")
			s.stays=true
			continue
		if s.ids.all(func(id): return f.groups.people[id].pos.distance_to(ramp)<14): f.ship.take_team(s)
	var out=f.ship.outward()
	var side=out.cross(Vector3.UP)
	var mouth=ramp+out*5
	var queue=cars().filter(func(v): return v.unload==null and v.can_drive())
	queue.sort_custom(func(a,b): return a.hull.position.distance_squared_to(mouth)<b.hull.position.distance_squared_to(mouth))
	var busy=f.vehicles.any(func(v): return v.unload!=null and not v.held)
	for i in queue.size():
		var v=queue[i]
		if i==0 and not busy:
			if v.hull.position.distance_to(mouth)<9:
				f.ship.take_vehicle(v)
				continue
			go(v,mouth)
		else: go(v,mouth+out*(6+5*i)+side*(8 if i%2 else -8))

func go(v,p):
	p=f.drive_grid.world(f.drive_grid.closest_free(p))
	if v.goal.distance_to(p)>4 or v.stalled>2 and v.hull.position.distance_to(p)>6: v.set_goal(p)

func depart():
	gone=true
	# Wer schon auf der Rampe ist, springt noch hinein.
	var aboard=inside()
	for s in teams():
		for id in s.ids:
			if f.groups.people[id].pos.distance_to(f.headquarters_ramp())<14 or s.has("board"): aboard.append(id)
	for v in f.vehicles:
		if v.owner==1 and v.hp>0 and v.unload!=null and not v.held: aboard.append_array(v.aboard)
	for s in teams():
		for id in s.ids:
			if not aboard.has(id): f.life.lost.append({"name":f.life.title(f.groups.people[id])+" (vermisst)","role":"","kills":0,"level":0})
	f.front.finished=true
	f.lift_off(f.FLIGHT_TIME)
	f.headquarters.hide()
	for s in f.squads:
		if not s.enemy and s.ids.any(func(id): return aboard.has(id)): s.inside=true
	for v in f.vehicles: if v.owner==1 and v.unload!=null: v.hull.hide()
	f.wucht.shake(f.headquarters.position,.8)
	f.focus=f.headquarters.position+Vector3.UP*4
	var text="Rückzug · %d Soldaten nach Hause gebracht"%aboard.size()
	if DisplayServer.get_name()=="headless": return f.finish_round(text,false,aboard)
	# Erst dem Schiff nachsehen, dann die Abrechnung.
	f.get_tree().create_timer(5.5,false).timeout.connect(f.finish_round.bind(text,false,aboard))
