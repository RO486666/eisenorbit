extends Control
## Anzeige beim Selbststeuern: Fadenkreuz mit Ladering in der Nähe des Ziels, unten eine schmale Leiste mit Zustand und Munition.

const DARK=Color(.03,.07,.11,.86)
const EDGE=Color("35576b")
const TEXT=Color("dcebf2")
const DIM=Color("8fa9b6")
const GOOD=Color("62e3a7")
const WARN=Color("ffca48")
const BAD=Color("ff5a4d")
const SLOT=Vector2(92,50)
var pilot

func _init():
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	z_index=3

func _process(_dt):
	if visible and pilot.active(): queue_redraw()

func say(at,text,size_,color,side=HORIZONTAL_ALIGNMENT_LEFT,wide=-1.0):
	draw_string_outline(ThemeDB.fallback_font,at,text,side,wide,size_,4,Color(0,0,0,.55))
	draw_string(ThemeDB.fallback_font,at,text,side,wide,size_,color)

func _draw():
	if pilot==null or not pilot.active(): return
	crosshair()
	bar()

func crosshair():
	var cam=pilot.f.cam
	var at=size*.5 if pilot.sight else pilot.f.get_viewport().get_mouse_position()
	var left=pilot.loading()
	var color=BAD if pilot.spotted else TEXT
	# Der kleine Punkt zeigt, wohin das Rohr gerade wirklich zielt.
	var tip=pilot.muzzle()+Vector3.UP*.3
	if not cam.is_position_behind(tip):
		var p=cam.unproject_position(tip)
		if p.distance_to(at)>9: draw_line(p,p.lerp(at,clampf(1-16/p.distance_to(at),0,1)),Color(WARN,.35),1.5,true)
		draw_circle(p,4.5,Color(0,0,0,.6))
		draw_circle(p,3.0,GOOD if p.distance_to(at)<=14 else WARN)
	for way in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(at+way*8,at+way*19,Color(0,0,0,.55),4.5)
		draw_line(at+way*8,at+way*19,color,2.0)
	draw_arc(at,25,0,TAU,48,Color(0,0,0,.35),4.5,true)
	draw_arc(at,25,-PI/2,-PI/2+TAU*(1-left),48,WARN if left>0 else color,2.4,true)
	say(at+Vector2(34,5),"%d m"%roundi(pilot.aim.distance_to(pilot.place())),14,TEXT)

func slots():
	# [Taste, Name, Anzahl, gewählt]
	if pilot.gun!=null: return [["","Granaten",pilot.gun.ammo,true]]
	var v=pilot.vehicle
	if v.kind!="panzer": return [["","Munition",maxi(v.inventory.mg,v.inventory.cannon),true]]
	return [["1","Spreng",v.inventory.cannon,pilot.shell=="HE"],["2","Panzer",v.inventory.cannon,pilot.shell=="AT"],["3","Bunker",v.atx,pilot.shell=="ATX"],["","MG",v.inventory.mg,false]]

func bar():
	var list=slots()
	var head=176.0
	var wide=head+list.size()*(SLOT.x+6)+14
	var box=Rect2((size.x-wide)*.5,size.y-82,wide,66)
	draw_style_box(plate(DARK,EDGE),box)
	var hp=clampf((pilot.gun.hp if pilot.gun!=null else pilot.vehicle.hp)/100.0,0,1)
	var tone=GOOD if hp>.6 else WARN if hp>.3 else BAD
	say(box.position+Vector2(16,27),pilot.title(),17,TEXT)
	draw_rect(Rect2(box.position+Vector2(16,40),Vector2(head-36,9)),Color(0,0,0,.5))
	draw_rect(Rect2(box.position+Vector2(16,40),Vector2((head-36)*hp,9)),tone)
	for i in list.size():
		var e=list[i]
		var r=Rect2(box.position+Vector2(head+i*(SLOT.x+6),8),SLOT)
		draw_style_box(plate(Color("1d4156") if e[3] else Color(0,0,0,.28),Color("69d8ff") if e[3] else Color(0,0,0,0)),r)
		if e[0]!="": say(r.position+Vector2(8,18),e[0],12,DIM)
		say(r.position+Vector2(0,20),e[1],13,TEXT if e[3] else DIM,HORIZONTAL_ALIGNMENT_CENTER,SLOT.x)
		say(r.position+Vector2(0,41),str(e[2]),18,BAD if e[2]<=0 else TEXT,HORIZONTAL_ALIGNMENT_CENTER,SLOT.x)
	var keys=("WASD fahren  ·  " if pilot.vehicle!=null else "")+"Links feuern"+("  ·  Rechts MG  ·  Q Nebel" if pilot.vehicle!=null and pilot.vehicle.kind=="panzer" else "")+"  ·  V "+("von oben" if pilot.sight else "Panzeransicht")+"  ·  Y beenden"
	var long=ThemeDB.fallback_font.get_string_size(keys,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+28
	draw_style_box(plate(Color(.03,.07,.11,.62),Color(0,0,0,0)),Rect2((size.x-long)*.5,box.position.y-29,long,25))
	say(Vector2(0,box.position.y-11),keys,14,Color("c3d6df"),HORIZONTAL_ALIGNMENT_CENTER,size.x)

var plates={}
func plate(color,edge):
	var key=str(color,edge)
	if not plates.has(key):
		var box=StyleBoxFlat.new()
		box.bg_color=color
		box.border_color=edge
		box.set_border_width_all(1)
		box.set_corner_radius_all(5)
		plates[key]=box
	return plates[key]
