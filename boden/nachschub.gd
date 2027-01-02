extends RefCounted

const RADIUS=5.0
const CAPACITY=600
## So nah an einer eigenen Flagge (der Gegner auch an seiner Fabrik) lädt alles langsam nach.
const FLAG_REACH=18.0
const FLAG_PULSE=5.0
var flag_at=0.0
var flag_turn=0
var boxes=[]
var pulse=0.0
var deliveries={}
var helpers={}
var runner_ids={}
var enemy_stock=3
var check_at=2.0

func setup(f):
	for spot in [Vector3(-105,0,7),Vector3(-105,0,11),Vector3(-105,0,15)]:
		var p=f.roads.world(f.roads.free_cell(spot+f.front.home()))
		create(f,p,false)

func create(f,p,enemy):
	var node=f.body(f.sandbox.prop_shape("crate").mesh)
	f.add_child(node)
	node.scale=Vector3.ONE*.85
	var circle=f.ring(RADIUS,f.CYAN)
	var label=Label3D.new()
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size=42
	label.outline_size=10
	label.position.y=1.55
	label.pixel_size=.008
	label.modulate=f.CYAN
	node.add_child(label)
	var box={"node":node,"label":label,"circle":circle,"stock":CAPACITY,"hp":70,"ids":[],"tank":null,"moving":false}
	boxes.append(box)
	drop(box,p)
	box.enemy=enemy
	box.node.visible=not enemy
	box.circle.visible=not enemy
	return box

func drop(box,p):
	box.ids=[]
	box.tank=null
	box.moving=false
	box.node.position=Vector3(p.x,0,p.z)
	box.node.rotation.y=0
	box.circle.position=box.node.position+Vector3.UP*.1
	box.circle.show()
	box.fresh=clock+4 if clock>5 else 0.0
	box.label.text="MUN · %d" % box.stock

func carrying(id):
	return boxes.any(func(b): return b.ids.has(id))

func selected_box(f):
	for box in boxes:
		if f.selected==2:
			if box.tank==f.armor: return box
		elif box.ids.any(func(id): return f.groups.chosen.has(id)): return box
	return null

func command(f,wanted=null):
	if f.paused: return
	var v=f.armor if f.selected==2 else null
	var current=selected_box(f)
	if current!=null:
		var p=current.node.position
		if current.moving and v!=null: p=v.hull.to_global(Vector3(0,0,4.7))
		if current.moving: p=f.roads.world(f.roads.free_cell(Vector3(p.x,0,p.z)))
		drop(current,p)
		return
	var ids=[]
	var origin
	if v!=null:
		if v.owner!=1 or not v.can_drive(): return f.tell("Fahrbereiten Panzer wählen")
		origin=v.hull.position
	else:
		for id in f.groups.chosen:
			var team=f.groups.find_unit(id)
			if not team.is_empty() and not f.busy(team) and not f.rescue.jobs.has(id) and not carrying(id):
				ids.append(id)
			if ids.size()==2: break
		if ids.size()<2: return f.tell("Zwei freie Soldaten auswählen")
		origin=f.groups.people[ids[0]].pos
	var nearest=null
	for box in boxes:
		if box.enemy or box.tank!=null or not box.ids.is_empty(): continue
		if nearest==null or origin.distance_to(box.node.position)<origin.distance_to(nearest.node.position): nearest=box
	if nearest==null: return f.tell("Keine freie Munitionskiste")
	if wanted!=null: nearest=wanted
	nearest.tank=v
	nearest.ids=ids
	if v!=null:
		v.set_goal(nearest.node.position)
	else:
		for i in 2:
			var id=ids[i]
			var team=f.groups.find_unit(id)
			if team.ids.size()>1:
				f.detach(team,team.ids.find(id))
				team=f.solo
			team.line=-1
			team.cover=-1
			team.posts.clear()
			team.follow.clear()
			team.goal=nearest.node.position+Vector3.RIGHT*(i*2-1)
			f.groups.people[id].sprint=false
		f.groups.choose(ids)
	f.tell("Kiste abholen · danach zum Ziel schicken und absetzen")

func transport(f,b):
	if b.tank!=null:
		var v=b.tank
		if not f.vehicles.has(v):
			drop(b,b.node.position)
			return
		if v.hp<=0 or v.owner!=1:
			drop(b,v.hull.to_global(Vector3(0,0,4)) if b.moving else b.node.position)
			return
		if not b.moving:
			if v.goal!=b.node.position:
				drop(b,b.node.position)
				return
			if v.hull.position.distance_to(b.node.position)>3.8: return
			v.set_goal(v.hull.position)
		b.node.position=v.hull.to_global(Vector3(0,1.82,2.38))
		b.node.rotation.y=v.hull.rotation.y
	elif b.ids.size()==2:
		for id in b.ids:
			var s=f.groups.find_unit(id)
			if s.is_empty() or f.busy(s) or (not b.moving and s.goal.distance_to(b.node.position)>1.5):
				drop(b,b.node.position)
				return
		var a=f.groups.people[b.ids[0]].pos
		var c=f.groups.people[b.ids[1]].pos
		if not b.moving and maxf(a.distance_to(b.node.position),c.distance_to(b.node.position))>1.8: return
		if a.distance_to(c)>3.8:
			drop(b,b.node.position)
			return
		b.node.position=(a+c)*.5+Vector3.UP*.65
		b.node.rotation.y=atan2(a.z-c.z,c.x-a.x)
	else: return
	b.moving=true
	b.circle.hide()

func fill(b,inventory,key,maximum,cost):
	var units=mini(maximum-inventory[key],floori(float(b.stock)/cost))
	if units<=0: return
	inventory[key]+=units
	b.stock-=units*cost

func serve(f,b):
	var p=b.node.position
	for team in f.squads:
		if team.enemy!=b.enemy or team.hp<=0 or f.is_vehicle_rider(team): continue
		for i in team.ids.size():
			if team.members[i].distance_to(p)>RADIUS: continue
			var man=f.groups.people[team.ids[i]]
			fill(b,man.inventory,"ammo",400 if team.mg else 120 if man.role=="Schützen" else 60,1)
			man.erase("bags")
	for v in f.vehicles:
		if v.owner==(-1 if b.enemy else 1) and v.hp>0 and v.hull.position.distance_to(p)<=RADIUS:
			if v.kind in ["panzer","art"]: fill(b,v.inventory,"cannon",20,20)
			if v.kind!="art": fill(b,v.inventory,"mg",600,1)
	for gun in f.guns.emplacements:
		if gun.side==(-1 if b.enemy else 1) and gun.hp>0 and gun.position.distance_to(p)<=RADIUS:
			fill(b,gun,"ammo",10,20)
	b.label.text="MUN · %d" % b.stock

func sources(f,enemy):
	var spots=[]
	for k in f.sectors: if k.owner==(-1 if enemy else 1): spots.append(k.pos)
	if enemy and f.front.plant.solid: spots.append(f.front.factory)
	return spots

func nearest_source(f,p,enemy):
	var best=null
	for q in sources(f,enemy): if best==null or q.distance_to(p)<best.distance_to(p): best=q
	return best

func flag_supply(f):
	# Wer leer ist, zieht sich zur nächsten Flagge zurück. Großkaliber kommt nur halb so schnell nach.
	flag_turn+=1
	for enemy in [false,true]:
		var spots=sources(f,enemy)
		if spots.is_empty(): continue
		var close=func(p): return spots.any(func(q): return q.distance_to(p)<FLAG_REACH)
		for v in f.vehicles:
			if v.owner!=(-1 if enemy else 1) or v.hp<=0 or not close.call(v.hull.position): continue
			if v.kind in ["panzer","art"] and v.inventory.cannon<20 and (v.kind=="panzer" or flag_turn%2==0): v.inventory.cannon+=1
			if enemy and v.get_meta("retired",false) and v.hp>0:
				# Angeschlagene Gegnerpanzer werden an ihrer Flagge geflickt und kommen wieder.
				v.hp=mini(100,v.hp+5)
				if v.hp>=90: v.set_meta("retired",false)
			if v.kind!="art" and v.inventory.mg<600: v.inventory.mg=mini(600,v.inventory.mg+30)
		for gun in f.guns.emplacements:
			if gun.side==(-1 if enemy else 1) and gun.hp>0 and gun.ammo<10 and flag_turn%2==0 and close.call(gun.position): gun.ammo+=1
		for s in f.squads:
			if s.enemy!=enemy or s.hp<=0 or f.is_vehicle_rider(s) or not close.call(s.pos): continue
			for id in s.ids:
				var man=f.groups.people[id]
				var bag=man.inventory
				if flag_turn%4==0 and man.has("bags"): man.bags=mini(f.works.full(man),man.bags+1)
				var full=400 if s.mg else 60
				if bag.ammo<full: bag.ammo=mini(full,bag.ammo+(40 if s.mg else 8))

func damage(p,amount,radius):
	for b in boxes:
		if b.node.position.distance_to(p)<=radius: b.hp-=amount

var clock=0.0
func tick(f,dt):
	clock=f.battle.time
	pulse-=dt
	for b in boxes.duplicate():
		transport(f,b)
		if b.enemy:
			b.node.visible=f.enemy_deployed and (f.reveal_map or f.vision.sees_ground(b.node.position,false))
			b.circle.visible=b.node.visible and not b.moving
		if f.front.enabled:
			# Der Kreis zeigt nur, wie weit die Kiste reicht: mit Alt oder kurz nach dem Absetzen.
			b.circle.visible=b.node.visible and not b.moving and (Input.is_key_pressed(KEY_ALT) or f.battle.time<b.get("fresh",0))
			b.label.visible=b.stock<CAPACITY or f.distance<45 or Input.is_key_pressed(KEY_ALT)
		if b.hp>0 and not b.moving and pulse<=0: serve(f,b)
		if b.stock<=0 or b.hp<=0:
			boxes.erase(b)
			b.node.queue_free()
			b.circle.queue_free()
	if pulse<=0: pulse=.5
	if f.battle.time>=flag_at:
		flag_at=f.battle.time+FLAG_PULSE
		flag_supply(f)
	if f.battle.time>=check_at:
		check_at=f.battle.time+1
		for enemy in [false,true]: courier(f,enemy)

func demand(f,enemy):
	var side=-1 if enemy else 1
	for gun in f.guns.emplacements:
		if gun.hp>0 and gun.side==side and gun.ammo==0: return gun.position
	for v in f.vehicles:
		if v.owner==side and v.hp>0 and v.dry():
			return v.hull.to_global(Vector3(0,0,4))
	for s in f.squads:
		if s.enemy!=enemy or s.hp<=0 or f.is_vehicle_rider(s) or s.get("runner",false): continue
		if s.ids.all(func(id): return f.groups.people[id].inventory.ammo==0): return s.pos
	return null

func courier(f,enemy):
	if enemy and not f.enemy_deployed:
		deliveries.erase(enemy)
		helpers.erase(enemy)
		return
	if deliveries.has(enemy):
		var job=deliveries[enemy]
		var b=job.box
		var teams=job.teams
		if not boxes.has(b) or b.ids.size()!=2 or teams.any(func(s): return s.goal!=job.goals[teams.find(s)]) or f.battle.time>job.timeout:
			if boxes.has(b) and b.ids.size()==2: drop(b,b.node.position)
			deliveries.erase(enemy)
			return
		if not b.moving: return
		if b.node.position.distance_to(job.dest)<2.5:
			drop(b,job.dest)
			deliveries.erase(enemy)
			for team in teams: team.goal=job.home
			if not enemy: f.tell("Munition abgesetzt")
		elif not job.loaded:
			job.loaded=true
			for i in teams.size():
				var offset=Vector3.RIGHT*(1.2 if teams.size()==1 else i*1.6-.8)
				teams[i].goal=job.dest+offset
				job.goals[i]=teams[i].goal
		return
	var dest=demand(f,enemy)
	if dest==null: return
	var home=f.front.factory+Vector3.LEFT*8 if enemy else f.headquarters_ramp()
	var source=null
	for b in boxes:
		if b.enemy!=enemy or not b.ids.is_empty() or b.tank!=null or b.stock<20: continue
		if b.node.position.distance_to(home)<18:
			source=b
			break
	if source==null and enemy and enemy_stock>0 and f.front.plant.solid:
		source=create(f,home,true)
		enemy_stock-=1
	if source==null: return
	if helpers.has(enemy) and not f.squads.has(helpers[enemy]): helpers.erase(enemy)
	if not helpers.has(enemy):
		if not enemy and not f.docked(): return
		f.spawn("Nachschub",home,2,enemy,false)
		helpers[enemy]=f.squads.back()
		helpers[enemy].origin=0
		helpers[enemy].runner=true
		runner_ids[enemy]=helpers[enemy].ids.duplicate()
	var ids=runner_ids[enemy]
	var teams=[]
	for id in ids:
		var team=f.groups.find_unit(id)
		if team.is_empty() or team.stress>.1 or carrying(id) or f.rescue.jobs.has(id): return
		if not enemy and f.groups.chosen.has(id): return
		if f.busy(team) and not f.is_vehicle_rider(team): return
		if not teams.has(team): teams.append(team)
	var goals=[]
	for i in teams.size():
		var team=teams[i]
		if f.is_vehicle_rider(team): f.riding_vehicle(team).deck.dismount(team.ids)
		team.posts.clear()
		team.line=-1
		team.follow.clear()
		team.goal=source.node.position+Vector3.RIGHT*(1.2 if teams.size()==1 else i*1.6-.8)
		goals.append(team.goal)
	source.ids=ids.duplicate()
	deliveries[enemy]={"teams":teams,"box":source,"home":home,"dest":f.roads.world(f.roads.free_cell(dest)),"goals":goals,"loaded":false,"timeout":f.battle.time+150+f.front.more}
	if not enemy: f.tell("Munitionsboten unterwegs")
