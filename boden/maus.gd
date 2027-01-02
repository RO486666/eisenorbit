extends RefCounted
## Alles über den Mauszeiger: was liegt darunter, wie sieht er aus und was macht ein Klick.
## Linksklick auf Gegner, Kisten und das Schiff wirkt sofort, Rechtsklick geht, greift an und steigt ein.

const ICONS={
	"attack":["M16 3V11 M16 21V29 M3 16H11 M21 16H29 M16 6A10 10 0 1 1 15.99 6 M15 16H17","#ff5a4d",16,16],
	"far":["M16 3V11 M16 21V29 M3 16H11 M21 16H29 M16 6A10 10 0 1 1 15.99 6","#ffb54a",16,16],
	"enter":["M16 3V19 M9 13L16 20L23 13 M5 18V28H27V18","#69d8ff",16,16],
	"leave":["M16 21V4 M9 11L16 4L23 11 M5 18V28H27V18","#69d8ff",16,16],
	"repair":["M5 27L17 15Q13 5 23 4L19 11L23 14L29 10Q29 20 19 19L9 30Z","#62e3a7",8,26],
	"cover":["M16 3L27 8V16Q26 25 16 30Q6 25 5 16V8Z M11 16H21","#69d8ff",16,16],
	"heal":["M12 4H20V12H28V20H20V28H12V20H4V12H12Z","#62e3a7",16,16],
	"hand":["M10 29L4 19L7 17L11 21V7L14 6L15 15V4H18V15L21 5L23 6V16L26 10L28 11L26 23L23 29Z","#ffdc6a",14,8],
	"move":["M6 8L16 17L26 8 M6 17L16 26L26 17","#62e3a7",16,26],
	"pick":["M5 3L24 17L15 18L20 28L16 30L11 20L5 26Z","#e8f6ff",5,3],
}
const PRIO={"attack":true,"far":true,"heal":true,"rescue":true,"carry":true}
var f
var images={}
var shape=""
var clock=0.0

func cursor(kind):
	kind={"rescue":"heal","carry":"hand","ship":"hand","gun":"hand"}.get(kind,kind)
	if kind==shape: return
	shape=kind
	if not images.has(kind):
		var icon=ICONS[kind]
		var image=Image.new()
		image.load_svg_from_string('<svg width="32" height="32" xmlns="http://www.w3.org/2000/svg"><g fill="none" stroke-linejoin="round" stroke-linecap="round"><path d="%s" stroke="#06111a" stroke-width="5.5"/><path d="%s" stroke="%s" stroke-width="2.3"/></g></svg>'%[icon[0],icon[0],icon[1]])
		images[kind]=ImageTexture.create_from_image(image)
	Input.set_custom_mouse_cursor(images[kind],Input.CURSOR_ARROW,Vector2(ICONS[kind][2],ICONS[kind][3]))

func chosen_teams():
	var teams=[]
	for id in f.groups.chosen:
		var team=f.groups.find_unit(id)
		if not team.is_empty() and not teams.any(func(t): return is_same(t,team)): teams.append(team)
	return teams

func enemy_team(point):
	for s in f.squads:
		if s.enemy and s.hp>0 and s.members.slice(0,s.ids.size()).has(point): return s
	return null

func under(pixel):
	# Was würde ein Klick hier tun?
	var tank=f.selected==2 and f.armor.owner==1 and f.armor.hp>0
	var men=f.selected!=2 and not f.groups.chosen.is_empty()
	var p=f.ground(pixel)
	var active=tank or men
	if f.mode!="": return {"kind":"attack" if f.mode in ["Granate","Rauch","Brand","Kanone","Artillerie"] else "hand","text":""}
	var store=f.stockroom.store_at(p,pixel) if p!=null else null
	var man=f.soldier_at(pixel)
	if active:
		var foe=f.enemy_at(pixel)
		var car=f.vehicle_at(pixel)
		if foe!=null: return aim({"team":enemy_team(foe),"point":foe},tank)
		if car!=null and car.owner<0 and car.hp>0: return aim({"vehicle":car,"point":car.hull.position},tank)
		if p!=null:
			for gun in f.guns.emplacements:
				if gun.hp>0 and gun.side<0 and gun.node.visible and gun.position.distance_to(p)<2.4: return aim({"gun":gun,"point":gun.position},tank)
			if f.front.hive!=null:
				var part=f.front.hive.at(p,.6)
				if part!=null: return aim({"point":part.p+part.p.direction_to(f.armor.hull.position if tank else f.groups.people[f.groups.chosen[0]].pos)*(part.r+.8),"text":"Brutmutter angreifen" if part.prop==f.front.plant else "Spore ausbrennen","brood":part.prop},tank)
			elif tank:
				for prop in f.sandbox.props:
					if prop==f.front.plant and prop.solid and prop.position.distance_to(p)<prop.radius+1: return aim({"point":prop.position,"text":f.front.volk.goal_name()+" beschießen"},tank)
	if not man.is_empty():
		var person=f.groups.people[man[0].ids[man[1]]]
		if men and person.hp<100 and f.groups.chosen.any(func(id): return id!=person.id and f.groups.people[id].role=="Sanitäter"): return {"kind":"heal","text":"Heilen","man":person.id}
		return {"kind":"pick","text":""}
	if store==f.headquarters: return {"kind":"ship","text":"Linksklick: Truppen anfordern"}
	if not active: return {"kind":"pick","text":""}
	if p==null: return {"kind":"pick","text":""}
	if men and f.groups.chosen.any(func(id): return f.groups.people[id].role=="Sanitäter"):
		for body in f.rescue.fallen:
			if not body.person.enemy and body.wounded and body.medic<0 and body.point.distance_to(p)<1.6: return {"kind":"rescue","text":"Verwundeten bergen","body":body}
	for box in f.logistics.boxes:
		if not box.enemy and not box.moving and box.tank==null and box.ids.is_empty() and box.node.position.distance_to(p)<1.5:
			if tank or f.groups.chosen.size()>=2: return {"kind":"carry","text":"Kiste mitnehmen","box":box}
	if tank: return {"kind":"move","text":""}
	var text=f.tank_hover_text(pixel)
	if text.is_empty(): return {"kind":"move","text":""}
	if "epar" in text: return {"kind":"repair","text":"Reparieren"}
	if "Absitzen" in text: return {"kind":"leave","text":"Absitzen"}
	if "itz" in text or "steig" in text or "Besatzung" in text: return {"kind":"enter","text":text}
	if "Geschütz" in text: return {"kind":"gun","text":"Geschütz besetzen"}
	return {"kind":"cover","text":text}

func aim(target,tank):
	var origin=f.armor.hull.position if tank else f.groups.people[f.groups.chosen[0]].pos
	var d=origin.distance_to(target.point)
	var reach=0.0
	if tank: reach=f.armor.spec.reach
	else:
		for team in chosen_teams(): reach=maxf(reach,f.Specials.ROCKET_RANGE if team.title=="Panzerjäger" and not target.has("team") else f.weapon_reach(team))
	target.kind="attack" if d<=reach else "far"
	target.text="%s · %d m"%[target.get("text","Angreifen"),d] if d<=reach else "Vorrücken und angreifen · %d m"%d
	return target

func click(pixel,right):
	# Gibt true zurück, wenn der Klick hier schon alles erledigt hat.
	var hit=under(pixel)
	if hit.kind=="ship" and not right:
		f.cockpit.focus_ship()
		return true
	if not PRIO.has(hit.kind): return false
	match hit.kind:
		"attack","far": attack(hit)
		"heal":
			f.mode="Kamerad heilen"
			f.abilities.target(f.ground(pixel),pixel)
			if f.mode!="": f.mode=""
		"rescue":
			f.rescue.patient=hit.body
			f.rescue.rescue(f,hit.body.point)
		"carry": f.logistics.command(f,hit.box)
	return true

func attack(hit):
	if f.selected==2:
		var v=f.armor
		if v.hull.position.distance_to(hit.point)>v.spec.reach and v.can_drive():
			v.hunt=hit
			clock=0
			return f.tell("Rückt vor und greift an")
		v.hunt=null
		return v.attack_order(hit.point,"HE" if not hit.has("vehicle") else "AT")
	var sent=false
	for team in chosen_teams():
		if f.busy(team) or hit.has("vehicle") and team.title!="Panzerjäger": continue
		team.attack=hit
		team.erase("barrage")
		team.rocket_target=hit.get("vehicle")
		for id in team.ids: f.groups.people[id].hold_fire=false
		sent=true
	clock=0
	f.tell("Greift an" if sent else "Dafür brauchst du Panzerjäger oder einen Panzer")

func drop(ids):
	# Ein neuer Laufbefehl beendet den Angriff.
	for id in ids:
		var team=f.groups.find_unit(id)
		if not team.is_empty():
			team.erase("attack")
			team.erase("rocket_target")
			team.erase("barrage")

func alive(hit):
	if hit.get("team")!=null: return hit.team.hp>0
	if hit.has("vehicle"): return hit.vehicle.hp>0
	if hit.has("gun"): return hit.gun.hp>0
	if hit.has("brood"): return hit.brood.solid
	return true

func place(hit):
	# Nur wissen, was die eigenen Leute sehen: sonst gilt der letzte bekannte Ort.
	if hit.get("team")!=null:
		var seen=f.vision.visible_members(hit.team,false)
		if not seen.is_empty(): hit.point=hit.team.members[seen[0]]
	elif hit.has("vehicle") and f.vision.sees_vehicle(hit.vehicle,false): hit.point=hit.vehicle.hull.position
	return hit.point

func tick(dt):
	clock-=dt
	if clock>0: return
	clock=.5
	for s in f.squads:
		if s.enemy or s.hp<=0 or not s.has("attack"): continue
		if not alive(s.attack) or f.busy(s):
			s.erase("attack")
			continue
		var p=place(s.attack)
		var d=s.pos.distance_to(p)
		var reach=(f.Specials.ROCKET_RANGE if s.attack.has("vehicle") else f.weapon_reach(s))*.86
		var clear=f.vision.clear(s.pos+Vector3.UP*1.3,p+Vector3.UP*1.2)
		if d<=reach and clear:
			if s.pos.distance_to(s.goal)>1: f.send(s,s.pos)
		elif d<4: s.erase("attack")
		elif s.goal.distance_to(p)>reach or s.pos.distance_to(s.goal)<1: f.send(s,f.roads.world(f.roads.free_cell(p.lerp(s.pos,clampf(reach*.85/d,0,.8)) if d>reach else s.pos.lerp(p,.35))))
	for v in f.vehicles:
		if v.hunt==null: continue
		if v.owner!=1 or v.hp<=0 or not alive(v.hunt):
			v.hunt=null
			continue
		var p=place(v.hunt)
		var d=v.hull.position.distance_to(p)
		if d<=v.spec.reach*.9:
			v.set_goal(v.hull.position)
			v.attack_order(p,"HE" if not v.hunt.has("vehicle") else "AT")
			v.hunt=null
		elif v.goal.distance_to(p)>v.spec.reach*.9: v.set_goal(f.drive_grid.world(f.drive_grid.closest_free(p.lerp(v.hull.position,v.spec.reach*.78/d))))
