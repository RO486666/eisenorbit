extends RefCounted

const LABELS={"ammo":"Gewehrmunition","grenades":"Handgranaten","bandages":"Verbände","kits":"Reparatursets","sandbags":"Sandsäcke","mines":"Minen","cannon":"Panzermunition","mg":"Panzer-MG","artillery":"Artillerie"}
var field
var drops={}
var item="grenades"

func loadout(team):
	var role=team.title
	return {
		"ammo":400 if team.get("mg",false) else (120 if role=="Schützen" else 60),
		"grenades":2 if role=="Schützen" else 0,
		"bandages":1,
		"kits":1 if role=="Pioniere" else 0,
		"sandbags":1 if team.get("mg",false) else 0,
		"mines":3 if role=="Pioniere" else 0,
	}

func selected():
	var carriers=[]
	if field.selected==2:
		if field.armor.owner==1 and field.armor.hp>0:
			carriers.append({"inventory":field.armor.inventory,"pos":field.tank.position})
	else:
		for id in field.groups.chosen:
			var person=field.groups.people[id]
			if person.hp>0: carriers.append(person)
	return carriers

func total(key):
	var count=0
	for carrier in selected(): count+=carrier.inventory.get(key,0)
	return count

func stock(depot):
	if not depot.has_meta("inventory"):
		depot.set_meta("inventory",{"ammo":1200,"grenades":16,"bandages":16,"kits":6,"cannon":30,"mg":1200,"artillery":6})
	return depot.get_meta("inventory")

func drop(person, position):
	if not person.inventory.values().any(func(count): return count>0): return
	var marker=field.ring(.55,field.GOLD)
	marker.position=position+Vector3.UP*.13
	drops[marker]=person.inventory
	person.inventory={}

func interact(position, pixel):
	var mode=field.mode
	var kind=item
	var carriers=selected()
	for depot in field.depots:
		if position.distance_to(depot.position)>2.7: continue
		if mode=="Geben": break
		for carrier in carriers:
			if carrier.pos.distance_to(depot.position)>9: continue
			var receive=mode=="Entnehmen"
			if transfer(stock(depot) if receive else carrier.inventory,carrier.inventory if receive else stock(depot)):
				return finish("Lager")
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

func transfer(source, destination):
	var count=mini(source.get(item,0),30 if item in ["ammo","mg"] else 1)
	if count<=0 or is_same(source,destination): return false
	source[item]-=count
	destination[item]=destination.get(item,0)+count
	return true

func finish(target):
	field.mode=""
	field.tell("%s   •   %s" % [LABELS[item],target])
