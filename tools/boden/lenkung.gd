extends RefCounted
## Selbst steuern: ein eigenes Fahrzeug oder besetztes Geschütz direkt lenken, zielen und feuern.
## Taste Y schaltet ein und aus. Soldaten werden bewusst nicht direkt gesteuert.

const LOOK=27.0
var f
var vehicle=null
var gun=null
var aim=Vector3.ZERO
var fire=false
var rattle=false
var throttle=0.0
var steer=0.0
var shell="HE"
var before=[]
var panel
var info
var cross

func active(): return vehicle!=null or gun!=null

func toggle():
	if active(): return leave()
	if f.paused or f.front.finished: return
	if f.selected==2:
		if f.armor.owner!=1 or f.armor.hp<=0 or f.armor.unload!=null: return f.tell("Dieses Fahrzeug kann gerade niemand steuern")
		if f.armor.aboard.is_empty(): return f.tell("Keine Besatzung an Bord")
		vehicle=f.armor
	else:
		for g in f.guns.emplacements:
			if g.side==1 and g.hp>0 and g.crew.any(func(id): return f.groups.chosen.has(id)) and not f.guns.active_crew(g).is_empty(): gun=g
		if gun==null: return f.tell("Fahrzeug oder besetztes Geschütz auswählen, dann Y")
	before=[f.distance,f.elevation,f.yaw]
	f.mode=""
	f.distance=LOOK
	f.elevation=.5
	aim=place()+forward()*20
	shell="HE"
	if vehicle!=null:
		vehicle.fire_order=null
		vehicle.hunt=null
		vehicle.final_yaw=null
		vehicle.set_goal(vehicle.hull.position)
	overlay()

func leave():
	if vehicle!=null:
		vehicle.track_delay=0
		vehicle.tracking=null
		vehicle.set_goal(vehicle.hull.position)
	vehicle=null
	gun=null
	fire=false
	rattle=false
	throttle=0
	steer=0
	if not before.is_empty():
		f.distance=before[0]
		f.elevation=before[1]
	if panel!=null: panel.hide()
	if cross!=null: cross.hide()

func place(): return vehicle.hull.position if vehicle!=null else gun.position
func forward():
	var node=vehicle.hull if vehicle!=null else gun.node
	return -node.global_basis.z

func overlay():
	if panel==null:
		panel=PanelContainer.new()
		f.hud.add_child(panel)
		panel.add_theme_stylebox_override("panel",f.panel(Color("08131de0"),Color("62e3a7")))
		panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
		info=Label.new()
		info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_font_size_override("font_size",14)
		panel.add_child(info)
		cross=f.ring(.9,Color("ffdc6a"))
		cross.material_override.no_depth_test=true
	panel.show()
	cross.show()

func input(e):
	# Gibt true zurück, wenn die Eingabe verbraucht ist.
	if not active(): return false
	if e is InputEventKey:
		if not e.pressed or e.echo: return e.keycode in [KEY_W,KEY_A,KEY_S,KEY_D]
		match e.keycode:
			KEY_Y,KEY_ESCAPE: leave()
			KEY_1: shell="HE"
			KEY_2: shell="AT"
			KEY_3: shell="ATX"
			KEY_Q: if vehicle!=null: vehicle.screen_smoke()
			KEY_P,KEY_F11,KEY_N,KEY_M:
				return false
		return true
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT: fire=e.pressed
		elif e.button_index==MOUSE_BUTTON_RIGHT: rattle=e.pressed
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			f.distance=clampf(f.distance*(.9 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.11),13,52)
		return true
	return e is InputEventMouseMotion

func step(dt):
	# Jedes Bild: Tasten lesen, zielen, Kamera hinter dem Fahrzeug führen.
	if not active(): return
	if vehicle!=null and (vehicle.hp<=0 or vehicle.owner!=1 or vehicle.aboard.is_empty()) or gun!=null and (gun.hp<=0 or gun.side!=1) or f.front.finished: return leave()
	if f.paused: return
	throttle=float(int(Input.is_key_pressed(KEY_W))-int(Input.is_key_pressed(KEY_S)))
	steer=float(int(Input.is_key_pressed(KEY_A))-int(Input.is_key_pressed(KEY_D)))
	var pixel=f.get_viewport().get_mouse_position()
	var car=f.vehicle_at(pixel)
	var man=f.enemy_at(pixel)
	var p=man if man!=null else car.hull.position if car!=null and car.owner<0 and car.hp>0 else f.ground(pixel)
	if p!=null: aim=place()+(Vector3(p.x,0,p.z)-place()).limit_length(reach())
	var hinter=vehicle.hull.rotation.y if vehicle!=null else atan2(-(aim-place()).x,-(aim-place()).z)
	f.yaw=lerp_angle(f.yaw,hinter,1-exp(-dt*(1.7 if vehicle!=null else .8)))
	f.focus=f.focus.lerp(place()+(aim-place()).limit_length(26)*.34+Vector3.UP,1-exp(-dt*7))
	cross.position=aim+Vector3.UP*.15
	show()

func reach():
	if gun!=null: return f.FIELD_GUN_RANGE
	return 55.0 if vehicle.kind=="panzer" else float(vehicle.spec.reach)

func show():
	var state
	if gun!=null: state="Granaten %d   ·   %s"%[gun.ammo,"bereit" if gun.reload<=0 else "lädt %.1f s"%gun.reload]
	elif vehicle.kind=="panzer": state="%s   ·   Granaten %d   ·   Bunkerbrecher %d   ·   MG %d"%[vehicle.load_status().replace("HE","Spreng").replace("ATX","Bunkerbrecher").replace("AT ","Panzergranate "),vehicle.inventory.cannon,vehicle.atx,vehicle.inventory.mg]
	else: state="%s   ·   Munition %d"%[vehicle.load_status(),maxi(vehicle.inventory.mg,vehicle.inventory.cannon)]
	var keys="Maus zielen   ·   Links feuern   ·   Y beenden"
	if vehicle!=null: keys="W S fahren   ·   A D drehen   ·   "+("Links Kanone   ·   Rechts MG   ·   1 Spreng 2 Panzer 3 Bunker   ·   Q Nebel   ·   Y beenden" if vehicle.kind=="panzer" else "Maus zielen   ·   Links feuern   ·   Y beenden")
	info.text=("Geschütz" if gun!=null else "%s   ·   Zustand %d %%"%[vehicle.spec.name,ceili(vehicle.hp)])+"   ·   "+state+"\n"+keys
	panel.reset_size()
	var room=f.get_viewport().get_visible_rect().size
	panel.position=Vector2(maxf((room.x-panel.size.x)*.5,minf(430.0,room.x-panel.size.x-96)),room.y-panel.size.y-14)

func gunner(v,dt):
	# Ersetzt das selbstständige Zielen der Besatzung.
	if v.repairing or v.boarding: return
	if v.kind!="panzer":
		v.duel_time=maxf(0,v.duel_time-dt)
		v.coax_time=maxf(0,v.coax_time-dt)
		v.track_delay=1.0
		v.fire_order=null
		if not fire:
			v.track_turret(aim,dt*1.5)
			return
		if v.kind=="art":
			v.tracking=aim if aim.distance_to(v.hull.position)>=28 else null
			return f.Specials.howitzer(f,v,dt)
		v.tracking=target(v)
		if v.kind=="flame": return f.Specials.flames(f,v,dt)
		if v.kind=="flak": return f.Specials.rapid(f,v,dt,v.spec.reach,.17,.15,.16)
		return f.Specials.rapid(f,v,dt,v.spec.reach,.28,.09,.10)
	v.load_round(shell)
	var aligned=v.track_turret(aim,dt*1.35)
	if fire and aligned and v.chamber==shell and v.duel_time<=0 and v.ready_weapon(shell) and aim.distance_to(v.hull.position)>4: v.discharge(shell,aim)
	if rattle and v.coax_time<=0 and v.staffed(2) and -v.gun_node.global_basis.z.dot(v.hull.position.direction_to(aim))>.97:
		v.coax_time=.24
		v.burst(v.gun_node.to_global(Vector3(.5,.63,-2.68)),trim(v.gun_node.to_global(Vector3(.5,.63,-2.68)),aim+Vector3.UP*.85),aim)

func trim(start,end):
	# Steht etwas im Weg, schlägt der Schuss dort ein.
	if f.vision.clear(start,start.lerp(end,.995)): return end
	var low=0.0
	var high=1.0
	for i in 9:
		var mid=(low+high)*.5
		if f.vision.clear(start,start.lerp(end,mid)): low=mid
		else: high=mid
	return start.lerp(end,maxf(.02,low-.01))

func target(v):
	# Wer nah am Fadenkreuz steht, wird getroffen, sonst geht der Schuss auf den Boden.
	var best=2.6
	var found={"point":aim}
	for s in f.squads:
		if not s.enemy or s.hp<=0 or s.pos.distance_squared_to(aim)>400: continue
		for i in s.ids.size():
			var d=s.members[i].distance_to(aim)
			if d<best:
				best=d
				found={"point":s.members[i],"team":s,"id":s.ids[i]}
	for o in f.vehicles:
		if o.owner<0 and o.hp>0 and o.hull.position.distance_to(aim)<3.4: return {"point":o.hull.position,"vehicle":o}
	return found
