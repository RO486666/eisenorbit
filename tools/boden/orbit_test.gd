extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var ui=f.cockpit
	f.select(2)
	f.paused=true
	ui.update_cards()
	assert(ui.pause_button.tooltip_text=="Fortsetzen" and ui.top_menu.get_child(1).tooltip_text=="Zur Fregatte")
	ui.toggle()
	ui.ranges_button.pressed.emit()
	assert(not ui.show_ranges and ui.range_profiles()[0].reach==45)
	ui.fog_button.pressed.emit()
	assert(f.reveal_map and ui.reveal_button.text.ends_with("AN") and not ui.show_ranges)
	ui.fog_button.pressed.emit()
	ui.toggle()
	ui.ranges_button.pressed.emit()
	assert(ui.show_ranges and not f.reveal_map)
	print(f.buildings.size()," houses ",f.front.lanes.size()," lanes")
	for town in f.front.towns:
		assert(f.front.lanes.any(func(e): return e[0]==town))
	assert(f.buildings.size()>20 and f.front.lanes.size()>=4)
	f.supplies=0
	f.fight(.1)
	assert(f.docked())
	f.paused=false
	f.stockroom.stock(f.headquarters).ammo=0
	f.fight(.1)
	assert(not f.docked() and not f.stockroom.stores().has(f.headquarters))
	f.orbit(5)
	assert(not f.shuttle.visible and not f.headquarters.visible)
	f.orbit(28)
	assert(f.shuttle.visible and not f.docked())
	f.orbit(3)
	assert(f.docked() and f.supplies>=300 and f.headquarters.visible)
	assert(f.stockroom.stock(f.headquarters).ammo==2400)
	print("ORBIT OK")
	quit()
