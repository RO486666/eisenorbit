extends SceneTree
# Gesten laufen hier durch die echte Eingabe, mit Knöpfen und künstlicher Maus.
# Aufruf: -s finger_test.gd

var f

func _initialize(): call_deferred("run")

func touch(i,p,pressed):
	var e=InputEventScreenTouch.new()
	e.index=i
	e.position=root.get_final_transform()*p
	e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func slide(i,p,rel):
	var e=InputEventScreenDrag.new()
	e.index=i
	e.position=root.get_final_transform()*p
	e.relative=rel
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(p):
	f.finger.clock+=1
	touch(0,p,true)
	touch(0,p,false)

func at(p): return f.cam.unproject_position(p)

func run():
	root.size=Vector2i(1600,720)
	Engine.set_meta("finger",true)
	set_meta("wurf",3)
	set_meta("planet","terra")
	f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	assert(f.finger!=null)
	if f.cinema!=null: f.cinema.finish()
	f.set_process(false)
	f.finger.set_process(false)
	await process_frame
	var s=f.squads.filter(func(t): return not t.enemy and t.hp>0 and not t.ids.is_empty() and not f.is_vehicle_rider(t))[0]
	f.focus=s.pos
	f.distance=40
	f.elevation=1.1
	f.update_camera()
	f.finger.clear()
	# Antippen wählt den Trupp, obwohl der Finger daneben liegt.
	tap(at(s.members[0]+Vector3.UP)+Vector2(6,0))
	assert(f.groups.chosen.size()>1)
	s=f.groups.find_unit(f.groups.chosen[0])
	# Antippen auf freien Boden schickt ihn los.
	var goal=s.pos+Vector3(5,0,7)
	var before=s.goal
	tap(at(goal))
	assert(s.goal!=before and s.goal.distance_to(goal)<8)
	# Ziehen schiebt nur die Karte.
	before=s.goal
	var eye=f.focus
	var mid=Vector2(root.size)*.5
	touch(0,mid,true)
	slide(0,mid+Vector2(60,0),Vector2(60,0))
	touch(0,mid+Vector2(60,0),false)
	assert(f.focus.distance_to(eye)>1 and s.goal==before)
	# Zwei Finger zoomen und lösen danach nichts aus.
	var far=f.distance
	touch(0,mid,true)
	touch(1,mid+Vector2(80,0),true)
	slide(1,mid+Vector2(160,0),Vector2(80,0))
	touch(0,mid,false)
	touch(1,mid+Vector2(160,0),false)
	assert(f.distance<far*.6 and s.goal==before)
	# Halten und ziehen wählt mit dem Rahmen.
	f.distance=40
	f.focus=s.pos
	f.update_camera()
	f.finger.clear()
	assert(f.groups.chosen.is_empty())
	var a=at(s.pos)
	touch(0,a-Vector2(150,150),true)
	f.finger._process(.5)
	assert(f.finger.act=="hold")
	slide(0,a+Vector2(150,150),Vector2(300,300))
	assert(f.groups.drag)
	touch(0,a+Vector2(150,150),false)
	assert(not f.groups.drag and not f.groups.chosen.is_empty())
	# Ein Knopf bekommt den Finger für sich allein.
	before=s.goal
	f.finger.bar.show()
	f.finger.drop.show()
	await process_frame
	tap(f.finger.drop.get_global_rect().get_center())
	assert(f.groups.chosen.is_empty() and f.finger.fingers.is_empty() and s.goal==before)
	# Abbrechen nimmt zuerst den Auftrag weg.
	f.groups.choose(s.ids)
	f.command("Granate")
	f.mode="Granate"
	f.finger.clear()
	assert(f.mode=="" and not f.groups.chosen.is_empty())
	assert(not "klick" in f.finger.words("Rechtsklick auf ihn greift an"))
	print("FINGER OK")
	quit()
