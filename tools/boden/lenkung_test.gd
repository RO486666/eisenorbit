extends SceneTree
# Selbst steuern: fahren, drehen, zielen, feuern und wieder abgeben.

func _initialize(): call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var v=f.vehicles.filter(func(o): return o.owner==1 and o.kind=="panzer")[0]
	f.select_vehicle(v)
	f.pilot.toggle()
	assert(f.pilot.vehicle==v)
	var start=v.hull.position
	var yaw=v.hull.rotation.y
	f.pilot.throttle=1
	for i in 60: f.fight(.05)
	var way=v.hull.position-start
	assert(way.length()>4 and way.normalized().dot(-v.hull.basis.z)>.95)
	f.pilot.throttle=0
	f.pilot.steer=1
	for i in 30: f.fight(.05)
	assert(absf(angle_difference(yaw,v.hull.rotation.y))>.3)
	f.pilot.steer=0
	for i in 40: f.fight(.05)
	# Der Schuss geht dorthin, wo die Maus zeigt.
	var p=v.hull.position+Vector3(0,0,24)
	f.pilot.aim=p
	f.pilot.shell="HE"
	var shells=v.inventory.cannon
	f.pilot.fire=true
	for i in 260: f.fight(.05)
	assert(v.inventory.cannon<shells)
	f.pilot.fire=false
	var belt=v.inventory.mg
	f.pilot.rattle=true
	for i in 30: f.fight(.05)
	assert(v.inventory.mg<belt)
	f.pilot.rattle=false
	# Kamera und Anzeige laufen mit.
	f.pilot.step(.1)
	assert(f.pilot.panel.visible and f.pilot.info.text.contains("Kampfpanzer"))
	f.refresh()
	f.pilot.toggle()
	assert(not f.pilot.active() and not f.pilot.panel.visible)
	# Flakpanzer und Haubitze
	for kind in ["flak","apc"]:
		var o=f.spawn_vehicle(v.hull.position+Vector3(14,0,0),1,Color.WHITE,kind)
		f.select_vehicle(o)
		f.pilot.toggle()
		f.pilot.aim=o.hull.position+Vector3(0,0,15)
		f.pilot.fire=true
		var ammo=o.inventory.mg
		for i in 80: f.fight(.05)
		assert(o.inventory.mg<ammo)
		f.pilot.leave()
		o.hull.position+=Vector3(0,0,12)
	# Geschütz
	var team=f.squads.filter(func(s): return not s.enemy and s.ids.size()>3)[0]
	var gun=f.guns.create(team.members[0].lerp(team.members[1],.5)+Vector3(0,0,-2.2))
	gun.crew=team.ids.slice(0,2)
	gun.side=1
	f.selected=0
	f.groups.choose(team.ids)
	for i in 5: f.fight(.05)
	f.pilot.toggle()
	assert(is_same(f.pilot.gun,gun))
	f.pilot.aim=gun.position+Vector3(-20,0,0)
	f.pilot.fire=true
	for i in 200: f.fight(.05)
	assert(gun.ammo<10)
	f.pilot.leave()
	print("LENKUNG OK")
	quit()
