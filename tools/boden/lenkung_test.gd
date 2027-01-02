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
	assert(f.pilot.panel.visible and f.pilot.title()=="Kampfpanzer")
	# Die Kamera bleibt am Panzer, auch beim Zoomen, und dreht sich nicht von allein.
	var facing=f.yaw
	for i in 30:
		f.pilot.steer=1
		f.fight(.05)
		f.pilot.step(.05)
		f.pilot.follow()
		assert(Vector2(f.focus.x-v.hull.position.x,f.focus.z-v.hull.position.z).length()<.01)
	assert(is_equal_approx(f.yaw,facing))
	var wheel=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	var far=f.distance
	f.pilot.input(wheel)
	f.pilot.follow()
	assert(f.distance>far and absf(f.focus.x-v.hull.position.x)<.01)
	# Panzeransicht und zurück
	f.pilot.look(true)
	f.pilot.follow()
	assert(f.distance<18 and f.pilot.sight)
	f.pilot.step(.05)
	assert(f.pilot.aim.distance_to(v.hull.position)<=f.pilot.reach()+.1)
	f.pilot.look(false)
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
