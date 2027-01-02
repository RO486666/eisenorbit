extends Node
## Steuerung mit dem Finger. Sie übersetzt Gesten in die Mausbefehle, die das Gefecht schon kennt:
## Antippen wählt aus oder gibt den Befehl, Ziehen schiebt die Karte, zwei Finger zoomen und drehen.
## Halten und loslassen schickt die Leute an die gezeigte Stelle, Halten und ziehen wählt mit einem Rahmen aus.
## Zum Ausprobieren am PC: --touch-test hinter zwei Strichen anhängen.

const HOLD=.34
const SLOP=16.0
## So weit darf ein Finger neben einem Mann liegen, in Bildpunkten der Oberfläche.
const NEAR_OWN=34.0
const NEAR_FOE=32.0
const DOUBLE=.32
const LINES=["Graben","Sandsäcke"]
## Die Oberfläche ist für einen Monitor gebaut, auf dem Handy wird alles größer.
const SCALE=1.3
var f
var fingers={}
var start=Vector2.ZERO
var held=0.0
## "" nichts, "tap" Finger liegt, "pan" Karte schieben, "pinch" zwei Finger,
## "hold" lange gedrückt, "frame" Auswahlrahmen, "line" Graben oder Sandsäcke ziehen
var act=""
var last_tap=-9.0
var last_spot=Vector2.ZERO
var clock=0.0
var bar

static func wanted(): return OS.has_feature("mobile") or Engine.has_meta("finger") or "--touch-test" in OS.get_cmdline_user_args()

func setup(field):
	f=field
	f.add_child(self)
	# Knöpfe und Karte verstehen nur die Maus, darum macht Godot aus jedem Finger zusätzlich einen Mausklick.
	Input.emulate_mouse_from_touch=true
	if f.embedded(): return
	get_window().content_scale_factor=SCALE

const WORDS=[["Danach die Leute mit Rechtsklick hineinschicken","Danach die Leute hineinschicken: antippen"],["Rechtsklick mit 4 bricht ab","noch im Bau"],["Rechtsklick auf den Boden","Antippen"],
	["Linke Taste ziehen","Mit dem Finger ziehen"],["mit Linksklick wählen","antippen"],["Maus oder Mausrad zum Drehen","Antippen dreht"],["Maus dreht","Antippen dreht"],
	["Rechtsklick","Antippen"],["Linksklick","Antippen"],["anklicken","antippen"],[" (P)",""],["P zum Fortsetzen","oben rechts geht es weiter"],
	["Esc zum Abbrechen","links abbrechen"],["Esc abbrechen","links abbrechen"],["Baut B zur","Baut eure Flagge zur"],["E zieht einen Graben, B zieht Sandsäcke","Die Leiste unten hat Graben und Sandsäcke"],["drückt B, dann wird er repariert","repariert ihn mit dem Knopf"]]

static func words(text):
	# Dieselben Sätze wie am PC, nur ohne Maus und Tasten.
	for w in WORDS: text=text.replace(w[0],w[1])
	return text

var drop
var gauge=Label.new()

func build():
	gauge.add_theme_font_size_override("font_size",13)
	gauge.add_theme_constant_override("outline_size",5)
	gauge.add_theme_color_override("font_outline_color",Color("0d1a26"))
	gauge.add_theme_color_override("font_color",Color("d7ecf7"))
	gauge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	f.hud.add_child(gauge)
	gauge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	gauge.position=Vector2(gauge.position.x-60,62)
	# Knöpfe für das, was am PC auf Tasten liegt.
	bar=HBoxContainer.new()
	bar.add_theme_constant_override("separation",8)
	f.hud.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bar.grow_vertical=Control.GROW_DIRECTION_BEGIN
	bar.offset_left=12
	bar.offset_bottom=-180
	bar.offset_top=-230
	for entry in [["Alle",everyone],["Abwählen",clear]]:
		drop=f.action(bar,entry[0],entry[1])
		drop.custom_minimum_size=Vector2(104,50)
		drop.add_theme_font_size_override("font_size",15)

func clear():
	# Erst den angefangenen Auftrag abbrechen, dann die Auswahl.
	if f.mode!="":
		f.mode=""
		f.abilities.pinned=null
		return f.clear_draft()
	f.groups.choose([])
	f.selected=0

func everyone():
	# Alle Trupps im Bild, ohne Besatzungen.
	var list=[]
	var view=f.get_viewport().get_visible_rect()
	for s in f.squads:
		if s.enemy or s.hp<=0 or s.has("unload") or s.get("runner",false) or f.is_vehicle_rider(s): continue
		if f.cam.is_position_behind(s.pos) or not view.has_point(f.cam.unproject_position(s.pos)): continue
		list.append_array(s.ids)
	if list.is_empty(): return f.tell("Kein Trupp im Bild")
	f.groups.choose(list)

## Zeigt gerade ein Finger auf eine Stelle? Nur dann gibt es eine Vorschau der Plätze.
func pointing(): return act in ["hold","line"]

func foreign(e):
	# Die künstlichen Mausklicks gehören den Knöpfen, auf dem Schlachtfeld zählen die Gesten.
	return e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION

func send(pixel,button,pressed,double=false):
	var e=InputEventMouseButton.new()
	e.position=pixel
	e.global_position=pixel
	e.button_index=button
	e.pressed=pressed
	e.double_click=double
	if pressed: f._unhandled_input(e)
	else:
		f._input(e)
		if f.drawing or f.facing_drag!=null: f._unhandled_input(e)

func move(pixel):
	var e=InputEventMouseMotion.new()
	e.position=pixel
	e.global_position=pixel
	f._input(e)
	f._unhandled_input(e)

func _unhandled_input(e):
	if e is InputEventScreenTouch and e.pressed and f.cinema==null:
		down(e.index,e.position)
		get_viewport().set_input_as_handled()

func _input(e):
	if e is InputEventScreenTouch and not e.pressed and fingers.has(e.index):
		up(e.index,e.position,e.canceled)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and fingers.has(e.index):
		drag(e.index,e.position)
		get_viewport().set_input_as_handled()

func down(index,pixel):
	fingers[index]=pixel
	if fingers.size()==1:
		start=pixel
		held=0.0
		act="tap"
		if f.mode in LINES and not f.paused:
			act="line"
			send(pixel,MOUSE_BUTTON_LEFT,true)
	elif fingers.size()==2:
		cancel()
		act="pinch"

func cancel():
	# Ein zweiter Finger bricht Rahmen und Linie ab.
	if act=="frame": f.groups.drag=false
	if act=="line": f.clear_draft()

func drag(index,pixel):
	var old=fingers[index]
	fingers[index]=pixel
	match act:
		"pinch":
			if fingers.size()!=2: return
			var other=fingers[fingers.keys().filter(func(k): return k!=index)[0]]
			var a=old-other
			var b=pixel-other
			if minf(a.length(),b.length())<18: return
			f.distance=clampf(f.distance*a.length()/b.length(),4,118)
			f.yaw+=a.angle_to(b)
			# Beide Finger zusammen schieben die Karte mit.
			pan((other+old)*.5,(other+pixel)*.5)
		"pan": pan(old,pixel)
		"tap":
			if start.distance_to(pixel)>SLOP:
				act="pan"
				pan(start,pixel)
		"hold":
			if start.distance_to(pixel)>SLOP:
				act="frame"
				send(start,MOUSE_BUTTON_LEFT,true)
				move(pixel)
		"frame","line": move(pixel)

func pan(from,to):
	if f.pilot.active():
		f.yaw-=(to.x-from.x)*.006
		return
	var a=f.ground(from)
	var b=f.ground(to)
	# Nah am Horizont wird aus einem Fingerbreit sonst ein halbes Schlachtfeld.
	if a!=null and b!=null: f.focus=(f.focus+(a-b).limit_length(f.distance)).limit_length(f.PLAY_RADIUS)

func up(index,pixel,canceled=false):
	fingers.erase(index)
	var was=act
	if was=="pinch":
		# Der zweite Finger bleibt meist kurz liegen, er soll nichts mehr auslösen.
		if fingers.is_empty(): act=""
		return
	act=""
	if canceled:
		if was=="frame": f.groups.drag=false
		if was=="line": f.clear_draft()
		return
	match was:
		"tap": tap(pixel)
		"hold": press(pixel)
		"frame","line": send(pixel,MOUSE_BUTTON_LEFT,false)

func chosen(): return f.selected==2 and f.armor.owner==1 and f.armor.hp>0 or f.selected!=2 and not f.groups.chosen.is_empty()

func snap(pixel,foes,reach):
	# Der Mann, der dem Finger am nächsten ist.
	var best=reach
	var found=null
	for s in f.squads:
		if s.enemy!=foes or s.hp<=0 or not foes and f.is_vehicle_rider(s): continue
		for i in (f.vision.visible_members(s,false) if foes else range(s.ids.size())):
			var p=s.members[i]+Vector3.UP
			if f.cam.is_position_behind(p): continue
			var q=f.cam.unproject_position(p)
			if q.distance_to(pixel)<best:
				best=q.distance_to(pixel)
				found=q
	return found

func tap(pixel):
	if f.paused: return
	var double=clock-last_tap<DOUBLE and last_spot.distance_to(pixel)<SLOP*2
	last_tap=clock
	last_spot=pixel
	if f.mode!="":
		send(pixel,MOUSE_BUTTON_LEFT,true)
		if f.groups.drag: send(pixel,MOUSE_BUTTON_LEFT,false)
		return
	var active=chosen()
	var foe=snap(pixel,true,NEAR_FOE) if active else null
	if foe!=null: return press(foe)
	var car=f.vehicle_at(pixel)
	# Wer schon jemanden ausgewählt hat, will meist daneben hinlaufen und nicht umwählen.
	var own=snap(pixel,false,NEAR_OWN*(.45 if active else 1.0))
	if own!=null or car!=null and car.owner>=0 and not (active and car.owner==0) or not active:
		# Ein Tipp nimmt den ganzen Trupp, ein zweiter gleich danach nur den einen Mann. Am PC ist es umgekehrt.
		return pick(own if own!=null else pixel,own!=null and not double)
	press(pixel,double)

func pick(pixel,double=false):
	send(pixel,MOUSE_BUTTON_LEFT,true,double)
	if f.groups.drag: send(pixel,MOUSE_BUTTON_LEFT,false)

func press(pixel,double=false):
	# Der Befehl, am PC die rechte Maustaste.
	if f.paused: return
	if not chosen(): return pick(pixel)
	send(pixel,MOUSE_BUTTON_RIGHT,true,double)
	if f.facing_drag!=null: send(pixel,MOUSE_BUTTON_RIGHT,false)

func home():
	get_tree().paused=false
	get_tree().change_scene_to_file("res://boden/handy.tscn")

func _notification(what):
	# Zurück-Taste und App im Hintergrund: Die Schlacht wartet.
	if not what in [NOTIFICATION_WM_GO_BACK_REQUEST,NOTIFICATION_APPLICATION_PAUSED]: return
	if f!=null and not f.embedded() and f.cinema==null and not f.paused: f.pause_game()

var frames=0
var span=0.0
var begun=0
var work=0.0

func clock_in(): begun=Time.get_ticks_usec()
func clock_out(): work+=(Time.get_ticks_usec()-begun)*.000001

var heavy=false
var owed=0.0

func share(dt):
	# Kommt das Handy mit dem Kampf nicht nach, rechnet er nur in jedem zweiten Bild, dafür mit doppeltem Schritt.
	# Kamera und Finger bleiben so flüssig.
	if not heavy or owed>0:
		dt+=owed
		owed=0.0
		return dt
	owed=dt
	return 0.0

func adapt(dt):
	# Ruckelt es, wird das 3D-Bild gröber gerechnet, läuft es gut, wieder feiner. Knöpfe und Schrift bleiben scharf.
	frames+=1
	span+=dt
	if span<2: return
	var rate=frames/span
	var busy=work/span
	var step=work/frames*1000
	heavy=step>(12 if heavy else 22)
	work=0.0
	frames=0
	span=0.0
	var view=get_viewport()
	# Ist vor allem der Kampf selbst die Bremse, bringt ein gröberes Bild nichts.
	if rate<32 and busy<.6: view.scaling_3d_scale=maxf(.45,view.scaling_3d_scale-.08)
	elif rate>54: view.scaling_3d_scale=minf(.9,view.scaling_3d_scale+.04)
	# Hilft auch das gröbste Bild nicht, gehen die Schatten aus.
	if rate<24 and busy<.6 and view.scaling_3d_scale<.5: f.scene_sun.shadow_enabled=false
	gauge.text="%d Bilder/s  ·  Rechnen %d ms  ·  Bild %d %%"%[roundi(rate),roundi(step),roundi(view.scaling_3d_scale*100)]

func _process(dt):
	clock+=dt
	if not f.embedded(): adapt(dt)
	if bar!=null:
		bar.visible=f.cinema==null and not f.paused
		drop.text="Abbrechen" if f.mode!="" else "Abwählen"
		drop.visible=f.mode!="" or chosen()
	if act!="tap": return
	held+=dt
	if held<HOLD: return
	act="hold"
	Input.vibrate_handheld(25)
