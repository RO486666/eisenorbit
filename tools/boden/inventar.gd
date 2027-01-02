extends RefCounted

const LABELS={"ammo":"Gewehrmunition","grenades":"Handgranaten","smoke":"Rauchgranaten","incendiary":"Brandgranaten","bandages":"Verbände","kits":"Reparatursets","sandbags":"Sandsäcke","mines":"Minen","cannon":"Panzermunition","mg":"Panzer-MG","artillery":"Artillerie","rockets":"Raketen"}
var field
var drops={}
var item="grenades"

func loadout(team):
	var role=team.title
	return {
		"ammo":400 if team.get("mg",false) else (120 if role=="Schützen" else 60),
		"grenades":2 if role=="Schützen" else (1 if field.sandbox.enabled or role=="Aufklärer" else 0),
		"smoke":1,"incendiary":1,
		"bandages":6 if role=="Sanitäter" else 1,
		"kits":1 if role=="Pioniere" else 0,
		"sandbags":1 if team.get("mg",false) else 0,
		"mines":3 if role=="Pioniere" else 0,
		"rockets":4 if role=="Panzerjäger" else 0,
	}

func selected():
	var carriers=[]
	if field.selected==2:
		if field.armor.owner==1 and field.armor.hp>0:
			carriers.append({"inventory":field.armor.inventory,"pos":field.armor.hull.position})
	else:
		for id in field.groups.chosen:
			var person=field.groups.people[id]
			if person.hp>0: carriers.append(person)
	return carriers

func total(key):
	var count=0
	for carrier in selected(): count+=carrier.inventory.get(key,0)
	return count

const DEPOT_CAPACITY={"ammo":360,"grenades":8,"smoke":8,"incendiary":8,"bandages":12,"kits":4,"sandbags":4,"mines":12,"cannon":12,"mg":360,"artillery":3,"rockets":8}
const FRIGATE_STOCK={"ammo":2400,"grenades":32,"smoke":32,"incendiary":32,"bandages":36,"kits":12,"sandbags":10,"mines":24,"cannon":40,"mg":1800,"artillery":12,"rockets":24}

func stores():
	var result=field.depots.duplicate()
	if field.docked() and is_instance_valid(field.headquarters): result.append(field.headquarters)
	return result

func stock(store):
	if not store.has_meta("inventory"):
		store.set_meta("inventory",FRIGATE_STOCK.duplicate() if store==field.headquarters else {})
	return store.get_meta("inventory")

func store_at(position, pixel):
	for depot in field.depots:
		if position.distance_to(depot.position)<=2.7: return depot
	var ship=field.headquarters
	if not field.docked() or not is_instance_valid(ship): return null
	if field.front.enabled:
		# Der ganze Rumpf ist anklickbar.
		var origin=ship.to_local(field.cam.project_ray_origin(pixel))
		var far=ship.to_local(field.cam.project_ray_origin(pixel)+field.cam.project_ray_normal(pixel)*400)
		return ship if AABB(Vector3(-6.2,.6,-25),Vector3(12.4,6,34)).intersects_segment(origin,far)!=null or AABB(Vector3(-2.9,0,9),Vector3(5.8,1.5,6.2)).intersects_segment(origin,far)!=null else null
	var local=ship.to_local(position)
	if absf(local.x)<=2.65 and local.z>=-5.6 and local.z<=7.4: return ship
	var ray=field.cam.project_ray_normal(pixel)
	if absf(ray.y)>.001:
		var hull=ship.to_local(position+ray*(2.3/ray.y))
		if absf(hull.x)<=2.5 and absf(hull.z)<=5.6: return ship
	return null

func drop(person, position):
	if not person.inventory.values().any(func(count): return count>0): return
	var marker=field.ring(.55,field.GOLD)
	marker.position=position+Vector3.UP*.13
	marker.set_meta("enemy",person.enemy)
	marker.visible=not person.enemy or field.vision.sees_ground(position,false)
	drops[marker]=person.inventory
	person.inventory={}

func interact(position, pixel):
	var mode=field.mode
	var kind=item
	var carriers=selected()
	var store=store_at(position,pixel)
	if store!=null and mode!="Geben":
		var stores_inventory=stock(store)
		var receive=mode=="Entnehmen"
		var central=store==field.headquarters
		var distance_limit=(21.0 if field.front.enabled else 10.0) if central else 9.0
		var room=DEPOT_CAPACITY[item]-stores_inventory.get(item,0) if not central and not receive else 2147483647
		if room<=0: return field.tell("Lager voll   •   "+LABELS[item])
		for carrier in carriers:
			if carrier.pos.distance_to(store.position)>distance_limit: continue
			if transfer(stores_inventory if receive else carrier.inventory,carrier.inventory if receive else stores_inventory,room):
				return finish("Fregatte" if central else "Außenlager")
		if receive and stores_inventory.get(item,0)==0: return field.tell("Kein Bestand   •   "+LABELS[item])
		return field.tell("Kein Transfer möglich   /   Bestand und Entfernung prüfen")
	for marker in drops.keys():
		if position.distance_to(marker.position)>1.2 or mode!="Entnehmen": continue
		for carrier in carriers:
			if carrier.pos.distance_to(marker.position)>3.5: continue
			if not transfer(drops[marker],carrier.inventory): continue
			if not drops[marker].values().any(func(count): return count>0):
				drops.erase(marker)
				marker.queue_free()
			return finish("Aufgehoben")
		return field.tell("Zum Fundstück gehen und Bestand prüfen")
	if mode=="Geben":
		var hit=field.soldier_at(pixel)
		if not hit.is_empty():
			var recipient=field.groups.people[hit[0].ids[hit[1]]]
			for carrier in carriers:
				if is_same(carrier.inventory,recipient.inventory) or carrier.pos.distance_to(recipient.pos)>3.5: continue
				if transfer(carrier.inventory,recipient.inventory): return finish(recipient.role)
	field.tell("Kein Ziel für %s in Reichweite" % LABELS[kind])

func transfer(source, destination, room=2147483647):
	var pack=30 if item in ["ammo","mg"] else 1
	var count=mini(room,mini(source.get(item,0),pack))
	if count<=0 or is_same(source,destination): return false
	source[item]-=count
	destination[item]=destination.get(item,0)+count
	return true

func finish(target):
	field.mode=""
	field.tell("%s   •   %s" % [LABELS[item],target])
