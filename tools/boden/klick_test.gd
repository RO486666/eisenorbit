extends SceneTree
## Klickt mit echten Mausereignissen auf jeden sichtbaren Knopf: Liegt etwas darüber, kommt der Klick nicht an.

var blocked=[]
var tried=0

func _initialize(): call_deferred("run")

func click(p):
	for k in 3:
		var e=InputEventMouseMotion.new() if k==0 else InputEventMouseButton.new()
		e.position=p
		e.global_position=p
		if k>0:
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=k==1
		root.push_input(e,true)

func reach(f,where,buttons):
	# Nur hinfahren, nicht drücken: Der Knopf unter dem Zeiger muss der gesuchte sein.
	for b in buttons:
		if not b.is_visible_in_tree() or b.size.x<4: continue
		var p=b.get_global_rect().get_center()
		if not f.cockpit.get_global_rect().has_point(p): continue
		var e=InputEventMouseMotion.new()
		e.position=p
		e.global_position=p
		root.push_input(e,true)
		await process_frame
		tried+=1
		if root.gui_get_hovered_control()!=b: blocked.append("%s: %s verdeckt von %s"%[where,b.text if b.text!="" else b.tooltip_text,root.gui_get_hovered_control()])

func run():
	set_meta("gelandet",true)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	f.set_process(false)
	if f.cinema!=null: f.cinema.finish()
	var ui=f.cockpit
	var commands=ui.command_buttons.values()
	f.select(2)
	f.armor=f.primary_armor
	f.ship.cancel()
	ui.update_cards()
	await process_frame
	await reach(f,"Panzer",commands)
	await click(ui.command_buttons.HE.get_global_rect().get_center())
	assert(f.armor.chamber=="HE" and f.mode=="Kanone")
	# Ohne Knopf: Ein Ziel dicht hinter dem Heck fährt er rückwärts an, eines vorn vorwärts.
	assert(not ui.command_buttons.reverse.visible)
	f.armor.drive_to(f.armor.hull.to_global(Vector3(0,0,10)))
	assert(f.armor.reverse)
	f.armor.drive_to(f.armor.hull.to_global(Vector3(0,0,-10)))
	assert(not f.armor.reverse)
	for i in [0,1,3]:
		f.select(i)
		ui.update_cards()
		await process_frame
		await reach(f,"Trupp %d"%i,commands)
	f.select(0)
	ui.update_cards()
	ui.toggle_inventory()
	ui.refresh_inventory()
	await process_frame
	await reach(f,"Inventar",ui.slots+ui.inventory_actions)
	ui.toggle_inventory()
	await reach(f,"Kopfleiste",ui.top_menu.find_children("*","Button",true,false))
	await reach(f,"Trupps",ui.cards.slice(0,4))
	f.flight=0
	ui.focus_ship()
	ui.refresh_inventory()
	await process_frame
	await process_frame
	await reach(f,"Schiff",ui.request_panel.find_children("*","Button",true,false))
	for line in blocked: print(line)
	assert(blocked.is_empty() and tried>50)
	print("KLICK OK · %d Knöpfe"%tried)
	quit()
