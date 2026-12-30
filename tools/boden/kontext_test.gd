extends SceneTree
var f
func _initialize():
	call_deferred("run")

func right_click(point):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	event.pressed=true
	event.position=f.cam.unproject_position(point)
	f._unhandled_input(event)

func run():
	set_meta("legacy_scenes",true)
	f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var a=f.armor
	var p=f.tank.position
	f.select(2)
	a.hatch.pressed.emit()
	var old=a.personnel.ids.duplicate()
	f.select(0)
	var ids=f.groups.chosen.slice(0,3)
	f.groups.hurt(f.squads[0],0,15)
	right_click(p)
	assert(a.boarding)
	for i in 600: f._process(.02)
	assert(a.owner==1 and a.aboard==ids and f.squads[0].ids.size()==5)
	for id in old: assert(f.groups.ids().has(id))
	a.hit(p+Vector3.RIGHT*10,85)
	f.select(3)
	right_click(p)
	assert(a.repairing)
	for i in 800: f._process(.02)
	assert(a.hp==100 and a.inventory.kits==2)
	a.hatch.pressed.emit()
	assert(a.personnel.ids==ids and a.personnel.hp==285)
	var depot=Node3D.new()
	f.add_child(depot)
	depot.set_meta("inventory",{"grenades":16})
	depot.position=Vector3(0,0,15)
	f.depots.append(depot)
	for id in a.personnel.ids: f.groups.people[id].inventory.grenades=0
	right_click(depot.position)
	for i in 1000: f._process(.02)
	assert(a.personnel.hp==300)
	f.stockroom.item="grenades"
	f.command("Entnehmen")
	f.stockroom.interact(depot.position,Vector2.ZERO)
	assert(f.stockroom.total("grenades")==1)
	print("KONTEXT OK")
	quit()
