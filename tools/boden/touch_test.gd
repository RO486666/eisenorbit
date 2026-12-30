extends SceneTree

func _initialize():
	call_deferred("run")

func finger(s,i,p,down):
	var e = InputEventScreenTouch.new()
	e.index=i
	e.position=p
	e.pressed=down
	s.touch_event(e)

func run():
	var s=load("res://feld.tscn").instantiate()
	root.add_child(s)
	s.auto_shot=0
	await process_frame
	await process_frame
	var p=s.cam.unproject_position(Vector3(0,0,-8))
	finger(s,0,p,true)
	finger(s,0,p,false)
	assert(s.walk_goal.distance_to(Vector3(0,0,-8))<.1)
	s.aim_mode()
	finger(s,0,p,true)
	finger(s,0,p,false)
	assert(s.fire_time==0 and not s.aiming)
	finger(s,0,p,true)
	finger(s,1,p+Vector2(70,0),true)
	var drag=InputEventScreenDrag.new()
	drag.index=1
	drag.position=p+Vector2(110,25)
	s.touch_event(drag)
	assert(s.distance<26 and s.yaw!=-.5)
	finger(s,0,p,false)
	finger(s,1,drag.position,false)
	assert(s.fingers.is_empty())
	for b in s.buttons:
		assert(b.get_parent().size.x<=root.get_visible_rect().size.x)
		b.pressed.emit()
	assert(s.count==1000)
	print("TOUCH OK")
	quit()
