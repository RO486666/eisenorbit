extends SceneTree

func _initialize():
	call_deferred("run")

func visible_ids(cockpit):
	var result=[]
	for id in cockpit.command_buttons:
		if cockpit.command_buttons[id].is_visible_in_tree(): result.append(id)
	return result

func run():
	set_meta("legacy_scenes",true)
	var field=load("res://gefecht.tscn").instantiate()
	root.add_child(field)
	field.set_process(false)
	await process_frame
	var ui=field.cockpit
	field.select(0)
	ui.update_cards()
	ui.command_buttons.auto.pressed.emit()
	assert(field.groups.chosen.all(func(id): return field.groups.people[id].rapid))
	ui.command_buttons.auto.pressed.emit()
	var rifles=visible_ids(ui)
	assert(rifles.has("grenade") and rifles.has("crouch") and rifles.has("bandage") and rifles.has("group"))
	for id in ["nest","trench","mine","depot","medic","cannon","tank_mg"]: assert(not rifles.has(id))
	ui.command_buttons.crouch.pressed.emit()
	ui.update_cards()
	assert(ui.command_buttons.crouch.tooltip_text=="Aufstehen")
	assert(not ui.inventory_panel.visible)
	ui.inventory_panel.show()
	ui.update_cards()
	assert(ui.inventory_text.text.contains("Gewehrmunition"))
	field.select(1)
	ui.update_cards()
	var mg=visible_ids(ui)
	assert(mg.has("nest") and not mg.has("grenade") and not mg.has("trench"))
	field.select(3)
	ui.update_cards()
	var engineer=visible_ids(ui)
	for id in ["trench","mine","tank_mine","depot","repair"]: assert(engineer.has(id))
	assert(not engineer.has("nest") and not engineer.has("cannon"))
	ui.command_buttons.repair.pressed.emit()
	assert(field.mode=="Reparieren")
	field.groups.choose(field.squads[3].ids)
	ui.update_cards()
	assert(visible_ids(ui).has("medic"))
	assert(not visible_ids(ui).has("trench"))
	var mixed=[field.squads[0].ids[0],field.squads[1].ids[0],field.squads[3].ids[0],field.engineer.ids[0]]
	field.groups.choose(mixed)
	field.notice_time=0
	ui.update_cards()
	for id in ["grenade","nest","medic","trench"]: assert(visible_ids(ui).has(id))
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://bedienung.png")
	field.select(2)
	ui.update_cards()
	field.armor.hp=73
	field.armor.track=true
	field.refresh()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://schaden.png")
	assert(not ui.command_buttons.service.disabled)
	field.armor.hp=100
	field.armor.track=false
	var tank=visible_ids(ui)
	assert(tank.has("cannon") and tank.has("hatch") and tank.has("tank_mg"))
	for id in ["crouch","fire","nest","grenade","mine","medic"]: assert(not tank.has(id))
	ui.command_buttons.tank_mg.pressed.emit()
	ui.update_cards()
	assert(field.armor.mg_hold_fire and ui.command_buttons.tank_mg.text=="MG Feuer frei")
	var ammo=field.armor.inventory.mg
	var target=field.tank.position+Vector3.BACK*14
	field.spawn("Test",target,1,true,false)
	field.vision.update()
	field.armor.reload_time=0
	field.armor.tick(.1)
	assert(field.armor.inventory.mg==ammo)
	ui.command_buttons.tank_mg.pressed.emit()
	field.armor.reload_time=0
	field.armor.tick(.1)
	assert(field.armor.inventory.mg==ammo-6)
	field.select(0)
	field.groups.choose([])
	ui.update_cards()
	assert(visible_ids(ui).is_empty())
	assert(not ui.test_panel.visible and not field.enemy_button.is_visible_in_tree())
	ui.toggle()
	assert(ui.test_panel.visible and field.enemy_button.is_visible_in_tree() and field.map_controls.is_visible_in_tree())
	ui.toggle()
	print("BEDIENUNG OK")
	quit()
