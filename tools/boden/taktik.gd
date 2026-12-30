extends Control

var f
var list=GridContainer.new()
var cards=[]
var inventory_panel=PanelContainer.new()
var skills_panel=PanelContainer.new()
var skill_actions={}
var inventory_text=Label.new()
var inventory_picker=OptionButton.new()
var infantry_commands=[]
var ride_command: Button
var tank_hint=Label.new()
var scroll=ScrollContainer.new()
var mini=Control.new()
var blue=Color("69d8ff")
var green=Color("62e3a7")
var dark=Color("09151fed")
var icons=[]
var role_icons={}
var names=["Schützen","MG","Panzer","Pioniere","Besatzung"]


func portrait(tank,role=""):
	var viewport=SubViewport.new()
	viewport.size=Vector2i(154,110)
	viewport.transparent_bg=true
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(viewport)
	var model=f.body(f.kit.tank() if tank else f.role_meshes.get(role,f.troop_mesh))
	viewport.add_child(model)
	if tank:
		var head=f.body(f.kit.turret())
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
	add_child(scroll)
	scroll.position=Vector2(14,18)
	scroll.size=Vector2(284,426)
	scroll.mouse_filter=Control.MOUSE_FILTER_PASS
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	list.columns=2
	add_child(mini)
	mini.size=Vector2(185,185)
	mini.set_anchors_preset(PRESET_BOTTOM_LEFT)
	mini.set_offsets_preset(PRESET_BOTTOM_LEFT,PRESET_MODE_KEEP_SIZE,14)
	mini.draw.connect(draw_map)
	mini.gui_input.connect(map_input)
	var options=f.action(self,"Karte",toggle)
	options.set_anchors_preset(PRESET_TOP_RIGHT)
	options.set_offsets_preset(PRESET_TOP_RIGHT,PRESET_MODE_MINSIZE,14)
	build_inventory()
	build_skills()
	f.map_controls.hide()
	f.enemy_button.hide()
	f.enemy_faction_button.hide()
	f.armor.bar.hide()
	f.armor.status.hide()
	f.objective.hide()
	f.orders.hide()
	var infantry_row=HBoxContainer.new()
	add_child(infantry_row)
	for setting in ["crouched","hold_fire"]:
		infantry_commands.append(f.action(infantry_row,"",f.infantry_order.bind(setting)))
	ride_command=f.action(infantry_row,"Aufsitzen",f.ride_selection)
	ride_command.custom_minimum_size=Vector2(122,40)
	ride_command.add_theme_font_size_override("font_size",14)
	for button in infantry_commands:
		button.custom_minimum_size=Vector2(122,40)
		button.add_theme_font_size_override("font_size",14)
	infantry_row.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	infantry_row.offset_left=-400
	infantry_row.offset_right=-14
	infantry_row.offset_top=-184
	infantry_row.offset_bottom=-144
	var row=f.hud.get_node("Befehle")
	for i in 4: row.get_child(i).hide()
	for child in f.armor.bar.get_children():
		child.reparent(row)
	f.action(row,"U  Gruppe",f.groups.group)
	f.action(row,"I  Teilen",f.groups.group.bind(true))
	for b in row.get_children():
		b.custom_minimum_size=Vector2(66,47)
		b.add_theme_font_size_override("font_size",14)
		b.text=b.text.replace("Testtreffer","Test")
		var style=f.panel(dark,Color("405261"))
		style.set_content_margin_all(7)
		b.add_theme_stylebox_override("normal",style)
	row.offset_left=60
	row.offset_right=60
	row.offset_top=-63
	row.offset_bottom=-14
	row.add_theme_constant_override("separation",3)
	f.enemy_button.offset_top=85
	f.enemy_button.offset_bottom=136

func build_inventory():
	var button=f.action(self,"Inventar",func():
		skills_panel.hide()
		inventory_panel.visible=not inventory_panel.visible)
	button.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	button.offset_left=-130
	button.offset_right=-14
	button.offset_top=-239
	button.offset_bottom=-193
	button.custom_minimum_size=Vector2(116,44)
	var ship_button=f.action(self,"Fregatte",func():
		f.focus=f.headquarters.position+Vector3.UP
		skills_panel.hide()
		inventory_panel.show()
	)
	ship_button.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	ship_button.offset_left=-254
	ship_button.offset_right=-134
	ship_button.offset_top=-239
	ship_button.offset_bottom=-193
	ship_button.custom_minimum_size=Vector2(120,44)
	add_child(inventory_panel)
	inventory_panel.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	inventory_panel.offset_left=-282
	inventory_panel.offset_right=-14
	inventory_panel.offset_top=-245
	inventory_panel.offset_bottom=-245
	inventory_panel.grow_horizontal=GROW_DIRECTION_BEGIN
	inventory_panel.grow_vertical=GROW_DIRECTION_BEGIN
	inventory_panel.add_theme_stylebox_override("panel",f.panel(dark,blue))
	var content=VBoxContainer.new()
	inventory_panel.add_child(content)
	content.add_child(inventory_text)
	content.add_child(inventory_picker)
	var items=f.stockroom.LABELS.keys()
	for key in items: inventory_picker.add_item(f.stockroom.LABELS[key])
	inventory_picker.select(items.find(f.stockroom.item))
	inventory_picker.focus_mode=FOCUS_NONE
	inventory_picker.item_selected.connect(func(index): f.stockroom.item=items[index])
	for order in ["Geben","Einlagern","Entnehmen"]:
		f.action(content,order,f.command.bind(order)).custom_minimum_size=Vector2(0,32)
	f.action(content,"3 Schützen  ·  45 Nachschub",f.call_reinforcements).custom_minimum_size=Vector2(0,32)
	inventory_panel.hide()

func build_skills():
	var button=f.action(self,"Fähigkeiten",func():
		inventory_panel.hide()
		skills_panel.visible=not skills_panel.visible
	)
	button.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	button.offset_left=-397
	button.offset_right=-258
	button.offset_top=-239
	button.offset_bottom=-193
	button.custom_minimum_size=Vector2(120,44)
	add_child(skills_panel)
	skills_panel.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	skills_panel.offset_left=-281
	skills_panel.offset_right=-14
	skills_panel.offset_top=-245
	skills_panel.offset_bottom=-245
	skills_panel.grow_horizontal=GROW_DIRECTION_BEGIN
	skills_panel.grow_vertical=GROW_DIRECTION_BEGIN
	skills_panel.add_theme_stylebox_override("panel",f.panel(dark,blue))
	var content=VBoxContainer.new()
	skills_panel.add_child(content)
	f.action(content,"Selbst verbinden",f.abilities.self_heal).custom_minimum_size=Vector2(0,32)
	for order in f.abilities.ORDERS:
		var action=f.action(content,order,f.abilities.begin.bind(order))
		action.custom_minimum_size=Vector2(0,32)
		skill_actions[order]=action
	skills_panel.hide()

func refresh_inventory():
	if not inventory_panel.visible: return
	var carriers=f.stockroom.selected()
	var lines=PackedStringArray()
	var nearby=null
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
		if count>0 or key==f.stockroom.item or (key=="ammo" and f.selected!=2) or (key=="cannon" and f.selected==2):
			lines.append("%s   %d%s" % [heading,count,warehouse])
	inventory_text.text="\n".join(lines) if not carriers.is_empty() else "Einheit wählen"

func toggle():
	f.map_controls.visible=not f.map_controls.visible
	f.enemy_button.visible=f.map_controls.visible
	f.enemy_faction_button.visible=f.map_controls.visible
	if not f.map_controls.visible: f.number_field.release_focus()

func add_card():
	var b=Button.new()
	b.focus_mode=FOCUS_NONE
	b.custom_minimum_size=Vector2(128,64)
	list.add_child(b)
	var picture=TextureRect.new()
	b.add_child(picture)
	picture.position=Vector2(1,2)
	picture.size=Vector2(61,56)
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter=MOUSE_FILTER_IGNORE
	var label=Label.new()
	b.add_child(label)
	label.position=Vector2(53,5)
	label.add_theme_font_size_override("font_size",13)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	var health=ColorRect.new()
	b.add_child(health)
	health.position=Vector2(4,58)
	health.mouse_filter=MOUSE_FILTER_IGNORE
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

func update_cards():
	refresh_inventory()
	var cursor=get_viewport().get_mouse_position()
	tank_hint.text=f.tank_hover_text(cursor) if get_viewport().gui_get_hovered_control()==null else ""
	tank_hint.visible=not tank_hint.text.is_empty()
	if tank_hint.visible:
		tank_hint.reset_size()
		tank_hint.position=(cursor+Vector2(17,19)).clamp(Vector2.ZERO,size-tank_hint.size)
	if skills_panel.visible:
		for order in skill_actions:
			skill_actions[order].disabled=not f.abilities.has_role(f.abilities.ROLES[order])
	var ids_selected=f.groups.chosen
	var has_infantry=f.selected!=2 and not ids_selected.is_empty()
	infantry_commands[0].text="C  Aufstehen" if has_infantry and ids_selected.all(func(id): return f.groups.people[id].crouched) else "C  Ducken"
	infantry_commands[1].text="V  Feuer frei" if has_infantry and ids_selected.all(func(id): return f.groups.people[id].hold_fire) else "V  Feuer einstellen"
	for button in infantry_commands: button.visible=has_infantry
	var chosen_riders=ids_selected.any(func(id): return f.riding_vehicle(f.groups.find_unit(id))!=null)
	var occupied=f.deck.riders.size()
	ride_command.text="Absitzen (%d/4)" % occupied if chosen_riders or f.selected==2 and occupied>0 else "Aufsitzen (%d/4)" % occupied
	if (f.selected==2 and occupied==0 and not f.deck.waiting.is_empty()) or (not chosen_riders and ids_selected.any(func(id): return f.deck.waiting.has(id))):
		ride_command.text="Aufsitzen abbrechen"
	ride_command.visible=has_infantry or (f.selected==2 and (occupied>0 or not f.deck.waiting.is_empty()))
	ride_command.disabled=f.armor.owner!=1 or f.armor.hp<=0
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
		if not tank:
			title=f.groups.people[ids[0]].role
			for id in ids:
				var person=f.groups.people[id]
				hp+=person.hp/(ids.size()*100.0)
				if title!=person.role: title="Verband"
			title=title.replace("Besatzung","Crew").replace("Mechaniker","Technik")
		b.get_child(0).texture=role_icons.get(title,icons[int(tank)])
		var detail="%d%%" % vehicle.hp if tank else "%d · %d%%" % [ids.size(),roundi(hp*100)]
		b.disabled=hp<=0
		b.get_child(1).text=title+"\n"+detail
		b.get_child(1).modulate=blue if picked else Color.WHITE
		b.get_child(2).size=Vector2(120*hp,3)
		b.get_child(2).color=green if hp>.4 else f.RED
		b.get_theme_stylebox("normal").border_color=blue if picked else Color("415561")
		b.modulate=Color.WHITE if hp>0 else Color(.5,.5,.5)
	mini.queue_redraw()
	queue_redraw()

func uv(p):
	return Vector2(92,92)+Vector2(p.x,p.z)*2.22

func draw_map():
	mini.draw_rect(Rect2(0,0,185,185),dark)
	mini.draw_circle(uv(f.headquarters.position),4.6,blue)
	mini.draw_circle(uv(f.headquarters.position),2.0,dark)
	mini.draw_rect(Rect2(0,0,185,185),Color("668094"),false,2)
	for line in f.lines:
		if not line.broken:
			var pts=PackedVector2Array()
			for p in line.curve.get_baked_points(): pts.append(uv(p))
			mini.draw_polyline(pts,Color("957e60"),2)
	for point in f.sectors:
		mini.draw_circle(uv(point.pos),9,blue if point.owner==1 else (f.RED if point.owner==-1 else f.GOLD),false,1.7)
	for bush in f.abilities.bushes:
		mini.draw_circle(uv(bush),4.5,Color("3a5947"))
	for s in f.squads:
		if s.hp<=0: continue
		if not s.enemy:
			mini.draw_circle(uv(s.pos),3,green)
			continue
		var contacts=f.vision.visible_members(s,false)
		if not contacts.is_empty(): mini.draw_circle(uv(s.members[contacts[0]]),3,f.RED)
	for vehicle in f.vehicles:
		if vehicle.hull.visible:
			var color=f.RED if vehicle.owner<0 else (blue if vehicle.owner==1 else f.GOLD)
			mini.draw_rect(Rect2(uv(vehicle.hull.position)-Vector2.ONE*3,Vector2.ONE*6),color)
	for emplacement in f.guns.emplacements:
		if emplacement.node.visible and emplacement.hp>0:
			mini.draw_circle(uv(emplacement.position),2.8,f.RED if emplacement.side<0 else f.GOLD)
	mini.draw_circle(uv(f.focus),minf(37,f.distance*.48),Color("caffffff"),false,1)

func map_input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index==1:
		var p=(e.position-Vector2(92,92))/2.22
		f.focus=Vector3(p.x,1,p.y)

func _draw():
	if f.groups.drag:
		var frame=Rect2(f.groups.start,f.groups.finish-f.groups.start).abs()
		draw_rect(frame,Color(.13,.75,.93,.14))
		draw_rect(frame,blue,false,1.5)
	var font=ThemeDB.fallback_font
	var x=size.x*.5
	var y=size.y
	var text="Vorrat %d   +%d/s     •     %d/%d Sektoren" % [f.supplies,f.held,f.held,f.sectors.size()]
	if not f.stockroom.selected().is_empty():
		var ammunition="cannon" if f.selected==2 else "ammo"
		var count=f.stockroom.total(ammunition)
		text+="    •    " + ("%d Schuss" % count if count>0 else "Munition leer")
		if f.selected!=2: text+="    •    %d Handgranaten" % f.stockroom.total("grenades")
	draw_rect(Rect2(x-285,y-100,570,30),dark)
	draw_string(font,Vector2(x-285,y-79),text,HORIZONTAL_ALIGNMENT_CENTER,570,14,green)
	if f.mode!="" or f.notice_time>0 or f.paused or f.armor.repairing or f.selected==2 or f.groups.chosen.size()>0:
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
		draw_rect(Rect2(x-256,y-135,512,31),dark)
		draw_string(font,Vector2(x-256,y-113),msg,HORIZONTAL_ALIGNMENT_CENTER,512,15,f.GOLD)
