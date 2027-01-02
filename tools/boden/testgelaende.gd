extends RefCounted

const OBJECTS={
	"Schützen (eigen)":"Schützen","MG (eigen)":"MG","Pionier (eigen)":"Pioniere",
	"Sanitäter (eigen)":"Sanitäter","Aufklärer (eigen)":"Aufklärer",
	"Schützen (feindlich)":"enemy_rifle","MG (feindlich)":"enemy_mg",
	"Union-Panzer (eigen)":"union_tank","Dominat-Panzer (feindlich)":"dominat_tank",
	"Vael-Panzer (feindlich)":"vael_tank","Panzer (leer)":"empty_tank",
	"Feldgeschütz (frei)":"gun","Feldgeschütz (feindlich)":"enemy_gun",
	"Haus":"house","Betonwand":"wall","Graben":"trench","MG-Nest":"nest",
	"Einschlagloch":"crater","Buschgruppe":"bush","Baum":"tree","Fässer":"barrel",
	"Nachschubkiste":"crate","Lager":"depot","Panzersperre":"barrier","Felsen":"rock",
	"Frachtcontainer":"container","Generator":"generator","Scheinwerfer":"floodlight",
	"Reifenstapel":"tires","Palette":"pallet","Kraftstofftank":"fuel","Stahlträger":"beam",
	"Schutzwand":"blast","Bunker":"bunker","Wohnkuppel":"dome_house","Funkmast":"mast","Straßenlampe":"lamp",
	"Schwebewagen (Wrack)":"car","Kristalle":"crystal","Hecke":"hedge","Baumstamm":"log","Rohrleitung":"pipes","Silo":"silo","Windturbine":"turbine",
	"Trümmerhaufen":"rubble","Sandsackwall":"sandbags",
	"Schützenmine (eigen)":"mine","Panzermine (feindlich)":"enemy_tank_mine"
}
var field
var enabled=false
var props=[]
var obstacle_revision=0
var hard_revision=0
var placement=""
var quantity=1
var ghost: Node3D
var ghost_material: StandardMaterial3D
var blocked_material: StandardMaterial3D
var ghost_slots=[]
var direction_marker: MeshInstance3D
var angle=0.0
var pinned=null
var wheel_offset=0.0

func arrange():
	field.deposit_supply(800)
	for side in [-1,1]:
		field.wall(Vector3(-11+side*9,0,37),false,PI/2)
		field.wall(Vector3(-11+side*5,0,45))
		field.place_house(Vector3(side*39,0,-23),side*.37)
		field.place_house(Vector3(side*38,0,22),-side*.25)
		field.wall(Vector3(side*17,0,-45),true,side*.4)
		for j in 5: make_prop("rock",Vector3(side*(34+j*3),0,3*sin(j)))
	for x in [-17,-5]:
		make_prop("floodlight",Vector3(x,0,31))
		make_prop("container",Vector3(x,0,41))
		make_prop("crate",Vector3(x,0,38))
	field.wall(Vector3(0,0,-54),false)
	for position in [Vector3(-19,0,14),Vector3(-22,0,-12),Vector3(20,0,-8)]:
		make_prop("crate",position)
	for position in [Vector3(15,0,9),Vector3(19,0,10),Vector3(11,0,-9)]:
		make_prop("barrel",position)
	for position in [Vector3(-13,0,-5),Vector3(17,0,-15)]:
		make_prop("barrier",position)
	make_prop("rock",Vector3(17,0,16))
	make_prop("tree",Vector3(-17,0,4))
	field.primary_armor.crater(Vector3(-4,0,-7))
	for entry in [
		["container",Vector3(-19,0,20)],["pallet",Vector3(-15,0,20)],["generator",Vector3(-14,0,23)],
		["floodlight",Vector3(-18,0,24)],["fuel",Vector3(21,0,12)],["tires",Vector3(20,0,15)],
		["beam",Vector3(16,0,14)],["rubble",Vector3(21,0,-2)],["sandbags",Vector3(-21,0,-6)]]:
		make_prop(entry[0],entry[1])

func arm(label,count):
	placement=OBJECTS[label]
	quantity=count
	angle=PI if placement in ["dominat_tank","vael_tank"] else 0.0
	wheel_offset=0.0
	pinned=null
	make_ghost()
	field.clear_draft()
	field.mode="Test platzieren"
	field.tell("%s · %d × · Boden anklicken" % [label,count])

func spacing():
	if placement=="house": return 13.0
	if placement.ends_with("tank"): return 7.4
	if placement in ["wall","trench","nest","gun","enemy_gun"]: return 9.0
	return 3.2

func offset(index):
	var gap=spacing()
	return Vector3((index%3)*gap,0,floorf(index/3.0)*gap)

func rotate_at(point):
	if pinned==null or point==null: return
	var vector=point-pinned
	if vector.length()>.32: angle=atan2(-vector.x,-vector.z)+wheel_offset

func wheel(direction):
	if pinned==null: return
	wheel_offset+=direction*PI/12
	angle+=direction*PI/12

func preview(point):
	if not is_instance_valid(ghost): return
	ghost.visible=field.mode=="Test platzieren" and not field.paused and (point!=null or pinned!=null)
	if not ghost.visible: return
	if pinned!=null:
		rotate_at(point)
		point=pinned
	ghost.position=point+Vector3.UP*.035
	ghost.rotation.y=angle
	direction_marker.visible=pinned!=null
	for i in ghost_slots.size():
		var candidate=point+offset(i).rotated(Vector3.UP,angle)
		var material=ghost_material if can_place(placement,candidate) else blocked_material
		for model in ghost_slots[i].get_children(): model.material_override=material

func valid_site(point):
	return point.length()<=field.PLAY_RADIUS and point.distance_to(field.headquarters.position)>=7

func place(point):
	if pinned==null:
		if not valid_site(point): return field.tell("Platz außerhalb der Testkarte oder zu nah an der Fregatte")
		pinned=point
		return field.tell("Standort gesetzt · Maus oder Mausrad drehen · Linksklick bestätigt")
	rotate_at(point)
	var made=0
	for i in quantity:
		var candidate=pinned+offset(i).rotated(Vector3.UP,angle)
		if not can_place(placement,candidate): continue
		if place_one(placement,candidate,angle):
			made+=1
			placed.append([placement,candidate,angle])
	field.mode=""
	ghost.hide()
	pinned=null
	if made>0: field.tell("%d platziert" % made)
	else: field.tell("Platz belegt oder außerhalb der Testkarte")

func make_ghost():
	if is_instance_valid(ghost): ghost.queue_free()
	ghost=Node3D.new()
	field.add_child(ghost)
	ghost.hide()
	ghost_material=StandardMaterial3D.new()
	ghost_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_material.albedo_color=Color(.13,.78,1,.65)
	blocked_material=ghost_material.duplicate()
	blocked_material.albedo_color=Color(1,.32,.21,.65)
	var shapes=preview_shapes(placement)
	ghost_slots.clear()
	for i in quantity:
		var slot=Node3D.new()
		ghost.add_child(slot)
		slot.position=offset(i)
		ghost_slots.append(slot)
		for shape in shapes:
			var model=field.body(shape.mesh)
			model.position=shape.position
			model.material_override=ghost_material
			model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			slot.add_child(model)
	var kit=field.kit
	kit.begin()
	kit.box(Vector3(0,.06,-2.5),Vector3(.12,.06,2.4),Color.WHITE)
	for side in [-1,1]:
		kit.box(Vector3(side*.31,.06,-3.62),Vector3(.12,.06,.91),Color.WHITE,Vector3(0,side*.73,0))
	direction_marker=field.body(kit.finish())
	direction_marker.material_override=ghost_material
	direction_marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	direction_marker.hide()
	ghost.add_child(direction_marker)

func preview_shapes(kind):
	var kit=field.kit
	if kind.ends_with("tank"): return [
		{"mesh":kit.tank(),"position":Vector3.ZERO},
		{"mesh":kit.turret(),"position":Vector3.UP*1.8}
	]
	if kind in ["Schützen","MG","Pioniere","Sanitäter","Aufklärer","enemy_rifle","enemy_mg"]:
		return [{"mesh":kit.soldier("MG" if kind=="enemy_mg" else kind),"position":Vector3.ZERO}]
	if kind=="house": return [{"mesh":preload("res://ruine.gd").gallery(kit),"position":Vector3.ZERO},{"mesh":house_shell(),"position":Vector3.ZERO}]
	if kind=="nest": return [{"mesh":kit.mg_nest(),"position":Vector3.ZERO}]
	if kind in ["wall","trench"]:
		var pieces=[]
		var count=4
		for i in count:
			pieces.append({"mesh":kit.barricade(),"position":Vector3((i-1.5)*2.4,0,0)})
		return pieces
	kit.begin()
	match kind:

		"bush":
			for i in 7:
				var a=i*TAU/7.0
				kit.tube(Vector3(cos(a)*1.25,.54,sin(a)*1.25),.95,1.08,Color.WHITE,Vector3.ZERO,.43,7)
		"mine","enemy_tank_mine":
			kit.tube(Vector3.UP*.1,.33,.2,Color.WHITE)
		"crater":
			var rim=TorusMesh.new()
			rim.inner_radius=1.48
			rim.outer_radius=1.72
			return [{"mesh":rim,"position":Vector3.UP*.06}]
		"gun","enemy_gun":
			kit.box(Vector3(0,.15,.25),Vector3(2.35,.27,2.7),Color.WHITE)
			kit.box(Vector3(0,.78,-.41),Vector3(1.48,.67,.23),Color.WHITE)
			kit.tube(Vector3(0,1.12,-1.24),.135,2.22,Color.WHITE,Vector3(1.29,0,0))
		_:
			return [{"mesh":prop_shape("crate" if kind=="depot" else kind).mesh,"position":Vector3.ZERO}]
	return [{"mesh":kit.finish(),"position":Vector3.ZERO}]

func can_place(kind,point):
	if not valid_site(point): return false
	if kind.ends_with("tank"):
		if field.vehicles.any(func(v): return v.hull.position.distance_to(point)<6): return false
		return not field.lines.any(func(line): return not line.broken and point.distance_to(line.curve.get_closest_point(point))<3.2)
	if kind=="house": return not field.buildings.any(func(building): return building.floor.visible and building.center.distance_to(point)<11)
	if kind=="nest": return field.abilities.valid(point,angle)
	if kind in ["wall","trench","depot"]: return field.snap(point)<0
	return true

func place_one(kind,point,heading=0.0):
	if kind.ends_with("tank"):
		var owner=1 if kind=="union_tank" else (0 if kind=="empty_tank" else -1)
		var paint=Color("df8569") if kind=="dominat_tank" else (Color("58cbbb") if kind=="vael_tank" else Color.WHITE)
		var vehicle=field.spawn_vehicle(point,owner,paint)
		vehicle.hull.rotation.y=heading
		if owner<0: mark_enemy()
		else: vehicle.deployed_enemy=false
		return true
	if kind=="enemy_rifle" or kind=="enemy_mg":
		var mg=kind=="enemy_mg"
		field.spawn("Feind-MG" if mg else "Feindschützen",point,4 if mg else 6,true,mg)
		field.squads.back().sandbox_guard=true
		field.squads.back().yaw=heading
		mark_enemy()
		return true
	if kind in ["Schützen","MG","Pioniere","Sanitäter","Aufklärer"]:
		var size=1 if kind in ["Sanitäter","Aufklärer"] else 4
		field.spawn(kind,point,size,false,kind=="MG")
		field.squads.back().origin=0
		field.squads.back().yaw=heading
		field.groups.choose(field.squads.back().ids)
		return true
	match kind:
		"house":
			field.place_house(point,heading)
		"nest": field.abilities.build_nest(point,heading)
		"wall","trench":
			field.wall(point,kind=="trench",heading)
			if kind=="wall": field.upgrade_test_wall(field.lines.back())
		"crater":
			field.primary_armor.crater(point)
		"gun","enemy_gun":
			var gun=field.guns.create(point,kind=="enemy_gun")
			gun.node.rotation.y=heading
			if kind=="enemy_gun":
				field.spawn("Feind-Artillerie",point+Vector3.BACK*2,2,true,false)
				field.guns.assign_enemy(gun,field.squads.back())
				mark_enemy()
		"depot":
			var depot=make_prop("crate",point,heading)
			field.depots.append(depot.node)
		"bush":
			field.abilities.plant_bush(point)
		"mine","enemy_tank_mine":
			field.abilities.add_mine(point,kind=="enemy_tank_mine",kind=="enemy_tank_mine")
		_:
			make_prop(kind,point,heading)
	return true

func mark_enemy():
	field.enemy_deployed=true
	field.enemy_button.text="Gegner entfernen"

var shapes={}

func cached_shape(kind):
	# Gleiche Dinge teilen sich ein Modell, Bäume wechseln zwischen sechs Formen.
	var key=kind+(str(props.size()%6) if kind in ["tree","rock","car","crystal","dome_house","turbine"] else "")
	if not shapes.has(key): shapes[key]=prop_shape(kind)
	return shapes[key]

func crown(kit):
	var n=props.size()%6
	var leaf=[Color("3f6b45"),Color("4d7a46"),Color("35604f"),Color("58804a"),Color("426f58"),Color("6a8447")][n]
	if n%3==2:
		# Laubbaum: mehrere Kronenballen an geneigten Ästen
		for i in 6:
			var a=i*2.4+n
			var r=1.05-.09*i
			var p=Vector3(cos(a)*(.95-.1*i),2.9+i*.36,sin(a)*(.95-.1*i))
			kit.tube(p,r,r*1.1,leaf.lightened(.05*i),Vector3(.2,a,.15),.55,7)
			kit.tube(p-Vector3.UP*r*.85,r*.55,r*.7,leaf.darkened(.2),Vector3(PI,a,0),1.6,7)
		return
	var tall=5+n%3
	for i in tall:
		# Gezackte Lagen statt glatter Kegel
		var y=1.75+i*.72
		var r=(1.75-.24*i)*(1.0 if n<3 else .82)
		for j in 5:
			var a=j*TAU/5+i*.63
			kit.tube(Vector3(cos(a)*r*.42,y,sin(a)*r*.42),r*.5,1.15,leaf.darkened(.16-.05*i+.03*(j%2)),Vector3(sin(a)*.5,0,-cos(a)*.5),.12,5)
		kit.tube(Vector3.UP*(y+.15),r*.5,1.3,leaf.darkened(.1-.04*i),Vector3.ZERO,.2,6)

const Kit=preload("res://baukasten.gd")
var placed=[]

func prop_shape(kind):
	if Kit.PARTS.has(kind): return Kit.shape(field,kind,props.size()%6)
	var kit=field.kit
	kit.begin()
	var radius=.72
	var life=65
	match kind:
		"barrel":
			kit.tube(Vector3.UP*.59,.46,1.18,Color("9d5940"),Vector3.ZERO,1.0,12)
			for y in [.16,.57,1.03]:
				kit.tube(Vector3.UP*y,.49,.09,Color("413a33"),Vector3.ZERO,1.0,12)
			kit.tube(Vector3(.17,1.2,-.12),.10,.06,Color("c1905a"))
			radius=.56
			life=40
		"tree":
			kit.tube(Vector3.UP*1.35,.23,2.7,Color("645147"))
			if field.front.enabled: crown(kit)
			else:
				for i in 4:
					kit.tube(Vector3.UP*(2+i*.74),1.48-.24*i,2.3,Color("3b5943"),Vector3.ZERO,.14,9)
			radius=.85
			life=58
		"rock":
			kit.tube(Vector3.UP*.45,1.2,.9,Color("767574"),Vector3(0,0,.24),.62,8)
			kit.tube(Vector3(.46,.79,-.23),.67,.63,Color("82817a"),Vector3(.1,0,-.28),.60,7)
			radius=1.28
			life=120
		"barrier":
			kit.box(Vector3.UP*.56,Vector3(.24,1.96,.28),Color("64717a"),Vector3(0,0,PI/3.2))
			kit.box(Vector3.UP*.56,Vector3(.24,1.96,.28),Color("535f69"),Vector3(PI/3.2,0,0))
			kit.box(Vector3.UP*.56,Vector3(.24,1.96,.28),Color("64717a"),Vector3(0,0,-PI/3.2))
			radius=1.05
			life=110
		"container":
			kit.box(Vector3.UP*.95,Vector3(3.55,1.9,1.84),Color("526d78"))
			for x in [-1.6,-1.05,-.50,0,.50,1.05,1.6]:
				for z in [-.94,.94]:
					kit.box(Vector3(x,.96,z),Vector3(.09,1.77,.10),Color("405463"))
			for z in [-.55,.55]:
				kit.box(Vector3(1.81,.96,z),Vector3(.07,1.65,.10),Color("ce9d55"))
			radius=1.86
			life=108
		"generator":
			kit.box(Vector3.UP*.61,Vector3(1.64,1.2,1.22),Color("345975"))
			kit.box(Vector3(0,.64,.65),Vector3(1.23,.7,.07),Color("212d39"))
			for x in [-.43,-.22,0,.22,.43]:
				kit.box(Vector3(x,.65,.71),Vector3(.071,.57,.05),Color("677480"))
			kit.box(Vector3(.30,.87,-.64),Vector3(.49,.29,.07),Color("82cad4"))
			radius=.96
		"floodlight":
			kit.box(Vector3.UP*.13,Vector3(1.42,.25,1.29),Color("505e62"))
			kit.tube(Vector3.UP*1.78,.09,3.54,Color("74828a"))
			for x in [-.31,.31]:
				kit.box(Vector3(x,3.42,-.09),Vector3(.58,.42,.29),Color("2f3b49"),Vector3(-.25,0,0))
				kit.box(Vector3(x,3.38,-.25),Vector3(.49,.31,.06),Color("f0da9a"),Vector3(-.25,0,0))
			radius=.72
			life=48
		"tires":
			for i in 4:
				var torus=TorusMesh.new()
				torus.inner_radius=.31
				torus.outer_radius=.60
				torus.rings=12
				torus.ring_segments=8
				kit.part(torus,Vector3(i*.07,i*.24+.14,0),Color("262933"))
			radius=.70
			life=45
		"pallet":
			for y in [.11,.24,.37]:
				for i in 5:
					kit.box(Vector3((i-2)*.24,y,0),Vector3(.18,.09,1.31),Color("a28b64"))
				for z in [-.54,.54]:
					kit.box(Vector3(0,y-.07,z),Vector3(1.18,.06,.22),Color("735f48"))
			kit.box(Vector3(.25,.68,.18),Vector3(.58,.59,.63),Color("596d71"))
			radius=.80
			life=40
		"fuel":
			kit.tube(Vector3.UP*1.04,.82,2.4,Color("a66e46"),Vector3(0,0,PI/2),1.0,12)
			for x in [-.72,.72]:
				kit.box(Vector3(x,.29,0),Vector3(.29,.57,1.52),Color("35414a"))
			kit.tube(Vector3(0,1.90,0),.21,.16,Color("ba9a6d"))
			radius=1.28
			life=75
		"beam":
			for i in 3:
				kit.box(Vector3(0,.17+i*.24,(i-1)*.25),Vector3(2.85,.22,.22),Color("8b6a51"))
			radius=1.39
			life=95
		"rubble":
			for i in 6:
				var angle=i*TAU/6.0
				kit.box(Vector3(cos(angle)*.66,.19+i*.04,sin(angle)*.71),Vector3(.59,.38,.48),Color("777b78").darkened(i*.035),Vector3(.13,angle,.24))
			radius=1.04
			life=56
		"sandbags":
			for i in 4:
				for y in [0,1]:
					kit.tube(Vector3((i-1.5)*.51,.19+y*.33,0),.30,.26,Color("ae9470"),Vector3(0,0,.2),.93,8)
			radius=1.02
			life=76
		_:
			kit.box(Vector3.UP*.44,Vector3(1.33,.88,1.12),Color("736848"))
			for x in [-.48,.48]:
				kit.box(Vector3(x,.46,0),Vector3(.1,.94,1.16),Color("404751"))
			kit.box(Vector3(0,.62,.574),Vector3(.38,.17,.025),Color("cda76b"))
	return {"mesh":kit.finish(),"radius":radius,"hp":life}

func make_prop(kind,point,heading=0.0):
	var shape=cached_shape(kind) if field.front.enabled else prop_shape(kind)
	var node=field.body(shape.mesh)
	field.add_child(node)
	node.rotation.y=heading
	node.position=point
	var object={"node":node,"position":point,"radius":shape.radius,"hp":shape.hp,"kind":kind,"heading":heading,"solid":true}
	props.append(object)
	obstacle_revision+=1
	hard_revision+=1
	field.rebuild_routes()
	return object

func wreck(object,point):
	# Hohes kippt vom Einschlag weg, Festes zerspringt an Ort und Stelle.
	var node=object.node
	var away=object.position-point
	away.y=0
	away=away.normalized() if away.length()>.2 else Vector3.RIGHT.rotated(Vector3.UP,field.rng.randf()*TAU)
	if object.has("stacks"): return preload("res://fabrik.gd").fall(field,object)
	var tint={"tree":Color("5d4838"),"crate":Color("736848"),"pallet":Color("a28b64"),"crystal":Color("6a74d8"),"hedge":Color("45693f"),"log":Color("5d4838")}.get(object.kind,Color("75828a"))
	if object.kind in ["tree","mast","lamp","silo","turbine","floodlight"]:
		var from=node.transform.basis
		var axis=Vector3.UP.cross(away).normalized()
		var spin=func(t): node.transform.basis=Basis(axis,t)*from
		var tween=node.create_tween()
		tween.tween_method(spin,0.0,1.50,1.5 if object.kind in ["silo","turbine"] else 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_method(spin,1.50,1.42,.12)
		tween.tween_method(spin,1.42,1.5,.14)
		field.debris.throw(object.position,away,tint,5,.3,3)
		return
	node.scale.y=.16
	node.rotation.z+=.1
	field.debris.throw(object.position+Vector3.UP*.4,away,tint,9 if object.radius<2 else 20,.34 if object.radius<2 else .6,4.5)
	field.wucht.puff(object.position+Vector3.UP*.6,Vector3.UP,Color(.5,.47,.42,.5),1.8,.6,2.6,1.2)

func damage(point,amount,radius,only_object=null):
	if only_object==null: field.logistics.damage(point,amount,radius)
	var previous=obstacle_revision
	var barrels=[]
	for object in props:
		if object.kind=="rock": continue
		if only_object!=null and object!=only_object: continue
		if not object.solid or object.position.distance_to(point)>radius: continue
		if field.front.enabled and object==field.front.plant: field.front.defense.alarm(field,point)
		object.hp-=amount
		if object.hp>0: continue
		object.solid=false
		if object.kind in field.drive_grid.HARD: hard_revision+=1
		if field.front.enabled: field.roads.unblock(object)
		obstacle_revision+=1
		if field.front.enabled and not field.front.building: wreck(object,point)
		else:
			object.node.scale.y=.12
			object.node.rotation.z=.12
		if field.depots.has(object.node): field.depots.erase(object.node)
		if object.kind in ["barrel","fuel"]: barrels.append(object.position)
	if not field.front.enabled and previous!=obstacle_revision: field.rebuild_routes()
	for location in barrels:
		field.primary_armor.crater(location)
		field.abilities.destroy_bushes(location,2.7)
		field.primary_armor.streak(location+Vector3(.2,.15,0),location+Vector3(.3,2.4,.15),field.GOLD)
		field.damage_walls(location,65)
		damage(location,50,2.6)

func house_shell():
	var kit=field.kit
	kit.begin()
	kit.box(Vector3(0,1.28,-3.6),Vector3(9.6,2.56,.42),Color.WHITE)
	for side in [-1,1]:
		kit.box(Vector3(side*4.8,1.28,0),Vector3(.42,2.56,7.2),Color.WHITE)
		kit.box(Vector3(side*3,1.28,3.6),Vector3(3.6,2.56,.42),Color.WHITE)
	kit.box(Vector3(0,.01,0),Vector3(9.6,.02,7.2),Color.WHITE)
	return kit.finish()
