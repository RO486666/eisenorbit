extends RefCounted
## Selbst steuern: ein eigenes Fahrzeug oder besetztes Geschütz direkt lenken, zielen und feuern.
## Taste Y schaltet ein und aus. Soldaten werden bewusst nicht direkt gesteuert.

const LOW=.035
const LOAD=3.4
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
## Panzeransicht dicht hinter dem Turm, sonst Blick von oben
var sight=false
var turn=0.0
var pitch=.12
var near=10.0
var wide=36.0
## Unter dem Fadenkreuz steht ein Gegner
var spotted=false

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
	aim=place()+forward()*20
	shell="HE"
	wide=clampf(f.distance,22,48)
	look(false)
	follow()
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
	sight=false
	f.cam.fov=43
	if not before.is_empty():
		f.distance=before[0]
		f.elevation=before[1]
	if panel!=null: panel.hide()
	mouse(Input.MOUSE_MODE_VISIBLE)

func place(): return vehicle.hull.position if vehicle!=null else gun.position
func forward():
	var node=vehicle.hull if vehicle!=null else gun.node
	return -node.global_basis.z

func overlay():
	if panel==null:
		panel=preload("res://boden/panzeranzeige.gd").new()
		panel.pilot=self
		f.hud.add_child(panel)
		# Verschwindet die Anzeige mit dem Spielfeld, gehört die Maus wieder dem Spieler.
		panel.tree_exiting.connect(func(): mouse(Input.MOUSE_MODE_VISIBLE))
	panel.show()

func mouse(mode):
	if DisplayServer.get_name()!="headless" and Input.mouse_mode!=mode: Input.mouse_mode=mode

func look(close):
	# Zwei Ansichten: von oben mit freiem Mauszeiger, oder dicht hinter dem Turm mit dem Visier in der Bildmitte.
	sight=close
	if close:
		turn=atan2(-(aim-place()).x,-(aim-place()).z)
		pitch=clampf(3.0/maxf(6,aim.distance_to(place())),LOW,.6)
		f.cam.fov=52
	else:
		f.distance=wide
		f.elevation=.72
		f.cam.fov=43

func input(e):
	# Gibt true zurück, wenn die Eingabe verbraucht ist.
	if not active(): return false
	if e is InputEventKey:
		if not e.pressed or e.echo: return e.keycode in [KEY_W,KEY_A,KEY_S,KEY_D]
		match e.keycode:
			KEY_Y,KEY_ESCAPE: leave()
			KEY_V: look(not sight)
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
			var by=.9 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.11
			if sight: near=clampf(near*by,7,17)
			else: wide=clampf(wide*by,13,85)
		return true
	if e is InputEventMouseMotion:
		if sight:
			turn-=e.relative.x*.0028
			pitch=clampf(pitch+e.relative.y*.0014,LOW,.6)
		elif e.button_mask&MOUSE_BUTTON_MASK_MIDDLE:
			f.yaw-=e.relative.x*.006
			f.elevation=clampf(f.elevation+e.relative.y*.005,.2,1.45)
		return true
	return false

func step(dt):
	# Jedes Bild: Tasten lesen und zielen.
	if not active(): return
	if vehicle!=null and (vehicle.hp<=0 or vehicle.owner!=1 or vehicle.aboard.is_empty()) or gun!=null and (gun.hp<=0 or gun.side!=1) or f.front.finished: return leave()
	if f.paused: return mouse(Input.MOUSE_MODE_VISIBLE)
	mouse(Input.MOUSE_MODE_CAPTURED if sight else Input.MOUSE_MODE_HIDDEN)
	throttle=float(int(Input.is_key_pressed(KEY_W))-int(Input.is_key_pressed(KEY_S)))
	steer=float(int(Input.is_key_pressed(KEY_A))-int(Input.is_key_pressed(KEY_D)))
	var pixel=f.get_viewport().get_visible_rect().size*.5 if sight else f.get_viewport().get_mouse_position()
	var car=f.vehicle_at(pixel)
	var man=f.enemy_at(pixel)
	spotted=man!=null or car!=null and car.owner<0 and car.hp>0
	var p=man if man!=null else car.hull.position if spotted else f.ground(pixel)
	# Über dem Horizont liegt kein Boden, dann geht der Schuss so weit wie möglich.
	if p==null: p=place()+Vector3(-sin(f.yaw),0,-cos(f.yaw))*reach()
	aim=place()+(Vector3(p.x,0,p.z)-place()).limit_length(reach())
	follow()

func follow():
	# Die Kamera hängt fest am Fahrzeug: Sie dreht und schwenkt nie von allein.
	if sight:
		f.yaw=turn
		f.elevation=pitch
		f.distance=near
		f.focus=place()+Vector3.UP*3.8
		# Steht hinter dem Panzer ein Haus, rückt die Kamera davor.
		var back=Vector3(sin(turn)*cos(pitch),sin(pitch),cos(turn)*cos(pitch))
		for wide_ in [0.0,-1.3,1.3]:
			var from=f.focus+back.cross(Vector3.UP).normalized()*wide_
			var hit=f.wall_intercept(from,from+back*(near+.8))
			if hit!=null: f.distance=minf(f.distance,maxf(2.5,hit.distance_to(from)-.8))
	else:
		f.distance=wide
		f.focus=place()+Vector3.UP

func reach():
	if gun!=null: return f.FIELD_GUN_RANGE
	return 55.0 if vehicle.kind=="panzer" else float(vehicle.spec.reach)

func title(): return "Geschütz" if gun!=null else vehicle.spec.name

func loading():
	# Anteil der Ladezeit, der noch fehlt: null heißt feuerbereit.
	if gun!=null: return clampf(gun.reload/3.0,0,1)
	return clampf(vehicle.duel_time/LOAD,0,1) if vehicle.kind in ["panzer","art"] else 0.0

func muzzle():
	# Dorthin zeigt das Rohr gerade, in der Entfernung des Ziels.
	var way=aim.distance_to(place())
	if gun!=null: return place()+Vector3(-sin(gun.pivot.rotation.y),0,-cos(gun.pivot.rotation.y))*way
	var ahead=-vehicle.gun_node.global_basis.z
	ahead.y=0
	return place()+ahead.normalized()*way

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
