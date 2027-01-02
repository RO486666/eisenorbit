extends RefCounted

var defense=preload('res://abwehr.gd').new()
var enabled=false
var building=false
var factory=Vector3(115,0,0)
var towns=[Vector3(-48,0,-66),Vector3(5,0,0),Vector3(66,0,-40),Vector3(68,0,48)]
var links=[]
var lanes=[]
var timer=45.0
var rng=RandomNumberGenerator.new()
var plant

func shift():
	return Vector3(-108,0,-28) if enabled else Vector3.ZERO

func on_road(p,r):
	return links.any(func(e): return Geometry3D.get_closest_point_to_segment(p,e[0],e[1]).distance_to(p)<r)

func district(f,center,plots):
	var count=0
	for i in 16:
		var axis=Vector3.RIGHT.rotated(Vector3.UP,i*PI/8)
		var side=axis.cross(Vector3.UP)
		var end=center+axis*30
		if end.length()>128 or on_road(end,8): continue
		if plots.any(func(q): return Geometry3D.get_closest_point_to_segment(q,center,end).distance_to(q)<8): continue
		var added=false
		for signum in [-1,1]:
			var p=center+axis*26+side*signum*9
			if p.length()>129 or on_road(p,9) or plots.any(func(q): return q.distance_to(p)<13): continue
			if f.buildings.any(func(h): return h.center.distance_to(p)<13): continue
			if lanes.any(func(e): return Geometry3D.get_closest_point_to_segment(p,e[0],e[1]).distance_to(p)<8): continue
			plots.append(p)
			var facing=-signum*side
			f.place_house(p,atan2(facing.x,facing.z))
			if count%2==0:
				var line=f.lines[f.buildings.back().edges[0]]
				f.damage_walls(line.curve.get_point_position(0),150,line)
			added=true
			count+=1
		if not added: continue
		lanes.append([center,end])
		var kit=f.kit
		kit.begin()
		var rot=Vector3(0,atan2(axis.x,axis.z),0)
		kit.box(center+axis*16,Vector3(4,.022,28),Color("454d52"),rot)
		for edge in [-1,1]:
			kit.box(center+axis*16+side*edge*1.93+Vector3.UP*.016,Vector3(.1,.015,28),Color("79b1ba"),rot)
			for j in 5:
				kit.box(center+axis*(8+j*4)+side*edge*1.72+Vector3.UP*.018,Vector3(.24,.02,.72),Color("b8e3eb"),rot)
		f.add_child(f.body(kit.finish()))
		if count>=3: break

func build(f):
	building=true
	f.deposit_supply(800)
	var base=f.headquarters.position
	var junction=Vector3(66,0,0)
	links=[[base,towns[1]],[towns[0],towns[1]],[towns[1],towns[2]],[towns[1],towns[3]],[towns[2],junction],[junction,towns[3]],[towns[1],junction],[junction,factory]]
	var kit=f.kit
	kit.begin()
	for edge in links:
		var length=edge[0].distance_to(edge[1])
		var mid=(edge[0]+edge[1])*.5
		var axis=edge[0].direction_to(edge[1])
		var rot=Vector3(0,atan2(axis.x,axis.z),0)
		kit.box(mid,Vector3(6,.03,length),Color("555650"),rot)
		for side in [-1,1]:
			kit.box(mid+axis.cross(Vector3.UP)*side*2.7+Vector3.UP*.021,Vector3(.09,.02,length-16),Color("c4b998"),rot)
		for j in range(2,int(length/5)-2):
			kit.box(edge[0]+axis*(j*5+2)+Vector3.UP*.022,Vector3(.13,.02,2),Color("cdb784"),rot)
	f.add_child(f.body(kit.finish()))
	for side in [-1,1]:
		f.wall(base+Vector3(side*9,0,1),false,PI/2)
		f.wall(base+Vector3(side*5,0,9))
		f.sandbox.make_prop("container",base+Vector3(side*6,0,5))
		f.sandbox.make_prop("floodlight",base+Vector3(side*6,0,-5))
	for center in towns+[factory]:
		var plots=[]
		for j in 24:
			var spot=center+Vector3.RIGHT.rotated(Vector3.UP,(j*7+3)*PI/12)*19
			if spot.length()>130 or on_road(spot,10) or plots.any(func(q): return q.distance_to(spot)<14): continue
			plots.append(spot)
			f.place_house(spot,.08*(j%4))
			if plots.size()==4: break
		if center!=factory: district(f,center,plots)
		for side in [-1,1]:
			var store=center+Vector3(-side*9,0,side*8)
			if not on_road(store,5.5) and not plots.any(func(q): return q.distance_to(store)<8):
				f.sandbox.make_prop("container",store,side*.4)
				f.sandbox.make_prop("crate",store+Vector3.RIGHT*3)
			var post=center+Vector3(-6,0,side*8)
			if not on_road(post,6): f.wall(post,false,PI/2)
			for j in 18:
				var pos=center+Vector3.RIGHT.rotated(Vector3.UP,j*.35)*side*26
				if lanes.any(func(e): return Geometry3D.get_closest_point_to_segment(pos,e[0],e[1]).distance_to(pos)<4): continue
				if pos.length()>133 or on_road(pos,6) or plots.any(func(q): return q.distance_to(pos)<8): continue
				if j%3==0: f.abilities.plant_bush(pos)
				else: f.sandbox.make_prop("tree" if j%2 else "rock",pos)
		f.sandbox.make_prop("barrel",center+Vector3(9,0,-13) if center==towns[0] else center+Vector3(6,0,10))
	plant=f.sandbox.make_prop("generator",factory+Vector3(2,0,-6))
	for i in 3:
		f.sandbox.make_prop("fuel",factory+Vector3(7,0,-6+i*4),PI/2)
	kit.begin()
	for x in [-2,2]:
		kit.tube(Vector3(x,4,0),.7,8,Color("414954"))
		kit.tube(Vector3(x,7,0),.72,.6,Color("d55536"))
	kit.box(Vector3(0,2,0),Vector3(6,4,4),Color("515b61"))
	for i in 6: kit.box(Vector3(-2.5+i,3,2),Vector3(.76,.38,.1),Color("ff9933"))
	plant.node.add_child(f.body(kit.finish()))
	var label=Label3D.new()
	label.text="FABRIK"
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y=9
	label.pixel_size=.035
	label.modulate=f.RED
	plant.node.add_child(label)
	rng.seed=486
	var used=[]
	for i in 430:
		var p=Vector3(rng.randf_range(-129,129),0,rng.randf_range(-100,100))
		if p.length()>131 or p.distance_to(base)<36 or (p.x<-66 and p.z>=-58 and p.z<=0) or p.distance_to(factory)<24: continue
		if towns.any(func(t): return t.distance_to(p)<35): continue
		if links.any(func(e): return Geometry3D.get_closest_point_to_segment(p,e[0],e[1]).distance_to(p)<6): continue
		if used.any(func(q): return q.distance_to(p)<5): continue
		used.append(p)
		if i%4==0: f.abilities.plant_bush(p)
		else: f.sandbox.make_prop("rock" if i%3==0 else "tree",p,rng.randf_range(0,TAU))
	building=false
	f.rebuild_routes()
	rng.randomize()

func deploy(f):
	for i in towns.size():
		f.add_sector("ABCD"[i],towns[i],9)
		f.sectors.back().progress=-10
		f.sectors.back().owner=-1
	guards(f)

func fireteam(f,p,mg,index,size=4):
	f.spawn("Feind-MG" if mg else "Feindschützen",p,size,true,mg)
	var team=f.squads.back()
	team.sandbox_guard=true
	team.yaw=PI/2
	team.duty=index
	return team

func guards(f):
	timer=45
	for shot in defense.throws: shot.node.queue_free()
	defense=preload('res://abwehr.gd').new()
	for p in towns+[factory]:
		for i in 5:
			var team=fireteam(f,p+Vector3(-7+i%2*6,0,-6+i*3),i>=3,i,3 if i>=3 else 4)
			team.station=p
		f.sandbox.place_one("dominat_tank",p+Vector3(4,0,1),PI/2)
		if p in [towns[1],towns[3],factory]: f.sandbox.place_one("dominat_tank",p+Vector3(12,0,2),PI/2)
		f.sandbox.place_one("enemy_gun",p+Vector3(0,0,-9),PI/2)

func tick(f,dt):
	defense.tick(f,dt)
	if not f.enemy_deployed or not plant.solid: return
	timer-=dt
	if timer>0: return
	timer=rng.randf_range(55,90)
	var teams=f.squads.filter(func(s): return s.hp>0 and s.has("wave"))
	if teams.size()>=12: return
	var attack=rng.randi_range(1,4)==1
	var sites=f.sectors.filter(func(s): return s.owner!=1)
	if not attack and sites.is_empty(): return
	var dest=f.headquarters_ramp() if attack else sites[rng.randi_range(0,sites.size()-1)].pos
	var origin=factory+Vector3(-11,0,0)
	if teams.any(func(s): return s.pos.distance_to(origin)<5): return
	# Ein Zug greift gemeinsam an: drei Schützentrupps, ein MG und oft ein Panzer.
	if rng.randf()<.55: armor_wave(f,dest)
	for i in mini(4,12-teams.size()):
		var group=fireteam(f,origin+Vector3(0,0,3.5*i-4),i==0,i,3 if i==0 else 4)
		group.wave=true
		group.raid=attack
		group.goal=f.roads.world(f.roads.free_cell(dest+Vector3(0,0,(i-1)*5)))
		group.mission=group.goal
		f.spread_team(group)
		if not attack: group.station=dest

func armor_wave(f,dest):
	if f.vehicles.filter(func(v): return v.hp>0 and v.owner<0 and v.mission!=null).size()>=3: return
	var p=factory+Vector3(-20,0,2)
	if not f.sandbox.can_place("dominat_tank",p): return
	f.sandbox.place_one("dominat_tank",p,PI/2)
	f.vehicles.back().mission=dest
	f.vehicles.back().set_goal(dest)

func allies(f):
	# Eigene Startstärke: ein verstärkter Zug mit drei Panzern.
	var base=f.headquarters.position
	for entry in [["Schützen",Vector3(13,0,-24),8],["Schützen",Vector3(20,0,-24),8],["MG",Vector3(27,0,-22),4]]:
		f.spawn(entry[0],base+entry[1],entry[2],false,entry[0]=="MG")
		f.squads.back().origin=0
		f.squads.back().yaw=-PI/2
	for offset in [Vector3(21,0,2),Vector3(21,0,13)]:
		var tank=f.spawn_vehicle(base+offset,1,Color.WHITE)
		tank.hull.rotation.y=-PI/2

func recruit(f,kind,count):
	if kind not in ["Schützen","MG","Pioniere","Sanitäter","Aufklärer","union_tank","gun"]:
		return f.tell("Eigene Einheit auswählen")
	var placed=0
	for i in 30:
		var p=Vector3(-108+(i%5)*8,0,-12-(i/5)*8)
		if not f.sandbox.can_place(kind,p) or f.squads.any(func(s): return s.hp>0 and s.pos.distance_to(p)<6): continue
		if f.vehicles.any(func(v): return v.hull.position.distance_to(p)<7): continue
		if not f.guns.near(p).is_empty(): continue
		if f.sandbox.props.any(func(obj): return obj.solid and obj.position.distance_to(p)<5): continue
		if f.buildings.any(func(b): return b.center.distance_to(p)<10): continue
		f.sandbox.place_one(kind,p,-PI/2)
		if placed==0: f.focus=p+Vector3.UP
		placed+=1
		if placed==count: break
	f.tell("%d / %d an der Basis bereit" % [placed,count])
