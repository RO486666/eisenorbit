extends Control
## Startseite der Handyversion: Runde einstellen und los. Das Hauptspiel hat dafür sein eigenes Menü.

const Volk=preload("res://boden/volk.gd")
const Jobs=preload("res://boden/missionen.gd")
const Worlds=preload("res://boden/welten.gd")
const Plans=preload("res://boden/ortsplan.gd")
const SCENE="res://boden/gefecht.tscn"
const INK=Color("0d1a26")
const CYAN=Color("7edaff")
const GOLD=Color("ffb454")
const LEVELS=["Leicht","Normal","Hart"]
var about=Label.new()
var rows=VBoxContainer.new()
var go=Button.new()

func _ready():
	var tree=get_tree()
	get_window().content_scale_factor=preload("res://boden/finger.gd").SCALE
	for pair in [["fraktion","union"],["volk","dominat"],["haerte",0],["auftrag","angriff"],["planet","terra"],["groesse",0],["wurf",randi_range(1,999999)]]:
		if not tree.has_meta(pair[0]): tree.set_meta(pair[0],pair[1])
	var back=TextureRect.new()
	back.texture=preload("res://boden/quelle.gd").picture("bodenkampf.webp")
	back.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.modulate=Color(.5,.55,.62)
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",box(Color(INK,.92),Color(CYAN,.4),20))
	var middle=CenterContainer.new()
	add_child(middle)
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	middle.add_child(panel)
	var content=VBoxContainer.new()
	content.add_theme_constant_override("separation",9)
	panel.add_child(content)
	var title=Label.new()
	title.text="EISENORBIT  ·  BODENKAMPF"
	title.add_theme_font_size_override("font_size",26)
	title.add_theme_color_override("font_color",CYAN)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	rows.add_theme_constant_override("separation",7)
	content.add_child(rows)
	about.custom_minimum_size=Vector2(700,46)
	about.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_font_size_override("font_size",15)
	about.add_theme_color_override("font_color",Color("b8c9d6"))
	content.add_child(about)
	style(go,false)
	go.text="LANDEN"
	go.custom_minimum_size=Vector2(0,58)
	go.add_theme_font_size_override("font_size",24)
	go.add_theme_color_override("font_color",GOLD)
	go.pressed.connect(start)
	content.add_child(go)
	refresh()

func box(fill,line,pad=10):
	var b=StyleBoxFlat.new()
	b.bg_color=fill
	b.border_color=line
	b.set_border_width_all(2)
	b.set_corner_radius_all(6)
	b.set_content_margin_all(pad)
	return b

func style(b,on):
	b.focus_mode=FOCUS_NONE
	b.add_theme_font_size_override("font_size",17)
	for state in ["normal","hover"]: b.add_theme_stylebox_override(state,box(Color("1d4258") if on else Color("132438"),CYAN if on else Color("3a5668"),6))
	b.add_theme_stylebox_override("pressed",box(Color("174861"),GOLD,6))
	b.add_theme_color_override("font_color",Color.WHITE if on else Color("9fb4c2"))

func choices():
	var folk=func(list): return list.map(func(id): return [id,Volk.NAMES[id]])
	var hive=get_tree().get_meta("volk")=="schwarm"
	# Die Brut kennt nur einen Auftrag: ausrotten.
	var jobs=[["angriff","Ausrotten"]] if hive else [["angriff","Fabrik"],["sabotage","Sabotage"],["rettung","Rettung"],["bergung","Bergung"],["konvoi","Konvoi"],["kopfgeld","Kopfgeld"]]
	var me=get_tree().get_meta("fraktion")
	return [
		["Du spielst","fraktion",folk.call(["union","dominat","vael"])],
		["Gegner","volk",folk.call(["union","dominat","vael","schwarm"].filter(func(id): return id!=me))],
		["Auftrag","auftrag",jobs],
		["Stärke","haerte",[[0,"Leicht"],[1,"Normal"],[2,"Hart"]]],
		["Karte","groesse",range(Plans.SIZES.size()).map(func(i): return [i,Plans.SIZES[i][0]])]]

func refresh():
	var tree=get_tree()
	for c in rows.get_children(): c.free()
	for row in choices():
		var key=row[1]
		if not row[2].any(func(o): return o[0]==tree.get_meta(key)): tree.set_meta(key,row[2][0][0])
		var line=new_line(row[0])
		for option in row[2]: line.add_child(button(option[1],tree.get_meta(key)==option[0],pick.bind(key,option[0])))
	var line=new_line("Planet")
	line.add_child(button("<",false,turn.bind(-1)))
	var world=button(Worlds.WORLDS[tree.get_meta("planet")].name,true,turn.bind(1))
	line.add_child(world)
	world.size_flags_stretch_ratio=4
	line.add_child(button(">",false,turn.bind(1)))
	var hive=tree.get_meta("volk")=="schwarm"
	about.text=(Volk.ABOUT.schwarm if hive else Jobs.ORDERS[tree.get_meta("auftrag")][1])+"\n"+Worlds.WORLDS[tree.get_meta("planet")].text

func new_line(text):
	var line=HBoxContainer.new()
	line.add_theme_constant_override("separation",7)
	rows.add_child(line)
	var name_=Label.new()
	name_.text=text
	name_.custom_minimum_size.x=105
	name_.add_theme_font_size_override("font_size",17)
	line.add_child(name_)
	return line

func button(text,on,call_):
	var b=Button.new()
	style(b,on)
	b.text=text
	b.custom_minimum_size=Vector2(60,44)
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.pressed.connect(call_)
	return b

func pick(key,value):
	get_tree().set_meta(key,value)
	refresh.call_deferred()

func turn(step):
	var names=Worlds.WORLDS.keys()
	pick("planet",names[posmod(names.find(get_tree().get_meta("planet"))+step,names.size())])

func start():
	# Das Bauen der Karte dauert auf dem Handy, der Knopf sagt es vorher.
	go.text="Karte wird gebaut, beim ersten Mal dauert es länger …"
	go.disabled=true
	get_tree().set_meta("wurf",randi_range(1,999999))
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(SCENE)

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: get_tree().quit()
