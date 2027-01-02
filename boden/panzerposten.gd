extends RefCounted
## Wo ein Panzer gut steht: Turm frei, Wanne gedeckt, Abstand zu den Kameraden, aus einem anderen Winkel als sie.
## Gegnerische Panzer suchen sich damit ihre Stellungen, eigene rücken nur auseinander und weichen schwerem Feuer aus.

const SPACING=13.0

static func friends(f,v):
	return f.vehicles.filter(func(o): return o!=v and o.hp>0 and o.owner*v.owner>0 and o.unload==null)

static func open(f,v,q,gap=7.5):
	if q.length()>f.PLAY_RADIUS-6 or f.drive_grid.grid.is_point_solid(f.drive_grid.cell(q)): return false
	return not f.vehicles.any(func(o): return o!=v and o.hp>0 and (o.hull.position.distance_to(q)<gap or o.owner==v.owner and o.goal.distance_to(q)<gap))

static func best(f,v,center,low,high,threats,spread=TAU,facing=Vector3.LEFT):
	# Viele Plätze rund um den Mittelpunkt ansehen und den besten nehmen, oder null.
	f.drive_grid.sync()
	var mates=friends(f,v)
	var top=-INF
	var place=null
	var p=v.hull.position
	for i in 30:
		var angle=(fposmod(i*.618034,1.0)-.5)*spread
		var q=center+facing.rotated(Vector3.UP,angle)*lerpf(low,high,sqrt((i+.5)/30.0))
		q.y=0
		if not open(f,v,q) or f.front.on_road(q,3.4) or f.trenches.near(q,5.5): continue
		var score=-q.distance_to(p)*.35
		for o in mates:
			var gap=minf(q.distance_to(o.hull.position),q.distance_to(o.goal))
			score-=maxf(0,SPACING-gap)*1.6
		score-=f.front.defense.lage.heat(f,q)*9 if v.owner<0 else 0.0
		for j in mini(3,threats.size()):
			var t=threats[j]
			var weight=1.0 if j==0 else .5
			var high_=f.vision.clear(q+Vector3.UP*2.3,t+Vector3.UP*1.5)
			if not high_: score-=13*weight
			elif not f.vision.clear(q+Vector3.UP*.8,t+Vector3.UP*1.5): score+=15*weight
			score-=absf(q.distance_to(t)-37)*.45*weight
			if j>0: continue
			# Kreuzfeuer: nicht aus derselben Richtung wie die anderen.
			for o in mates:
				if o.hull.position.distance_to(t)<60 and absf(angle_difference(atan2(o.goal.x-t.x,o.goal.z-t.z),atan2(q.x-t.x,q.z-t.z)))<.28: score-=7
		if score>top:
			top=score
			place=q
	return place

static func look(v,point):
	var dir=v.hull.position.direction_to(point) if v.goal.distance_to(v.hull.position)<1 else v.goal.direction_to(point)
	v.final_yaw=atan2(-dir.x,-dir.z)

static func garrison(f,v,site,facing):
	# Aufstellung einer Wache vor dem Gefecht: gleich an den guten Platz stellen.
	var big=site==f.front.factory
	v.hull.position=site+Vector3(0,0,500)
	v.goal=v.hull.position
	var q=best(f,v,site,11,29 if big else 21,[site+facing*52],4.4,facing)
	if q==null: q=site+Vector3(4,0,1)
	v.hull.position=q
	v.hull.rotation.y=atan2(-facing.x,-facing.z)
	v.set_goal(q)
	f.abilities.destroy_bushes(q,3)

static func shift(f,v,threat,reach=22.0):
	# Stellungswechsel im Gefecht.
	var eyes=f.front.defense.lage.near(v.hull.position,70).map(func(k): return k.p) if v.owner<0 else []
	if threat!=null: eyes.push_front(threat)
	if eyes.is_empty(): return false
	var q=best(f,v,v.hull.position,6,reach,eyes)
	if q==null: return false
	v.reverse=(-v.hull.basis.z).dot(v.hull.position.direction_to(q))<-.35
	v.set_goal(q)
	look(v,eyes[0])
	return true

static func threat_to_own(f,v):
	var near=62.0
	var found=null
	for o in f.vehicles:
		if o.owner>=0 or o.hp<=0 or not o.hull.visible: continue
		var d=o.hull.position.distance_to(v.hull.position)
		if d<near:
			near=d
			found=o.hull.position
	return found

static func own(f,now):
	# Eigene Panzer denken mit, solange der Spieler sie nicht gerade führt.
	for v in f.vehicles:
		if v.owner!=1 or v.hp<=0 or v.unload!=null or not v.can_drive() or v.boarding or f.front.retreat!=null: continue
		if f.pilot.vehicle==v or v.hunt!=null or v.fire_order!=null or not v.deck.waiting.is_empty(): continue
		if v.hull.position.distance_to(v.goal)>1:
			v.idle_since=now
			continue
		if v.reverse and v.get_meta("dodging",false):
			v.reverse=false
			v.remove_meta("dodging")
		if now-v.idle_since<5 or f.selected==2 and f.armor==v and now-v.idle_since<20: continue
		var threat=threat_to_own(f,v)
		if threat!=null and now-v.hit_at<4 and now>v.get_meta("dodge_after",0.0):
			# Getroffen: in Deckung rangieren, aber in der Nähe bleiben.
			v.set_meta("dodge_after",now+16)
			if shift(f,v,threat,15):
				v.set_meta("dodging",true)
				f.life.news("%s wechselt die Stellung"%v.spec.name,Color("a9d8ff"))
				continue
		var mate=null
		for o in friends(f,v):
			if o.hull.position.distance_to(v.hull.position)<8.5 and o.hull.get_instance_id()<v.hull.get_instance_id(): mate=o
		if mate!=null and now>v.get_meta("space_after",0.0):
			v.set_meta("space_after",now+12)
			var away=mate.hull.position.direction_to(v.hull.position)
			away.y=0
			var q=best(f,v,v.hull.position,5,13,[],PI,away.normalized())
			if q!=null:
				var yaw=v.hull.rotation.y
				v.set_goal(q)
				v.final_yaw=yaw
				continue
		if threat!=null and absf(angle_difference(v.hull.rotation.y,atan2(-v.hull.position.direction_to(threat).x,-v.hull.position.direction_to(threat).z)))>.5: look(v,threat)
