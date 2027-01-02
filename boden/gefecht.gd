extends "res://boden/feld.gd"

const RED = Color("ff6953")
var primary_armor=preload("res://boden/panzer.gd").new()
var armor=primary_armor
var vehicles=[]
var reveal_map=false
var enemy_deployed=false
var enemy_faction_button: Button
var enemy_faction=0
var shot_vehicle
var guns=preload("res://boden/geschuetz.gd").new()
const RIFLE_RANGE=25.0
const MG_RANGE=35.0
const NEST_RANGE=40.0
const TANK_MG_RANGE=30.0
const CANNON_RANGE=45.0
const FIELD_GUN_RANGE=50.0

func weapon_reach(team):
	var nest=team.mg and team.cover>=0 and lines[team.cover].get("nest",false)
	if team.get("bite",false): return .1
	if not front.enabled: return (34 if nest else 29) if team.mg else 22
	if nest: return NEST_RANGE
	if team.title=="Scharfschütze": return SNIPER_RANGE
	return MG_RANGE if team.mg else RIFLE_RANGE

## Auf großen Welten weiter, siehe front.measure
var PLAY_RADIUS=136.0
var front=preload("res://boden/front.gd").new()
var sandbox=preload("res://boden/testgelaende.gd").new()
var drive_grid=preload("res://boden/fahrwege.gd").new()
var deck:
	get: return armor.deck
var squads = []
var walls = []
var roads = preload("res://boden/wege.gd").new()
var selected = 0
var individual=-1
var solo={}
var serial=0
var groups=preload("res://boden/gruppen.gd").new()
var cockpit
var zone = Vector3(0,0,-5)
var gauge = 0.0
var enemies = []
var enemy_button: Button
var orders = Label.new()
var objective = Label.new()
var battle=preload("res://boden/gefechtszustand.gd").new()
var elapsed_battle: float:
	get: return battle.time-battle.encounter_start
var mode = ""
var cooldown = 0.0
var fuse = -1.0
var bomb
var landing
var launch
var sectors=[]
var map_controls=HBoxContainer.new()
var number_field=LineEdit.new()
var climate_button:Button
var income: float:
	get: return battle.income
	set(value): battle.income=value
var held=0
var supplies: int:
	get: return battle.supplies
	set(value): battle.supplies=value
var depots=[]
const Ruin=preload("res://boden/ruine.gd")
const THROWS={"Granate":"grenades","Rauch":"smoke","Brand":"incendiary"}
var logistics=preload("res://boden/nachschub.gd").new()
var rescue=preload("res://boden/bergung.gd").new()
var payload="grenades"
var fx=preload("res://boden/feldwirkung.gd").new()
var wucht=preload("res://boden/wucht.gd").new()
var ship=preload("res://boden/landeschiff.gd").new()
var mouse=preload("res://boden/maus.gd").new()
var barrage=preload("res://boden/dauerfeuer.gd").new()
var trenches=preload("res://boden/graben.gd").new()
var houses=preload("res://boden/haus.gd").new()
const Units=preload("res://boden/einheiten.gd")
const Specials=preload("res://boden/spezialisten.gd")
const SNIPER_RANGE=45.0
var buildings=[]
var headquarters: MeshInstance3D
var headquarters_tag=Label.new()
var flight=0.0
var shuttle: MeshInstance3D
const FLIGHT_TIME=36.0

func docked():
	return flight<=0 and not ship.dead

var cinema=null

func lift_off(time):
	flight=time
	shuttle=body(headquarters.mesh)
	add_child(shuttle)
	shuttle.transform=headquarters.transform
	for part in [0,1]: shuttle.add_child(body(headquarters.get_child(part).mesh))

func orbit(dt):
	if front.enabled and ship.dead: return
	if docked():
		if supplies>=30 and not front.enabled: return
		if front.enabled:
			# An der Front bleibt sie stehen, bis ihr Lager leer ist.
			var stock=stockroom.stock(headquarters)
			if stock.get("ammo",0)>0 or ship.active(): return
			ship.cancel()
		else: supplies=0
		flight=FLIGHT_TIME
		shuttle=body(headquarters.mesh)
		add_child(shuttle)
		shuttle.transform=headquarters.transform
		if front.enabled:
			for part in [0,1]: shuttle.add_child(body(headquarters.get_child(part).mesh))
		headquarters.hide()
		tell("Fregatte startet · Nachschub wird aufgefüllt")
	flight=maxf(0,flight-dt)
	var progress=clampf(minf(FLIGHT_TIME-flight,flight)/4.0,0,1)
	shuttle.position.y=progress*progress*65
	shuttle.visible=progress<1
	if front.enabled: ship.jets(shuttle,dt)
	if docked():
		shuttle.queue_free()
		headquarters.show()
		headquarters.set_meta("inventory",stockroom.FRIGATE_STOCK.duplicate())
		deposit_supply(300 if front.enabled else 920)
		tell("Fregatte gelandet · %d Nachschub eingetroffen"%(300 if front.enabled else 920))

var stockroom=preload("res://boden/inventar.gd").new()
var lines = []
var plans = []
var draft = PackedVector3Array()
var engineer
var builder
var work = Label.new()
var ghost
var drawing = false
var notice = ""
var notice_time = 0.0
const STEP = 2.4

const Beschuss=preload("res://boden/beschuss.gd")
const Search=preload("res://boden/stellungssuche.gd")
var preview = []
var tracers = []
var troop_mesh
var role_meshes={}
var abilities=preload("res://boden/faehigkeiten.gd").new()
var vision=preload("res://boden/sicht.gd").new()
var clock_ai = 0.0

var ring_meshes={}

func ring(radius,color):
	if not ring_meshes.has(radius):
		var mesh=TorusMesh.new()
		mesh.rings=32 if radius<1 else 80
		mesh.ring_segments=6
		mesh.outer_radius=radius+.055
		mesh.inner_radius=radius-.055
		ring_meshes[radius]=mesh
	var node=body(ring_meshes[radius])
	node.material_override = color_mat(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func wall(pos,trench=false,heading=0.0):
	var path=PackedVector3Array()
	for i in 5: path.append(pos+Vector3.RIGHT.rotated(Vector3.UP,heading)*(i-2)*STEP)
	build(path,trench)

func segment(a,b,trench):
	var part=Node3D.new()
	add_child(part)
	part.position=(a+b)*.5
	part.rotation.y=atan2(a.z-b.z,b.x-a.x)
	if trench and front.enabled:
		trenches.lining(part,a.distance_to(b))
		part.scale.x=a.distance_to(b)/STEP
		return part
	part.add_child(body(kit.barricade()))
	if trench:
		kit.begin()
		kit.box(Vector3(0,.01,1),Vector3(2.44,.035,1.65),Color("392f27"))
		for i in 4:
			kit.box(Vector3(i*.59-.89,.04,1),Vector3(.53,.04,1.4),Color("574736"))
		kit.box(Vector3(0,.17,1.87),Vector3(2.44,.34,.15),Color("534638"))
		part.add_child(body(kit.finish()))
	part.scale.x=a.distance_to(b)/STEP

	return part

func build(path,trench):
	var pieces=[]
	var curve=Curve3D.new()
	for i in path.size():
		curve.add_point(path[i])
		if i: pieces.append(segment(path[i-1],path[i],trench))
	lines.append({"curve":curve,"deep":trench,"pieces":pieces,"broken":false,"hp":100})
	if trench and front.enabled:
		# Der Erdwall ist niedrig, Schüsse gehen darüber hinweg.
		lines.back().height=trenches.BERM+.06
		for piece in pieces: trenches.dig(piece,1.0)
	if front.enabled and not front.building: close_routes(lines.back())
	else: rebuild_routes()
	walls.append(curve.sample_baked(curve.get_baked_length()*.5))

func post(idx,t,enemy=false):
	# In einen Graben steigt jeder von hinten, egal auf welcher Seite er kämpft.
	if front.enabled and lines[idx].deep: enemy=false
	var c=lines[idx].curve
	var length=c.get_baked_length()
	var x=t*length
	var tangent=(c.sample_baked(minf(length,x+.25))-c.sample_baked(maxf(0,x-.25))).normalized()
	return c.sample_baked(x)+tangent.cross(Vector3.UP)*(-1 if enemy else 1)

func place(idx,i,n,enemy=false,anchor=.5,gap=1.15):
	var size=lines[idx].curve.get_baked_length()
	return post(idx,anchor+(i-(n-1)*.5)*minf(gap,size/n)/size,enemy)

func active():
	if selected==5: return solo
	if selected==4: return armor.personnel
	return engineer if selected==3 else squads[selected]


func spawn(title,p,n,enemy,mg):
	var root = MultiMeshInstance3D.new()
	root.multimesh = batch(front.volk.figure(title,enemy) if front.enabled else role_meshes.get(title,troop_mesh),n,front.enabled)
	var shader = ShaderMaterial.new()
	shader.shader = preload("res://boden/trupp.gdshader")
	shader.set_shader_parameter("enemy",enemy)
	shader.set_shader_parameter("moving_mask",0)
	root.material_override = preload("res://boden/soldat.gd").material() if front.enabled else shader
	add_child(root)
	var label = Label.new()
	badge(label,Vector2.ZERO,0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",14)
	label.add_theme_stylebox_override("normal",panel(Color("101d2ad9"),RED if enemy else CYAN))
	var team = { "title":title,"pos":p,"goal":p,"hp":n*100.0,"n":n,"enemy":enemy,"mg":mg,"node":root,"label":label,"delay":.4,"stress":0.0,"cool":0.0,"yaw":PI if enemy else 0.0,"cover":-1,"line":-1,"marks":[],"kick":0.0,"flank":false,"follow":{},"motion":[],"follow_edge":"heck" }
	for i in n: team.marks.append(ring(.43,CYAN))
	if front.enabled: team.rig=true
	team.anchor=.5
	team.gap=1.15
	team.route={}
	team.routes=[]
	for i in n: team.routes.append({})
	team.posts={}
	team.members=[]
	for i in n: team.members.append(p+slot(i,n,false))
	squads.append(team)
	groups.register(team)
	if front.enabled: front.volk.dress(team)

func _ready():
	sandbox.field=self
	sandbox.enabled=not get_tree().has_meta("legacy_scenes")
	drive_grid.field=self
	front.enabled=sandbox.enabled and not get_tree().has_meta("practice")
	if front.enabled:
		# Alles Gebaute teilt sich eine verwitterte Oberfläche.
		kit.skin=ShaderMaterial.new()
		kit.skin.shader=preload("res://boden/leuchtend.gdshader")
	var id=486 if sandbox.enabled else int(get_tree().get_meta("map_number",0))
	var land=int(get_tree().get_meta("einsatz",{}).get("welt",get_tree().get_meta("welt",0))) if front.enabled else 0
	if front.enabled:
		planet=preload("res://boden/welten.gd").new()
		planet.read(self,land)
		land=planet.now.land
		get_tree().set_meta("welt",land)
		planet.globals()
		front.measure(self)
	else: RenderingServer.global_shader_parameter_set("welt",0.0)
	if id!=0: terrain_plan=preload("res://boden/karte.gd").new(id,land if sandbox.enabled else int(get_tree().get_meta("climate",0)))
	company.setup(self)
	front.gefahren.read(self)
	front.volk.begin(self)
	pilot.f=self
	barrage.f=self
	trenches.setup(self)
	houses.setup(self)
	groups.f=self
	stockroom.field=self
	abilities.field=self
	vision.field=self
	guns.field=self
	super._ready()
	if front.enabled and get_viewport().msaa_3d==Viewport.MSAA_4X:
		get_viewport().msaa_3d=Viewport.MSAA_2X
	# Mehr Tiefengenauigkeit, sonst flimmern die Straßen von weit oben.
	if front.enabled:
		cam.near=.3
		cam.far=370+front.more*1.6
	auto_shot = 0
	player.hide()
	barriers.hide()
	for h in highlights: h.hide()
	if not embedded(): DisplayServer.window_set_title("Eisenorbit   /   Korrun   •   Brückenkopf")
	tank.position = Vector3(9,0,10)
	tank_goal = tank.position
	life.f=self
	works.f=self
	debris.f=self
	ducken.setup(self)
	if front.enabled:
		wucht.setup(self)
		roads.pockets=true
		helper.setup(self)
		if Finger.wanted():
			finger=Finger.new()
			finger.setup(self)
		if DisplayServer.get_name()!="headless":
			klang=preload("res://boden/klang.gd").new()
			klang.setup.call_deferred(self)
		debris.setup(self)
		weather.setup(self)
	primary_armor.setup(self)
	if front.enabled: front.volk.dress_vehicle(primary_armor)
	vehicles.append(primary_armor)
	troop_mesh = kit.soldier()
	for role in ["MG","Pioniere","Sanitäter","Aufklärer","Panzerjäger","Scharfschütze","Schildträger"]:
		role_meshes[role]=kit.soldier(role)
	if front.enabled:
		troop_mesh=Figure.statue(front.volk.figure("",false),"zielen")
		for role in role_meshes: role_meshes[role]=Figure.statue(front.volk.figure(role,false),"zielen")
	if terrain_plan:
		if not front.enabled: terrain_plan.decorate(self)
		var shift=front.shift()
		zone=Vector3.ZERO
		tank.position=Vector3(10,0,26)+shift
		tank_goal=tank.position
		spawn("Schützen",Vector3(-6,0,26)+shift,8,false,false)
		spawn("MG",Vector3(4,0,26)+shift,4,false,true)
		spawn("Pioniere",Vector3(0,0,29)+shift,4,false,false)
	else:
		wall(Vector3(-7,0,2),true)
		wall(Vector3(7,0,-1))
		wall(Vector3(-3,0,-12))
		wall(Vector3(11,0,-19))
		spawn("Schützen",Vector3(-6,0,9),8,false,false)
		spawn("MG",Vector3(3,0,6),4,false,true)
		spawn("Pioniere",Vector3(-13,0,13),4,false,false)
	engineer=squads.back()
	builder=engineer
	setup_headquarters()
	var specialists_z=25.0 if terrain_plan else 14.0
	for role in ["Sanitäter","Aufklärer"]:
		var x=-4.5 if role=="Sanitäter" else 4.5
		spawn(role,Vector3(x,0,specialists_z)+front.shift(),1,false,false)
		squads.back().origin=0
	if not front.enabled: plant_concealment()
	if terrain_plan and not front.enabled:
		place_house(Vector3(-25,0,9))
		place_house(Vector3(25,0,-9))
	guns.create(Vector3(15,0,15) if not terrain_plan else Vector3(19,0,17)+front.shift())
	if front.enabled:
		front.build(self)
		preload("res://boden/gras.gd").grow(self,soil,terrain_plan.phase)
	elif sandbox.enabled: sandbox.arrange()
	select(0)
	cockpit=preload("res://boden/taktik.gd").new()
	hud.add_child(cockpit)
	cockpit.setup(self)
	if finger!=null: finger.build()
	ghost=body(kit.barricade())
	ghost.material_override=color_mat(CYAN)
	ghost.hide()
	add_child(ghost)
	badge(work,Vector2.ZERO,0)
	work.mouse_filter=Control.MOUSE_FILTER_IGNORE
	work.hide()
	if front.enabled:
		front.deploy(self)
		front.gefahren.begin()
		front.allies(self)
		logistics.setup(self)
	elif terrain_plan:
		for i in 5: add_sector("ABCDE"[i],terrain_plan.sites[i],4.3)
	else: add_sector("C",zone,5.0)
	bomb = body(SphereMesh.new())
	bomb.scale = Vector3.ONE*.45
	bomb.material_override = color_mat(GOLD)
	add_child(bomb)
	bomb.hide()
	ensure_markers(24)
	reset_camera()
	update_camera()
	vision.update()
	for s in squads:
		if s.hp<=0 and not s.node.visible and not s.label.visible: continue
		formation(s)
	refresh()
	# Nur im echten Spiel, nicht in Tests und Werkzeugen.
	if front.enabled and preload("res://boden/quelle.gd").real(self) and DisplayServer.get_name()!="headless": preload("res://boden/anflug.gd").new().begin(self)

func ensure_markers(count):
	while preview.size()<count:
		var m = ring(.42,CYAN)
		m.material_override.no_depth_test=true
		m.hide()
		var silhouette=body(troop_mesh)
		var tint=color_mat(Color(.04,.84,1,.62))
		tint.no_depth_test=true
		tint.render_priority=3
		silhouette.material_override=tint
		silhouette.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(silhouette)
		preview.append(m)

func reset_camera():
	focus = Vector3(0,1,-4)
	yaw = -.18
	elevation = .81
	distance = 48
	if terrain_plan:
		distance=64.0 if sandbox.enabled else 94.0
		focus=Vector3(0,1,26)+front.shift() if sandbox.enabled else Vector3(0,1,3)
		elevation=.95 if sandbox.enabled else 1.04
		yaw=0

func clear_enemies(preserve_loot=false):
	enemy_deployed=false
	for casualty in rescue.fallen.duplicate():
		if casualty.person.enemy and casualty.wounded:
			rescue.jobs.erase(casualty.medic)
			casualty.node.queue_free()
			casualty.mark.queue_free()
			rescue.fallen.erase(casualty)
	for team in squads.duplicate():
		if not team.enemy: continue
		squads.erase(team)
		team.node.queue_free()
		team.label.queue_free()
		for mark in team.marks: mark.queue_free()
	for vehicle in vehicles.duplicate():
		if not vehicle.deployed_enemy or vehicle.owner==1 or (preserve_loot and vehicle.owner==0): continue
		vehicle.deck.dismount(vehicle.deck.riders.keys())
		if armor==vehicle: armor=primary_armor
		vehicle.hull.queue_free()
		vehicles.erase(vehicle)
	guns.clear_enemy(preserve_loot)
	enemies.clear()
	for mine in abilities.mines.duplicate():
		if not mine.enemy: continue
		mine.marker.queue_free()
		abilities.mines.erase(mine)
	for team in squads:
		team.stress=0
		team.flank=false
	for shot in tracers: shot[0].queue_free()
	tracers.clear()
	gauge=0
	enemy_button.text="Gegner spawnen"

func toggle_enemies(infantry_only=false):
	if enemy_deployed:
		clear_enemies()
		return
	if front.enabled:
		front.guards(self)
		return
	enemy_deployed=true
	battle.restart_encounter()
	clock_ai=0
	gauge=0
	if terrain_plan:
		spawn("Dominat",Vector3(6,0,-26),8,true,false)
		spawn("Sturm",Vector3(-4,0,-26),8,true,false)
		spawn("Feind-MG",Vector3(0,0,-29),4,true,true)
	else:
		spawn("Dominat",Vector3(-3,0,-18),8,true,false)
		spawn("Sturm",Vector3(12,0,-24),8,true,false)
		spawn("Feind-MG",Vector3(-14,0,-23),4,true,true)
	enemies=squads.filter(func(team): return team.enemy)
	if not infantry_only:
		var hostile_tank=spawn_vehicle(Vector3(11,0,-28),-1,[Color("d36b55"),Color("53cabb")][enemy_faction])
		hostile_tank.set_goal(Vector3(11,0,-8))
		var enemy_gun=guns.create(Vector3(-12,0,-21),true)
		spawn("Feind-Artillerie",enemy_gun.position+Vector3.BACK*2,2,true,false)
		guns.assign_enemy(enemy_gun,squads.back())
	vision.update()
	for team in enemies: formation(team)
	abilities.add_mine(Vector3(25,0,-13),true,false)
	abilities.add_mine(Vector3(-25,0,-14),true,true)
	enemy_button.text="Gegner entfernen"

func setup_hud():
	hud.add_child(stats)
	stats.hide()
	hud.add_child(info)
	info.hide()
	add_child(hud)
	enemy_button=action(hud,"Gegner spawnen",toggle_enemies)
	enemy_faction_button=action(hud,"Gegner: Dominat",change_enemy_faction)
	enemy_faction_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	enemy_faction_button.set_offsets_preset(Control.PRESET_TOP_RIGHT,Control.PRESET_MODE_MINSIZE,20)
	enemy_faction_button.offset_top=141
	enemy_faction_button.offset_bottom=196
	enemy_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	enemy_button.set_offsets_preset(Control.PRESET_TOP_RIGHT,Control.PRESET_MODE_MINSIZE,20)
	enemy_button.add_theme_color_override("font_color",GOLD)
	hud.add_child(map_controls)
	map_controls.set_anchors_preset(Control.PRESET_CENTER_TOP)
	map_controls.grow_horizontal=Control.GROW_DIRECTION_BOTH
	map_controls.offset_left=0
	map_controls.offset_right=0
	map_controls.offset_top=18
	map_controls.offset_bottom=76
	climate_button=action(map_controls,terrain_plan.NAMES[terrain_plan.climate] if terrain_plan else "Korrun",change_climate)
	number_field.text=str(terrain_plan.number if terrain_plan else 0)
	number_field.custom_minimum_size.x=96
	number_field.max_length=6
	number_field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	number_field.select_all_on_focus=true
	number_field.text_submitted.connect(load_number)
	map_controls.add_child(number_field)
	action(map_controls,"Laden",load_number)
	action(map_controls,"Würfeln",roll_map)
	badge(objective,Vector2(20,18),420)
	badge(orders,Vector2(20,77),400)
	orders.modulate = CYAN
	var row=HFlowContainer.new()
	hud.add_child(row)
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.grow_vertical=Control.GROW_DIRECTION_BEGIN
	row.offset_left=210
	row.offset_right=-210
	row.offset_top=-59
	row.offset_bottom=-14
	row.name="Befehle"
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.alignment=FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation",5)
	row.add_theme_constant_override("v_separation",5)


func change_enemy_faction():
	enemy_faction=1-enemy_faction
	enemy_faction_button.text="Gegner: "+["Dominat","Vael"][enemy_faction]
	if enemy_deployed: tell("Farbe gilt für das nächste Gefecht")

## Im Hauptspiel entscheidet dieses, was nach dem Bodenkampf kommt.
signal go_home
signal land_again
## Kurz hinauf in den Weltraum, hier unten wartet alles.
signal go_up
## Lufthoheit über diesem Schlachtfeld von 0 bis 1, das Hauptspiel trägt sie ein.
var air=1.0
func embedded(): return preload("res://boden/quelle.gd").embedded(self)

func restart():
	if embedded(): land_again.emit()
	else: get_tree().reload_current_scene.call_deferred()

func select(i):
	individual=-1
	clear_draft()
	selected = i
	groups.chosen=[] if i==2 else active().ids.duplicate()
	mode = ""

func command(kind):
	individual=-1
	if paused: return
	clear_draft()
	mode = "" if mode==kind else kind
	if mode in THROWS and (selected==2 or groups.chosen.is_empty()):
		select(0)
		mode=kind
	if mode=="Kanone": selected=2

func snap(p):
	var best = 1.95
	var idx = -1
	for i in walls.size():
		if lines[i].broken: continue
		var d = p.distance_to(lines[i].curve.get_closest_point(p))
		if lines[i].get("nest",false): d=minf(d,lines[i].seat.distance_to(p))
		if d<best:
			best=d
			idx=i
	return idx

func placement(s,p,one=-1):
	var idx=snap(p)
	var plan={"idx":idx,"anchor":.5,"gap":1.15,"blocked":false,"relief":false,"goal":p}
	if idx<0 or s.hp<=0: return plan
	var curve=lines[idx].curve
	var length=curve.get_baked_length()
	var wanted=curve.get_closest_offset(p)
	var n=1 if one>=0 else s.ids.size()
	for relief in [false,true]:
		if relief and (one>=0 or s==engineer or engineer.line!=idx or s.enemy): break
		var spans=[[0.0,length]]
		for other in squads:
			if other.enemy!=s.enemy or other.hp<=0: continue
			if other==s and one<0: continue
			if relief and other==engineer: continue
			for member in other.ids.size():
				if other==s and one==member: continue
				var reservation=member_plan(other,member)
				if reservation.idx!=idx: continue
				var center=reservation.anchor*length
				var free=[]
				for span in spans:
					if center-.47>span[0]: free.append([span[0],minf(span[1],center-.47)])
					if center+.47<span[1]: free.append([maxf(span[0],center+.47),span[1]])
				spans=free
		var best=INF
		for span in spans:
			var gap=minf(1.15,(span[1]-span[0])/n)
			if gap<.91: continue
			var half=gap*n*.5
			var x=clampf(wanted,span[0]+half,span[1]-half)
			if absf(x-wanted)>=best: continue
			best=absf(x-wanted)
			plan.anchor=x/length
			plan.gap=gap
			plan.goal=post(idx,plan.anchor,s.enemy)
			plan.relief=relief
		if best<INF: return plan
	plan.blocked=true
	return plan

func destination(s,plan,i,n):
	if plan.idx>=0: return place(plan.idx,i,n,s.enemy,plan.anchor,plan.gap)
	var point=plan.goal if n==1 else plan.goal+slot(i,n,false)
	if roads.grid.is_point_solid(roads.cell(point)): return roads.world(roads.free_cell(point))
	return point

func member_plan(s,i):
	if front.enabled and i<s.ids.size():
		var id=s.ids[i]
		if rescue.jobs.has(id) and rescue.jobs[id].get("auto",false):
			var task=rescue.jobs[id]
			return {"goal":task.body.point if task.phase==0 else task.dest,"idx":-1,"anchor":0.0,"gap":1.0}
		for v in vehicles:
			if v.repairing and v.repair_person==id:
				return {"goal":v.repair_target,"idx":-1,"anchor":0.0,"gap":1.0}
	if s.posts.has(i): return s.posts[i]
	var n=s.ids.size()
	var plan={"idx":s.line,"anchor":s.anchor,"gap":s.gap,"goal":s.goal}
	var point=destination(s,plan,i,n)
	if s.line>=0:
		plan.anchor+=(i-(n-1)*.5)*s.gap/lines[s.line].curve.get_baked_length()
	plan.goal=point
	return plan

func cover_cursor(p,screen):
	if not sandbox.enabled: return p
	var ray=cam.project_ray_origin(screen)
	var end=ray+cam.project_ray_normal(screen)*200
	var best=INF
	var target=p
	for obj in sandbox.props:
		if not obj.solid or not Search.SIZE.has(obj.kind): continue
		var extent=Search.SIZE[obj.kind]
		var box=AABB(Vector3(-extent.x,0,-extent.z),Vector3(extent.x*2,extent.y,extent.z*2))
		var local=box.intersects_segment(obj.node.to_local(ray),obj.node.to_local(end))
		if local==null: continue
		var hit=obj.node.to_global(local)
		if hit.distance_to(ray)<best:
			best=hit.distance_to(ray)
			target=Vector3(hit.x,0,hit.z)
	return target

func sprinting(team):
	return not team.ids.is_empty() and team.ids.all(func(id): return groups.people[id].get("sprint",false))

func move_selected(p):
	if groups.chosen.is_empty(): return
	if front.enabled: mouse.drop(groups.chosen)
	leave_vehicle_decks(groups.chosen)
	var spots=Search.plan(self,p)
	if not spots.is_empty(): return Search.assign(self,p,spots)
	if groups.whole(active()): send(active(),p)
	else: groups.move(p)

func busy(s):
	return is_vehicle_rider(s) or vehicles.any(func(vehicle): return vehicle.deck.is_boarding(s) or vehicle.repairing and vehicle.mechanic==s or vehicle.boarding and vehicle.personnel==s) or (s==builder and job.size())

func unit_key(s):
	if s.has("origin"): return 5
	if s==engineer: return 3
	for vehicle in vehicles:
		if s==vehicle.personnel:
			armor=vehicle
			return 4
	return 0 if s==squads[0] else 1

func choose_team(s):
	if s.has("origin"): solo=s
	select(unit_key(s))

func detach(s,j):
	choose_team(s)
	var n=s.ids.size()
	if n<=1: return
	if busy(s):
		return tell("Laufenden Auftrag zuerst beenden")
	var saved=[]
	for i in n: saved.append(member_plan(s,i))
	var pos=s.members[j]
	serial+=1
	spawn("Soldat "+str(serial),pos,1,false,false)
	solo=squads.back()
	solo.origin=s.get("origin",unit_key(s))
	groups.people.erase(solo.ids[0])
	solo.ids[0]=s.ids[j]
	s.follow.erase(s.ids[j])
	s.ids.remove_at(j)
	solo.hp=groups.people[solo.ids[0]].hp
	solo.mg=s.mg
	solo.title=groups.people[solo.ids[0]].role
	solo.node.multimesh.mesh=front.volk.figure(solo.title,false) if front.enabled else role_meshes.get(solo.title,troop_mesh)
	solo.yaw=s.yaw
	solo.stress=s.stress
	solo.members[0]=pos
	solo.line=saved[j].idx
	solo.anchor=saved[j].anchor
	solo.goal=saved[j].goal
	if saved[j].has("upper"):
		solo.posts[0]=saved[j]
		solo.goal=buildings[saved[j].upper].ladder
	solo.cover=s.cover
	s.hp-=solo.hp
	s.posts.clear()
	var k=0
	for i in n:
		if i==j: continue
		s.members[k]=s.members[i]
		s.routes[k]=s.routes[i]
		s.posts[k]=saved[i]
		k+=1
	s.routes[k]={}
	select(5)

func rejoin():
	if selected!=5 or solo.hp<=0 or paused: return
	if solo.ids.size()!=1 or armor.boarding or busy(solo): return tell("Mit U gruppieren")
	var origin=solo.origin
	var group=armor.personnel if origin==4 else (engineer if origin==3 else squads[origin])
	if group.is_empty() or group.hp<=0: return tell("Kein aktiver Stammtrupp")
	if solo.pos.distance_to(group.pos)>5:
		send(solo,group.pos)
		return tell("Zum Trupp unterwegs   •   In der Nähe J drücken")
	var n=group.ids.size()
	if n>=group.n: return tell("Trupp voll")
	group.members[n]=solo.pos
	group.routes[n]={}
	group.hp+=solo.hp
	group.ids.append(solo.ids[0])
	groups.people[solo.ids[0]].group=groups.people[group.ids[0]].group
	group.posts.clear()
	squads.erase(solo)
	solo.node.queue_free()
	solo.label.queue_free()
	solo.marks[0].queue_free()
	solo={}
	select(origin)

func soldier_at(pixel):
	var hit={}
	var person=-1
	var best=INF
	for s in squads:
		if s.enemy: continue
		for i in s.ids.size():
			var base=s.members[i]
			if cam.is_position_behind(base): continue
			var foot=cam.unproject_position(base)
			var unit_data=groups.people[s.ids[i]]
			var height=.71 if unit_data.prone else (1.33 if unit_data.crouched else 1.85)
			if is_vehicle_rider(s): height=1.12
			var head=cam.unproject_position(base+Vector3.UP*height)
			var radius=maxf(6,foot.distance_to(cam.unproject_position(base+cam.basis.x*.49)))
			var d=pixel.distance_to(Geometry2D.get_closest_point_to_segment(pixel,foot,head))
			var score=d+pixel.distance_to(foot.lerp(head,.48))*.16
			if d<=radius and score<best:
				best=score
				hit=s
				person=i
	return [] if hit.is_empty() else [hit,person]

func enemy_at(pixel):
	var hit=null
	var best=18.0
	for team in squads:
		if not team.enemy or team.hp<=0: continue
		for i in vision.visible_members(team,false):
			var point=team.members[i]
			if cam.is_position_behind(point): continue
			var foot=cam.unproject_position(point)
			var head=cam.unproject_position(point+Vector3.UP*1.9)
			var distance=pixel.distance_to(Geometry2D.get_closest_point_to_segment(pixel,foot,head))
			if distance<best:
				best=distance
				hit=point
	return hit

func pick_soldier(pixel,shift=false,dbl=false):
	var hit=soldier_at(pixel)
	if hit.is_empty(): return false
	groups.click(hit[0],hit[1],shift,dbl)
	return true

# Reserve destinations once per order. Explicit cover and facing orders keep their slots.
func spread_points(center,ids,enemy):
	var reserved=[]
	for team in squads:
		if team.hp<=0 or team.enemy!=enemy or team.goal.distance_squared_to(center)>900: continue
		for i in team.ids.size():
			if ids.has(team.ids[i]): continue
			var goal=team.posts[i].goal if team.posts.has(i) else member_plan(team,i).goal
			if goal.distance_squared_to(center)<400: reserved.append(goal)
	var points=[]
	var cols=ceili(sqrt(ids.size()*1.5))
	var rows=ceili(float(ids.size())/cols)
	for i in ids.size():
		var width=mini(cols,ids.size()-i/cols*cols)
		var base=center+Vector3((i%cols-(width-1)*.5)*2.1,0,(i/cols-(rows-1)*.5)*2.2)
		var pick=null
		for j in 49:
			var q=base+Vector3.RIGHT.rotated(Vector3.UP,j*2.39996)*sqrt(float(j))*1.25
			if not Search.available(self,q,[]): continue
			var occupied=false
			for other in reserved:
				if other.distance_squared_to(q)<2.89:
					occupied=true
					break
			if occupied: continue
			pick=q
			break
		if pick==null: pick=roads.world(roads.free_cell(base))
		reserved.append(pick)
		points.append({"goal":pick,"idx":-1,"anchor":.5,"gap":1.7})
	return points

func spread_team(s):
	if not front.enabled or s.line>=0 or s.ids.is_empty(): return
	var points=spread_points(s.goal,s.ids,s.enemy)
	for i in points.size(): s.posts[i]=points[i]

func send(s,p):
	var plan=placement(s,p)
	if plan.blocked:
		if not s.enemy: tell("Zu wenig freie Plätze in dieser Stellung")
		return
	if plan.relief:
		engineer.line=-1
		engineer.cover=-1
		engineer.goal=engineer.pos+Vector3.BACK*4
	s.follow.clear()
	s.posts.clear()
	s.line=plan.idx
	s.anchor=plan.anchor
	s.gap=plan.gap
	s.goal=plan.goal
	s.cover=-1
	spread_team(s)

func clear_draft():
	drawing=false
	draft.clear()
	if ghost: ghost.hide()
	for piece in plans: piece.queue_free()
	plans.clear()

func tell(msg):
	notice=msg
	notice_time=2.2

var works=preload("res://boden/bauwerk.gd").new()

func dig():
	if front.enabled: return works.begin("Graben")
	if armor.repairing: return tell("B beendet die Reparatur")
	if paused: return
	if job.size(): return tell("Pioniere arbeiten   /   Rechtsklick mit 4 bricht ab")
	if supplies<32: return tell("Zu wenig Nachschub")
	if not select_builder(): return tell("Keine Pioniere verfügbar")
	mode="Graben"

func select_builder():
	var pioneers=groups.chosen.filter(func(id): return groups.people[id].role=="Pioniere") if selected!=2 else []
	if pioneers.is_empty():
		if engineer.hp<=0 or busy(engineer): return false
		builder=engineer
	else:
		var id=pioneers[0]
		builder=groups.find_unit(id)
		if busy(builder): return false
		if builder.ids.size()>1 and not builder.ids.all(func(member): return pioneers.has(member)):
			detach(builder,builder.ids.find(id))
			builder=solo
	choose_team(builder)
	return true

func trench_joint(point):
	var nearest=null
	var best=1.5
	for line in lines:
		if line.broken or not line.deep: continue
		var curve=line.curve
		var length=curve.get_baked_length()
		for offset in [0.0,length]:
			var end=curve.sample_baked(offset)
			var distance=point.distance_to(end)
			if distance<best:
				best=distance
				nearest=end
	return nearest

func extend_line(p):
	if draft.is_empty(): return
	while draft[-1].distance_to(p)>=STEP-.25 and plans.size()<(works.limit() if front.enabled else mini(24,supplies/8)):
		var origin=draft[-1]
		var direction=(p-origin).normalized()
		if draft.size()>1 and direction.dot((origin-draft[-2]).normalized())<.78: break
		var b=origin+direction*STEP
		var joint=trench_joint(b)
		var joining=joint!=null and absf(origin.distance_to(joint)-STEP)<.28
		if joining: b=joint
		if b.length()>PLAY_RADIUS or (not joining and snap(b)>=0): break
		var midpoint=(b+origin)*.5
		if lines.any(func(line): return not line.broken and midpoint.distance_to(line.curve.get_closest_point(midpoint))<.64): break
		var near=false
		for i in maxi(0,draft.size()-2):
			if draft[i].distance_to(b)<3: near=true
		if near: break
		var piece=ghost.duplicate()
		add_child(piece)
		piece.position=midpoint
		piece.rotation.y=atan2(origin.z-b.z,b.x-origin.x)
		piece.scale.x=origin.distance_to(b)/STEP
		piece.show()
		plans.append(piece)
		draft.append(b)
		if joining: break

var job = {}
func confirm_line():
	if front.enabled: return works.confirm()
	drawing=false
	if draft.size()<5:
		clear_draft()
		tell("Graben braucht mindestens vier Abschnitte")
		return
	if draft[-1].x<draft[0].x: draft.reverse()
	var cost=plans.size()*8
	if not job.is_empty() or not battle.spend(cost):
		clear_draft()
		return
	job={"path":draft.duplicate(),"cost":cost,"progress":0.0}
	var mid=int(plans.size()/2)
	builder.line=-1
	builder.cover=-1
	builder.posts.clear()
	builder.follow.clear()
	builder.goal=(draft[mid]+draft[mid+1])*.5+(draft[mid+1]-draft[mid]).normalized().cross(Vector3.UP)
	for piece in plans: piece.position.y=-.79
	job.pieces=plans.duplicate()
	plans.clear()
	clear_draft()
	mode=""

func stop_work():
	for piece in job.pieces: piece.queue_free()
	job.clear()
	work.hide()

func excavate(dt):
	if front.enabled: works.tick(dt)
	if job.is_empty(): return
	if builder.hp<=0:
		stop_work()
		return
	var status="Anmarsch"
	if builder.stress>.05: status="Unter Beschuss"
	elif builder.pos.distance_to(builder.goal)<.15:
		job.progress+=dt*builder.ids.size()/(20.0 if job.has("depot") else job.pieces.size()*3.6)
		status=("Lager %d%%" if job.has("depot") else "Graben %d%%") % mini(100,int(job.progress*100))
		for piece in job.pieces: piece.position.y=-.79*(1-job.progress)
	work.text=status
	work.visible=not cam.is_position_behind(builder.goal)
	work.position=cam.unproject_position(builder.goal)+Vector2(-55,18)
	if job.progress>=1:
		if job.has("depot"):
			var depot=job.pieces.pop_back()
			depot.position.y=0
			depot.material_override=null
			depots.append(depot)
			var radius=ring(9,CYAN)
			radius.position=depot.position+Vector3.UP*.1
			stop_work()
			return
		build(job.path,true)
		builder.anchor=.5
		builder.gap=1.15
		builder.goal=post(lines.size()-1,.5)
		builder.line=lines.size()-1
		stop_work()


func target_order(p):
	if mode=="Artillerie":
		primary_armor.order(p)
		return
	if mode=="Testtreffer":
		armor.hit(p,85)
		mode=""
		return
	if primary_armor.shell_time>=0: return tell("Artillerie im Anflug")
	if mode in THROWS:
		if fuse>=0 or fire_time>=0: return tell("Feuerauftrag läuft")
		var item=THROWS[mode]
		if stockroom.total(item)==0: return tell("Leer · Am Lager nachfüllen")
		var nearest={}
		var distance_to_target=16.01
		for carrier in stockroom.selected():
			var distance=carrier.pos.distance_to(p)
			if carrier.inventory.get(item,0)>0 and distance<distance_to_target:
				nearest=carrier
				distance_to_target=distance
		if nearest.is_empty(): return tell("Ziel zu weit entfernt")
		payload=item
		nearest.inventory[item]-=1
		vision.reveal(nearest.id,nearest.pos)
		launch=nearest.pos+Vector3.UP
		landing=p
		fuse=1.6
		bomb.show()
		mode=""
	elif mode=="Kanone":
		if front.enabled:
			armor.attack_order(p,armor.weapon)
			mode=""
			return
		if front.enabled and armor.hull.position.distance_to(p)>CANNON_RANGE: return tell("Außer Reichweite · Kanone %d m" % CANNON_RANGE)
		if armor.gun or armor.owner!=1 or armor.repairing: return tell("Kanone nicht verfügbar")
		if armor.inventory.cannon<=0: return tell("Panzermunition leer")
		if cooldown<=0 and fire_time<0 and fuse<0 and armor.hull.position.distance_to(p)>=7:
			armor.inventory.cannon-=1
			shot_vehicle=armor
			var obstruction=wall_intercept(armor.gun_node.to_global(Vector3(0,.62,-2.0)),p+Vector3.UP*.15)
			shot_end=obstruction if obstruction!=null else p+Vector3.UP*.15
			fire_time=0.0
			previous_fire=false
			cooldown=10
			mode=""

func _input(e):
	if finger!=null and finger.foreign(e): return
	if facing_drag!=null and e is InputEventMouseButton and not e.pressed and e.button_index==2:
		_unhandled_input(e)
		get_viewport().set_input_as_handled()
		return
	if facing_drag!=null and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		facing_drag=null
		return
	if groups.drag:
		if e is InputEventMouseMotion:
			groups.finish=e.position
		if e is InputEventMouseButton and e.button_index==1 and not e.pressed:
			groups.drag=false
			get_viewport().set_input_as_handled()
			if mode!="" or paused: return
			var rect=Rect2(groups.start,e.position-groups.start).abs()
			if rect.size.length()>7: groups.rectangle(rect,e.shift_pressed)
			elif front.enabled and mouse.click(e.position,false): pass
			elif front.enabled and cockpit.same_soldier(e.position): cockpit.toggle_inventory()
			elif not pick_soldier(e.position,e.shift_pressed,false):
				var p=ground(e.position)
				if p!=null and stockroom.store_at(p,e.position)==headquarters:
					cockpit.focus_ship()
				else:
					var picked_vehicle=vehicle_at(e.position)
					if picked_vehicle!=null and picked_vehicle.owner>=0: select_vehicle(picked_vehicle)
					elif not e.shift_pressed: groups.choose([])
			return
	if drawing and e is InputEventMouseButton and e.button_index==1 and not e.pressed:
		if paused: clear_draft()
		else: confirm_line()
		get_viewport().set_input_as_handled()

var facing_drag=null
const Finger=preload("res://boden/finger.gd")
## Nur auf dem Handy gesetzt.
var finger
var tank_ghost: Node3D

func show_tank_goal(p):
	if tank_ghost!=null: tank_ghost.hide()
	if facing_drag==null or not facing_drag.has("vehicle") or p==null: return
	if paused or selected!=2 or armor!=facing_drag.vehicle:
		facing_drag=null
		return
	var dir=p-facing_drag.point
	if dir.length()<.55: return
	if tank_ghost==null:
		tank_ghost=Node3D.new()
		add_child(tank_ghost)
		var tint=color_mat(Color(.07,.82,1,.48))
		for mesh in [armor.hull.get_child(0),armor.gun_node.get_child(0)]:
			var part=body(mesh.mesh)
			part.material_override=tint
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tank_ghost.add_child(part)
		tank_ghost.get_child(1).position=Vector3.UP*1.8
		if armor.barrel!=null:
			var tube=body(armor.barrel.mesh)
			tube.material_override=tint
			tube.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tank_ghost.get_child(1).add_child(tube)
	tank_ghost.position=facing_drag.point
	tank_ghost.rotation.y=atan2(-dir.x,-dir.z)
	tank_ghost.show()

func facing_plan(p):
	if facing_drag==null or p==null or facing_drag.point.distance_to(p)<.55: return []
	var center=facing_drag.point
	var dir=center.direction_to(p)
	var angle=atan2(-dir.x,-dir.z)
	var spots=Search.plan(self,center)
	if spots.is_empty():
		var n=groups.chosen.size()
		var occupied=[]
		for team in squads:
			for i in team.ids.size():
				if not groups.chosen.has(team.ids[i]): occupied.append(team.members[i])
		for i in n:
			var width=mini(8,n-8*(i/8))
			var q=center+Vector3((i-(i/8)*8-(width-1)*.5)*1.9,0,(i/8-floori((n-1)/8)*.5)*2.0).rotated(Vector3.UP,angle)
			if not Search.available(self,q,occupied): return []
			occupied.append(q)
			spots.append({"goal":q,"idx":-1,"anchor":.5,"auto_pose":false})
	for spot in spots: spot.face=angle
	return spots

func _unhandled_input(e):
	if finger!=null and finger.foreign(e): return
	if pilot.input(e): return
	if facing_drag!=null and e is InputEventMouseButton and e.button_index==2 and not e.pressed:
		var drag=facing_drag
		var end=ground(e.position)
		if drag.has("vehicle"):
			facing_drag=null
			if tank_ghost!=null: tank_ghost.hide()
			if paused or selected!=2 or armor!=drag.vehicle or not armor.can_drive(): return
			if not front.enabled: armor.fire_order=null
			armor.drive_to(drag.point)
			if end!=null and drag.point.distance_to(end)>=.55:
				var dir=end-drag.point
				armor.final_yaw=atan2(-dir.x,-dir.z)
			return
		var plans=facing_plan(end)
		facing_drag=null
		if paused or groups.chosen!=drag.ids: return
		if end!=null and drag.point.distance_to(end)>=.55:
			if plans.is_empty(): return tell("Formation blockiert")
			leave_vehicle_decks(groups.chosen)
			Search.assign(self,drag.point,plans)
		else: move_selected(drag.point)
		return
	if mode=="MG-Nest" and sandbox.enabled and e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_RIGHT:
			mode=""
			abilities.pinned=null
			return
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var step=PI/12 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -PI/12
			abilities.wheel+=step
			abilities.angle+=step
			return
	if mode=="Test platzieren" and e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_RIGHT:
			mode=""
			sandbox.preview(null)
			return
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and sandbox.pinned!=null:
			sandbox.wheel(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			return
	if e is InputEventMouseButton and e.pressed: number_field.release_focus()
	if number_field.has_focus() and e is InputEventKey:
		if e.keycode==KEY_ESCAPE: number_field.release_focus()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if front.enabled and e.keycode>=KEY_1 and e.keycode<=KEY_9 and hotkey(e.keycode-KEY_0,e.ctrl_pressed): return
		match e.keycode:
			KEY_U: groups.group()
			KEY_I: groups.group(true)
			KEY_C: infantry_order("crouched")
			KEY_Z: infantry_order("prone")
			KEY_V:
				if selected==2: armor.toggle_mg()
				else: infantry_order("hold_fire")
			KEY_1: select(0)
			KEY_2: select(1)
			KEY_3: select(2)
			KEY_4: select(3)
			KEY_T: command("Artillerie")
			KEY_X: armor.toggle_crew()
			KEY_B:
				if front.enabled and selected!=2 and not groups.chosen.is_empty(): works.begin("Sandsäcke")
				else: armor.repair()
			KEY_H:
				if cockpit.test_panel.visible:
					cockpit.toggle()
					command("Testtreffer")
			KEY_Y: if front.enabled: pilot.toggle()
			KEY_R:
				if front.enabled: barrage.begin()
				else: reset_camera()
			KEY_G: command("Granate")
			KEY_F,KEY_SPACE: command("Kanone")
			KEY_E: dig()
			KEY_L: depot_mode()
			KEY_ESCAPE: select(selected)
			KEY_M: if klang!=null: klang.toggle()
			KEY_N: restart()
			_: super._unhandled_input(e)
		return
	if drawing and e is InputEventMouseButton and not e.pressed and e.button_index==1 and paused:
		clear_draft()
		return
	if mode in ["Graben","Sandsäcke"] and not paused:
		if e is InputEventMouseMotion and drawing:
			var spot=ground(e.position)
			if spot!=null: extend_line(spot)
			return
		if e is InputEventMouseButton and e.button_index==1:
			if e.pressed:
				clear_draft()
				var start=ground(e.position)
				var joint=trench_joint(start) if start!=null else null
				if start!=null and start.length()<PLAY_RADIUS and (joint!=null or snap(start)<0):
					draft.append(joint if joint!=null else start)
					drawing=true
				else: tell("Freien Boden oder Grabenende wählen")
			elif drawing: confirm_line()
			return
	if e is InputEventMouseButton and e.pressed and e.button_index in [1,2]:
		if paused: return
		var p = ground(e.position)
		if p==null: return
		p=p.limit_length(PLAY_RADIUS)
		if e.button_index==2:
			mode=""
			if selected!=2 and groups.chosen.is_empty(): return
			if front.enabled:
				helper.ordered=true
				if mouse.click(e.position,true): return
				if selected==2:
					armor.hunt=null
					if vehicle_at(e.position)!=null or enemy_at(e.position)!=null: barrage.stop(armor)
				else: mouse.drop(groups.chosen)
			var store=stockroom.store_at(p,e.position)
			if store!=null:
				if store==headquarters: p=headquarters_ramp()
				else: p=store.position+Vector3.BACK*3
				tell("Zur Fregatte" if store==headquarters else "Zum Lager")
			if selected==2:
				if not deck.waiting.is_empty(): return tell("Infanterie sitzt gerade auf")
				var foe=vehicle_at(e.position)
				var enemy_target=enemy_at(e.position)
				if foe!=null and foe.owner<0 and foe.hp>0: armor.attack_order(foe.hull.position,"AT")
				elif enemy_target!=null: armor.attack_order(enemy_target)
				elif armor.can_drive():
					if sandbox.enabled:
						facing_drag={"point":p,"vehicle":armor}
					else:
						if not front.enabled: armor.fire_order=null
						armor.drive_to(p)
				else: tell(armor.stop_reason())
			else:
				clear_draft()
				cancel_vehicle_approaches(groups.chosen)
				var picked_vehicle=vehicle_at(e.position) if store==null else null
				if picked_vehicle!=null:
					if picked_vehicle.owner<0: return tell("Feindlicher Panzer")
					armor=picked_vehicle
					armor.context_order()
					return
				var upper=Ruin.pick(self,e.position)
				if upper!=null:
					var places=Ruin.places(self,upper)
					if places.size()!=groups.chosen.size(): return tell("Zu wenig freie Plätze oben")
					leave_vehicle_decks(groups.chosen)
					Search.assign(self,upper.point,places)
					return
				if store==null: p=cover_cursor(p,e.position)
				var cover_vehicle=vehicle_behind(p) if store==null else null
				if cover_vehicle!=null and (not sandbox.enabled or snap(p)<0 and Search.nearby(self,p)==null):
					leave_vehicle_decks(groups.chosen)
					armor=cover_vehicle
					follow_tank(cover_edge(cover_vehicle,p))
					return
				if guns.order_at(p): return
				if active()==builder and job.size():
					deposit_supply(floori(job.cost*(1-job.progress)))
					stop_work()
				for id in groups.chosen:
					var runner=groups.people[id]
					runner.sprint=e.double_click
					if runner.sprint:
						runner.prone=false
						runner.crouched=false
				if sandbox.enabled and not e.double_click and store==null:
					facing_drag={"point":p,"ids":groups.chosen.duplicate()}
					return
				move_selected(p)
				if e.double_click: tell("Sprint · Feuer erst im Stand")
		elif mode==barrage.MODE: barrage.order(p)
		elif mode in abilities.ORDERS: abilities.target(p,e.position)
		elif mode in ["Geben","Einlagern","Entnehmen"]: stockroom.interact(p,e.position)
		elif mode=="Deckung":
			var plans=Search.plan(self,cover_cursor(p,e.position))
			if plans.is_empty(): tell("Keine freie Deckung · anderes Ziel wählen")
			else:
				mode=""
				Search.assign(self,p,plans)
		elif mode=="Reparieren":
			var repair_target=vehicle_at(e.position)
			if repair_target==null or repair_target.owner<0 or repair_target.hp<=0 or repair_target.hp>=100:
				tell("Beschädigten eigenen oder verlassenen Panzer anklicken")
			else:
				armor=repair_target
				mode=""
				armor.repair()
		elif mode=="Bergen": rescue.choose(self,e.position)
		elif mode=="Bergungsziel": rescue.rescue(self,p)
		elif mode=="Test platzieren": sandbox.place(p)
		elif mode=="Lager": start_depot(p)
		elif mode in ["Granate","Rauch","Brand","Kanone","Artillerie","Testtreffer"]:
			var under_aim=vehicle_at(e.position) if mode=="Kanone" else null
			target_order(under_aim.hull.position if under_aim!=null else p)
		elif e.double_click: pick_soldier(e.position,false,true)
		else:
			groups.start=e.position
			groups.finish=e.position
			groups.drag=true
	elif not e is InputEventScreenTouch:
		super._unhandled_input(e)

func slot(i,n,line):
	if line: return Vector3.RIGHT*(i-(n-1)*.5)*1.12
	return Vector3((i%4-1.5)*1.2,0,floori(i/4.0)*1.25)

var active_repairs=false

func advance_members(s,dt):
	if s.has("unload"): return ship.step_team(s,dt)
	if s.has("board"): return ship.board_team(s,dt)
	var carrier=riding_vehicle(s)
	s.kick=maxf(0,s.kick-dt)
	if front.enabled and s.get("rest",0)>0 and s.goal==s.rest_goal and s.posts.size()==s.rest_posts:
		# Wer steht, wird nur jeden vierten Schritt neu geprüft.
		s.rest-=1
		return
	if front.enabled and (s.get("off",false) or s.enemy and not s.node.visible) and not s.ids.is_empty():
		# Wer nicht im Bild ist, geht in halb so vielen, doppelt so großen Schritten.
		s.owed=s.get("owed",0.0)+dt
		s.odd=not s.get("odd",false)
		if s.odd: return
		dt=minf(s.owed,.12)
	s.owed=0.0
	s.motion.clear()
	var quiet=front.enabled
	for i in s.ids.size():
		var person=groups.people[s.ids[i]]
		var post_plan=s.posts[i] if s.posts.has(i) and not rescue.jobs.has(person.id) and not active_repairs else member_plan(s,i)
		var dest=post_plan.goal
		if person.has("auto_pose") and (not post_plan.get("auto_pose",false) or dest!=person.auto_pose):
			person.prone=false
			person.crouched=false
			person.erase("auto_pose")
		if post_plan.get("auto_pose",false) and s.members[i].distance_to(dest)<.2 and not person.has("auto_pose") and not person.prone and not person.crouched:
			person.auto_pose=dest
			person.prone=post_plan.get("down",false)
			person.crouched=not person.prone
		var point=s.members[i]
		var moved=point
		if carrier!=null: moved=carrier.deck.passenger_position(person.id)
		elif point==dest and not person.has("level") and not post_plan.has("upper"):
			person.sprint=false
		else:
			var speed=infantry_speed(s.stress,person.crouched,person.prone)*s.get("pace",1.0)
			if person.get("sprint",false):
				if point.distance_to(dest)<.15: person.sprint=false
				else: speed=infantry_speed(0,false,false)*1.85
			if logistics.carrying(person.id): speed=minf(speed,2.2)
			if rescue.jobs.has(person.id) and rescue.jobs[person.id].phase==1: speed*=.48
			if person.has("level") or post_plan.has("upper"):
				moved=Ruin.step(self,person,s.routes[i],point,post_plan,dt*speed)
			else: moved=roads.advance(s.routes[i],point,dest,dt*speed*(1+.012*i),s.follow.has(person.id))
			if sandbox.enabled and point.y==0 and moved.y==0 and not post_plan.has("upper"):
				var route=s.routes[i]
				if moved!=point:
					for v in vehicles:
						if v.hull.position.distance_squared_to(moved)<25 and hull_blocks(v.hull,point,moved):
							moved=roads.detour(route,point,dest,dt*speed,vehicles)
							break
				if point.distance_to(dest)>.3 and moved.distance_to(point)<.001 and point.distance_to(route.get("end",dest))>.1:
					route.stuck=route.get("stuck",0.0)+dt
					if route.stuck>.55:
						route.clear()
						moved=roads.detour(route,point,dest,dt*speed,vehicles)
				else: route.stuck=0.0
		s.motion.append(moved-point)
		if moved!=point or moved.distance_squared_to(dest)>.01 or person.get("sprint",false): quiet=false
		s.members[i]=moved
		person.pos=moved
		person.goal=dest
	s.rest=3 if quiet and carrier==null and not s.ids.any(func(id): return rescue.jobs.has(id)) else 0
	s.rest_goal=s.goal
	s.rest_posts=s.posts.size()

func hull_blocks(hull,point,moved):
	var q=hull.to_local(moved).abs()
	if q.x>=2.26 or q.z>=3.29: return false
	var old=hull.to_local(point).abs()
	return maxf(q.x-2.26,q.z-3.29)<=maxf(old.x-2.26,old.z-3.29)

const EMPTY_POST={"idx":-1}

const Figure=preload("res://boden/soldat.gd")

func formation(s):
	var n=s.ids.size()
	s.node.multimesh.visible_instance_count=n
	var bits=0
	var first_visible=-1
	var seated=is_vehicle_rider(s)
	if s.get("inside",false) or seated and riding_vehicle(s).deck.inside(s.ids[0]):
		s.node.hide()
		s.label.hide()
		for mark in s.marks: mark.hide()
		return
	s.node.material_override.set_shader_parameter("seated",seated)
	s.node.material_override.set_shader_parameter("phase",battle.time*11)
	var rig=s.has("rig")
	if s.kick>0: s.shot_at=battle.time
	var passed=clampf(battle.time-s.get("drawn",battle.time),0,.3)
	s.drawn=battle.time
	for i in s.n:
		var mark=s.marks[i]
		mark.visible=i<n and selected!=2 and groups.chosen.has(s.ids[i])
		if i>=n: continue
		var point=s.members[i]
		var person=groups.people[s.ids[i]]
		var delta_pos=s.motion[i] if i<s.motion.size() else Vector3.ZERO
		var walking=not paused and delta_pos.length()>.001
		if walking: bits|=1<<i
		if rig:
			if s.enemy and not reveal_map and not vision.sees(person.id,false):
				s.node.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ZERO),point))
				continue
			if first_visible<0: first_visible=i
			if not seated: point.y-=trenches.sink(person,point,passed)
			if mark.visible: mark.position=point+Vector3.UP*.1
			var post=s.posts.get(i,EMPTY_POST) if s.line<0 else member_plan(s,i)
			var aiming=s.get("aiming",false) or s.get("shot_at",-10)>battle.time-2.2
			var face=atan2(-delta_pos.x,-delta_pos.z) if walking else post.face if post.has("face") and not seated and not aiming else s.yaw
			# Niemand dreht sich auf der Stelle um hundertachtzig Grad.
			person.turn=rotate_toward(person.get("turn",face),face,passed*9) if not seated else face
			var covered=post.idx>=0 and point.distance_to(post.goal)<.2
			s.node.multimesh.set_instance_custom_data(i,Figure.frame(self,s,i,person,point,passed,walking,seated,covered,aiming))
			# Jeder kniet ein wenig anders, sonst sieht eine Reihe aus wie gestempelt.
			var stance=Basis(Vector3.UP,person.turn+(fposmod(person.id*.618,1.0)-.5)*.42*float(not walking and not aiming))
			if not walking and not seated:
				if not trenches.inside(person): point+=person.get("lean",Vector3.ZERO)
				if s.kick>0 and not person.hold_fire: point+=stance.z*s.kick*.35
			s.node.multimesh.set_instance_transform(i,Transform3D(stance,point))
			continue
		if mark.visible: mark.position=point+Vector3.UP*.1
		var basis=Basis(Vector3.UP,atan2(-delta_pos.x,-delta_pos.z) if walking else s.yaw)
		var plan=s.posts.get(i,EMPTY_POST) if s.line<0 else member_plan(s,i)
		if not walking and not seated and plan.has("face") and not s.get("aiming",false):
			basis=Basis(Vector3.UP,plan.face)
		if not seated and person.prone:
			basis=basis*Basis(Vector3.RIGHT,-PI*.43)
			point+=Vector3.UP*.52
		elif not seated and ((plan.idx>=0 and point.distance_to(plan.goal)<.2) or s.stress>=1 or person.crouched):
			basis=basis.scaled(Vector3(1,.65,1))
		if s.kick>0 and not walking and not seated and not plan.get("gunner",false):
			var lean=person.get("peek",Vector3.ZERO)*(s.kick/.12)
			if lean.y>0: basis=basis.scaled(Vector3(1,1+lean.y,1))
			else: point+=lean
		var visible_to_player=reveal_map or not s.enemy or vision.sees(person.id,false)
		if visible_to_player and first_visible<0: first_visible=i
		var draw_basis=basis if visible_to_player else Basis.from_scale(Vector3.ZERO)
		var recoil=0.0 if person.hold_fire else s.kick
		s.node.multimesh.set_instance_transform(i,Transform3D(draw_basis,point+basis.z*recoil))
	s.node.material_override.set_shader_parameter("moving_mask",bits)
	s.node.visible=first_visible>=0
	s.label.visible=s.enemy and first_visible>=0 and cam.is_position_in_frustum(s.members[first_visible])
	# Der Umriss gehört auch an Trupps, die nur halb im Bild stehen.
	if s.enemy and first_visible>=0 and front.enabled and not s.label.has_meta("badge"): cockpit.foe_badge(s)
	if s.label.visible:
		if front.enabled: cockpit.foe_badge(s)
		elif s.label.text!="▼":
			s.label.text="▼"
			s.label.reset_size()
		var marker=s.members[first_visible]+Vector3.UP*2.35
		s.label.position=cam.unproject_position(marker)-Vector2(s.label.size.x*.5,s.label.size.y+9)

func protected_by_wall(s,attacker):
	if s.cover<0: return false
	var d=attacker-s.pos
	var c=lines[s.cover].curve
	var normal=(c.sample_baked(c.get_baked_length()*s.anchor)-post(s.cover,s.anchor,s.enemy)).normalized()
	return d.length()>2 and normal.dot(d.normalized())>.49

func firing_origin(s,i,aim):
	if front.walled(s.members[i],aim): return null
	var mounted=member_plan(s,i)
	if fx.obscured(s.members[i],aim): return null
	if mounted.get("gunner",false) and mounted.idx>=0 and s.members[i].distance_to(mounted.goal)<.3:
		var nest=lines[mounted.idx]
		var muzzle=nest.seat+nest.front*2.56+Vector3.UP*1.19
		if nest.front.dot((aim-muzzle).normalized())<.49: return null
		if wall_intercept(nest.seat+Vector3.UP*1.19,muzzle)!=null or wall_intercept(muzzle,aim)!=null: return null
		return muzzle
	var start=rifle_point(s,i)
	if fx.obscured(start,aim): return null
	if wall_intercept(start,aim)==null: return start
	var spot=member_plan(s,i)
	var person=groups.people[s.ids[i]]
	if person.prone or s.members[i].distance_to(spot.goal)>.3: return null
	var normal=Vector3.ZERO
	if spot.has("upper"):
		var up=start+Vector3.UP*.43
		if wall_intercept(start,up)==null and wall_intercept(up,aim)==null: return up
		return null
	if spot.idx>=0 and debris.standing(lines[spot.idx],spot.goal):
		normal=spot.goal-lines[spot.idx].curve.get_closest_point(spot.goal)
	elif spot.has("prop"): normal=spot.goal-spot.prop
	else: return null
	var side=normal.normalized().cross(Vector3.UP)
	for offset in [Vector3.UP*.39,side*.9,-side*.9]:
		var muzzle=start+offset
		if wall_intercept(start,muzzle)==null and wall_intercept(muzzle,aim)==null: return muzzle
	return null

func volley(s,v,targets=[]):
	var mg=s.mg
	var ready=[]
	for id in s.ids:
		var shooter=groups.people[id]
		if shooter.get("sprint",false) or shooter.hold_fire or shooter.inventory.ammo<=0: continue
		if shooter.get("next_round",0.0)>battle.time or rescue.jobs.has(id): continue
		if logistics.carrying(id) or vehicles.any(func(vehicle): return vehicle.repairing and vehicle.repair_person==id): continue
		ready.append(id)
	if ready.is_empty() or v.ids.is_empty(): return
	if targets.is_empty(): targets=vision.visible_members(v,s.enemy)
	var candidates=targets.duplicate()
	var victim=-1
	var hit_point=Vector3.ZERO
	var target_muzzle=Vector3.ZERO
	var shooters=[]
	var origins={}
	while not candidates.is_empty():
		var roll=rng.randi_range(0,candidates.size()-1)
		var index=candidates.pop_at(roll)
		var aim=rifle_point(v,index)
		for id in ready:
			if front.enabled and s.members[s.ids.find(id)].distance_to(v.members[index])>weapon_reach(s): continue
			var origin=firing_origin(s,s.ids.find(id),aim)
			if origin!=null and vision.clear(origin,aim):
				origins[id]=origin
				shooters.append(id)
		if shooters.is_empty(): continue
		victim=index
		hit_point=v.members[index]
		target_muzzle=aim
		break
	if victim<0:
		s.delay=.16
		return
	for id in s.ids: groups.people[id].erase("peek")
	for id in shooters:
		groups.people[id].peek=origins[id]-rifle_point(s,s.ids.find(id))
		groups.people[id].inventory.ammo-=1
		groups.people[id].next_round=battle.time+(.16 if mg else 2.6 if s.title=="Scharfschütze" else .64)*(.55 if groups.people[id].get("rapid",false) else 1.0)
		vision.reveal(id,s.members[s.ids.find(id)])
		if front.enabled: ducken.shot(groups.people[id],groups.people[id].role,s.members[s.ids.find(id)],member_plan(s,s.ids.find(id)))
	s.delay=(.16 if mg else .64)*(.55 if shooters.any(func(id): return groups.people[id].get("rapid",false)) else 1.0)
	if front.enabled: return Beschuss.fire(self,s,v,victim,shooters,origins,target_muzzle)
	var spot=member_plan(v,victim)
	var protected_hit=false
	if spot.idx>=0 and not lines[spot.idx].broken and hit_point.distance_to(spot.goal)<.3:
		var curve=lines[spot.idx].curve
		var normal=curve.sample_baked(curve.get_baked_length()*spot.anchor)-spot.goal
		var direction=s.pos-hit_point
		protected_hit=direction.length()>2 and normal.dot(direction.normalized())>.49
	v.flank=not protected_hit
	var power=(6 if mg else 27)*shooters.size()/float(8 if s.has("origin") and not s.mg else (4 if s.mg else s.n))
	if protected_hit:
		var cover=lines[spot.idx]
		power*=.07 if cover.deep else (.12 if cover.get("nest",false) else .22)
	elif not is_vehicle_rider(v):
		if vehicles.any(func(vehicle): return vehicle.blocks_fire(s.pos,hit_point)): power*=.12
		elif primary_armor.sheltered(hit_point): power*=.65
	if s.stress>=1: power*=.22
	if s.pos.distance_to(s.goal)>.15: power*=.45
	var missed=not is_vehicle_rider(v) and (groups.people[v.ids[victim]].crouched or groups.people[v.ids[victim]].prone) and rng.randf()<.5
	v.last_fire=battle.time
	if not missed:
		if sandbox.enabled: groups.bullet(v,victim,power)
		else: groups.hurt(v,victim,power)
		v.stress=minf(2,v.stress+(.33 if mg else .075))
	s.kick=.12
	var mesh=BoxMesh.new()
	var a=origins[shooters[rng.randi_range(0,shooters.size()-1)]]
	var b=target_muzzle
	if missed and vision.clear(a,b+Vector3.UP*.8): b+=Vector3.UP*.8
	mesh.size=Vector3(.048,.048,a.distance_to(b))
	var bolt=body(mesh)
	bolt.material_override=color_mat(RED if s.enemy else CYAN)
	add_child(bolt)
	bolt.position=(a+b)*.5
	if a.distance_to(b)>.2: bolt.look_at(b)
	tracers.append([bolt,.075])

func rifle_point(team,index):
	var person=groups.people[team.ids[index]]
	var height=1.18
	if is_vehicle_rider(team): height=.83
	elif trenches.inside(person): height=.40
	elif person.prone: height=.40
	elif person.crouched: height=.81
	return team.members[index]+Vector3.UP*height

# Broad phase only. Keep the exact slab and window tests for each candidate.
const WALL_CELL=12.0
var wall_cells={}
var indexed_lines=-1
var indexed_props=-1
var indexed_houses=-1
var prop_cells={}
var roof_cells={}

func register_obstacle(cells: Dictionary,index: int,item: Dictionary,p: Vector3,r: float):
	for x in range(floori((p.x-r)/WALL_CELL),floori((p.x+r)/WALL_CELL)+1):
		for z in range(floori((p.z-r)/WALL_CELL),floori((p.z+r)/WALL_CELL)+1):
			var key=Vector2i(x,z)
			if not cells.has(key): cells[key]={}
			cells[key][index]=item

var indexed_revision=-1

func update_obstacles():
	if indexed_lines!=lines.size() or indexed_revision!=roads.path_revision or indexed_props!=sandbox.props.size() or indexed_houses!=buildings.size():
		indexed_props=sandbox.props.size()
		indexed_houses=buildings.size()
		prop_cells.clear()
		roof_cells.clear()
		for i in indexed_props:
			var prop=sandbox.props[i]
			if Search.SIZE.has(prop.kind):
				register_obstacle(prop_cells,i,prop,prop.position,3.0)
		for i in indexed_houses:
			register_obstacle(roof_cells,i,buildings[i],buildings[i].center,7.0)
		indexed_lines=lines.size()
		indexed_revision=roads.path_revision
		wall_cells.clear()
		for i in lines.size():
			var line=lines[i]
			for piece in line.pieces:
				register_obstacle(wall_cells,i,line,piece.position,1.215*piece.scale.x+.25)

func nearby_obstacles(cells: Dictionary,a: Vector3,b: Vector3):
	var candidates={}
	for x in range(floori(minf(a.x,b.x)/WALL_CELL),floori(maxf(a.x,b.x)/WALL_CELL)+1):
		for z in range(floori(minf(a.z,b.z)/WALL_CELL),floori(maxf(a.z,b.z)/WALL_CELL)+1):
			var key=Vector2i(x,z)
			if cells.has(key): candidates.merge(cells[key])
	return candidates.values()

func wall_intercept(start,finish):
	var best=start.distance_squared_to(finish)
	var nearest=null
	var midpoint=(start+finish)*.5
	var length=midpoint.distance_to(start)
	if front.enabled: update_obstacles()
	for line in (nearby_obstacles(wall_cells,start,finish) if front.enabled else lines):
		if line.broken: continue
		var curve=line.curve
		if curve.get_closest_point(midpoint).distance_to(midpoint)>length+2.6: continue
		var height=line.get("height",1.72 if line.get("house",false) else 1.04)
		var slab=AABB(Vector3(-1.215,0,-.24),Vector3(2.43,height,.48))
		for piece in line.pieces:
			if piece.scale.y<.2: continue
			var local=slab.intersects_segment(piece.to_local(start),piece.to_local(finish))
			if local==null: continue
			if line.get("house",false) and absf(local.x)<.57 and local.y>1.0 and local.y<1.86:
				var exit_hit=slab.intersects_segment(piece.to_local(finish),piece.to_local(start))
				if exit_hit!=null and absf(exit_hit.x)<.57 and exit_hit.y>1.0 and exit_hit.y<1.86: continue
			var point=piece.to_global(local)
			var distance=start.distance_squared_to(point)
			if distance<best:
				best=distance
				nearest=point
	for house in (nearby_obstacles(roof_cells,start,finish) if front.enabled else buildings):
		if not house.upper.visible or midpoint.distance_to(house.center)>length+7: continue
		var from=house.floor.to_local(start)
		var to=house.floor.to_local(finish)
		for surface in house.surfaces:
			var contact=surface.intersects_segment(from,to)
			if contact==null: continue
			var world=house.floor.to_global(contact)
			if start.distance_squared_to(world)<best:
				best=start.distance_squared_to(world)
				nearest=world
	for prop in (nearby_obstacles(prop_cells,start,finish) if front.enabled else sandbox.props):
		if not prop.solid or prop.position.distance_to(midpoint)>length+2.6: continue
		if not Search.SIZE.has(prop.kind): continue
		var extent=Search.SIZE[prop.kind]
		var box=AABB(Vector3(-extent.x,0,-extent.z),Vector3(extent.x*2,extent.y,extent.z*2))
		var local=box.intersects_segment(prop.node.to_local(start),prop.node.to_local(finish))
		if local==null: continue
		var point=prop.node.to_global(local)
		var distance=start.distance_squared_to(point)
		if distance<best:
			best=distance
			nearest=point
	if front.enabled and docked():
		var from=headquarters.to_local(start)
		if not ship.AREA.has_point(from):
			var local=ship.AREA.intersects_segment(from,headquarters.to_local(finish))
			if local!=null and start.distance_squared_to(headquarters.to_global(local))<best: nearest=headquarters.to_global(local)
	return nearest

func damage_walls(hit,damage,only_line=null):
	if front.enabled:
		if only_line==null and not front.building: ship.struck(hit,damage)
		return debris.walls(hit,damage,only_line)
	var changed=false
	for i in lines.size():
		var line=lines[i]
		if only_line!=null and line!=only_line: continue
		if line.broken or (line.deep and damage<95): continue
		var ground_hit=Vector3(hit.x,0,hit.z) if line.get("house",false) else hit
		var d=line.curve.get_closest_point(ground_hit).distance_to(ground_hit)
		if d>3.5: continue
		if front.enabled and line.get("house",false): front.defense.alarm(self,hit)
		line.hp-=damage
		if line.hp>0: continue
		line.broken=true
		if front.enabled and not front.building: roads.unblock(line)
		if line.has("model"): line.model.hide()
		changed=true
		for piece in line.pieces:
			piece.scale.y=.12
			piece.rotation.x=.09
		for s in squads:
			for key in s.posts:
				if s.posts[key].idx==i: s.posts[key].idx=-1
			if s.line==i or s.cover==i:
				s.line=-1
				s.cover=-1
		if not front.building: tell("Deckung zerstört   /   Durchgang offen")
	if changed:
		Ruin.collapse(self)
		if not front.enabled: rebuild_routes()

func shock(p,radius,force):
	# Druckwelle: auch wer nicht getroffen wird, geht in Deckung.
	if front.enabled: front.defense.lage.mark(self,p,force)
	for s in squads:
		if s.hp<=0 or is_vehicle_rider(s): continue
		var d=s.pos.distance_to(p)
		if d<radius: s.stress=minf(2,s.stress+force*(1.1-d/radius))

func impact():
	var from=launch if bomb.visible else (shot_vehicle if shot_vehicle!=null else primary_armor).hull.position
	if from!=null and front.walled(from,shot_end):
		front.bounce(self,from,shot_end,120)
		return
	super.impact()
	if front.enabled:
		wucht.explosion(shot_end,.75 if bomb.visible else 1.5)
		shock(shot_end,7 if bomb.visible else 12,1.2)
	primary_armor.crater(shot_end-Vector3.UP*.15)
	damage_walls(shot_end,50 if bomb.visible else 100)
	abilities.destroy_bushes(shot_end,3.8 if not bomb.visible else 2.4)
	sandbox.damage(shot_end,44 if bomb.visible else 145,3.8)
	guns.damage_at(shot_end,55 if bomb.visible else 100)
	for vehicle in vehicles:
		if vehicle==shot_vehicle and not bomb.visible: continue
		if vehicle.hull.position.distance_to(shot_end)<(3.0 if bomb.visible else 4.8):
			var source=launch if bomb.visible else (shot_vehicle.hull.position if shot_vehicle!=null else shot_end)
			vehicle.hit(source,76 if bomb.visible else 125,"Granate" if bomb.visible else "Panzerkanone")
	for s in squads:
		var d=s.pos.distance_to(shot_end)
		if d<6:
			groups.blast(s,420*(1-d/6))
			s.stress=2

var debris=preload("res://boden/truemmer.gd").new()
var ducken=preload("res://boden/ducken.gd").new()
## Ende der Runde, für das Hauptspiel. Der Aufbau steht in kompanie.gd.
signal round_over(report)
var company=preload("res://boden/kompanie.gd").new()
var klang=null
var helper=preload("res://boden/hilfe.gd").new()
var weather=preload("res://boden/wetter.gd").new()
var life=preload("res://boden/leben.gd").new()

func think():
	for i in enemies.size():
		var s=enemies[i]
		if s.hp<=0: continue
		if i==1:
			var ambush=Vector3(17,0,-8)
			var shrub=null
			var distance=6.0
			for bush in abilities.bushes:
				if bush.distance_to(ambush)>=distance: continue
				distance=bush.distance_to(ambush)
				shrub=bush
			var hiding=shrub!=null and elapsed_battle<15 and not sectors.any(func(point): return point.battle)
			for id in s.ids: groups.people[id].crouched=hiding
			if hiding:
				if s.goal.distance_to(shrub)>.7: send(s,shrub)
				continue
		if terrain_plan:
			var goal=sectors[[2,3,4][i]]
			if goal.owner==-1: goal=sectors[[0,1,2][i]]
			if s.goal.distance_to(goal.pos)>1: send(s,goal.pos)
			continue
		var p = [walls[2],Vector3(10,0,-6),Vector3(-11,0,-13)][i]
		if elapsed_battle>12 and i==1: p=zone+Vector3.RIGHT*2
		if elapsed_battle>24 and i==0: p=zone-Vector3.RIGHT*2
		if gauge>2 and i==2: p=zone
		if s.goal.distance_to(p)>1.2: send(s,p)

func fight(dt):
	if paused or dt<=0: return
	battle.advance(dt)
	if front.enabled:
		orbit(dt)
		ship.tick(dt)
		front.tick(self,dt)
		Specials.tick(self,dt)
		front.volk.tick(dt)
		mouse.tick(dt)
		barrage.tick()
	fx.advance(self,dt)
	if front.enabled:
		wucht.advance(dt)
		debris.tick(dt)
		life.tick(dt)
		helper.tick(dt)
		weather.tick(dt)
		front.flags.tick(self)
	for vehicle in vehicles:
		vehicle.drive(dt)
		if vehicle.kind!="apc" and not vehicle.beast and not vehicle.hover: vehicle.tracks.update(vehicle)
	step_effects(dt)
	for vehicle in vehicles: vehicle.deck.advance()
	vision.scan()
	for vehicle in vehicles:
		vehicle.tick(dt)
		vehicle.duel(dt)
		vehicle.hull.visible=reveal_map or vehicle.owner>=0 or vision.sees_vehicle(vehicle,false)
	guns.tick(dt)
	drop_turn=(drop_turn+1)%6
	var markers=stockroom.drops.keys()
	for i in range(drop_turn if front.enabled else 0,markers.size(),6 if front.enabled else 1):
		var marker=markers[i]
		marker.visible=loot_wanted(marker.position) and (reveal_map or not marker.get_meta("enemy") or vision.watched(marker.position))
	clock_ai-=dt
	if clock_ai<=0:
		think()
		clock_ai=.6
	for t in tracers.duplicate():
		t[1]-=dt
		if t[1]<=0:
			t[0].queue_free()
			tracers.erase(t)
	cooldown=maxf(0,cooldown-dt)
	if fuse>=0:
		fuse-=dt
		var f=1-fuse/1.6
		bomb.position=launch.lerp(landing,f)+Vector3.UP*sin(f*PI)*4
		if fuse<=0:
			fuse=-1
			if payload=="grenades":
				shot_end=landing+Vector3.UP*.15
				impact()
			else: fx.deploy(self,payload,landing)
			payload="grenades"
			bomb.hide()
	notice_time-=dt
	excavate(dt)
	supply(dt)
	abilities.tick(dt)
	rescue.tick(self,dt)
	if front.enabled: logistics.tick(self,dt)

	var contacts=[[],[]]
	for other in squads:
		if other.hp<=0: continue
		var span=0.0
		for i in other.ids.size(): span=maxf(span,other.pos.distance_squared_to(other.members[i]))
		other.extent=sqrt(span)
		var side=not other.enemy
		for id in other.ids:
			if vision.sees(id,side):
				contacts[int(side)].append(other)
				break
	for s in squads:
		if s.hp<=0 or s.has("unload") or s.has("board"): continue
		s.cool=maxf(0,s.cool-dt)
		if front.enabled: Beschuss.reactions(self,s,dt)
		else: s.stress=maxf(0,s.stress-dt*.42)
		s.delay-=dt
		var carrier=riding_vehicle(s)
		var passenger=carrier!=null
		if passenger and (not s.mg or carrier.deck.inside(s.ids[0])):
			s.yaw=carrier.hull.rotation.y
			continue
		update_tank_followers(s)
		var heading=s.goal-s.pos
		var old=s.pos
		if not passenger and s.pos!=s.goal:
			var crouched=s.ids.all(func(id): return groups.people[id].crouched)
			var prone=s.ids.any(func(id): return groups.people[id].prone)
			s.pos=roads.advance(s.route,s.pos,s.goal,dt*(infantry_speed(0,false,false)*1.85 if sprinting(s) else infantry_speed(s.stress,crouched,prone)*s.get("pace",1.0)),not s.follow.is_empty())
		if s.pos!=old: heading=s.pos-old
		if s.pos.distance_to(s.goal)<.1: s.cover=s.line
		# Stagger target acquisition. Actual shots always use fresh range and obstruction checks.
		if front.enabled and s.get("aim_until",0)>battle.time and (s.delay>0 or not s.get("aiming",false)):
			if s.get("aiming",false): heading=s.aim_point-s.pos
			if heading.length_squared()>.0025: s.yaw=rotate_toward(s.yaw,atan2(-heading.x,-heading.z),dt*6)
			continue
		if front.enabled: s.aim_until=battle.time+.09+(s.ids[0]%7)*.009
		var nest=s.mg and s.cover>=0 and lines[s.cover].get("nest",false)
		var reach=weapon_reach(s)
		var nearest=reach+.001
		var victim=null
		var target_position=Vector3.ZERO
		var targets=[]
		for other in contacts[int(s.enemy)]:
			if other.hp<=0: continue
			if not front.enabled and s.pos.distance_to(other.pos)>reach+8: continue
			if front.enabled and s.pos.distance_squared_to(other.pos)>pow(reach+s.extent+other.extent,2): continue
			var reachable=[]
			var closest=nearest
			var aim=Vector3.ZERO
			for i in other.ids.size():
				if not vision.sees(other.ids[i],s.enemy): continue
				var position=other.members[i]
				var distance=s.pos.distance_to(position)
				if front.enabled:
					distance=INF
					for j in s.ids.size(): distance=minf(distance,s.members[j].distance_to(position))
				if distance>reach or (nest and not protected_by_wall(s,position)): continue
				reachable.append(i)
				if distance<closest:
					closest=distance
					aim=position
			if front.enabled and s.has("attack") and is_same(s.attack.get("team"),other) and not reachable.is_empty():
				# Befohlenes Ziel geht vor.
				closest=0.0
				aim=other.members[reachable[0]]
			if closest<nearest:
				nearest=closest
				victim=other
				target_position=aim
				targets=reachable
		s.aiming=victim!=null
		s.aim_point=target_position
		if s.has("barrage") and (victim==null or nearest>barrage.CLOSE and not s.has("brut")) and s.pos.distance_to(s.barrage)<=reach*1.15:
			s.aiming=true
			s.aim_point=s.barrage
			heading=s.barrage-s.pos
			if s.delay<=0: barrage.shoot(s)
		elif victim!=null and (s!=builder or job.is_empty()) and s.ids.any(func(id): return not groups.people[id].hold_fire):
			heading=target_position-s.pos
			if s.delay<=0: volley(s,victim,targets)
		if heading.length()>.05: s.yaw=rotate_toward(s.yaw,atan2(-heading.x,-heading.z),dt*6)
		elif passenger: s.yaw=carrier.hull.rotation.y
	active_repairs=vehicles.any(func(v): return v.repairing)
	for team in squads:
		if team.hp>0: advance_members(team,dt)
	capture(dt)
	if enemy_deployed and (not front.enabled or not front.plant.solid) and not squads.any(func(team): return team.enemy and team.hp>0) and not vehicles.any(func(vehicle): return vehicle.owner<0 and vehicle.hp>0):
		clear_enemies(true)

func refresh():
	armor.display()
	var occupied=[Rect2(cockpit.size.x*.5-254,17,508,45)]
	for panel in [cockpit.left_rail,cockpit.top_menu,cockpit.test_panel,cockpit.unit_area if front.enabled else cockpit.command_plate,cockpit.command_area,cockpit.mini]:
		if panel.is_visible_in_tree(): occupied.append(panel.get_global_rect())
	for s in squads:
		if not s.label.visible: continue
		var rect=s.label.get_rect()
		if front.enabled:
			# Der Punkt bleibt über seinem Trupp. Ausweichen ließ ihn Bild für Bild höher steigen, bis in den Himmel.
			if occupied.any(func(panel): return panel.intersects(rect)): s.label.visible=false
			continue
		for j in 6:
			var padded=rect.grow(3)
			var overlaps=false
			for other in occupied:
				if other.intersects(padded):
					overlaps=true
					break
			if not overlaps: break
			rect.position.y-=rect.size.y+4
		s.label.position=rect.position
		occupied.append(rect)
	headquarters_tag.visible=docked() and not cam.is_position_behind(headquarters.position)
	if headquarters_tag.visible:
		headquarters_tag.position=cam.unproject_position(headquarters.position+Vector3.UP*(6.5 if front.enabled else 3.4))-headquarters_tag.size*.5
		occupied.append(headquarters_tag.get_rect())
	show_sectors(occupied)
	objective.text="TEST    •    %d/%d Sektoren    +%d/s    •    %d FPS" % [held,sectors.size(),held,Engine.get_frames_per_second()]
	orders.text=["Schützen","MG","Panzer","Pioniere","Besatzung","Soldat"][selected]+"   •   G ×%d   F %ds   Vorrat %d" % [stockroom.total("grenades"),ceili(cooldown),supplies]
	if individual>=0 and selected!=2:
		orders.text=active().title+"   /   Soldat "+str(individual+1)+"   •   Rechtsklick bewegt nur ihn"
	if front.enabled and mode=="Sandsäcke": orders.text="Linke Taste ziehen   •   %d von %d Abschnitten   ·   Säcke für %d"%[plans.size(),works.limit(),works.limit()]
	elif mode in ["Graben","Sandsäcke"]: orders.text="Linke Taste ziehen   •   %.1f m   /   %d von %d Nachschub" % [plans.size()*STEP,plans.size()*(works.cost() if front.enabled else 8),supplies]
	elif mode in ["Geben","Einlagern","Entnehmen"]:
		orders.text=mode+"   •   Ziel mit Linksklick wählen"
	elif mode=="Deckung": orders.text="Deckung anklicken · Esc zum Abbrechen"
	elif mode=="Reparieren": orders.text="Beschädigten Panzer anklicken   •   Esc abbrechen"
	elif mode=="Test platzieren":
		orders.text="Linksklick setzt den Standort" if sandbox.pinned==null else "Maus oder Rad dreht · Linksklick platziert · Rechtsklick bricht ab"
	elif mode==barrage.MODE: orders.text="Dauerfeuer   •   Stelle anklicken   •   Esc abbrechen"
	elif mode=="Lager": orders.text="Lager   •   60 Nachschub   /   Eigener Sektor"
	elif mode=="Testtreffer": orders.text="H   •   Herkunft des Schusses anklicken"
	elif mode=="Bergen": orders.text="Rotes Kreuz wählen"
	elif mode=="Bergungsziel": orders.text="Verwundeten hierhin ziehen · Linksklick"
	elif mode=="MG-Nest": orders.text="Standort wählen" if abilities.pinned==null else "Maus dreht · Linksklick baut · Rechtsklick bricht ab"
	elif mode=="Artillerie": orders.text="T   •   Ziel innerhalb von 26 m eines Trupps anklicken"
	elif mode!="": orders.text=mode+"   /   Ziel anklicken    •    Esc abbrechen"+("    /    max. 16 m" if mode in THROWS else "    /    min. 7 m")
	if notice_time>0: orders.text=notice
	if finger!=null: orders.text=finger.words(orders.text)
	if paused: orders.text="Pause · Befehle gehen erst nach „Fortsetzen“ (P)" if front.enabled and cockpit.flashes.get("pause",0)>Time.get_ticks_msec() else "Pause   •   P zum Fortsetzen"
	# Ein Finger schwebt nicht: Ohne Auftrag gibt es die Vorschau nur, solange er hält.
	var p=ground(get_viewport().get_mouse_position()) if finger==null or mode!="" or finger.pointing() else null
	abilities.show_nest(p)
	sandbox.preview(p if get_viewport().gui_get_hovered_control()==null else null)
	cockpit.refresh_frame()
	preview_at(p)
	highlights[0].visible=selected==2 and not pilot.sight
	highlights[0].position=armor.hull.position+Vector3.UP*.07
	highlights[0].scale=Vector3.ONE*1.55
	highlights[1].visible=mode in ["Granate","Rauch","Brand","Kanone","Artillerie","Testtreffer","Lager"] and p!=null
	if highlights[1].visible: highlights[1].position=p+Vector3.UP*.07

func due(s):
	# Außerhalb des Bildes reichen fünf Haltungen je Sekunde, weit weg zwanzig.
	var wait=battle.time-s.get("drawn",-9.0)
	if wait<0 or wait>.2 or s.ids.is_empty(): return true
	if not [s.members[0],s.members[s.ids.size()-1],s.pos].any(func(p): return cam.is_position_in_frustum(p+Vector3.UP)):
		s.label.visible=false
		s.off=true
		return false
	s.off=false
	return wait>.045 or cam.position.distance_squared_to(s.pos)<3600

func toggle_reveal():
	reveal_map=not reveal_map
	for vehicle in vehicles:
		vehicle.hull.visible=reveal_map or vehicle.owner>=0 or vision.sees_vehicle(vehicle,false)
	for gun in guns.emplacements: guns.show_contact(gun)
	for mine in abilities.mines:
		mine.marker.visible=reveal_map or not mine.enemy or abilities.scout_near(mine.position,false,12)
	for marker in stockroom.drops:
		marker.visible=loot_wanted(marker.position) and (reveal_map or not marker.get_meta("enemy") or vision.sees_ground(marker.position,false))
	for body in rescue.fallen:
		if body.person.enemy:
			body.node.visible=reveal_map or vision.sees_ground(body.point,false)
			if body.wounded: body.mark.visible=body.node.visible and not front.enabled
	for b in logistics.boxes:
		if b.enemy:
			b.node.visible=enemy_deployed and (reveal_map or vision.sees_ground(b.node.position,false))
			b.circle.visible=b.node.visible and not b.moving
	for s in squads: formation(s)
	cockpit.mini.queue_redraw()
	tell("Alles sehen · AN" if reveal_map else "Alles sehen · AUS")

func _process(dt):
	if cinema!=null: return cinema.step(minf(dt,.05))
	if finger!=null: finger.clock_in()
	var move=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if number_field.has_focus() or pilot.active(): move=Vector3.ZERO
	pilot.step(dt)
	focus=(focus+move.rotated(Vector3.UP,yaw)*distance*.65*dt).limit_length(PLAY_RADIUS)
	update_camera()
	if front.enabled and not pilot.active(): wucht.shake_camera(dt)
	# Am PC gilt höchstens ein Zwanzigstel, das Handy darf größere Schritte machen, sonst läuft die Schlacht in Zeitlupe.
	fight(battle.frame_delta(dt) if finger==null else minf(finger.share(dt),.14)*battle.rate)
	if pilot.active():
		# Erst nach der Fahrt ansetzen, sonst zittert das Bild hinter dem Panzer her.
		pilot.follow()
		update_camera()
		wucht.shake_camera(dt)
	if front.enabled: houses.tick(dt,house_cursor())
	for s in squads:
		if s.hp<=0 and not s.node.visible and not s.label.visible: continue
		if s.has("rig") and s.hp>0 and not due(s): continue
		formation(s)
	refresh()
	if finger!=null: finger.clock_out()

func house_cursor():
	# Wohin zeigt der Spieler mit ausgewählten Leuten? Dort geht das Haus auf, damit man den Platz sieht.
	if selected==2 or groups.chosen.is_empty() or pilot.active() or get_viewport().gui_get_hovered_control()!=null: return null
	var screen=get_viewport().get_mouse_position()
	var upper=Ruin.pick(self,screen)
	return upper.point if upper!=null else ground(screen)

func step_effects(dt):
	var original_tank=tank
	var original_turret=turret
	if shot_vehicle!=null and fire_time>=0:
		tank=shot_vehicle.hull
		turret=shot_vehicle.gun_node
	effects(dt)
	tank=original_tank
	turret=original_turret
	if fire_time<0: shot_vehicle=null

func combat_snapshot():
	return battle.snapshot(self)

func open_map(id,climate):
	get_tree().set_meta("map_number",id)
	get_tree().set_meta("climate",climate)
	restart()

func load_number(input=number_field.text):
	number_field.release_focus()
	if not input.is_valid_int() or int(input)<0:
		tell("Kartennummer 0 bis 999999")
		return
	open_map(int(input),terrain_plan.climate if terrain_plan else 0)

func roll_map():
	open_map(randi_range(1,999999),terrain_plan.climate if terrain_plan else 0)

func loot_wanted(p):
	# Beuteringe nur zeigen, wenn jemand Ausgewähltes in der Nähe ist, beim Entnehmen oder mit Alt.
	if not front.enabled or mode=="Entnehmen" or Input.is_key_pressed(KEY_ALT): return true
	return groups.chosen.any(func(id): return groups.people[id].pos.distance_squared_to(p)<64)

func change_climate():
	if terrain_plan:
		open_map(terrain_plan.number,(terrain_plan.climate+1)%3)
	else: roll_map()

func add_sector(title,pos,radius):
	var marker=ring(radius,GOLD)
	marker.position=pos+Vector3.UP*.1
	var tag=Label.new()
	badge(tag,Vector2.ZERO,0)
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sectors.append({"title":title,"pos":pos,"radius":radius,"marker":marker,"tag":tag,"owner":0,"progress":0.0,"battle":false})

func capture(dt):
	held=0
	for point in sectors:
		if front.hive!=null:
			# Sporen wechseln nicht die Seite, sie sterben. Danach gehört der Ort dem Spieler.
			held+=int(point.owner==1)
			continue
		var blue=false
		var red=false
		for team in squads:
			if team.hp<=0 or team.pos.distance_to(point.pos)>point.radius or team.title in ["Pioniere","Sanitäter","Aufklärer"] or is_vehicle_rider(team) or vehicles.any(func(vehicle): return is_same(team,vehicle.personnel)): continue
			if team.enemy: red=true
			else: blue=true
		point.battle=blue and red
		var dir=int(blue)-int(red)
		point.progress=clampf(point.progress+dt*dir,-10,10)
		if point.progress*point.owner<=0: point.owner=0
		if absf(point.progress)>=10: point.owner=signi(int(point.progress))
		if point.owner==1: held+=1
		if point.title=="C": gauge=point.progress
	# An der Front schickt die Fregatte auch ohne Flaggen ein wenig Nachschub.
	income+=(front.supply_rate(self) if front.enabled and docked() and enemy_deployed else float(held))*dt
	var delivered=floori(income)
	if delivered>0:
		deposit_supply(delivered)
		income-=delivered

func show_sectors(occupied):
	for point in sectors:
		var col=CYAN if point.owner==1 else (RED if point.owner==-1 else GOLD)
		point.marker.material_override.albedo_color=Color("ffdc39") if front.enabled and point.owner!=1 else col
		var label=point.tag
		label.visible=not cam.is_position_behind(point.pos)
		if not label.visible: continue
		var suffix=""
		if point.battle: suffix=" • Kampf"
		elif absf(point.progress)>0 and absf(point.progress)<10:
			suffix=" %s %d%%" % ["+" if point.progress>0 else "−",absf(point.progress)*10]
		if label.text!=point.title+suffix:
			label.text=point.title+suffix
			label.reset_size()
		label.modulate=col if not front.enabled else Color.WHITE
		if front.enabled: cockpit.flag_badge(label,point,col)
		var rect=label.get_rect()
		rect.position=cam.unproject_position(point.pos+Vector3.FORWARD*point.radius)-rect.size*.5
		for j in 5:
			if not occupied.any(func(other): return other.intersects(rect.grow(2))): break
			rect.position.y-=rect.size.y+3
		label.position=rect.position
		occupied.append(rect)

var preview_state=[]
var preview_next=0

func preview_at(p):
	var now=Time.get_ticks_msec()
	var state=[p,mode,selected,groups.chosen,paused,groups.drag,get_viewport().gui_get_hovered_control()]
	if front.enabled and facing_drag==null and not drawing and now<preview_next and state==preview_state: return
	preview_state=state
	preview_state[3]=groups.chosen.duplicate()
	preview_next=now+60
	show_tank_goal(p)
	ensure_markers(groups.chosen.size())
	for mark in preview:
		mark.hide()
		mark.get_child(0).transform=Transform3D.IDENTITY
	if p==null or p.length()>PLAY_RADIUS or selected==2 or mode!="" or paused or groups.chosen.is_empty() or groups.drag: return
	if get_viewport().gui_get_hovered_control()!=null: return
	var s=active()
	if s.is_empty() or s.hp<=0: return
	var mouse=get_viewport().get_mouse_position()
	if vehicle_at(mouse)!=null: return
	if facing_drag!=null:
		if facing_drag.has("vehicle"): return
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			facing_drag=null
			return
		var plans=facing_plan(p)
		for j in plans.size():
			preview[j].position=plans[j].goal+Vector3.UP*.1
			if front.enabled: preview[j].position.y-=trenches.depth(plans[j].goal)
			preview[j].rotation.y=plans[j].face
			if front.enabled: ducken.show_ghost(preview[j],plans[j])
			preview[j].show()
		return
	var upper=Ruin.pick(self,mouse)
	if upper!=null:
		var places=Ruin.places(self,upper)
		if places.size()!=groups.chosen.size(): return
		for i in places.size():
			preview[i].position=places[i].goal+Vector3.UP*.1
			preview[i].rotation.y=upper.house.heading
			if front.enabled: ducken.show_ghost(preview[i],places[i])
			else: preview[i].get_child(0).scale.y=.65
			preview[i].show()
		return
	p=cover_cursor(p,mouse)
	var cover_vehicle=vehicle_behind(p)
	if cover_vehicle==null or snap(p)>=0 or Search.nearby(self,p)!=null:
		var spots=Search.plan(self,p)
		if not spots.is_empty():
			for j in mini(spots.size(),preview.size()):
				var hint=preview[j]
				var spot=spots[j]
				hint.position=spot.goal+Vector3.UP*.1
				if front.enabled: hint.position.y-=trenches.depth(spot.goal)
				hint.rotation.y=Search.facing(self,spot,p)
				var model=hint.get_child(0)
				if front.enabled: ducken.show_ghost(hint,spot)
				elif spot.get("down",false):
					model.rotation.x=-PI*.43
					model.position.y=.52
				else: model.scale.y=.65
				hint.show()
			return
	if cover_vehicle!=null:
		var edge=cover_edge(cover_vehicle,p)
		var slots=follow_slots(groups.chosen,cover_vehicle,edge)
		for i in mini(slots.size(),preview.size()):
			preview[i].position=follow_position(slots[groups.chosen[i]],cover_vehicle,edge)+Vector3.UP*.1
			preview[i].rotation.y=cover_vehicle.hull.rotation.y
			if front.enabled: ducken.show_ghost(preview[i],{"goal":preview[i].position,"tank":cover_vehicle})
			preview[i].show()
		return
	if not groups.whole(s):
		if snap(p)<0: return
		var plans=groups.plan(p)
		for j in mini(plans.size(),preview.size()):
			preview[j].position=plans[j].goal+Vector3.UP*.1
			preview[j].show()
		return
	var plan=placement(s,p,individual)
	if plan.idx<0: return
	if lines[plan.idx].curve.get_closest_point(p).distance_to(p)>1.95: return
	if plan.blocked:
		orders.text="Stellung voll   /   Kein Platz für diesen Trupp"
		return
	var n=1 if individual>=0 else s.ids.size()
	for i in n:
		var mark=preview[i]
		var point=destination(s,plan,i,n)
		mark.position=point+Vector3.UP*.1
		var face=s.pos-point
		if plan.idx>=0:
			face=point-lines[plan.idx].curve.get_closest_point(point)
		mark.rotation.y=atan2(face.x,face.z)
		mark.show()

func depot_mode():
	if paused: return
	if armor.repairing or job.size(): return tell("Pioniere nicht verfügbar")
	if supplies<60: return tell("60 Nachschub benötigt")
	if not select_builder(): return tell("Keine Pioniere verfügbar")
	mode="Lager"

func start_depot(p):
	if mode!="Lager" or not job.is_empty() or supplies<60 or builder.hp<=0: return
	if not sectors.any(func(site): return site.owner==1 and site.pos.distance_to(p)<=site.radius):
		return tell("Erst Sektor erobern, dann im Kreis bauen")
	if snap(p)>=0 or depots.any(func(d): return d.position.distance_to(p)<4):
		return tell("Bauplatz belegt")
	if not battle.spend(60): return
	kit.begin()
	kit.box(Vector3(0,.15,0),Vector3(3.8,.3,2.8),Color("303948"))
	for x in [-1,0,1]:
		kit.box(Vector3(x*1.17,.92,0),Vector3(1.09,1.3,2.5),Color("98a5af") if x!=0 else Color("1853a0"))
		for z in [-.82,.82]:
			kit.box(Vector3(x*1.17,1.58,z),Vector3(1.1,.09,.16),Color("354259"))
	kit.box(Vector3(0,1.63,0),Vector3(.32,.08,1.32),Color.WHITE)
	kit.box(Vector3(0,1.63,0),Vector3(1.33,.08,.32),Color.WHITE)
	var depot=body(kit.finish())
	add_child(depot)
	depot.position=p-Vector3.UP*.79
	depot.material_override=color_mat(CYAN)
	job={"depot":true,"cost":60,"progress":0.0,"pieces":[depot]}
	builder.posts.clear()
	builder.line=-1
	builder.cover=-1
	builder.follow.clear()
	builder.goal=p+Vector3.BACK*2
	mode=""

func supply(dt):
	if depots.is_empty(): return
	for team in squads:
		if team.enemy or team.hp<=0: continue
		if not depots.any(func(d): return team.pos.distance_to(d.position)<=9): continue
		team.hp=0.0
		for id in team.ids:
			var person=groups.people[id]
			person.hp=minf(100,person.hp+dt*12)
			team.hp+=person.hp

func infantry_speed(stress,crouched,prone=false):
	var speed=1.15 if stress>=1 else 3.3
	if front.enabled:
		# Unter Druck langsamer, liegend wird gerobbt.
		speed=3.5*(1-.38*clampf(stress,0,1))
		if prone: return speed*.3
	if prone: return speed*.28
	return speed*.5 if crouched else speed

func rapid_fire():
	if paused or groups.chosen.is_empty(): return
	var enabled=not groups.chosen.all(func(id): return groups.people[id].get("rapid",false))
	for id in groups.chosen:
		groups.people[id].rapid=enabled
		if enabled: groups.people[id].hold_fire=false

func infantry_order(setting):
	if paused or groups.chosen.is_empty(): return
	var enabled=not groups.chosen.all(func(id): return groups.people[id][setting])
	for id in groups.chosen:
		var person=groups.people[id]
		if setting!="hold_fire":
			person.erase("auto_pose")
			person.erase("ducked")
			var squad=groups.find_unit(id)
			if squad.posts.has(squad.ids.find(id)): squad.posts[squad.ids.find(id)].erase("auto_pose")
		person[setting]=enabled
		if setting=="hold_fire" and enabled: person.rapid=false
		if setting=="prone" and enabled: person.crouched=false
		if setting=="crouched" and enabled: person.prone=false
	match setting:
		"prone": tell("Hingelegt" if enabled else "Aufgestanden")
		"crouched": tell("Geduckt" if enabled else "Aufgestanden")
		_: tell("Feuer eingestellt" if enabled else "Feuer frei")

func follow_tank(edge="heck"):
	if paused or groups.chosen.is_empty(): return
	if armor.owner!=1 or armor.hp<=0: return tell("Kein eigener Panzer")
	var selected_ids=groups.chosen.duplicate()
	for id in selected_ids:
		if busy(groups.find_unit(id)): return tell("Auswahl im Einsatz")
	var slots=follow_slots(selected_ids,armor,edge)
	for id in selected_ids:
		var team=groups.find_unit(id)
		if team.ids.size()>1 and team.ids.any(func(other): return not selected_ids.has(other)):
			detach(team,team.ids.find(id))
			team=solo
		team.follow[id]=slots[id]
		team.follow_vehicle=armor.hull
		team.follow_edge=edge
		team.cover=-1
		team.line=-1
	groups.choose(selected_ids)
	tell("Seitendeckung am Panzer" if edge!="heck" else "Folgt hinter dem Panzer")

func follow_slots(selected_ids,vehicle=armor,edge="heck"):
	var slots={}
	var occupied_slots=[]
	for squad in squads:
		for id in squad.ids:
			if squad.get("follow_vehicle")==vehicle.hull and squad.follow_edge==edge and squad.follow.has(id) and not selected_ids.has(id):
				occupied_slots.append(squad.follow[id])
	var next_slot=0
	for id in selected_ids:
		while occupied_slots.has(next_slot): next_slot+=1
		slots[id]=next_slot
		next_slot+=1
	return slots

func follow_position(index: int,vehicle=armor,edge="heck"):
	var local=Vector3((index%3-1)*1.02,0,3.8+floorf(index/3.0)*1.04)
	if edge!="heck":
		var side=-1.0 if edge=="links" else 1.0
		local=Vector3(side*(3.25+floorf(index/4.0)),0,(index%4-1.5)*1.12)
	var target=vehicle.hull.to_global(local)
	if roads.grid.is_point_solid(roads.cell(target)): target=roads.world(roads.free_cell(target))
	return target

func vehicle_at(screen):
	var origin=cam.project_ray_origin(screen)
	var direction=cam.project_ray_normal(screen)
	var hull_box=AABB(Vector3(-2.16,.04,-3.15),Vector3(4.32,2.52,6.3))
	var nearest=null
	var distance=200.0
	for vehicle in vehicles:
		if not vehicle.hull.visible: continue
		var body_node=vehicle.hull
		var point=hull_box.intersects_segment(body_node.to_local(origin),body_node.to_local(origin+direction*200))
		if point==null: continue
		var depth=origin.distance_to(body_node.to_global(point))
		if depth<distance:
			distance=depth
			nearest=vehicle
	return nearest

func vehicle_behind(point):
	for vehicle in vehicles:
		if vehicle.hp<=0 or vehicle.owner!=1: continue
		if not cover_edge(vehicle,point).is_empty(): return vehicle
	return null

func cover_edge(vehicle,point):
	var local=vehicle.hull.to_local(point)
	if absf(local.x)<=2.65 and local.z>3.15 and local.z<=8.3: return "heck"
	if absf(local.x)>=2.25 and absf(local.x)<=5.2 and absf(local.z)<=3.15:
		return "links" if local.x<0 else "rechts"
	return ""

func tank_hover_text(screen):
	if selected==2 or groups.chosen.is_empty() or paused or mode!="" or groups.drag: return ""
	var vehicle=vehicle_at(screen)
	if vehicle==null:
		var p=ground(screen)
		if p==null: return ""
		var upstairs=Ruin.pick(self,screen)
		if upstairs!=null:
			return "Obergeschoss · Leiter" if Ruin.places(self,upstairs).size()==groups.chosen.size() else "Obergeschoss voll"
		var shelter=vehicle_behind(p)
		if shelter!=null: return "Deckung am Heck" if cover_edge(shelter,p)=="heck" else "Seitendeckung am Panzer"
		if Search.nearby(self,cover_cursor(p,screen))!=null: return "Deckung · Stellung"
		var wall_index=snap(p)
		if wall_index>=0 and lines[wall_index].get("house",false): return "Hauswand · Stellung"
		if vision.in_bush(p): return "Busch · Tarnung"
		var emplacement=guns.near(p)
		if not emplacement.is_empty() and emplacement.side>=0: return "↪  Geschütz besetzen"
		return ""
	if vehicle.hp<=0 or vehicle.owner<0 or vehicle.repairing or vehicle.boarding: return ""
	if vehicle.pioneers_repair_on_click(): return "⚒  Reparieren"
	if front.enabled and vehicle.aboard.size()<5: return "Besatzung · %d Plätze frei" % (5-vehicle.aboard.size())
	if vehicle.owner==0: return "↪  Einsteigen"
	var seats=vehicle.deck
	if groups.chosen.any(func(id): return seats.riders.has(id)): return "↓  Absitzen"
	if groups.chosen.any(func(id): return seats.waiting.has(id)): return "×  Aufsitzen abbrechen"
	if sandbox.enabled:
		var free=8-seats.riders.size()-seats.waiting.size()
		if free<=0: return "Panzer voll"
		var interior=4-seats.count_inside()-seats.waiting.values().filter(func(slot): return slot>=4).size()
		return "Einsteigen · %d innen frei · %d außen frei" % [interior,free-interior]
	if seats.riders.size()+seats.waiting.size()>=4: return "Außenplätze belegt"
	return "↑  Aufsitzen"

func cancel_vehicle_approaches(ids):
	for vehicle in vehicles:
		if vehicle.boarding and ids.any(func(id): return vehicle.entrants.has(id)): vehicle.boarding=false
		if vehicle.repairing and ids.any(func(id): return vehicle.mechanic.ids.has(id)): vehicle.repairing=false

func leave_vehicle_decks(ids):
	for vehicle in vehicles: vehicle.deck.dismount(ids)

func riding_vehicle(team):
	if riding.is_empty() or team.is_empty() or team.ids.size()!=1: return null
	return riding.get(team.ids[0])

var riding={}
var pilot=preload("res://boden/lenkung.gd").new()
var drop_turn=0

func is_vehicle_rider(team):
	return riding_vehicle(team)!=null

func ride_selection():
	if paused: return
	if selected!=2:
		var mounted=groups.chosen.filter(func(id): return riding_vehicle(groups.find_unit(id))!=null)
		if not mounted.is_empty():
			leave_vehicle_decks(mounted)
			tell("%d abgesessen" % mounted.size())
			return
	deck.order()

var packs={}

func hotkey(number,save):
	# Strg und Zahl merkt sich die Auswahl, die Zahl allein ruft sie zurück, zweimal tippen springt hin.
	if save:
		if selected==2 and groups.chosen.is_empty(): packs[number]={"vehicle":armor}
		elif not groups.chosen.is_empty(): packs[number]={"ids":groups.chosen.duplicate()}
		else: return true
		tell("Gruppe %d gespeichert"%number)
		return true
	if not packs.has(number): return false
	var pack=packs[number]
	var spot
	if pack.has("vehicle"):
		if pack.vehicle.hp<=0 or pack.vehicle.owner!=1:
			packs.erase(number)
			tell("Gruppe %d ist gefallen"%number)
			return true
		select_vehicle(pack.vehicle)
		spot=pack.vehicle.hull.position
	else:
		var alive=pack.ids.filter(func(id): return not groups.find_unit(id).is_empty() and groups.people[id].hp>0)
		if alive.is_empty():
			packs.erase(number)
			tell("Gruppe %d ist gefallen"%number)
			return true
		groups.choose(alive)
		spot=groups.people[alive[0]].pos
	var now=Time.get_ticks_msec()
	if pack.get("tapped",-999)>now-420: focus=Vector3(spot.x,1,spot.z)
	pack.tapped=now
	return true

func select_vehicle(vehicle):
	armor=vehicle
	select(2)

func spawn_vehicle(position,side,paint,kind="panzer"):
	var hull=Node3D.new()
	add_child(hull)
	hull.position=position
	hull.rotation.y=PI if side<0 else 0.0
	var body_mesh=body(tank_mesh("transporter" if kind=="apc" else "tank"))
	var paint_material=body_mesh.mesh.surface_get_material(0).duplicate()
	paint_material.albedo_color=paint
	if front.enabled: paint_material=steel_paint()
	body_mesh.material_override=paint_material
	hull.add_child(body_mesh)
	var turret_base=Node3D.new()
	hull.add_child(turret_base)
	turret_base.position.y=1.8
	var turret_mesh=body(tank_mesh({"apc":"turret_apc","flak":"turret_flak","art":"turret_art","flame":"turret_flame"}.get(kind,"turret")))
	turret_mesh.material_override=paint_material
	turret_base.add_child(turret_mesh)
	var vehicle=preload("res://boden/panzer.gd").new()
	vehicle.kind=kind
	vehicle.bind_vehicle(self,hull,turret_base,side)
	vehicle.deployed_enemy=side<0
	vehicles.append(vehicle)
	if front.enabled: front.volk.dress_vehicle(vehicle)
	return vehicle

var tank_meshes={}
func tank_mesh(part):
	# Alle Panzer teilen sich die Netze, nur die Farbe ist eigen.
	if not tank_meshes.has(part): tank_meshes[part]=vehicle_kit().call(part)
	return tank_meshes[part]

var garage
func vehicle_kit():
	# Im echten Spiel die neuen Fahrzeuge, in den alten Prüfungen die alten.
	if not front.enabled: return kit
	if garage==null: garage=preload("res://boden/fahrzeuge.gd").new()
	return garage

func steel_paint(soot=0.0):
	var paint=ShaderMaterial.new()
	paint.shader=preload("res://boden/stahl.gdshader")
	paint.set_shader_parameter("soot",soot)
	return paint

func update_tank_followers(team):
	if team.follow.is_empty(): return
	var followed=team.get("follow_vehicle")
	var vehicle=null
	for candidate in vehicles:
		if candidate.hull==followed:
			vehicle=candidate
			break
	if vehicle==null or vehicle.owner!=1 or vehicle.hp<=0:
		team.follow.clear()
		team.goal=team.pos
		for i in team.ids.size():
			team.posts[i]={"idx":-1,"anchor":.5,"goal":team.members[i]}
		return
	var center=Vector3.ZERO
	var count=0
	for i in team.ids.size():
		var id=team.ids[i]
		if not team.follow.has(id): continue
		var target=follow_position(team.follow[id],vehicle,team.follow_edge)
		team.posts[i]={"idx":-1,"anchor":.5,"goal":target,"auto_pose":true}
		center+=target
		count+=1
	if count==team.ids.size() and count>0: team.goal=center/count

func tank_travel_speed(vehicle):
	for team in squads:
		if team.get("follow_vehicle")==vehicle.hull and not team.follow.is_empty(): return 1.3
	return 6.0

func setup_headquarters():
	if front.enabled: headquarters=ship.build(self)
	else:
		headquarters=body(preload("res://boden/union_frigate.res"))
		add_child(headquarters)
		headquarters.position=Vector3(-11,0,36)+front.shift() if terrain_plan else Vector3(-11,0,26)
		var toward_allies=(squads[0].pos-headquarters.position).normalized()
		headquarters.rotation.y=atan2(toward_allies.x,toward_allies.z)
		var ramp=body(kit.frigate_ramp())
		headquarters.add_child(ramp)
	rebuild_routes()
	badge(headquarters_tag,Vector2.ZERO,0)
	headquarters_tag.text="FREGATTE"
	headquarters_tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	headquarters_tag.reset_size()

func close_routes(line):
	# Neue Mauer im Gefecht: nur wer dort entlang wollte, sucht einen neuen Weg.
	var cells=roads.add(line)
	for s in squads:
		for route in s.routes:
			if route.get("path",[]).any(func(id): return cells.has(id)): route.clear()

func rebuild_routes():
	if front.building: return
	roads.rebuild(lines)
	for obj in sandbox.props:
		if not obj.solid: continue
		obj.route_cells={}
		var size=Search.SIZE.get(obj.kind,Vector3(.68,.25,.68))
		var origin=roads.cell(obj.position)
		for x in range(-5,6):
			for z in range(-5,6):
				var cell=origin+Vector2i(x,z)
				if not roads.grid.is_in_boundsv(cell): continue
				var local=obj.node.to_local(roads.world(cell)).abs()
				if local.x<size.x+.18 and local.z<size.z+.18:
					roads.block(obj,cell)
	for pool in front.lakes.pools:
		for p in front.lakes.cells(pool,.5,.3):
			var wet=roads.cell(p)
			if roads.grid.is_in_boundsv(wet): roads.block(null,wet)
	if not is_instance_valid(headquarters): return
	var center=roads.cell(headquarters.position)
	var span=84 if front.enabled else 13
	for x in range(-span,span+1):
		for z in range(-span,span+1):
			var cell=center+Vector2i(x,z)
			var local=headquarters.to_local(roads.world(cell))
			if front.enabled:
				# Rumpf und Rampe
				if absf(local.x)<6.5*ship.G and local.z>ship.BACK and local.z<8.6*ship.G or absf(local.x)<3.2*ship.G and local.z>0 and local.z<ship.RAMP_END+.4:
					roads.block(null,cell)
				continue
			if absf(local.x)<2.2 and absf(local.z)<5.4:
				roads.block(null,cell)

func headquarters_ramp():
	return headquarters.to_global(Vector3(0,0,ship.CLEAR if front.enabled else 8.05))

func deposit_supply(amount: int):
	# Sektoren und spätere Orbitlieferungen zahlen hier auf dasselbe Konto ein.
	battle.deposit(amount)

func finish_round(title,won=true,home=null):
	tell(title)
	if front.enabled: company.close(title,won,home)
	if klang!=null: klang.ui("win" if won else "lose",-5)
	enemy_deployed=false
	cockpit.show_victory(title,won)

const PLATOON_COST=184
func call_platoon():
	if paused or not docked() or supplies<PLATOON_COST: return
	var ramp=headquarters_ramp()
	var side=(ramp-headquarters.position).normalized().cross(Vector3.UP)
	var spots=[]
	for offset in [0,-4,4,7,-7,10,-10]:
		var p=ramp+side*offset
		if not Search.available(self,p,[]): continue
		if squads.any(func(t): return t.hp>0 and t.pos.distance_to(p)<3): continue
		spots.append(p)
		if spots.size()==4: break
	if spots.size()<4: return tell("Laderampe freimachen")
	if not battle.spend(PLATOON_COST): return
	var ids=[]
	for entry in [["Schützen",6],["MG",3],["Sanitäter",1],["Pioniere",2]]:
		spawn(entry[0],spots.pop_front(),entry[1],false,entry[0]=="MG")
		squads.back().origin=0
		if front.enabled:
			spread_team(squads.back())
			ship.put_team(squads.back(),ids.size()/4)
		ids.append_array(squads.back().ids)
	groups.choose(ids)
	tell("12 Soldaten kommen über die Rampe" if front.enabled else "12 Soldaten an der Fregatte")

func call_reinforcements():
	if paused: return
	if not docked(): return tell("Fregatte im Orbit")
	if supplies<30: return tell("Verstärkung braucht 30 Nachschub")
	var count=mini(3,supplies/15)
	var ramp=headquarters_ramp()
	if squads.any(func(team): return team.hp>0 and team.pos.distance_to(ramp)<2.8):
		return tell("Laderampe freimachen")
	if not battle.spend(count*15): return
	spawn("Schützen",ramp,count,false,false)
	var reinforcements=squads.back()
	reinforcements.origin=0
	if front.enabled:
		reinforcements.goal=roads.world(roads.free_cell(ramp+ship.outward()*4))
		spread_team(reinforcements)
		ship.put_team(reinforcements,0)
	groups.choose(reinforcements.ids)
	tell("%d Schützen an der Fregatte"%count)

func plant_concealment():
	var layout=[Vector3(-19,0,-6),Vector3(-13,0,-9),Vector3(-16,0,1),Vector3(-14,0,7),
		Vector3(13,0,17),Vector3(16,0,13),Vector3(17,0,9),Vector3(18,0,5),
		Vector3(17,0,1),Vector3(16,0,-3),Vector3(18,0,-7),Vector3(20,0,-11)]
	if terrain_plan:
		var twist=(terrain_plan.number%9-4)*.031
		for i in layout.size(): layout[i]=layout[i].rotated(Vector3.UP,twist)
	for point in layout:
		for candidate in [point,-point]:
			if snap(candidate)>=0 or candidate.distance_to(headquarters.position)<9: continue
			if abilities.bushes.any(func(bush): return bush.distance_to(candidate)<3.7): continue
			abilities.plant_bush(candidate)

func place_house(center,heading=0.0):
	var wing=4.8
	var depth=3.6
	var corners=[Vector3(-wing,0,-depth),Vector3(wing,0,-depth),Vector3(wing,0,depth),Vector3(-wing,0,depth)]
	var walls_to_build=[[corners[0],corners[1]],[corners[1],corners[2]],
		[corners[2],Vector3(1.2,0,depth)],[Vector3(-1.2,0,depth),corners[3]],[corners[3],corners[0]]]
	abilities.destroy_bushes(center,6.5)
	var edges=[]
	for edge in walls_to_build:
		var path=PackedVector3Array()
		var count=ceili(edge[0].distance_to(edge[1])/STEP)
		for i in count+1: path.append(center+edge[0].lerp(edge[1],float(i)/count).rotated(Vector3.UP,heading))
		build(path,false)
		var line=lines.back()
		line.house=true
		line.hp=135
		edges.append(lines.size()-1)
		Ruin.decorate(self,line,Ruin.look(self,center))
	kit.begin()
	kit.box(Vector3(0,-.015,0),Vector3(9.6,.03,7.2),Color("535951"))
	for x in [-3.9,3.9]:
		kit.box(Vector3(x,.75,-2.8),Vector3(.32,1.5,.32),Color("46535c"))
	for x in range(-4,5):
		kit.box(Vector3(x,.009,0),Vector3(.031,.01,7.1),Color("425049"))
	for z in range(-3,4):
		kit.box(Vector3(0,.011,z),Vector3(9.45,.01,.031),Color("425049"))
	for x in [-1.27,1.27]:
		kit.box(Vector3(x,.84,3.6),Vector3(.15,1.68,.56),Color("45535a"))
	var floor_mesh=body(kit.finish())
	add_child(floor_mesh)
	floor_mesh.position=center
	floor_mesh.rotation.y=heading
	var gallery=body(Ruin.gallery(kit,Ruin.look(self,center)))
	floor_mesh.add_child(gallery)
	buildings.append({"center":center,"heading":heading,"floor":floor_mesh,"upper":gallery,
		"id":buildings.size(),"surfaces":Ruin.surfaces(),"edges":edges,"ladder":floor_mesh.to_global(Vector3(0,0,-.35))})
	if front.enabled: houses.build(buildings.back(),Ruin.look(self,center))

func upgrade_test_wall(line):
	line.height=1.72
	line.hp=130
	for piece in line.pieces:
		piece.get_child(0).hide()
		kit.begin()
		kit.box(Vector3(0,.84,0),Vector3(2.43,1.68,.54),Color("81878a"))
		kit.box(Vector3(0,1.68,0),Vector3(2.43,.09,.62),Color("515a61"))
		piece.add_child(body(kit.finish()))
