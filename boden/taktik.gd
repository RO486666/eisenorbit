extends Control

var f
var list=GridContainer.new()
var cards=[]
var inventory_panel=PanelContainer.new()
var inventory_text=Label.new()
var inventory_picker=OptionButton.new()
var command_buttons={}
var utility=GridContainer.new()
var command_plate=Control.new()
var command_row: HFlowContainer
var top_menu=HBoxContainer.new()
var orbit_key
var test_panel=PanelContainer.new()
var left_rail=VBoxContainer.new()
var inventory_actions=[]
var platoon: Button
var reinforcement: Button
var inspect_ship=false
var ride_command: Button
var tank_hint=Label.new()
var reveal_button: Button
var ranges_button: Button
var fog_button: Button
var pause_button: Button
var show_ranges=true
var scroll=ScrollContainer.new()
var mini=Control.new()
var unit_area=Control.new()
var command_area=Control.new()
var request_panel=PanelContainer.new()
var request_cards=[]
var slots=[]
var vehicle_icons={}
var blue=Color("69d8ff")
var green=Color("62e3a7")
var dark=Color("09151fed")
var icons=[]
var role_icons={}


func portrait(tank,role="",kind="panzer"):
	var viewport=SubViewport.new()
	viewport.size=Vector2i(154,110)
	viewport.transparent_bg=true
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(viewport)
	var parts=f.front.volk.vehicle_look(kind) if tank else []
	var paint=null
	if tank and f.front.enabled and f.front.volk.own!="union":
		paint=StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo=true
		paint.roughness=.6
	var model=f.body(parts[0] if tank else f.role_meshes.get(role,f.troop_mesh))
	viewport.add_child(model)
	if tank:
		var head=f.body(parts[1])
		for part in [model,head]: if paint!=null: part.material_override=paint
		head.position.y=1.8
		viewport.add_child(head)
	var camera=Camera3D.new()
	viewport.add_child(camera)
	var center=Vector3.UP*(1.3 if tank else 1.24)
	camera.position=center+Vector3(1,.51,-1)*(8.3 if tank else 1.43)
	camera.fov=49
	camera.look_at(center)
	var light=DirectionalLight3D.new()
	viewport.add_child(light)
	light.rotation_degrees=Vector3(-39,145,0)
	light.light_energy=1.8
	return viewport.get_texture()

func setup(scene):
	f=scene
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(tank_hint)
	tank_hint.mouse_filter=MOUSE_FILTER_IGNORE
	tank_hint.add_theme_stylebox_override("normal",f.panel(dark,blue))
	tank_hint.add_theme_font_size_override("font_size",16)
	tank_hint.z_index=5
	tank_hint.hide()
	icons=[portrait(false),portrait(true)]
	for role in f.role_meshes:
		role_icons[role]=portrait(false,role)
	add_child(left_rail)
	left_rail.set_anchors_preset(PRESET_BOTTOM_LEFT)
	left_rail.grow_vertical=Control.GROW_DIRECTION_BEGIN
	left_rail.offset_left=12
	left_rail.offset_bottom=-142
	left_rail.offset_top=-142
	left_rail.custom_minimum_size.x=222
	left_rail.add_theme_constant_override("separation",8)
	left_rail.add_child(scroll)
	scroll.custom_minimum_size=Vector2(222,144)
	scroll.mouse_filter=Control.MOUSE_FILTER_PASS
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	list.columns=2
	add_child(mini)
	mini.clip_contents=true
	mini.size=Vector2(185,185)
	mini.set_anchors_preset(PRESET_TOP_LEFT)
	mini.set_offsets_preset(PRESET_TOP_LEFT,PRESET_MODE_KEEP_SIZE,12)
	mini.pivot_offset=Vector2.ZERO
	mini.scale=Vector2.ONE*.90
	mini.draw.connect(draw_map)
	mini.gui_input.connect(map_input)
	build_inventory()
	build_menu()
	build_commands()
	if f.front.enabled: build_front()
	f.primary_armor.bar.hide()
	f.primary_armor.status.hide()
	f.objective.hide()
	f.orders.hide()

const SLOT_GLYPHS={"ammo":"ammo","grenades":"grenade","smoke":"smoke","incendiary":"incendiary","bandages":"bandage","kits":"service","sandbags":"sacks","mines":"mine","cannon":"AT","mg":"tank_mg","artillery":"artillery","rockets":"rockets"}

func build_front():
	# Aufgeräumt: Trupps links oben, Karte rechts oben, Auswahl links unten, Befehle rechts unten.
	f.mouse.f=f
	for kind in f.Units.VEHICLES: vehicle_icons[kind]=portrait(true,"",kind)
	left_rail.set_anchors_preset(PRESET_TOP_LEFT)
	left_rail.grow_vertical=Control.GROW_DIRECTION_END
	left_rail.offset_left=12
	left_rail.offset_top=12
	for child in left_rail.get_children(): child.visible=child==scroll
	scroll.custom_minimum_size=Vector2(222,238)
	mini.set_anchors_preset(PRESET_TOP_RIGHT)
	mini.offset_left=-180
	mini.offset_right=5
	mini.offset_top=12
	mini.offset_bottom=197
	command_plate.mouse_filter=MOUSE_FILTER_IGNORE
	for area in [unit_area,command_area]:
		add_child(area)
		area.hide()
	unit_area.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	unit_area.tooltip_text="Anklicken öffnet das Inventar"
	unit_area.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index==1: toggle_inventory())
	move_child(unit_area,0)
	# Die Fläche fängt Klicks zwischen den Knöpfen ab und muss deshalb hinter ihnen liegen.
	command_area.reparent(f.hud,false)
	f.hud.move_child(command_area,command_plate.get_index())
	build_slots()
	build_requests()

func build_slots():
	inventory_panel.offset_left=12
	inventory_panel.offset_top=-180
	inventory_panel.offset_bottom=-180
	inventory_text.hide()
	inventory_picker.hide()
	var content=inventory_panel.get_child(0)
	var grid=GridContainer.new()
	grid.columns=4
	content.add_child(grid)
	content.move_child(grid,1)
	for key in f.stockroom.LABELS:
		var slot=f.action(grid,"0",func():
			f.stockroom.item=key
			refresh_inventory())
		style_command(slot)
		slot.custom_minimum_size=Vector2(66,56)
		slot.icon=command_icon(SLOT_GLYPHS[key])
		slot.add_theme_constant_override("icon_max_width",26)
		slot.tooltip_text=f.stockroom.LABELS[key]
		slot.set_meta("item",key)
		slots.append(slot)

func toggle_inventory():
	inventory_panel.visible=not inventory_panel.visible
	refresh_inventory()

func same_soldier(pixel):
	# Zweiter Klick auf den schon gewählten Soldaten öffnet sein Inventar, wie bei Men of War.
	if f.selected==2:
		return f.vehicle_at(pixel)==f.armor and f.armor.owner==1 and f.soldier_at(pixel).is_empty()
	var hit=f.soldier_at(pixel)
	return f.groups.chosen.size()==1 and not hit.is_empty() and hit[0].ids[hit[1]]==f.groups.chosen[0]

var request_title

func build_requests():
	add_child(request_panel)
	request_panel.hide()
	request_panel.add_theme_stylebox_override("panel",f.panel(dark,blue))
	var content=VBoxContainer.new()
	content.add_theme_constant_override("separation",8)
	request_panel.add_child(content)
	var head=HBoxContainer.new()
	content.add_child(head)
	var title=Label.new()
	title.text="FREGATTE  ·  TRUPPEN ANFORDERN"
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color",blue)
	title.add_theme_font_size_override("font_size",16)
	head.add_child(title)
	request_title=title
	var leave=f.action(head,"Schließen",func(): inspect_ship=false)
	leave.custom_minimum_size=Vector2(96,32)
	leave.add_theme_font_size_override("font_size",13)
	var grid=GridContainer.new()
	grid.columns=4
	content.add_child(grid)
	for entry in f.Units.LIST:
		var card=f.action(grid,"",f.ship.request.bind(entry))
		style_command(card)
		card.custom_minimum_size=Vector2(152,112)
		card.tooltip_text=entry.name+": "+entry.text
		var picture=TextureRect.new()
		card.add_child(picture)
		picture.texture=vehicle_icons[entry.vehicle] if entry.has("vehicle") else role_icons.get(entry.role,icons[0])
		# Erst schrumpfen erlauben, dann die Größe setzen, sonst verdeckt das Bild den Namen.
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.position=Vector2(2,-10) if entry.has("vehicle") else Vector2(24,2)
		picture.size=Vector2(148,92) if entry.has("vehicle") else Vector2(104,64)
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter=MOUSE_FILTER_IGNORE
		for row in [["%d × %s"%[entry.count,entry.name] if entry.get("count",1)>1 else entry.name,66,14,Color.WHITE],["%d Nachschub"%entry.cost,87,13,f.GOLD]]:
			var label=Label.new()
			card.add_child(label)
			label.text=row[0]
			label.position=Vector2(4,row[1])
			label.size=Vector2(144,20)
			label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size",row[2])
			label.add_theme_color_override("font_color",row[3])
			label.mouse_filter=MOUSE_FILTER_IGNORE
		request_cards.append([card,entry])
	var bottom=HBoxContainer.new()
	content.add_child(bottom)
	var away=f.action(bottom,"Rückzug",func(): pass)
	away.custom_minimum_size=Vector2(300,34)
	away.add_theme_font_size_override("font_size",13)
	away.tooltip_text="Alle laufen zur Fregatte und gehen an Bord. Du kannst warten, sofort abfliegen oder abbrechen."
	away.pressed.connect(func():
		inspect_ship=false
		f.front.withdraw(f))
	build_retreat()

var retreat_panel
var retreat_text
var retreat_bar
var retreat_go

func build_retreat():
	retreat_panel=PanelContainer.new()
	retreat_text=Label.new()
	retreat_bar=ProgressBar.new()
	add_child(retreat_panel)
	retreat_panel.add_theme_stylebox_override("panel",f.panel(dark,f.GOLD))
	var content=VBoxContainer.new()
	content.add_theme_constant_override("separation",8)
	retreat_panel.add_child(content)
	content.add_child(retreat_text)
	retreat_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	retreat_text.add_theme_font_size_override("font_size",18)
	retreat_text.add_theme_color_override("font_color",f.GOLD)
	content.add_child(retreat_bar)
	retreat_bar.show_percentage=false
	retreat_bar.custom_minimum_size=Vector2(440,8)
	retreat_bar.add_theme_stylebox_override("background",f.panel(Color("0d1a24"),Color("0d1a24")))
	retreat_bar.add_theme_stylebox_override("fill",f.panel(green,green))
	var row=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	content.add_child(row)
	for entry in [["Jetzt abfliegen",func(): f.front.retreat.depart()],["+30 s warten",func(): f.front.retreat.wait()],["Abbrechen",func(): f.front.retreat.cancel()]]:
		var b=f.action(row,entry[0],entry[1])
		b.custom_minimum_size=Vector2(150,40)
		b.add_theme_font_size_override("font_size",14)
		if retreat_go==null: retreat_go=b
	retreat_panel.hide()

func refresh_retreat():
	var r=f.front.retreat
	retreat_panel.visible=r!=null and not r.gone
	if not retreat_panel.visible: return
	var safe=r.inside().size()
	var out=r.count()
	retreat_text.text="RÜCKZUG   ·   Abflug in %d:%02d   ·   An Bord %d / %d"%[int(r.left)/60,int(r.left)%60,safe,safe+out]
	retreat_bar.max_value=maxi(1,safe+out)
	retreat_bar.value=safe
	retreat_go.tooltip_text="Alle sind an Bord" if out==0 else "%d Leute bleiben zurück"%out
	retreat_panel.reset_size()
	retreat_panel.position=Vector2((size.x-retreat_panel.size.x)*.5,74)

var rescue_button

func refresh_ship_call():
	if rescue_button==null:
		rescue_button=f.action(self,"",func(): f.ship.replace())
		rescue_button.set_anchors_preset(PRESET_CENTER_TOP)
		rescue_button.position=Vector2(size.x*.5-170,70)
		rescue_button.custom_minimum_size=Vector2(340,40)
	rescue_button.visible=f.ship.dead and not f.front.finished
	if not rescue_button.visible: return
	rescue_button.position.x=size.x*.5-170
	var left=f.ship.flak()
	rescue_button.text="Neue Fregatte rufen" if left==0 else "Keine Luftüberlegenheit · noch %d Flugabwehr"%left
	rescue_button.disabled=left>0

func refresh_requests():
	if f.front.enabled:
		refresh_ship_call()
		refresh_retreat()
	if inspect_ship and not f.docked(): inspect_ship=false
	request_panel.visible=inspect_ship
	if not inspect_ship: return
	var now=f.ship.strength()
	request_title.text="TRUPPEN ANFORDERN   ·   Fahrzeuge %d / %d   ·   Soldaten %d / %d"%[now[0],f.ship.MOST_VEHICLES,now[1],f.ship.MOST_MEN]
	for card in request_cards:
		card[0].disabled=f.supplies<card[1].cost or not f.ship.room(card[1])
		card[0].modulate=Color(1,1,1,.45) if card[0].disabled else Color.WHITE
	request_panel.reset_size()
	request_panel.position=Vector2((size.x-request_panel.size.x)*.5,74)

func refresh_slots():
	if not inventory_panel.visible: return
	var carriers=f.stockroom.selected()
	if carriers.is_empty():
		inventory_panel.hide()
		return
	for slot in slots:
		var key=slot.get_meta("item")
		var count=f.stockroom.total(key)
		slot.text=str(count)
		slot.visible=count>0 or key==f.stockroom.item
		slot.modulate=blue if key==f.stockroom.item else Color.WHITE
	inventory_panel.get_child(0).get_child(0).text="INVENTAR  ·  "+f.stockroom.LABELS[f.stockroom.item]
	inventory_panel.reset_size()
	inventory_panel.position=Vector2(12,size.y-180-inventory_panel.size.y)

func build_inventory():
	var toggle_inventory=f.action(left_rail,"Inventar öffnen",func():
		inventory_panel.visible=not inventory_panel.visible
		refresh_inventory())
	toggle_inventory.custom_minimum_size=Vector2(0,37)
	toggle_inventory.add_theme_font_size_override("font_size",15)
	inventory_panel.visibility_changed.connect(func():
		toggle_inventory.text="Inventar schließen" if inventory_panel.visible else "Inventar öffnen")
	add_child(inventory_panel)
	inventory_panel.set_anchors_preset(PRESET_BOTTOM_LEFT)
	inventory_panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
	inventory_panel.offset_left=242
	inventory_panel.offset_top=-149
	inventory_panel.offset_bottom=-149
	inventory_panel.add_theme_stylebox_override("panel",f.panel(dark,blue))
	var content=VBoxContainer.new()
	inventory_panel.add_child(content)
	var heading=Label.new()
	heading.text="INVENTAR"
	heading.add_theme_color_override("font_color",blue)
	heading.add_theme_font_size_override("font_size",13)
	content.add_child(heading)
	content.add_child(inventory_text)
	inventory_text.add_theme_font_size_override("font_size",14)
	var transfer=VBoxContainer.new()
	content.add_child(transfer)
	transfer.add_child(inventory_picker)
	var items=f.stockroom.LABELS.keys()
	for key in items: inventory_picker.add_item(f.stockroom.LABELS[key])
	inventory_picker.select(items.find(f.stockroom.item))
	inventory_picker.focus_mode=FOCUS_NONE
	inventory_picker.item_selected.connect(func(index): f.stockroom.item=items[index])
	var actions=HBoxContainer.new()
	transfer.add_child(actions)
	for order in ["Geben","Einlagern","Entnehmen"]:
		var button=f.action(actions,order,f.command.bind(order))
		button.custom_minimum_size=Vector2(0,32)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",13)
		inventory_actions.append(button)
	reinforcement=f.action(left_rail,"3 Schützen  ·  45 Nachschub",f.call_reinforcements)
	reinforcement.custom_minimum_size=Vector2(0,34)
	reinforcement.add_theme_font_size_override("font_size",14)
	reinforcement.hide()
	platoon=f.action(left_rail,"12 Soldaten · %d Nachschub"%f.PLATOON_COST,f.call_platoon)
	platoon.tooltip_text="6 Schützen, 3 MG, 1 Sanitäter, 2 Pioniere"
	platoon.custom_minimum_size=Vector2(0,34)
	platoon.add_theme_font_size_override("font_size",14)
	platoon.hide()
	inventory_panel.hide()

func toggle_fog():
	f.toggle_reveal()
	reveal_button.text="Alles sehen · AN" if f.reveal_map else "Alles sehen · AUS"
	if fog_button!=null: fog_button.modulate=f.GOLD if f.reveal_map else Color.WHITE

func build_menu():
	if f.front.enabled: top_menu=VBoxContainer.new()
	add_child(top_menu)
	top_menu.set_anchors_preset(PRESET_TOP_RIGHT)
	top_menu.grow_horizontal=GROW_DIRECTION_BEGIN
	top_menu.offset_right=-14
	top_menu.offset_left=-314
	top_menu.offset_top=17
	top_menu.offset_bottom=64
	if f.front.enabled:
		top_menu.offset_left=-362
		fog_button=f.action(top_menu,"Nebel · AN",toggle_fog)
		fog_button.custom_minimum_size=Vector2(88,45)
		fog_button.add_theme_font_size_override("font_size",12)
	var buttons=[
		f.action(top_menu,"Fregatte",func():
			focus_ship()
			if test_panel.visible: toggle()),
		f.action(top_menu,"Pause",f.pause_game),
		f.action(top_menu,"Testmenü",toggle)]
	pause_button=buttons[1]
	for button in buttons:
		button.custom_minimum_size=Vector2(80 if f.front.enabled else 92,45)
		button.add_theme_font_size_override("font_size",12)
	if f.front.enabled:
		top_menu.offset_left=-228
		top_menu.offset_right=-188
		top_menu.offset_top=12
		top_menu.add_theme_constant_override("separation",2)
		var glyphs=["eye","ship","pause","menu"]
		for i in 4:
			var b=top_menu.get_child(i)
			style_command(b)
			b.custom_minimum_size=Vector2(40,38)
			b.vertical_icon_alignment=VERTICAL_ALIGNMENT_CENTER
			b.icon=command_icon(glyphs[i])
			b.add_theme_constant_override("icon_max_width",24)
			b.tooltip_text=["Nebel an oder aus","Zur Fregatte","Pause","Menü"][i]
			b.text=""
	if f.front.enabled and f.embedded() and not get_tree().get_meta("einsatz",{}).get("nur_boden",false): orbit_button()
	add_child(test_panel)
	test_panel.set_anchors_preset(PRESET_TOP_RIGHT)
	test_panel.grow_horizontal=GROW_DIRECTION_BEGIN
	test_panel.offset_left=-360 if not f.front.enabled else -586
	test_panel.offset_right=-14 if not f.front.enabled else -240
	test_panel.offset_top=71
	test_panel.offset_bottom=71
	test_panel.add_theme_stylebox_override("panel",f.panel(dark,blue))
	var menu=VBoxContainer.new()
	test_panel.add_child(menu)
	var heading=Label.new()
	heading.text="CHEATS  /  TESTGELÄNDE" if f.sandbox.enabled else "TESTMENÜ"
	heading.add_theme_color_override("font_color",blue)
	menu.add_child(heading)
	f.map_controls.reparent(menu,false)
	for child in f.map_controls.get_children():
		child.custom_minimum_size=Vector2(72,34)
		child.add_theme_font_size_override("font_size",13)
	if f.sandbox.enabled:
		f.map_controls.hide()
		build_spawn_picker(menu)
		var cheats=GridContainer.new()
		cheats.columns=2
		menu.add_child(cheats)
		for entry in [["+ 1000 Nachschub","supply"],["Ausrüstung voll","stock"],["Kette sprengen","track"],["Verwundeter","hurt"],["Alles sehen · AUS","reveal"],["Reichweiten · AN","ranges"]]:
			var cheat=f.action(cheats,entry[0],run_cheat.bind(entry[1]))
			if entry[1]=="reveal": reveal_button=cheat
			if entry[1]=="ranges": ranges_button=cheat
			cheat.custom_minimum_size=Vector2(144,32)
			cheat.add_theme_font_size_override("font_size",12)
	for button in [f.enemy_button,f.enemy_faction_button]:
		button.reparent(menu,false)
		button.custom_minimum_size=Vector2(0,36)
		button.add_theme_font_size_override("font_size",12)
	var hit=f.action(menu,"Testtreffer",func():
		toggle()
		f.command("Testtreffer"))
	hit.custom_minimum_size=Vector2(0,36)
	hit.add_theme_font_size_override("font_size",15)
	if f.front.enabled:
		var aid=f.action(menu,"Hilfe · AN" if f.helper.on else "Hilfe · AUS",func(): pass)
		aid.pressed.connect(func(): aid.text=f.helper.toggle())
		aid.custom_minimum_size=Vector2(0,34)
		aid.add_theme_font_size_override("font_size",12)
		level_button(menu,Vector2(0,34),12)
		var book=f.action(menu,"Kompanie und Gedenktafel",func():
			toggle()
			show_company())
		book.custom_minimum_size=Vector2(0,34)
		book.add_theme_font_size_override("font_size",12)
		f.enemy_faction_button.hide()
	if f.front.enabled and not f.embedded():
		var versus=Label.new()
		versus.text="Neue Runde gegen"
		versus.add_theme_font_size_override("font_size",12)
		menu.add_child(versus)
		order_button(menu,Vector2(0,34),12)
		map_button(menu,Vector2(0,34),12)
		size_button(menu,Vector2(0,34),12)
		land_button(menu,Vector2(0,34),12)
		folk_buttons(menu,Vector2(0,34),12)
	for entry in [["Noch einmal landen",f.restart],["Zurück in den Orbit",f.go_home.emit]] if f.embedded() else [["Neu starten",f.restart],["Zum Startmenü",f.finger.home] if f.finger!=null else ["Spiel beenden",get_tree().quit]]:
		var button=f.action(menu,entry[0],entry[1])
		button.custom_minimum_size=Vector2(0,36)
		button.add_theme_font_size_override("font_size",12)
	if f.front.enabled: sort_menu(menu,heading,hit)
	test_panel.hide()

func bond():
	# Bei einem einzelnen Soldaten steht hier, zu wem er gehört.
	if f.groups.chosen.size()==1:
		var person=f.groups.people[f.groups.chosen[0]]
		if person.get("grief",-1.0)>f.battle.time: return "Trauert, kämpft verbissen"
		if f.groups.people.has(person.get("mate",-1)): return "Kamerad: "+f.groups.people[person.mate].get("name","")
	return "TRUPP  ·  %s: Inventar"%("Antippen" if f.finger!=null else "Klick")

func sort_menu(menu,heading,border):
	# Oben steht nur, was zur Runde gehört. Die Testwerkzeuge liegen hinter einem Knopf.
	var tools=VBoxContainer.new()
	var rounds=VBoxContainer.new()
	var split=border.get_index()
	var parts=menu.get_children()
	for i in parts.size():
		if parts[i]!=heading: parts[i].reparent(tools if i<=split else rounds,false)
	menu.add_child(rounds)
	var swap=f.action(menu,"Testgelände öffnen",func(): pass)
	swap.custom_minimum_size=Vector2(0,34)
	swap.add_theme_font_size_override("font_size",12)
	menu.add_child(tools)
	tools.hide()
	heading.text="MENÜ"
	swap.pressed.connect(func():
		tools.visible=not tools.visible
		rounds.visible=not tools.visible
		heading.text="TESTGELÄNDE" if tools.visible else "MENÜ"
		swap.text="Zurück zum Menü" if tools.visible else "Testgelände öffnen"
		test_panel.reset_size()
		# Rechte Kante bleibt neben der Knopfleiste.
		test_panel.position.x=size.x-240-test_panel.size.x)

func run_cheat(kind):
	match kind:
		"ranges":
			show_ranges=not show_ranges
			ranges_button.text="Reichweiten · AN" if show_ranges else "Reichweiten · AUS"
			mini.queue_redraw()
			queue_redraw()
		"reveal": toggle_fog()
		"supply": f.deposit_supply(1000)
		"stock":
			for s in f.squads:
				if s.enemy: continue
				for id in s.ids:
					var item=f.groups.people[id]
					var full=f.stockroom.loadout(s)
					for key in full: item.inventory[key]=maxi(item.inventory.get(key,0),full[key])
			for v in f.vehicles:
				if v.owner==1: v.inventory.merge({"mg":600,"cannon":20,"artillery":6,"kits":2},true)
		"track":
			var v=f.armor
			if v.hp<=0 or v.owner!=1: return f.tell("Eigenen Panzer wählen")
			v.track=true
			v.hp=mini(v.hp,73)
			v.set_goal(v.hull.position)
			f.select_vehicle(v)
		"hurt":
			var s=f.squads[0]
			if s.ids.is_empty(): return f.tell("Keine Schützen verfügbar")
			f.focus=s.members[0]+Vector3.UP
			f.groups.hurt(s,0,100)
	toggle()

func build_spawn_picker(menu):
	var picker=OptionButton.new()
	picker.focus_mode=FOCUS_NONE
	picker.add_theme_font_size_override("font_size",15)
	for label in f.sandbox.OBJECTS: picker.add_item(label)
	menu.add_child(picker)
	var row=HBoxContainer.new()
	menu.add_child(row)
	var count=SpinBox.new()
	count.min_value=1
	count.max_value=12
	count.value=1
	count.tooltip_text="Anzahl der ausgewählten Objekte oder Trupps"
	row.add_child(count)
	count.custom_minimum_size=Vector2(70,36)
	var button=f.action(row,"Auf Karte platzieren",func():
		toggle()
		f.sandbox.arm(picker.get_item_text(picker.selected),int(count.value)))
	button.custom_minimum_size=Vector2(0,36)
	button.add_theme_font_size_override("font_size",12)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL

	if f.front.enabled:
		var line=HBoxContainer.new()
		menu.add_child(line)
		for entry in [["Wetter wechseln",func(): f.weather.cycle()],["Karte sichern",func(): f.sandbox.Kit.save(f)],["Eigene Teile löschen",func(): f.sandbox.Kit.wipe(f)]]:
			var b=f.action(line,entry[0],entry[1])
			b.custom_minimum_size=Vector2(0,34)
			b.add_theme_font_size_override("font_size",11)
			b.size_flags_horizontal=SIZE_EXPAND_FILL
		f.action(menu,"Bei Fregatte spawnen",func():
			f.front.recruit(f,f.sandbox.OBJECTS[picker.get_item_text(picker.selected)],int(count.value))
			toggle())

func focus_ship():
	f.focus=f.headquarters.position+Vector3.UP
	inspect_ship=f.docked()
	if f.front.enabled: refresh_requests()

func build_commands():
	command_row=f.hud.get_node("Befehle")
	f.hud.add_child(command_plate)
	f.hud.move_child(command_plate,command_row.get_index())
	command_plate.set_anchors_preset(PRESET_BOTTOM_WIDE)
	command_row.item_rect_changed.connect(queue_redraw)
	command_row.z_index=1
	command_row.offset_left=390
	command_row.offset_right=-10
	command_row.offset_top=-68
	add_command("auto","Dauerfeuer",func(): f.barrage.begin() if f.front.enabled else f.rapid_fire(),"R")
	add_command("service","Reparatur",func():
		if f.armor.repairing or f.armor.inventory.kits==0: f.armor.repair()
		else: f.armor.toggle_crew()
	)
	add_command("crouch","Ducken",f.infantry_order.bind("crouched"),"C")
	add_command("cover","Deckung",f.command.bind("Deckung"))
	add_command("prone","Hinlegen",f.infantry_order.bind("prone"),"Z")
	add_command("fire","Feuer einstellen",f.infantry_order.bind("hold_fire"),"V")
	add_command("group","Gruppe bilden",f.groups.group,"U")
	add_command("split","Teilen",f.groups.group.bind(true),"I")
	add_command("bandage","Verbinden",f.abilities.self_heal)
	ride_command=add_command("ride","Aufsitzen",f.ride_selection)
	add_command("smoke","Rauch",f.command.bind("Rauch"))
	add_command("incendiary","Brand",f.command.bind("Brand"))
	add_command("rescue","Bergen",f.command.bind("Bergen"))
	add_command("grenade","Granate",f.command.bind("Granate"),"G")
	add_command("nest","MG-Nest",f.abilities.begin.bind("MG-Nest"))
	add_command("trench","Graben",f.dig,"E")
	add_command("sacks","Sandsäcke",func(): f.works.begin("Sandsäcke"),"B" if f.front.enabled else "")
	add_command("mine","Schützenmine",f.abilities.begin.bind("Schützenmine"))
	add_command("tank_mine","Panzermine",f.abilities.begin.bind("Panzermine"))
	add_command("depot","Lager bauen",f.depot_mode,"L")
	add_command("repair","Reparieren",f.command.bind("Reparieren"))
	add_command("medic","Kamerad heilen",f.abilities.begin.bind("Kamerad heilen"))
	add_command("artillery","Artillerie",f.command.bind("Artillerie"),"T")
	for kind in ["HE","AT","ATX","Koax"]:
		add_command(kind,kind,select_weapon.bind(kind))
	add_command("cargo","Kiste tragen",func(): f.logistics.command(f))
	add_command("screen","Nebel",func(): f.armor.screen_smoke())
	add_command("reverse","Rückwärts",func(): f.armor.reverse=not f.armor.reverse)
	add_command("cannon","Kanone",f.command.bind("Kanone"),"F")
	add_command("pilot","Steuern",func(): f.pilot.toggle(),"Y")
	add_command("tank_mg","MG Feuer einstellen",func(): f.armor.toggle_mg(),"V")
	var hatch=f.primary_armor.hatch
	hatch.reparent(command_row,false)
	style_command(hatch)
	command_buttons["hatch"]=hatch
	for id in command_buttons: command_buttons[id].icon=command_icon(id)
	add_child(utility)
	utility.columns=3
	utility.set_anchors_preset(PRESET_BOTTOM_LEFT)
	utility.offset_left=243
	utility.offset_top=-124
	utility.offset_right=381
	utility.offset_bottom=-12
	if f.front.enabled:
		command_row.hide()
		command_plate.z_index=1
		command_plate.offset_top=-170
		for id in command_buttons:
			var btn=command_buttons[id]
			btn.reparent(command_plate,false)
			btn.custom_minimum_size=Vector2(40,38)
			btn.clip_text=true
			btn.add_theme_constant_override("icon_max_width",28)
			btn.draw.connect(paint_button.bind(id))
			btn.add_theme_constant_override("v_separation",1)
			btn.add_theme_font_size_override("font_size",12)
		return
	for id in ["auto","crouch","prone","fire","group","split","ride","artillery","service"]:
		var button=command_buttons[id]
		button.reparent(utility,false)
		button.custom_minimum_size=Vector2(40,36)
		button.tooltip_text=button.text
		button.text=""
		button.vertical_icon_alignment=VERTICAL_ALIGNMENT_CENTER

func arrange_buttons(order,columns,x,width):
	var shown=order.filter(func(key): return command_buttons[key].visible)
	var two=shown.size()>columns
	var cell=minf(width/columns,120)
	var start=x+(width-cell*mini(columns,shown.size()))*.5
	for i in shown.size():
		var b=command_buttons[shown[i]]
		b.position=Vector2(roundf(start+cell*(i%columns)),(42+61*floori(float(i)/columns)) if two else 64)
		b.size=Vector2(floorf(cell)-5,56 if two else 78)
		var key=shown[i]
		var hints={"HE":"Plasma-Druckwelle gegen Infanterie und Deckung","AT":"Penetrator gegen Panzer","ATX":"Bunkerbrecher · an der Fregatte nachladen","Koax":"Koaxiales MG · Ziel anklicken","cover":"Deckung wählen · Wand, Haus oder Hindernis anklicken","cargo":"Kiste mit zwei Soldaten oder einem Panzer transportieren"}
		b.tooltip_text=hints.get(key,b.text)

func chosen_group_count():
	var found={}
	for id in f.groups.chosen: found[f.groups.people[id].group]=true
	return found.size()

func arrange_front():
	# Ein Block rechts unten, die Mitte bleibt frei für das Gefecht.
	var order=["HE","AT","ATX","Koax","cannon","crouch","prone","fire","cover","trench","sacks","nest","grenade","smoke","incendiary","mine","tank_mine","depot","artillery","bandage","auto","group","pilot","tank_mg","screen","reverse","hatch","service","cargo","ride"]
	var shown=order.filter(func(key): return command_buttons[key].visible)
	var rows=1 if shown.size()<=6 else 2
	var columns=ceili(float(shown.size())/rows)
	var hints={"HE":"Plasma-Druckwelle gegen Infanterie und Deckung","AT":"Penetrator gegen Panzer","ATX":"Bunkerbrecher · an der Fregatte nachladen","Koax":"Koaxiales MG · Ziel anklicken","cover":"Deckung wählen · Wand, Haus oder Hindernis anklicken"}
	var cell=Vector2(94,74)
	var wide=columns*cell.x+16
	command_area.position=Vector2(size.x-wide-10,size.y-rows*cell.y-50)
	command_area.size=Vector2(wide,rows*cell.y+40)
	unit_area.position=Vector2(8,size.y-170)
	unit_area.size=Vector2(412 if f.selected==2 else 230,162)
	for i in shown.size():
		var b=command_buttons[shown[i]]
		b.position=command_area.position+Vector2(10+cell.x*(i%columns),33+cell.y*(i/columns))-command_plate.position
		b.size=cell-Vector2(6,6)
		if hints.has(shown[i]): b.tooltip_text=hints[shown[i]]

func arrange_old():
	var tank=f.selected==2
	var middle=["HE","AT","ATX","Koax"] if tank else ["crouch","prone","fire","cover","trench","auto","group","split","ride","artillery","nest","depot"]
	var right=["auto","screen","hatch","reverse","service","tank_mg","pilot","cargo","ride","artillery"] if tank else ["grenade","smoke","incendiary","cargo","rescue","medic","bandage","mine","tank_mine","repair","pilot"]
	var start=421 if tank else 245
	var divider=roundf(size.x*.685)
	arrange_buttons(middle,4 if tank else 6,start,divider-start-10)
	arrange_buttons(right,4 if tank else 5,divider+13,size.x-divider-21)

func select_weapon(kind):
	if f.mode=="Kanone" and f.armor.weapon!=kind: f.mode=""
	f.armor.weapon=kind
	if f.front.enabled:
		f.armor.fire_order=null
		f.armor.load_round(kind)
	f.command("Kanone")

func add_command(id,title,callback,key=""):
	var button=f.action(command_row,title,press.bind(id,callback))
	style_command(button)
	if not key.is_empty(): button.tooltip_text=title+"  ["+key+"]"
	command_buttons[id]=button
	return button

const ANSWERS={
	"HE":"HE gewählt · Ziel anklicken","AT":"AT gewählt · Panzer anklicken","ATX":"ATX gewählt · Bunker oder Panzer anklicken","Koax":"Koax-MG gewählt · Ziel anklicken",
	"screen":"Nebelwand steht","artillery":"Artillerie · Ziel anklicken","cover":"Deckung anklicken","grenade":"Granate · Ziel anklicken","smoke":"Rauch · Ziel anklicken","incendiary":"Brandsatz · Ziel anklicken",
}
var flashes={}
var lights={}

func press(id,callback):
	# Jeder Druck gibt eine Antwort: Aufleuchten, Ton und ein Satz in der Leiste.
	flashes[id]=Time.get_ticks_msec()+220
	if f.front.enabled and f.paused:
		if f.klang!=null: f.klang.ui("deny",-14)
		flashes["pause"]=Time.get_ticks_msec()+1600
		return
	var before=f.notice_time
	callback.call()
	if not f.front.enabled: return
	if f.klang!=null: f.klang.ui("click",-16)
	if f.notice_time<=before and ANSWERS.has(id) and (f.mode!="" or id=="screen"): f.tell(ANSWERS[id])
	if id=="reverse": f.tell("Rückwärtsgang drin · Ziel mit Rechtsklick" if f.armor.reverse else "Vorwärtsgang drin")
	if id=="auto" and not f.front.enabled: f.tell("Dauerfeuer" if f.groups.chosen.all(func(who): return f.groups.people[who].get("rapid",false)) else "Normalfeuer")
	update_commands()

func light(id,on,fill=-1.0):
	# Merkt sich, ob ein Knopf leuchtet und wie weit er geladen ist.
	var state=[on,snappedf(fill,.02)]
	if lights.get(id,[false,-1.0])==state: return
	lights[id]=state
	command_buttons[id].queue_redraw()

func paint_button(id):
	var b=command_buttons[id]
	var state=lights.get(id,[false,-1.0])
	var box=Rect2(Vector2.ZERO,b.size)
	var flash=clampf((flashes.get(id,0)-Time.get_ticks_msec())/220.0,0,1)
	if state[0]:
		b.draw_rect(box.grow(-2),Color(f.GOLD,.16))
		b.draw_rect(box.grow(-1),f.GOLD,false,2)
	if state[1]>=0:
		# Was im Rohr steckt: Der Balken füllt sich, bei Grün ist die Kanone bereit.
		var ready=state[1]>=1
		b.draw_rect(Rect2(5,b.size.y-7,b.size.x-10,4),Color(0,0,0,.6))
		b.draw_rect(Rect2(5,b.size.y-7,(b.size.x-10)*state[1],4),green if ready else f.GOLD)
	if flash>0:
		b.draw_rect(box.grow(-1),Color(.75,.95,1,flash*.45))
		b.queue_redraw()
	var key=KEYS.get(id,"") if f.finger==null else ""
	if key!="": b.draw_string(ThemeDB.fallback_font,Vector2(b.size.x-15,14),key,HORIZONTAL_ALIGNMENT_CENTER,12,10,Color(.7,.8,.87,.8))

const KEYS={"crouch":"C","prone":"Z","fire":"V","tank_mg":"V","grenade":"G","trench":"E","sacks":"B","depot":"L","artillery":"T","pilot":"Y","auto":"R"}

func style_command(button):
	button.custom_minimum_size=Vector2(69,54)
	button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
	button.add_theme_font_size_override("font_size",12)
	var style=f.panel(dark,Color("405261"))
	style.set_content_margin_all(5)
	for state in ["hover","pressed","disabled"]:
		var alt=f.panel(Color("214055") if state!="disabled" else dark,blue if state=="hover" else Color("374858"))
		alt.set_content_margin_all(5)
		button.add_theme_stylebox_override(state,alt)
	button.add_theme_stylebox_override("normal",style)

func orbit_button():
	# Hinauf in den Weltraum und zurück. Der Balken zeigt, wem der Himmel über dem Schlachtfeld gehört.
	orbit_key=f.action(self,"",func():
		if f.cinema==null and not f.front.finished: f.pilot.leave(); f.go_up.emit())
	style_command(orbit_key)
	orbit_key.set_anchors_preset(PRESET_CENTER_TOP)
	orbit_key.offset_left=318
	orbit_key.offset_right=482
	orbit_key.offset_top=17
	orbit_key.offset_bottom=62
	if f.finger!=null:
		# Auf dem Handy ist oben rechts kein Platz, dort steht der Knopf unter der Leiste.
		orbit_key.offset_left=-330
		orbit_key.offset_right=-166
		orbit_key.offset_top=66
		orbit_key.offset_bottom=111
	orbit_key.custom_minimum_size=Vector2(164,45)
	orbit_key.tooltip_text="Hinauf in den Weltraum, hier unten wartet alles auf dich.\nMit Lufthoheit kommt mehr Nachschub und eine neue Fregatte."
	orbit_key.draw.connect(func():
		var share=f.air
		var tone=green if share>=.6 else Color("ffca48") if share>=.4 else Color("ff6953")
		var font=ThemeDB.fallback_font
		orbit_key.draw_colored_polygon(PackedVector2Array([Vector2(20,10),Vector2(29,21),Vector2(11,21)]),blue)
		orbit_key.draw_rect(Rect2(17,21,6,7),blue)
		orbit_key.draw_string(font,Vector2(38,19),"Zum Weltraum",HORIZONTAL_ALIGNMENT_LEFT,120,14,Color("e8f2f8"))
		orbit_key.draw_string(font,Vector2(38,34),"Lufthoheit %d %%"%roundi(share*100),HORIZONTAL_ALIGNMENT_LEFT,120,12,tone)
		orbit_key.draw_rect(Rect2(10,38,144,3),Color(1,1,1,.16))
		orbit_key.draw_rect(Rect2(10,38,144*share,3),tone))

func update_commands():
	var ids=f.groups.chosen
	var visible_commands=[]
	var vehicle=f.armor
	var bottom=-176 if f.front.enabled else -142
	if not f.front.enabled:
		left_rail.offset_top=bottom-left_rail.size.y
		left_rail.offset_bottom=bottom
	if f.selected==2:
		if vehicle.owner==1 and vehicle.hp>0:
			visible_commands=["cannon","tank_mg","hatch","artillery","service"]
			if f.front.enabled:
				visible_commands.append_array(["screen","pilot"])
				if vehicle.kind=="panzer":
					visible_commands.erase("cannon")
					visible_commands.append_array(["HE","AT","ATX","Koax"])
				else: visible_commands.erase("artillery")
				if vehicle.kind!="flame": visible_commands.append("auto")
				command_buttons.auto.text="Normalfeuer" if vehicle.barrage!=null else "Dauerfeuer"
				for kind in ["HE","AT","ATX","Koax"]:
					var btn=command_buttons[kind]
					btn.disabled=not vehicle.ready_weapon(kind)
					var aimed=(f.mode=="Kanone" and vehicle.weapon==kind) or (vehicle.fire_order!=null and vehicle.pending==kind)
					var inside=kind!="Koax" and vehicle.chamber==kind
					var wait=vehicle.SWITCH_SECONDS if vehicle.duel_time<=vehicle.SWITCH_SECONDS else vehicle.LOAD_SECONDS
					light(kind,aimed,clampf(1-vehicle.duel_time/wait,0,1) if inside else -1.0)
				command_buttons.ATX.text="ATX [%d/2]" % vehicle.atx
				command_buttons.Koax.text="Koax-MG"
				command_buttons.reverse.text="Vorwärts" if vehicle.reverse else "Rückwärts"
				command_buttons.screen.disabled=vehicle.smoke_delay>0
				command_buttons.screen.text="Nebel %ds" % ceili(vehicle.smoke_delay) if vehicle.smoke_delay>0 else "Nebel"
			command_buttons.service.disabled=vehicle.hp==100 or vehicle.boarding
			command_buttons.service.text="Abbrechen" if vehicle.repairing else "Reparatur"
			if not f.deck.riders.is_empty() or not f.deck.waiting.is_empty(): visible_commands.append("ride")
			command_buttons.cannon.disabled=vehicle.gun or vehicle.repairing or (vehicle.inventory.cannon==0 if vehicle.kind in ["panzer","art"] else vehicle.inventory.mg<2)
			if f.front.enabled: command_buttons.cannon.text="Ziel"
			command_buttons.tank_mg.text="MG Feuer frei" if vehicle.mg_hold_fire else "MG stoppen"
			command_buttons.tank_mg.disabled=vehicle.inventory.mg<=0 and vehicle.kind!="art"
			if vehicle.kind!="panzer": command_buttons.tank_mg.text="Feuer frei" if vehicle.mg_hold_fire else "Feuer halt"
			ride_command.text="Absitzen (%d/4)" % f.deck.riders.size() if not f.deck.riders.is_empty() else "Aufsitzen abbrechen"
		elif vehicle.owner==0 and vehicle.hp>0 and not vehicle.personnel.is_empty():
			visible_commands=["hatch"]
	elif not ids.is_empty():
		var selection_roles={}
		for id in ids: selection_roles[f.groups.people[id].role]=true
		var stock={}
		for carrier in f.stockroom.selected():
			for key in carrier.inventory: stock[key]=stock.get(key,0)+carrier.inventory[key]
		visible_commands=["crouch","prone","fire","bandage","auto"]
		if f.front.enabled: visible_commands.append("cover")
		command_buttons.auto.text="Normalfeuer" if ids.all(func(id): return f.groups.people[id].get("rapid",false)) else "Dauerfeuer"
		if f.front.enabled: command_buttons.auto.text="Normalfeuer" if ids.all(func(id): return f.barrage.firing(f.groups.find_unit(id))) else "Dauerfeuer"
		command_buttons.crouch.text="Aufstehen" if ids.all(func(id): return f.groups.people[id].crouched) else "Ducken"
		command_buttons.prone.text="Aufstehen vom Boden" if ids.all(func(id): return f.groups.people[id].prone) else "Hinlegen"
		command_buttons.fire.text="Feuer frei" if ids.all(func(id): return f.groups.people[id].hold_fire) else "Feuer einstellen"
		command_buttons.bandage.disabled=stock.get("bandages",0)==0
		if ids.size()>1: visible_commands.append("group")
		if ids.size()>1 or f.groups.teams()[f.groups.people[ids[0]].group].size()>1: visible_commands.append("split")
		var mounted=ids.any(func(id): return f.riding_vehicle(f.groups.find_unit(id))!=null)
		var approaching=ids.any(func(id): return f.deck.waiting.has(id))
		if mounted or approaching or vehicle.owner==1 and vehicle.hp>0:
			visible_commands.append("ride")
			ride_command.text="Absitzen" if mounted else ("Aufsitzen abbrechen" if approaching else "Aufsitzen (%d/4)" % (f.deck.riders.size()-f.deck.count_inside()))
		if selection_roles.has("Schützen") or selection_roles.has("Aufklärer") or stock.get("grenades",0)>0:
			visible_commands.append("grenade")
			command_buttons.grenade.disabled=stock.get("grenades",0)==0
		if f.front.enabled: visible_commands.append("sacks")
		visible_commands.append_array(["smoke","incendiary"])
		for kind in ["smoke","incendiary"]:
			command_buttons[kind].disabled=stock.get(kind,0)<=0
		if selection_roles.has("MG"):
			visible_commands.append("nest")
			command_buttons.nest.disabled=stock.get("sandbags",0)==0
		if selection_roles.has("Pioniere"):
			visible_commands.append_array(["trench","mine","tank_mine","depot","repair"])
			command_buttons.mine.disabled=stock.get("mines",0)==0
			command_buttons.tank_mine.disabled=stock.get("mines",0)==0
		elif stock.get("kits",0)>0 and vehicle.hp<100 and vehicle.hp>0 and vehicle.owner>=0:
			visible_commands.append("repair")
		if selection_roles.has("Sanitäter"):
			visible_commands.append("medic")
			if f.sandbox.enabled: visible_commands.append("rescue")
			command_buttons.medic.disabled=ids.all(func(id):
				var person=f.groups.people[id]
				return person.role!="Sanitäter" or person.inventory.get("bandages",0)==0
			)
		if selection_roles.has("Aufklärer"): visible_commands.append("artillery")
	if f.front.enabled and (not ids.is_empty() or f.selected==2 and vehicle.owner==1):
		var cargo=f.logistics.selected_box(f)
		if cargo!=null or f.selected==2 or ids.size()>=2:
			visible_commands.append("cargo")
			command_buttons.cargo.text=("Absetzen" if cargo.moving else "Abbrechen") if cargo!=null else ("Aufladen" if f.selected==2 else "Kiste tragen")
	if f.front.enabled:
		# Was die Maus kann, braucht keinen Knopf.
		var spare=["repair","medic","rescue","split"]
		if not ride_command.text.begins_with("Absitzen") and not "abbrechen" in ride_command.text: spare.append("ride")
		if f.logistics.selected_box(f)==null and f.selected!=2: spare.append("cargo")
		if chosen_group_count()<2: spare.append("group")
		visible_commands=visible_commands.filter(func(id): return not id in spare)
		if f.selected!=2 and f.guns.emplacements.any(func(g): return g.side==1 and g.crew.any(func(id): return ids.has(id))): visible_commands.append("pilot")
		# Selbst fahren braucht Tasten, das Handy lässt es vorerst weg.
		if f.finger!=null: visible_commands.erase("pilot")
		if f.pilot.active(): visible_commands=["pilot"]
		command_buttons.pilot.text="Beenden" if f.pilot.active() else "Steuern"
	for id in command_buttons:
		command_buttons[id].visible=id in visible_commands
	if f.front.enabled: refresh_symbols(vehicle,ids)
	unit_area.visible=f.front.enabled and not f.pilot.active() and (f.selected==2 or not ids.is_empty())
	command_area.visible=unit_area.visible and not visible_commands.is_empty()
	if f.front.enabled:
		command_plate.visible=not f.pilot.active() and (f.selected==2 or not ids.is_empty())
		if command_plate.visible:
			if f.selected!=2:
				command_buttons.prone.text="Aufstehen" if ids.all(func(id): return f.groups.people[id].prone) else "Hinlegen"
				command_buttons.fire.text="Feuer frei" if ids.all(func(id): return f.groups.people[id].hold_fire) else "Feuer halt"
				command_buttons.medic.text="Heilen"
				command_buttons.mine.text="Mine"
				command_buttons.tank_mine.text="AT-Mine"
				command_buttons.group.text="Gruppieren"
			if ride_command.visible:
				ride_command.text="Absitzen" if ride_command.text.begins_with("Absitzen") else "Abbrechen" if "abbrechen" in ride_command.text else "Aufsitzen"
			arrange_front()
		return
	for button in utility.get_children():
		if button.text!="":
			button.tooltip_text=button.text
			button.text=""
	command_row.visible=not visible_commands.is_empty()
	command_plate.visible=f.selected==2 or not ids.is_empty()
	command_plate.offset_top=minf(-137,command_row.position.y-size.y-43) if command_row.visible else -137

func swap_icon(id,glyph):
	var icon=command_icon(glyph)
	if command_buttons[id].icon!=icon: command_buttons[id].icon=icon

func refresh_symbols(vehicle,ids):
	# Der Knopf zeigt, was der nächste Druck bewirkt, und leuchtet, solange etwas gilt.
	var tank=f.selected==2
	swap_icon("tank_mg","tank_mg" if vehicle.mg_hold_fire else "mg_hold")
	swap_icon("reverse","forward" if vehicle.reverse else "reverse")
	swap_icon("hatch","hatch" if vehicle.owner==1 else "hatch_in")
	light("reverse",tank and vehicle.reverse)
	light("tank_mg",tank and vehicle.mg_hold_fire)
	light("screen",false,clampf(1-vehicle.smoke_delay/35.0,0,.98) if tank and vehicle.smoke_delay>0 else -1.0)
	light("artillery",f.mode=="Artillerie")
	light("pilot",f.pilot.active())
	light("service",tank and vehicle.repairing)
	if tank: light("auto",f.mode=="Dauerfeuer" or vehicle.barrage!=null)
	for pair in [["cover","Deckung"],["grenade","Granate"],["smoke","Rauch"],["incendiary","Brand"],["nest","MG-Nest"],["mine","Schützenmine"],["tank_mine","Panzermine"],["depot","Lager"],["trench","Graben"],["sacks","Sandsäcke"]]: light(pair[0],f.mode==pair[1])
	if tank or ids.is_empty(): return
	var all=func(key): return ids.all(func(id): return f.groups.people[id].get(key,false))
	swap_icon("crouch","stand" if all.call("crouched") else "crouch")
	swap_icon("prone","stand" if all.call("prone") else "prone")
	swap_icon("fire","fire_free" if all.call("hold_fire") else "fire")
	light("crouch",all.call("crouched"))
	light("prone",all.call("prone"))
	light("fire",all.call("hold_fire"))
	light("auto",all.call("rapid") or f.mode=="Dauerfeuer" or f.front.enabled and ids.all(func(id): return f.barrage.firing(f.groups.find_unit(id))))

func refresh_inventory():
	if f.front.enabled:
		refresh_requests()
		return refresh_slots()
	if inspect_ship and (not f.docked() or f.focus.distance_to(f.headquarters.position)>17): inspect_ship=false
	platoon.visible=inspect_ship
	platoon.disabled=not f.docked() or f.supplies<f.PLATOON_COST
	reinforcement.visible=inspect_ship
	reinforcement.text="2 Schützen · 30 Nachschub" if f.supplies<45 else "3 Schützen · 45 Nachschub"
	reinforcement.disabled=not f.docked() or f.supplies<30
	if not inventory_panel.visible: return
	var carriers=f.stockroom.selected()
	var has_selection=not carriers.is_empty()
	inventory_picker.visible=has_selection
	for button in inventory_actions: button.visible=has_selection
	var lines=PackedStringArray()
	var nearby=f.headquarters if inspect_ship else null
	var nearest=INF
	for store in f.stockroom.stores():
		var reach=10.0 if store==f.headquarters else 9.0
		for carrier in carriers:
			var distance=carrier.pos.distance_to(store.position)
			if distance<=reach and distance<nearest:
				nearest=distance
				nearby=store
	for key in f.stockroom.LABELS:
		var count=f.stockroom.total(key)
		var heading=f.stockroom.LABELS[key]
		var warehouse=""
		if nearby!=null: warehouse="  /  %s %d" % ["Fregatte" if nearby==f.headquarters else "Lager",f.stockroom.stock(nearby).get(key,0)]
		if count>0 or key==f.stockroom.item or (inspect_ship and nearby==f.headquarters) or (key=="ammo" and f.selected!=2) or (key=="cannon" and f.selected==2):
			lines.append("%s   %d%s" % [heading,count,warehouse])
	inventory_text.text="\n".join(lines) if has_selection or inspect_ship else "Einheit wählen"

func folk_buttons(parent,space,letters):
	var line=HBoxContainer.new()
	parent.add_child(line)
	for id in f.front.volk.NAMES:
		var b=f.action(line,f.front.volk.NAMES[id],func(): f.front.volk.next_round(id))
		b.custom_minimum_size=space
		b.add_theme_font_size_override("font_size",letters)
		b.size_flags_horizontal=SIZE_EXPAND_FILL

var company=null

func show_company():
	# Links die Lebenden mit Rang und Abschüssen, rechts die Gefallenen.
	if company!=null: company.queue_free()
	company=PanelContainer.new()
	add_child(company)
	company.z_index=25
	company.add_theme_stylebox_override("panel",f.panel(dark,f.GOLD))
	var content=VBoxContainer.new()
	content.add_theme_constant_override("separation",10)
	company.add_child(content)
	var heading=Label.new()
	heading.text=f.company.summary()
	heading.add_theme_color_override("font_color",f.GOLD)
	heading.add_theme_font_size_override("font_size",18)
	content.add_child(heading)
	var columns=HBoxContainer.new()
	columns.add_theme_constant_override("separation",18)
	content.add_child(columns)
	for side in [["Im Einsatz",f.company.muster(),green,"Noch keine Schlacht überlebt."],["Wir vergessen euch nicht",f.company.memorial(),Color("ff9c8d"),"Noch niemand gefallen."]]:
		var box=VBoxContainer.new()
		columns.add_child(box)
		var title=Label.new()
		title.text=side[0]
		title.add_theme_color_override("font_color",side[2])
		box.add_child(title)
		var scroll=ScrollContainer.new()
		scroll.custom_minimum_size=Vector2(360,330)
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		box.add_child(scroll)
		var text=Label.new()
		text.text="\n".join(side[1]) if not side[1].is_empty() else side[3]
		text.add_theme_font_size_override("font_size",14)
		text.size_flags_horizontal=SIZE_EXPAND_FILL
		scroll.add_child(text)
	var row=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	content.add_child(row)
	f.action(row,"Schließen",func():
		company.queue_free()
		company=null).custom_minimum_size=Vector2(170,40)
	var fresh=f.action(row,"Neue Kompanie aufstellen",func(): pass)
	fresh.custom_minimum_size=Vector2(300,40)
	fresh.pressed.connect(func():
		# Erst nachfragen: die alten Namen sind danach weg.
		if fresh.text.begins_with("Sicher"):
			f.company.reset()
			show_company()
		else: fresh.text="Sicher? Alle Namen sind dann weg")
	company.reset_size()
	company.set_anchors_and_offsets_preset(PRESET_CENTER)
	company.grow_horizontal=Control.GROW_DIRECTION_BOTH
	company.grow_vertical=Control.GROW_DIRECTION_BOTH

func order_button(parent,space,letters):
	# Der Auftrag gilt ab der nächsten Runde.
	var orders=preload("res://boden/missionen.gd").ORDERS
	var names=orders.keys().filter(func(id): return id!="halten")
	var now=func(): return maxi(0,names.find(f.get_tree().get_meta("auftrag","angriff")))
	var word=func(): return "Auftrag: "+orders[names[now.call()]][0]
	var b=f.action(parent,word.call(),func(): pass)
	b.pressed.connect(func():
		f.get_tree().set_meta("auftrag",names[(now.call()+1)%names.size()])
		b.tooltip_text=orders[names[now.call()]][1]
		b.text=word.call())
	b.tooltip_text=orders[names[now.call()]][1]
	b.custom_minimum_size=space
	b.add_theme_font_size_override("font_size",letters)

func map_button(parent,space,letters):
	var plans=preload("res://boden/ortsplan.gd").PLANS+[{"name":"Zufall","hint":"Flaggen, Straßen, Häuser und Wald werden gewürfelt"}]
	var hint=func(k):
		if k==3: return plans[3].hint
		var own=f.sandbox.Kit.own(k)
		return plans[k].hint+("\nMit deinen %d eigenen Teilen"%own if own>0 else "")
	var now=func(): return 3 if int(f.get_tree().get_meta("wurf",0))>0 else int(f.get_tree().get_meta("karte",0))
	var b=f.action(parent,"Karte: "+plans[now.call()].name,func(): pass)
	b.tooltip_text=hint.call(now.call())
	b.pressed.connect(func():
		var next=(now.call()+1)%plans.size()
		f.get_tree().set_meta("wurf",randi_range(1,999999) if next==3 else 0)
		if next<3: f.get_tree().set_meta("karte",next)
		b.text="Karte: "+plans[next].name
		b.tooltip_text=hint.call(next))
	b.custom_minimum_size=space
	b.add_theme_font_size_override("font_size",letters)

func size_button(parent,space,letters):
	# Kleine Welten sind schnell erobert, auf großen liegen die Flaggen weit auseinander.
	var sizes=preload("res://boden/ortsplan.gd").SIZES
	var now=func(): return preload("res://boden/ortsplan.gd").size(f.get_tree())
	var b=f.action(parent,"Größe: "+sizes[now.call()][0],func(): pass)
	b.pressed.connect(func():
		var next=(now.call()+1)%sizes.size()
		f.get_tree().set_meta("groesse",next)
		b.text="Größe: "+sizes[next][0])
	b.tooltip_text="Wie weit die Flaggen auseinanderliegen, ab der nächsten Runde"
	b.custom_minimum_size=space
	b.add_theme_font_size_override("font_size",letters)

func land_button(parent,space,letters):
	# Auch die Landschaft gilt ab der nächsten Runde.
	var worlds=f.planet.WORLDS
	var names=worlds.keys()
	var b=f.action(parent,"Planet: "+worlds[f.planet.id].name,func(): pass)
	b.pressed.connect(func():
		var next=names[(names.find(str(f.get_tree().get_meta("planet",f.planet.id)))+1)%names.size()]
		f.get_tree().set_meta("planet",next)
		b.text="Planet: "+worlds[next].name
		b.tooltip_text=worlds[next].text)
	b.tooltip_text=f.planet.now.text
	b.custom_minimum_size=space
	b.add_theme_font_size_override("font_size",letters)

func level_button(parent,space,letters):
	var b=f.action(parent,"Schwierigkeit: "+f.front.LEVELS[f.front.hard],func(): pass)
	b.pressed.connect(func(): b.text="Schwierigkeit: "+f.front.level_up(f))
	b.custom_minimum_size=space
	b.add_theme_font_size_override("font_size",letters)

var victory=null
func show_victory(title,won=true):
	var lost=0
	for body in f.rescue.fallen:
		if not body.person.enemy: lost+=1
	var beaten=f.rescue.fallen.size()-lost
	victory=PanelContainer.new()
	add_child(victory)
	victory.add_theme_stylebox_override("panel",f.panel(dark,green))
	var content=VBoxContainer.new()
	content.add_theme_constant_override("separation",12)
	victory.add_child(content)
	for line in [["SIEG" if won else "GEFECHT VERLOREN" if not title.begins_with("Rückzug") else "ABZUG",44,green if won else f.RED],[title,22,Color.WHITE],["Zeit %d:%02d   ·   Ausgeschaltet %d   ·   Eigene Verluste %d"%[int(f.battle.time)/60,int(f.battle.time)%60,beaten,lost],16,blue]]:
		var label=Label.new()
		label.text=line[0]
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",line[1])
		label.add_theme_color_override("font_color",line[2])
		content.add_child(label)
	if f.front.enabled:
		var troop=Label.new()
		troop.text=f.company.summary()
		troop.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		troop.add_theme_color_override("font_color",f.GOLD)
		content.add_child(troop)
		# Die Runde endet mit den Menschen, nicht mit Zahlen.
		for entry in [["Gerettete Verwundete: %d"%f.life.saved,green]]+f.life.heroes().map(func(p): return ["★  %s · %s · %d Abschüsse"%[f.life.title(p),p.role,p.kills],f.GOLD])+[["Wir vergessen euch nicht:" if not f.life.lost.is_empty() else "Alle kommen nach Hause.",Color.WHITE]]:
			var text=Label.new()
			text.text=entry[0]
			text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			text.add_theme_color_override("font_color",entry[1])
			content.add_child(text)
		if not f.life.lost.is_empty():
			var names=Label.new()
			var shown=f.life.lost.slice(0,24).map(func(n): return n.name)
			names.text=" · ".join(shown)+(" und %d weitere"%(f.life.lost.size()-24) if f.life.lost.size()>24 else "")
			names.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			names.custom_minimum_size.x=620
			names.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			names.add_theme_font_size_override("font_size",13)
			names.add_theme_color_override("font_color",Color("ff9c8d"))
			content.add_child(names)
	var row=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	content.add_child(row)
	if f.embedded():
		for entry in ([] if won else [["Noch einmal landen",f.restart]])+[["Zurück in den Orbit",f.go_home.emit],["Weiter umsehen",func(): victory.queue_free()]]:
			f.action(row,entry[0],entry[1]).custom_minimum_size=Vector2(200,48)
	elif f.front.enabled:
		var heading=Label.new()
		heading.text="Nächste Runde gegen"
		content.add_child(heading)
		content.move_child(heading,row.get_index())
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var choice=HBoxContainer.new()
		choice.alignment=BoxContainer.ALIGNMENT_CENTER
		content.add_child(choice)
		content.move_child(choice,row.get_index())
		order_button(choice,Vector2(230,40),14)
		map_button(choice,Vector2(170,40),14)
		size_button(choice,Vector2(150,40),14)
		land_button(choice,Vector2(180,40),14)
		level_button(choice,Vector2(190,40),14)
		folk_buttons(row,Vector2(140,48),15)
		f.action(row,"Weiter umsehen",func(): victory.queue_free()).custom_minimum_size=Vector2(150,48)
	else:
		for entry in [["Neue Runde",f.restart if f.finger==null else f.finger.home],["Weiter umsehen",func(): victory.queue_free()]]:
			f.action(row,entry[0],entry[1]).custom_minimum_size=Vector2(170,48)
	victory.z_index=30
	victory.reset_size()
	victory.set_anchors_and_offsets_preset(PRESET_CENTER)
	victory.grow_horizontal=Control.GROW_DIRECTION_BOTH
	victory.grow_vertical=Control.GROW_DIRECTION_BOTH

func toggle():
	test_panel.visible=not test_panel.visible
	# Das offene Menü liegt über allem, auch über der Befehlsleiste.
	test_panel.z_index=20
	if not test_panel.visible: f.number_field.release_focus()

func add_card():
	var b=Button.new()
	b.focus_mode=FOCUS_NONE
	b.custom_minimum_size=Vector2(101,44)
	list.add_child(b)
	var picture=TextureRect.new()
	b.add_child(picture)
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.position=Vector2(1,2)
	picture.size=Vector2(34,32)
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter=MOUSE_FILTER_IGNORE
	var label=Label.new()
	b.add_child(label)
	label.clip_text=true
	label.size=Vector2(65,32)
	label.position=Vector2(35,3)
	label.add_theme_font_size_override("font_size",10 if f.front.enabled else 11)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	var health=ColorRect.new()
	b.add_child(health)
	health.position=Vector2(4,36)
	health.mouse_filter=MOUSE_FILTER_IGNORE
	var rounds=ColorRect.new()
	b.add_child(rounds)
	rounds.mouse_filter=MOUSE_FILTER_IGNORE
	rounds.position=Vector2(4,40)
	b.pressed.connect(choose.bind(b))
	for style in ["normal","hover","pressed"]:
		var panel=f.panel(dark,blue if style!="normal" else Color("415561"))
		panel.set_content_margin_all(0)
		b.add_theme_stylebox_override(style,panel)
	cards.append(b)

func choose(b):
	var ids=b.get_meta("ids")
	if ids.is_empty(): f.select_vehicle(b.get_meta("vehicle"))
	elif Input.is_key_pressed(KEY_SHIFT):
		var result=f.groups.chosen.duplicate()
		for id in ids:
			if result.has(id): result.erase(id)
			else: result.append(id)
		f.groups.choose(result)
	else: f.groups.choose(ids)

var last_ui=[]
var next_ui=0
var next_overlay=0
var map_due=false

func refresh_frame():
	if f.front.enabled: mark_vehicles()
	var now=Time.get_ticks_msec()
	var state=[f.selected,f.groups.chosen,f.mode,f.paused,f.reveal_map,show_ranges,inspect_ship,size,f.armor.hull.get_instance_id()]
	var moving=f.groups.drag or f.facing_drag!=null or f.cam.global_transform!=last_camera
	last_camera=f.cam.global_transform
	if state!=last_ui:
		last_ui=state.duplicate()
		last_ui[1]=f.groups.chosen.duplicate()
		next_ui=now+100
		update_cards()
	elif now>=next_ui:
		next_ui=now+(125 if f.finger==null else 250)
		map_due=true
		update_cards(false)
		if moving: queue_redraw()
	elif map_due:
		map_due=false
		mini.queue_redraw()
		if moving: queue_redraw()
	elif moving or now>=next_overlay:
		next_overlay=now+(50 if f.finger==null else 100)
		queue_redraw()

var last_camera=Transform3D.IDENTITY

func update_cards(redraw=true):
	if f.front.enabled:
		pause_button.tooltip_text="Fortsetzen" if f.paused else "Pause"
		pause_button.modulate=f.GOLD if f.paused else Color.WHITE
	else: pause_button.text="Fortsetzen" if f.paused else "Pause"
	refresh_inventory()
	var cursor=get_viewport().get_mouse_position()
	if f.front.enabled:
		var hover=f.mouse.under(cursor) if get_viewport().gui_get_hovered_control()==null and not f.groups.drag and not f.paused and (f.finger==null or f.finger.pointing()) else {"kind":"pick","text":""}
		f.mouse.cursor(hover.kind)
		tank_hint.text=hover.text
	else: tank_hint.text=f.tank_hover_text(cursor) if get_viewport().gui_get_hovered_control()==null else ""
	tank_hint.visible=not tank_hint.text.is_empty()
	if tank_hint.visible:
		tank_hint.reset_size()
		tank_hint.position=Vector2((size.x-tank_hint.size.x)*.5,65)
		if f.front.enabled: tank_hint.position=(cursor+Vector2(24,20)).min(size-tank_hint.size)
	update_commands()
	var teams=f.groups.teams().values()
	var row_vehicles=[]
	for vehicle in f.vehicles:
		if vehicle==f.primary_armor or vehicle.owner==1:
			teams.insert(mini(2+row_vehicles.size(),teams.size()),[])
			row_vehicles.append(vehicle)
	var vehicle_index=0
	while cards.size()<teams.size(): add_card()
	for i in cards.size():
		var b=cards[i]
		b.visible=i<teams.size()
		if not b.visible: continue
		var ids=teams[i]
		var tank=ids.is_empty()
		var vehicle=row_vehicles[vehicle_index] if tank else null
		if tank: vehicle_index+=1
		b.set_meta("vehicle",vehicle)
		var hp=vehicle.hp/100.0 if tank else 0.0
		var picked=f.selected==2 and f.armor==vehicle if tank else f.selected!=2 and ids.any(func(id): return f.groups.chosen.has(id))
		b.set_meta("ids",ids)
		var title="Beutepanzer" if tank and vehicle!=f.primary_armor else "Panzer"
		if tank and f.front.enabled: title="Panzer" if vehicle.kind=="panzer" else vehicle.spec.name
		if not tank:
			title=f.groups.people[ids[0]].role
			for id in ids:
				var person=f.groups.people[id]
				hp+=person.hp/(ids.size()*100.0)
				if title!=person.role: title="Verband"
			title=title.replace("Besatzung","Crew").replace("Mechaniker","Technik")
		b.get_child(0).texture=vehicle_icons[vehicle.kind] if tank and f.front.enabled else role_icons.get(title,icons[int(tank)])
		var detail="%d%%" % vehicle.hp if tank else "%d · %d%%" % [ids.size(),roundi(hp*100)]
		b.disabled=hp<=0
		b.get_child(1).text=title+"\n"+detail
		b.get_child(1).modulate=blue if picked else Color.WHITE
		var ratio=ammo_fraction(ids,vehicle)
		b.get_child(3).size=Vector2(93*maxf(.04,ratio),2)
		b.get_child(3).color=f.GOLD if ratio>.15 else f.RED
		b.tooltip_text="%s · Munition %d%%" % [title,roundi(ratio*100)]
		b.get_child(2).size=Vector2(93*hp,3)
		b.get_child(2).color=green if hp>.4 else f.RED
		b.get_theme_stylebox("normal").border_color=blue if picked else Color("415561")
		b.modulate=Color.WHITE if hp>0 else Color(.5,.5,.5)
	if redraw:
		mini.queue_redraw()
		queue_redraw()

func map_scale(): return 92/(143.75+f.front.more) if f.front.enabled else 1.25

func uv(p):
	return Vector2(92,92)+Vector2(p.x,p.z)*map_scale()

const FIRE_COLOR=Color("ffad54")
const MG_COLOR=Color("ffe590")

func range_profiles():
	var result=[]
	if not f.front.enabled: return result
	var seen={}
	for eye in f.vision.observers[0]:
		var origin=eye.pos
		var secondary=0.0
		var arc=PI
		var axis=eye.forward
		var weapon=""
		var reach=0.0
		if f.selected==2:
			if eye.get("tank_id",-1)!=f.armor.hull.get_instance_id(): continue
			weapon="Kanone"
			reach=f.CANNON_RANGE if f.armor.ready_weapon("AT") or f.armor.ready_weapon("ATX") else 0
			if f.armor.kind!="panzer":
				weapon=f.armor.spec.name
				reach=f.armor.spec.reach
			secondary=f.TANK_MG_RANGE if f.armor.kind=="panzer" and f.armor.inventory.mg>=3 and f.armor.staffed(1) else 0
		else:
			if not eye.has("id") or not f.groups.chosen.has(eye.id): continue
			var team=f.groups.find_unit(eye.id)
			if team.is_empty() or f.is_vehicle_rider(team) and not team.mg: continue
			weapon="MG" if team.mg else "Gewehr"
			reach=f.weapon_reach(team)
			if reach==f.NEST_RANGE:
				weapon="MG-Nest"
				axis=f.lines[team.cover].front
				arc=acos(.49)
			for gun in f.guns.emplacements:
				if gun.hp>0 and gun.crew.has(eye.id) and f.guns.active_crew(gun).has(eye.id):
					weapon="Geschütz"
					origin=gun.position
					reach=f.FIELD_GUN_RANGE
					break
			var key=[team.node.get_instance_id(),weapon,f.vision.horizon(eye)]
			if seen.has(key): continue
			seen[key]=true
		result.append({"origin":origin,"eye":eye,"axis":axis,"arc":arc,"name":weapon,"reach":reach,"mg":secondary})
	return result

func range_arc(on_map,origin,axis,radius,half,color,dashed=false):
	if radius<=0: return
	var previous=null
	var vertices=PackedVector2Array()
	var steps=96 if half==PI else 42
	for i in steps+1:
		var point=origin+axis.rotated(Vector3.UP,lerpf(-half,half,float(i)/steps))*radius
		if not on_map and (f.cam.is_position_behind(point) or point.length()>f.PLAY_RADIUS):
			previous=null
			continue
		var pixel=uv(point) if on_map else f.cam.unproject_position(point)
		if previous!=null and (not dashed or i%2==0):
			vertices.append(previous)
			vertices.append(pixel)
		previous=pixel
	if vertices.size()>0:
		var canvas=mini if on_map else self
		canvas.draw_multiline(vertices,color,1.35 if on_map else 2.0,true)

func draw_ranges(on_map):
	if on_map and not show_ranges: return
	# Im Spiel stören die Kreise: Sie erscheinen nur, solange Alt gedrückt ist.
	if f.front.enabled and not Input.is_key_pressed(KEY_ALT):
		if not on_map and f.selected>=0 and not f.pilot.active():
			var rows=[] if f.finger!=null else [["Alt halten: Reichweiten",Color(blue,.85)]]
			var air=f.weather
			if f.front.enabled and air.kind!="Klar": rows.push_front(["%s · Sicht %d%%"%[air.kind,roundi(air.sight*100)],Color("ffd68a")])
			for i in rows.size():
				var at=mini.position+Vector2(0,mini.size.y*mini.scale.y+4+i*20)
				draw_rect(Rect2(at,Vector2(mini.size.x*mini.scale.x,18)),Color(.03,.07,.12,.72))
				draw_string(ThemeDB.fallback_font,at+Vector2(6,13),rows[i][0],HORIZONTAL_ALIGNMENT_LEFT,mini.size.x*mini.scale.x-8,12,rows[i][1])
		return
	var profiles=range_profiles()
	if profiles.is_empty(): return
	var labels=[]
	for r in profiles:
		var eye=r.eye
		var far=f.vision.horizon(eye)
		var near=f.vision.peripheral(eye)
		var half=f.vision.HALF_VIEW
		if show_ranges:
			range_arc(on_map,eye.pos,eye.forward,far,half,blue)
			range_arc(on_map,eye.pos,-eye.forward,near,PI-half,blue,true)
			for side in [-1,1]:
				var axis=eye.forward.rotated(Vector3.UP,half*side)
				var a=eye.pos+axis*near
				var b=eye.pos+axis*far
				if on_map: mini.draw_line(uv(a),uv(b),blue,1.2,true)
				elif not f.cam.is_position_behind(a) and not f.cam.is_position_behind(b):
					draw_dashed_line(f.cam.unproject_position(a),f.cam.unproject_position(b),blue,1.5,8)
			range_arc(on_map,r.origin,r.axis,r.reach,r.arc,FIRE_COLOR)
			range_arc(on_map,r.origin,r.axis,r.mg,PI,MG_COLOR,true)
		for item in [["Sicht vorn",far,blue],["Rundsicht",near,blue],[r.name,r.reach,FIRE_COLOR],["Bord-MG",r.mg,MG_COLOR]]:
			if item[1]>0 and not labels.has(item): labels.append(item)
	if on_map: return
	var cursor=f.ground(get_viewport().get_mouse_position())
	if cursor!=null and cursor.length()<=f.PLAY_RADIUS and get_viewport().get_visible_rect().has_point(get_viewport().get_mouse_position()) and get_viewport().gui_get_hovered_control()==null:
		var distance=cursor.distance_to(profiles[0].origin)
		var within=distance<=maxf(profiles[0].reach,profiles[0].mg)
		labels.append(["Distanz",roundi(distance),green if within else Color.WHITE])
	var at=mini.position+Vector2(0,mini.size.y*mini.scale.y+4)
	var width=mini.size.x*mini.scale.x
	draw_rect(Rect2(at,Vector2(width,labels.size()*20+10)),dark)
	for item in labels:
		var p=at+Vector2(9,19)
		draw_string(ThemeDB.fallback_font,p,item[0],HORIZONTAL_ALIGNMENT_LEFT,width-18,14,item[2])
		draw_string(ThemeDB.fallback_font,p,"%d m" % item[1],HORIZONTAL_ALIGNMENT_RIGHT,width-18,14,item[2])
		at.y+=20

func pool_shape(pool):
	var out=PackedVector2Array()
	for i in 32: out.append(uv(pool.at+Vector3(cos(i*TAU/32),0,sin(i*TAU/32))*pool.shape[i]))
	return out

var map_revision=-1
var map_walls=PackedVector2Array()

func draw_map():
	mini.draw_rect(Rect2(0,0,185,185),dark)
	if f.front.enabled:
		for lane in f.front.lanes: mini.draw_line(uv(lane[0]),uv(lane[1]),Color('597781'),1)
		for pool in f.front.lakes.pools: mini.draw_colored_polygon(pool_shape(pool),Color(f.front.lakes.LOOKS[f.front.lakes.kind].hell,.55))
		for way in f.front.ways.ways: mini.draw_polyline(PackedVector2Array(Array(way).map(uv)),Color("84919e"),2)
		mini.draw_rect(Rect2(uv(f.front.factory)-Vector2.ONE*4,Vector2.ONE*8),f.RED)
		mini.draw_circle(uv(f.headquarters.position),10,green,false,1.8)
		for a in f.front.luft.fields:
			if f.front.luft.works(a): mini.draw_circle(uv(a.p),a.r*.5*(uv(Vector3(2,0,0)).x-uv(Vector3.ZERO).x),Color("8fd8ff",.5),false,1)
		if f.front.job!=null:
			var trail=f.front.job.trail()
			if trail.size()>1: mini.draw_polyline(PackedVector2Array(trail.map(uv)),Color("ffb54a"),3)
			for p in f.front.job.marks(): mini.draw_rect(Rect2(uv(p)-Vector2.ONE*5,Vector2.ONE*10),Color("ffca48"),false,2)
	draw_ranges(true)
	mini.draw_circle(uv(f.headquarters.position),4.6,green)
	mini.draw_circle(uv(f.headquarters.position),2.0,dark)
	mini.draw_rect(Rect2(0,0,185,185),Color("668094"),false,2)
	if map_revision!=f.roads.revision:
		map_revision=f.roads.revision
		map_walls.clear()
		for line in f.lines:
			if line.broken: continue
			for i in range(1,line.curve.point_count):
				if f.debris.gone(line,i-1): continue
				map_walls.append(uv(line.curve.get_point_position(i-1)))
				map_walls.append(uv(line.curve.get_point_position(i)))
	if not map_walls.is_empty(): mini.draw_multiline(map_walls,Color("957e60"),2)
	for point in f.sectors:
		mini.draw_circle(uv(point.pos),7,blue if point.owner==1 else Color("ffdc39") if f.front.enabled else (f.RED if point.owner==-1 else f.GOLD),false,1.7)
	for bush in f.abilities.bushes:
		mini.draw_circle(uv(bush),1.6 if f.front.enabled else 4.5,Color("3a5947"))
	for s in f.squads:
		if s.hp<=0: continue
		if not s.enemy:
			mini.draw_circle(uv(s.pos),3,green)
			continue
		var contacts=[0] if f.reveal_map and not s.ids.is_empty() else f.vision.visible_members(s,false)
		if not contacts.is_empty(): mini.draw_circle(uv(s.members[contacts[0]]),3,f.RED)
	if f.reveal_map:
		for b in f.logistics.boxes: mini.draw_rect(Rect2(uv(b.node.position)-Vector2.ONE*2,Vector2.ONE*4),f.GOLD)
		for mine in f.abilities.mines: mini.draw_circle(uv(mine.position),1.6,f.RED if mine.enemy else green)
	for vehicle in f.vehicles:
		if vehicle.hull.visible:
			var color=f.RED if vehicle.owner<0 else (blue if vehicle.owner==1 else f.GOLD)
			mini.draw_rect(Rect2(uv(vehicle.hull.position)-Vector2.ONE*3,Vector2.ONE*6),color)
	for emplacement in f.guns.emplacements:
		if emplacement.node.visible and emplacement.hp>0:
			mini.draw_circle(uv(emplacement.position),2.8,f.RED if emplacement.side<0 else f.GOLD)
	for v in f.vehicles:
		if v.hit_time<=0: continue
		var start=uv(v.hull.position)
		mini.draw_circle(start,6,f.RED,false,2)
		mini.draw_line(start,start+start.direction_to(uv(v.hit_source))*14,f.RED,2)
	mini.draw_circle(uv(f.focus),minf(37,f.distance*.48),Color("caffffff"),false,1)

func map_input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index==1:
		var p=(e.position-Vector2(92,92))/map_scale()
		f.focus=Vector3(p.x,1,p.y)

func draw_hits():
	var font=ThemeDB.fallback_font
	var row=72
	for v in f.vehicles:
		if v.hit_time<=0: continue
		var point=v.hull.position
		var origin=f.cam.unproject_position(point)
		var heading=(f.cam.unproject_position(v.hit_source)-origin).normalized()
		var color=Color("ff7456")
		if not f.cam.is_position_behind(point):
			var radius=clampf(3400/f.distance,54,130)
			draw_arc(origin,radius,heading.angle()-.48,heading.angle()+.48,24,color,5,true)
			var tip=origin+heading*(radius+23)
			var base=origin+heading*(radius+4)
			draw_colored_polygon(PackedVector2Array([tip,base+heading.orthogonal()*10,base-heading.orthogonal()*10]),color)
		var label="TREFFER   "+v.hit_text
		var width=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+30
		draw_rect(Rect2((size.x-width)/2,row,width,31),Color("32191bf5"))
		draw_string(font,Vector2((size.x-width)/2,row+21),label,HORIZONTAL_ALIGNMENT_CENTER,width,16,color)
		row+=33
	if f.selected==2:
		var reason=f.armor.stop_reason()
		if reason!="":
			draw_rect(Rect2(size.x/2-215,row,430,30),dark)
			draw_string(font,Vector2(size.x/2-215,row+21),reason,HORIZONTAL_ALIGNMENT_CENTER,430,16,f.GOLD)

func draw_drive():
	var v=f.armor
	if v.owner!=1 or v.hp<=0: return
	var font=ThemeDB.fallback_font
	var color=f.GOLD if v.reverse else blue
	var route=v.drive_route
	if v.hull.position.distance_to(v.goal)>.1:
		var a=f.cam.unproject_position(v.hull.position)
		for i in range(route.get("index",0),route.get("path",[]).size()):
			var b=f.cam.unproject_position(f.drive_grid.world(route.path[i]))
			draw_line(a,b,color,2,true)
			a=b
		if route.get("exact",true):
			var dest=f.cam.unproject_position(v.goal)
			draw_line(a,dest,color,2,true)
			draw_arc(dest,8,0,TAU,32,color,2,true)
	var y=size.y-120
	if v.charge>0: draw_string(font,Vector2(16,y-64),"ATX lädt · %d%%" % int(v.charge*20),HORIZONTAL_ALIGNMENT_LEFT,330,16,blue)
	if v.critical>=0:
		draw_string(font,Vector2(16,y-64),"KRITISCH · Reparieren! %ds" % ceili(14-v.critical),HORIZONTAL_ALIGNMENT_LEFT,330,16,f.RED)

func floating_status(point,title,color):
	if f.cam.is_position_behind(point): return
	var at=f.cam.unproject_position(point)
	var font=ThemeDB.fallback_font
	var w=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+14
	draw_rect(Rect2(at.x-w*.5,at.y-16,w,21),dark)
	draw_string(font,at-Vector2(w*.5,0),title,HORIZONTAL_ALIGNMENT_CENTER,w,13,color)

func draw_life():
	# Zurufe schweben über den Leuten, Nachrichten stehen links unter den Karten.
	var font=ThemeDB.fallback_font
	for c in f.life.calls:
		var p=c.p+Vector3.UP*3.1
		if f.cam.is_position_behind(p): continue
		var at=f.cam.unproject_position(p)
		var w=font.get_string_size(c.text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+18
		var box=Rect2(at.x-w*.5,at.y-18,w,24)
		draw_rect(box,Color("f2ead8e8") if not c.enemy else Color("43201cec"))
		draw_colored_polygon(PackedVector2Array([at+Vector2(-5,6),at+Vector2(5,6),at+Vector2(0,13)]),Color("f2ead8e8") if not c.enemy else Color("43201cec"))
		draw_string(font,Vector2(box.position.x,at.y-1),c.text,HORIZONTAL_ALIGNMENT_CENTER,w,14,Color("1b232b") if not c.enemy else Color("ffb39d"))
	for i in f.life.feed.size():
		var n=f.life.feed[i]
		var fade=clampf(n.until-f.battle.time,0,1)
		var y=size.y*.5+i*22
		draw_rect(Rect2(10,y-15,font.get_string_size(n.text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+16,20),Color(.03,.07,.12,.72*fade))
		draw_string(font,Vector2(18,y),n.text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(n.color,fade))

func draw_help():
	# Ein Satz Hilfe unten in der Mitte, zwischen Truppkarte und Befehlen.
	var text=f.helper.text
	if text=="": return
	var font=ThemeDB.fallback_font
	var wide=minf(470,size.x*.36)
	var inner=wide-58
	var tall=font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,inner,15).y
	var box=Rect2(size.x*.43-wide*.5,size.y-tall-34,wide,tall+20)
	var fade=clampf(minf(f.helper.until,14.0-f.helper.until)*3,0,1)
	draw_rect(box,Color(.03,.07,.12,.86*fade))
	draw_rect(Rect2(box.position,Vector2(4,box.size.y)),Color(green,fade))
	draw_circle(box.position+Vector2(25,box.size.y*.5),11,Color(green,.22*fade))
	draw_string(font,box.position+Vector2(14,box.size.y*.5+6),"?",HORIZONTAL_ALIGNMENT_CENTER,22,17,Color(green,fade))
	draw_multiline_string(font,box.position+Vector2(46,10+font.get_ascent(15)),text,HORIZONTAL_ALIGNMENT_LEFT,inner,15,-1,Color(.93,.97,1,fade))

func draw_barrages():
	# Auf welche Stellen gerade dauernd geschossen wird.
	for e in f.barrage.marks():
		var p=e[1]+Vector3.UP*.3
		if f.cam.is_position_behind(p): continue
		var at=f.cam.unproject_position(p)
		var beat=14+2*sin(f.battle.time*9)
		draw_arc(at,beat,0,TAU,32,Color(0,0,0,.45),4,true)
		draw_arc(at,beat,0,TAU,32,f.GOLD,2,true)
		for way in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]: draw_line(at+way*(beat-5),at+way*(beat+5),f.GOLD,2,true)

func draw_logistics():
	for team in f.squads:
		if team.enemy or team.hp<=0 or f.is_vehicle_rider(team): continue
		for i in team.ids.size():
			if f.groups.people[team.ids[i]].inventory.ammo<=0:
				floating_status(team.members[i]+Vector3.UP*2.35,"MUN LEER",f.RED)
	for v in f.vehicles:
		if v.hp<=0: continue
		if v.repairing and v.owner>=0:
			floating_status(v.hull.position+Vector3.UP*4.8,v.repair_label(),green)
		if v.owner!=1: continue
		var empty=[]
		if v.kind=="panzer":
			if v.inventory.cannon==0: empty.append("HE/AT")
			if v.inventory.mg<3: empty.append("MG")
			if v.atx==0: empty.append("ATX")
		elif v.inventory.cannon==0 if v.kind=="art" else v.inventory.mg<3: empty.append("MUNITION")
		if not empty.is_empty(): floating_status(v.hull.position+Vector3.UP*4," · ".join(empty)+" LEER",f.RED)

func _draw():
	draw_ranges(false)
	if f.front.enabled:
		draw_logistics()
		draw_barrages()
		draw_life()
		draw_help()
	if f.selected==2 and f.front.enabled: draw_drive()
	draw_hits()
	if f.reveal_map: draw_string(ThemeDB.fallback_font,Vector2(12,302),"ALLES SEHEN · AN",HORIZONTAL_ALIGNMENT_LEFT,190,13,f.GOLD)
	if f.facing_drag!=null:
		var center=f.cam.unproject_position(f.facing_drag.point)
		var d=center.direction_to(get_viewport().get_mouse_position())
		draw_arc(center,49,0,TAU,64,blue,2,true)
		draw_line(center,center+d*64,blue,3,true)
		draw_colored_polygon(PackedVector2Array([center+d*78,center+d*60+d.orthogonal()*9,center+d*60-d.orthogonal()*9]),blue)
	if f.groups.drag:
		var frame=Rect2(f.groups.start,f.groups.finish-f.groups.start).abs()
		draw_rect(frame,Color(.13,.75,.93,.14))
		draw_rect(frame,blue,false,1.5)
	var font=ThemeDB.fallback_font
	var x=size.x*.5
	var y=size.y
	var word="Flaggen" if f.front.hive==null else "Sporen"
	var text="Nachschub der Fregatte  %d    +%d/s     •     Sektoren  %d/%d" % [f.supplies,f.held,f.held,f.sectors.size()]
	if not f.docked():
		text="Fregatte im Orbit · Rückkehr in %d s   •   Sektoren %d/%d" % [ceili(f.flight),f.held,f.sectors.size()]
	if f.front.enabled and f.ship.dead: text="Fregatte verloren    •     Nachschub %d     •     %s  %d/%d     •     Ziel: %s     •     %s" % [f.supplies,word,f.held,f.sectors.size(),f.front.goal_text(f),f.front.clock_text(f)]
	if f.front.enabled and f.docked(): text="Nachschub  %d    +%d/s     •     %s  %d/%d     •     Ziel: %s     •     %s" % [f.supplies,roundi(f.front.supply_rate(f)),word,f.held,f.sectors.size(),f.front.goal_text(f),f.front.clock_text(f)]
	if f.front.stand!=null and f.docked(): text="Nachschub  %d    +%d/s     •     %s     •     %s"%[f.supplies,roundi(f.front.supply_rate(f)),f.front.goal_text(f),f.front.clock_text(f)]
	if f.front.enabled and f.front.hold>0 and not f.front.finished: text="%s halten   %d / 15 s"%[f.front.volk.goal_name(),f.front.hold]
	var half=(310 if f.front.hive==null else 345) if f.front.enabled else 254
	var letters=17
	if f.front.enabled:
		# Die Leiste wächst mit dem Text, und reicht der Platz nicht, wird die Schrift kleiner. Die Uhr muss immer draufpassen.
		half=clampf(snappedf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x*.5+24,10),half,maxf(half,x-290))
		while letters>11 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x>half*2-16: letters-=1
	draw_rect(Rect2(x-half,17,half*2,45),dark)
	draw_rect(Rect2(x-half,17,half*2,45),Color("405261"),false,1)
	draw_string(font,Vector2(x-half,45),text,HORIZONTAL_ALIGNMENT_CENTER,half*2,letters,green)
	var status_y=y-130 if f.front.enabled else command_row.position.y-6 if command_row.visible else y-18
	if f.selected==2 or not f.groups.chosen.is_empty():
		var top=y+command_plate.offset_top
		if f.front.enabled:
			for area in [unit_area,command_area]:
				if not area.visible: continue
				draw_rect(area.get_rect(),Color("08131fe8"))
				draw_rect(area.get_rect(),Color("476579"),false,1.5)
			if f.pilot.active() and f.selected==2:
				# Beim Selbststeuern bleibt links nur das Panzerbild mit der Panzerung, die Mitte gehört der Waffenleiste.
				var box=Rect2(8,top,238,y-8-top)
				draw_rect(box,Color("08131fe8"))
				draw_rect(box,Color("476579"),false,1.5)
		else:
			draw_rect(Rect2(0,top,size.x,y-top),Color("08131ff3"))
			draw_line(Vector2(0,top),Vector2(size.x,top),Color("476579"),2)
		draw_unit_panel(y)
		x=(390+size.x-10)*.5
		if f.front.enabled:
			var tank=f.selected==2
			x=command_area.position.x+command_area.size.x*.5
			status_y=command_area.position.y+34
			if tank: draw_crew(font,top)
			else: draw_string(font,Vector2(14,top+26),bond(),HORIZONTAL_ALIGNMENT_LEFT,195,13,blue)
	if not f.pilot.active() and (f.mode!="" or f.notice_time>0 or f.paused or f.armor.repairing or f.selected==2 or f.groups.chosen.size()>0):
		var msg=f.orders.text if f.mode!="" or f.notice_time>0 or f.paused else f.primary_armor.status.text
		if f.mode=="" and f.notice_time<=0 and not f.paused and not f.armor.repairing and f.selected!=2:
			msg="%d ausgewählt" % f.groups.chosen.size()
			if f.groups.chosen.size()==1:
				var unit=f.groups.people[f.groups.chosen[0]]
				msg="%s   •   %d LP" % [unit.role,ceili(unit.hp)]
			var concealed=f.groups.chosen.all(func(id):
				var soldier=f.groups.people[id]
				return f.vision.in_bush(soldier.pos) and soldier.get("revealed_until",0.0)<=f.vision.time
			)
			if concealed: msg+="   •   Im Busch"
			elif f.groups.chosen.all(func(id):
				var team=f.groups.find_unit(id)
				return team.cover>=0 and f.lines[team.cover].get("house",false)
			): msg+="   •   Hauswand"
			elif f.groups.chosen.all(func(id):
				var team=f.groups.find_unit(id)
				return team.follow.has(id) and team.follow_edge!="heck"
			): msg+="   •   Seitendeckung"
			if f.groups.chosen.all(func(id): return f.groups.people[id].prone): msg+="   •   Liegend"
			elif f.groups.chosen.all(func(id): return f.groups.people[id].crouched): msg+="   •   Geduckt"
		var width=maxf(240,command_area.size.x-16) if f.front.enabled and command_plate.visible else 512
		draw_string(font,Vector2(x-width*.5,status_y-12),msg,HORIZONTAL_ALIGNMENT_CENTER,width,13 if f.front.enabled else 15,f.GOLD)

func draw_crew(font,top):
	var v=f.armor
	var column=14
	for zone in v.plates:
		var tint=green if v.plates[zone]==100 else f.GOLD if v.plates[zone]>30 else f.RED
		draw_string(font,Vector2(column,top+26),"%s %d%%" % [zone,v.plates[zone]],HORIZONTAL_ALIGNMENT_LEFT,77,11,tint)
		column+=77
	if f.pilot.active(): return
	draw_string(font,Vector2(248,top+26),"BESATZUNG   %d/5" % v.aboard.size(),HORIZONTAL_ALIGNMENT_LEFT,165,13,blue)
	for i in 5:
		var tint=green if v.staffed(i) else f.RED
		var at=Vector2(249,top+58+22*i)
		draw_circle(at+Vector2(4,-4),3.5,tint)
		draw_string(font,at+Vector2(15,0),v.SEATS[i],HORIZONTAL_ALIGNMENT_LEFT,104,12,Color.WHITE)
		draw_string(font,at+Vector2(117,0),"#%d" % v.aboard[i] if v.staffed(i) else "frei",HORIZONTAL_ALIGNMENT_RIGHT,42,12,tint)

const Symbole=preload("res://boden/symbole.gd")
var glyph_cache={}

func command_icon(id):
	if not glyph_cache.has(id): glyph_cache[id]=Symbole.texture(id)
	return glyph_cache[id]

func ammo_fraction(ids,v=null):
	if v!=null: return clampf((v.inventory.cannon*20+v.inventory.mg)/1000.0,0,1)
	var capacity=0
	var count=0
	for id in ids:
		var person=f.groups.people[id]
		capacity+=400 if person.role=="MG" else 120 if person.role=="Schützen" else 60
		count+=person.inventory.get("ammo",0)
	return clampf(float(count)/maxi(1,capacity),0,1)

func draw_unit_panel(y):
	var v=f.armor
	var font=ThemeDB.fallback_font
	var origin=Vector2(12,y-126)
	draw_set_transform(origin)
	draw_rect(Rect2(0,0,222,116),Color("112231"))
	draw_rect(Rect2(0,0,222,116),Color("466275"),false,1)
	var ids=f.groups.chosen
	if f.selected==2:
		var steel=Color("7594a6")
		var warn=Color("ffca48")
		var dead=Color("ff505d")
		var shell=dead if v.hp<=0 else (warn if v.hp<100 else steel)
		for x in [9,68]:
			draw_rect(Rect2(x,22,12,83),dead if v.track or v.hp<=0 else steel)
			for i in 10: draw_line(Vector2(x,25+i*8),Vector2(x+12,25+i*8),dark,2)
		draw_rect(Rect2(23,21,43,86),shell)
		draw_rect(Rect2(26,26,37,77),Color("243849"))
		draw_rect(Rect2(27,79,35,22),dead if v.engine or v.hp<=0 else steel)
		for i in 4: draw_line(Vector2(30,82+i*5),Vector2(59,82+i*5),dark,2)
		draw_circle(Vector2(44,55),17,steel)
		draw_circle(Vector2(44,55),12,Color("263b4a"))
		draw_rect(Rect2(40,5,8,47),dead if v.gun or v.hp<=0 else blue)
		draw_string(font,Vector2(90,20),"%s   %d%%" % [v.spec.name.to_upper(),v.hp],HORIZONTAL_ALIGNMENT_LEFT,112,12 if v.spec.name.length()>9 else 13,shell if v.hp<100 else green)
		if f.front.enabled:
			for zone in v.plates:
				var tint=dead if v.hp<=0 or v.plates[zone]<=30 else warn if v.plates[zone]<100 else steel
				if zone=="Seite":
					for x in [23,62]: draw_rect(Rect2(x,26,4,73),tint)
				else: draw_rect(Rect2(23,21 if zone=="Front" else 102,43,5),tint)
		var entries=[["Wanne",v.hp<=0],["Kette",v.track],["Motor",v.engine],["Kanone",v.gun]]
		for i in entries.size():
			var off=entries[i][1] or v.hp<=0
			var damaged=i==0 and v.hp<100
			var tint=dead if off else (warn if damaged else green)
			draw_rect(Rect2(91,29+i*16,6,6),tint)
			draw_string(font,Vector2(103,36+i*16),entries[i][0]+("  AUS" if off else ("  Treffer" if damaged else "")),HORIZONTAL_ALIGNMENT_LEFT,116,12,tint)
		ammo_symbol(Vector2(90,100),v.inventory.cannon,false)
		ammo_symbol(Vector2(151,100),v.inventory.mg,true)
	elif not ids.is_empty():
		var unit=f.groups.people[ids[0]]
		var hp=0.0
		var ammo=0
		var grenades=0
		for id in ids:
			var person=f.groups.people[id]
			hp+=person.hp
			ammo+=person.inventory.get("ammo",0)
			grenades+=person.inventory.get("grenades",0)
		var roles=[]
		for id in ids:
			var role=f.groups.people[id].role
			if not roles.has(role): roles.append(role)
		if roles.size()==1:
			draw_texture_rect(role_icons.get(unit.role,icons[0]),Rect2(-21,9,130,96),false)
		else:
			var rows=ceili(roles.size()/2.0)
			var height=minf(51,106.0/rows)
			for i in roles.size():
				var at=Vector2(22+40*(i%2),58+(floori(i/2.0)-(rows-1)*.5)*height)
				var extent=Vector2(height*1.35,height)
				draw_texture_rect(role_icons.get(roles[i],icons[0]),Rect2(at-extent*.5,extent),false)
		draw_string(font,Vector2(85,24),(unit.get("name",unit.role) if ids.size()==1 else "%d SOLDATEN" % ids.size()),HORIZONTAL_ALIGNMENT_LEFT,136,14,blue)
		draw_rect(Rect2(85,35,122,6),dark)
		draw_rect(Rect2(85,35,122*hp/(100*ids.size()),6),green)
		draw_string(font,Vector2(85,61),("%s · %d%%"%[f.life.RANKS[f.life.level(unit)],roundi(hp)] if ids.size()==1 and f.front.enabled else "Leben   %d%%" % roundi(hp/ids.size())),HORIZONTAL_ALIGNMENT_LEFT,135,13,Color.WHITE)
		if f.front.enabled:
			var ratio=ammo_fraction(ids)
			draw_string(font,Vector2(85,77),"Munition   %d%%" % roundi(ratio*100),HORIZONTAL_ALIGNMENT_LEFT,135,12,f.GOLD if ratio>.15 else f.RED)
			if f.front.luft.on:
				var left=f.front.luft.share(ids)
				draw_string(font,Vector2(178,77),"Luft %d%%"%roundi(left*100),HORIZONTAL_ALIGNMENT_LEFT,50,11,Color("8fd8ff") if left>.3 else f.RED)
		ammo_symbol(Vector2(86,96),ammo,true)
		draw_texture_rect(command_icon("grenade"),Rect2(149,82,26,26),false)
		draw_string(font,Vector2(180,101),str(grenades),HORIZONTAL_ALIGNMENT_LEFT,43,13,blue)
	draw_set_transform(Vector2.ZERO)

func ammo_symbol(at,count,belt):
	for i in (3 if belt else 1):
		var pos=at+Vector2(0,i*5-5 if belt else 0)
		var h=1.6 if belt else 4.0
		draw_colored_polygon(PackedVector2Array([pos+Vector2(0,-h),pos+Vector2(14,-h),pos+Vector2(20,0),pos+Vector2(14,h),pos+Vector2(0,h)]),f.GOLD)
	draw_string(ThemeDB.fallback_font,at+Vector2(24,5),str(count),HORIZONTAL_ALIGNMENT_LEFT,44,13,blue)


var rims={}
func rim(skinned):
	# Roter Umriss: dieselbe Form noch einmal, etwas aufgeblasen und von innen gesehen. Immer gleich dünn auf dem Bildschirm.
	if rims.has(skinned): return rims[skinned]
	var code="shader_type spatial;\nrender_mode cull_front,unshaded,shadows_disabled,fog_disabled;\nvoid vertex(){\n}\n"
	if skinned: code=preload("res://boden/soldat.gdshader").code.replace("shader_type spatial;","shader_type spatial;\nrender_mode cull_front,unshaded,shadows_disabled,fog_disabled;")
	var head=code.substr(0,code.find("void fragment(){")) if skinned else code
	var end=head.rfind("}")
	head=head.substr(0,end)+"	VERTEX+=NORMAL*clamp(length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz)*%s,%s,.16);\n}\n"
	head=head%(["0.0016","0.018"] if skinned else ["0.0010","0.012"])
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=head+"void fragment(){\n	ALBEDO=vec3(1.0,.06,.04);\n}\n"
	if skinned: mat.set_shader_parameter("poses",preload("res://boden/soldat.gd").prepare())
	rims[skinned]=mat
	return mat

func foe_badge(s):
	# Gegner haben einen roten Umriss. Aus der Ferne kommt ein kleiner Punkt dazu, sonst gehen sie im Gelände unter.
	var label=s.label
	if not label.has_meta("badge"):
		label.set_meta("badge",true)
		label.text=""
		label.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		label.custom_minimum_size=Vector2(12,12)
		label.draw.connect(func():
			label.draw_circle(Vector2(6,6),5.5,Color(0,0,0,.55))
			label.draw_circle(Vector2(6,6),4.0,f.RED))
		var mat=s.node.material_override
		if s.has("rig") and mat is ShaderMaterial and mat.shader==preload("res://boden/soldat.gdshader"): mat.next_pass=rim(true)
		elif mat is ShaderMaterial: mat.set_shader_parameter("saum",1.0)
	label.size=Vector2(12,12)
	label.self_modulate.a=smoothstep(34,52,f.distance)

func mark_vehicles():
	for v in f.vehicles:
		if v.has_meta("rim")==(v.owner<0 and v.hp>0): continue
		if v.owner<0 and v.hp>0: v.set_meta("rim",true)
		else: v.remove_meta("rim")
		for part in v.hull.find_children("*","MeshInstance3D",true,false)+[v.hull]:
			if part is MeshInstance3D: part.material_overlay=rim(false) if v.has_meta("rim") else null

func flag_badge(label,point,color):
	# Runde Flaggenmarke: Der Ring füllt sich, während die Flagge die Seite wechselt.
	if not label.has_meta("ring"):
		var disc=f.panel(Color("08131fe8"),color)
		disc.set_border_width_all(2)
		disc.set_corner_radius_all(17)
		disc.content_margin_left=12
		disc.content_margin_right=12
		disc.content_margin_top=4
		disc.content_margin_bottom=4
		label.set_meta("ring",disc)
		label.add_theme_stylebox_override("normal",disc)
		label.add_theme_font_size_override("font_size",18)
		label.custom_minimum_size=Vector2(34,34)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		label.reset_size()
	var disc=label.get_meta("ring")
	if disc.border_color!=color or not label.has_theme_color_override("font_color"):
		disc.border_color=color
		label.add_theme_color_override("font_color",color.lightened(.35))
