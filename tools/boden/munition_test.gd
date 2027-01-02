extends SceneTree
## An der eigenen Flagge wird nachgeladen, sonst nirgends, und der leere Gegner zieht sich dorthin zurück.

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	if not f.enemy_deployed: f.toggle_enemies()
	var supply=f.logistics
	f.sectors[0].owner=1
	var mine=f.vehicles.filter(func(v): return v.owner==1 and v.kind=="panzer")[0]
	mine.inventory=mine.inventory.duplicate()
	mine.inventory.cannon=0
	assert(mine.dry())
	mine.hull.position=f.sectors[0].pos+Vector3(40,0,0)
	supply.flag_supply(f)
	assert(mine.dry())
	mine.hull.position=f.sectors[1].pos+Vector3(6,0,0)
	supply.flag_supply(f)
	assert(mine.dry())
	mine.hull.position=f.sectors[0].pos+Vector3(6,0,0)
	for i in 3: supply.flag_supply(f)
	assert(mine.inventory.cannon==3)
	for i in 60: supply.flag_supply(f)
	assert(mine.inventory.cannon==20 and mine.inventory.mg<=600)
	# Artillerie halb so schnell, Gewehre bis zur vollen Tasche.
	var art=f.vehicles.filter(func(v): return v.owner<0 and v.kind=="art")[0]
	art.inventory.cannon=0
	art.hull.position=f.front.factory+Vector3(-12,0,6)
	for i in 8: supply.flag_supply(f)
	assert(art.inventory.cannon==4)
	var team=f.squads.filter(func(s): return not s.enemy and not s.mg and not s.ids.is_empty() and not f.is_vehicle_rider(s))[0]
	team.pos=f.sectors[0].pos
	f.groups.people[team.ids[0]].inventory.ammo=0
	for i in 20: supply.flag_supply(f)
	assert(f.groups.people[team.ids[0]].inventory.ammo==60)
	# Ein leerer Gegnerpanzer fährt zu seiner nächsten Flagge.
	var foe=f.vehicles.filter(func(v): return v.owner<0 and v.kind=="panzer")[0]
	foe.inventory.cannon=0
	foe.hull.position=f.drive_grid.world(f.drive_grid.closest_free(Vector3(30,0,0)))
	foe.goal=foe.hull.position
	f.defense.reposition(f,foe) if f.get("defense")!=null else f.front.defense.reposition(f,foe)
	var home=supply.nearest_source(f,foe.hull.position,true)
	assert(foe.goal.distance_to(home)<supply.FLAG_REACH)
	# Obergrenze: Beim zwölften Fahrzeug ist Schluss, Soldaten gehen weiter.
	var car=f.Units.LIST[9]
	f.supplies=99999
	while f.ship.strength()[0]<f.ship.MOST_VEHICLES: f.ship.waiting.append(car)
	assert(not f.ship.room(car) and f.ship.room(f.Units.LIST[0]))
	f.ship.waiting.clear()
	assert(f.ship.room(car))
	print("MUNITION OK")
	quit()
