extends RefCounted

const H=2.65
const STEEL=Color("394655")
const STONE=Color("91918c")
const LIGHT=Color("83e1fd")
const GOLD=Color("e5a450")

const ROWS=[6,5,2,2,5,4,3,2,2,1,1,4,2,2,5,6]
const SIDE=[5,4,2,1]

## Bauarten: Beton, Ziegel, Sandstein, helles Labor, dazu je zwei eigene für Wüste und Eis.
## Maße und Deckung sind immer gleich.
const LOOKS=[
	{"wall":STONE,"steel":STEEL,"light":LIGHT,"floor":Color("536371")},
	{"wall":Color("8d6c5e"),"steel":Color("453b3a"),"light":Color(1,.72,.35,.3),"floor":Color("6a5348")},
	{"wall":Color("b3a68c"),"steel":Color("5d5342"),"light":Color(.45,.92,1,.3),"floor":Color("77694f")},
	{"wall":Color("bfc8c8"),"steel":Color("2c5361"),"light":Color(.45,1,.78,.3),"floor":Color("55696c")},
	{"wall":Color("b98758"),"steel":Color("6b452c"),"light":Color(1,.66,.28,.3),"floor":Color("9a7048")},
	{"wall":Color("cfc0a2"),"steel":Color("7a4a30"),"light":Color(.40,.95,.90,.3),"floor":Color("8d7c60")},
	{"wall":Color("a8453a"),"steel":Color("d5dde2"),"light":Color(1,.80,.42,.3),"floor":Color("7d8890")},
	{"wall":Color("a5805f"),"steel":Color("57493d"),"light":Color(1,.72,.32,.3),"floor":Color("6b5c50")},
]
const CHOICE=[[0,1,2,3],[4,5,4,2],[6,7,6,3]]

static func look(f,center):
	if not f.front.enabled: return 0
	return CHOICE[f.terrain_plan.climate][posmod(int(center.x*7)+int(center.z*13),4)]

static func extras(kit,style):
	# Anbauten außen an der Rückwand und auf den Ecken, ohne Platz zum Stehen wegzunehmen.
	var c=LOOKS[style]
	match style:
		0:
			for x in [-2.6,-2.3]: kit.tube(Vector3(x,1.9,-3.86),.08,3.4,GOLD,Vector3.ZERO,1.0,7)
			kit.box(Vector3(2.4,1.5,-3.88),Vector3(1.1,.8,.22),c.steel)
		1:
			kit.box(Vector3(0,2.2,-3.88),Vector3(3.4,.8,.1),c.steel)
			for i in 4: kit.box(Vector3(-1.2+i*.8,2.2,-3.95),Vector3(.44,.42,.05),c.light)
			kit.box(Vector3(4.56,H+1.95,-3.06),Vector3(.62,.5,.62),c.wall.darkened(.25))
			kit.tube(Vector3(4.56,H+2.5,-3.06),.17,.7,c.steel,Vector3.ZERO,.9,8)
		2:
			kit.tube(Vector3(-4.56,H+2.0,-3.06),.06,.6,c.steel,Vector3.ZERO,1.0,6)
			kit.tube(Vector3(-4.5,H+2.4,-3.15),.16,.24,c.wall.lightened(.25),Vector3(-.8,.4,0),4.2,12)
			for x in [-3,0,3]: kit.box(Vector3(x,2.5,-4.05),Vector3(1.7,.06,.62),Color("a34a35"),Vector3(-.32,0,0))
		3:
			for x in [-3,-1,1,3]: kit.box(Vector3(x,1.35,-3.85),Vector3(.12,2.7,.16),c.steel)
			kit.box(Vector3(0,2.45,-3.86),Vector3(8.6,.1,.08),c.light)
			kit.tube(Vector3(-4.56,H+2.5,-3.06),.05,1.6,c.steel,Vector3.ZERO,.5,6)
			kit.tube(Vector3(-4.56,H+3.3,-3.06),.11,.14,Color(1,.25,.16,.3),Vector3.ZERO,1.0,7)
		4:
			# Lehmbau: Balkenköpfe ragen heraus, ein Sonnensegel spendet Schatten.
			for i in 9: kit.tube(Vector3(-4+i,2.28,-3.95),.09,.62,c.steel,Vector3(PI/2,0,0),1.0,7)
			for x in [-2.7,2.7]:
				kit.box(Vector3(x,1.95,-4.35),Vector3(2.5,.05,1.15),Color("c8563a") if x<0 else Color("3f8f92"),Vector3(-.30,0,0))
				for s in [-1,1]: kit.tube(Vector3(x+s*1.15,.85,-4.85),.04,1.7,c.steel,Vector3.ZERO,1.0,5)
		5:
			# Wüstenstation: Wassertank auf der Ecke, Kühlrippen an der Wand.
			kit.tube(Vector3(4.5,H+2.35,-3.1),.62,1.1,Color("8f9a9c"),Vector3.ZERO,1.0,12)
			kit.tube(Vector3(4.5,H+2.98,-3.1),.64,.18,c.steel,Vector3.ZERO,.3,12)
			kit.tube(Vector3(4.05,1.6,-3.9),.06,3.3,c.steel,Vector3.ZERO,1.0,6)
			for i in 9: kit.box(Vector3(-2.6+i*.32,.5,-3.9),Vector3(.10,.8,.26),Color("9c8f7a"))
			kit.box(Vector3(-1.3,2.55,-3.9),Vector3(3.0,.08,.3),c.light)
		6:
			# Polarstation: gedämmte Platten, warme Bullaugen, Funkmast.
			for x in [-3.6,-1.8,0,1.8,3.6]: kit.box(Vector3(x,1.35,-3.85),Vector3(.14,2.7,.14),c.steel)
			for x in [-2.7,-.9,.9,2.7]:
				kit.tube(Vector3(x,1.7,-3.84),.36,.12,c.steel,Vector3(PI/2,0,0),1.0,12)
				kit.tube(Vector3(x,1.7,-3.91),.25,.06,c.light,Vector3(PI/2,0,0),1.0,12)
			kit.tube(Vector3(-4.56,H+2.9,-3.06),.05,2.4,c.steel,Vector3.ZERO,.5,6)
			for i in 3: kit.box(Vector3(-4.56,H+2.5+i*.5,-3.06),Vector3(.9-.2*i,.04,.04),c.steel)
			icicles(kit)
		7:
			# Blockhütte: runde Stämme, Kamin, Brennholz an der Wand.
			for i in [0,1,5,6]: kit.tube(Vector3(0,.22+i*.38,-3.88),.19,9.2,c.wall.darkened(.08*(i%3)),Vector3(0,0,PI/2),1.0,8)
			kit.box(Vector3(4.56,H+1.9,-3.06),Vector3(.7,1.1,.7),Color("7d7a76"))
			for i in 9: kit.tube(Vector3(-3.0+(i%5)*.3+(.15 if i>4 else 0.0),.16+.27*floori(i/5.0),-4.45),.14,.8,Color("8a6a4a"),Vector3(PI/2,0,0),1.0,7)
			icicles(kit)

static func icicles(kit):
	for i in 22: kit.tube(Vector3(-4.3+i*.41,H-.14-.5*(.25+.14*((i*5)%4)),-3.98),.012,.25+.14*((i*5)%4),Color("cfe4f2"),Vector3.ZERO,5.0,5)

static func surfaces():
	var boxes=[AABB(Vector3(-4.56,H-.2,-3.39),Vector3(9.12,.2,2.8))]
	for i in ROWS.size():
		boxes.append(AABB(Vector3(-4.72+i*.59,H,-3.75),Vector3(.59,ROWS[i]*.34,.42)))
	for sign_side in [-1,1]:
		boxes.append(AABB(Vector3(sign_side*3.54-.75,H+1.525,-3.77),Vector3(1.5,.15,.46)))
		for i in SIDE.size():
			boxes.append(AABB(Vector3(sign_side*4.56-.225,H,-3.4+i*.69),Vector3(.45,SIDE[i]*.34,.69)))
	return boxes

static func decorate(f,line,style=0):
	var kit=f.kit
	var c=LOOKS[style]
	line.height=2.55
	for i in line.pieces.size():
		var piece=line.pieces[i]
		piece.get_child(0).hide()
		kit.begin()
		for row in 8:
			for col in 4:
				if row>=3 and row<=5 and col in [1,2]: continue
				var shade=c.wall.darkened(.055*((row*7+col+i)%4))
				if row in [0,7]: shade=c.steel
				kit.box(Vector3((col-1.5)*.6,.16+row*.32,0),Vector3(.59,.309,.46),shade)
		kit.box(Vector3(-1.12,1.3,0),Vector3(.16,2.6,.58),c.steel)
		kit.box(Vector3(0,.94,0),Vector3(1.38,.1,.63),c.steel)
		kit.box(Vector3(0,1.92,0),Vector3(1.38,.09,.57),c.steel)
		for side in [-1,1]:
			kit.box(Vector3(0,2.13,side*.244),Vector3(.86,.06,.04),c.light)
			kit.box(Vector3(-1.12,.62,side*.3),Vector3(.17,.24,.03),GOLD)
		piece.add_child(f.body(kit.finish()))

static func gallery(kit,style=0,outside=false):
	var c=LOOKS[style]
	kit.begin()
	if outside: extras(kit,style)
	for x in 12:
		for z in 4:
			kit.box(Vector3((x-5.5)*.76,H-.1,-3.04+z*.70),Vector3(.752,.20,.69),c.floor.lightened(.04*((x+z)%3)))
	kit.box(Vector3(0,H-.18,-.56),Vector3(9.3,.28,.16),c.steel)
	for side in [-1,1]:
		kit.box(Vector3(side*.48,H*.5,-.35),Vector3(.09,H+.55,.09),GOLD)
		kit.box(Vector3(side*2.7,H-.18,-.46),Vector3(3.2,.056,.055),c.light)
		for j in 4:
			var rows=SIDE[j]
			for r in rows:
				kit.box(Vector3(side*4.56,H+.17+r*.34,-3.06+j*.69),Vector3(.45,.33,.68),c.wall.darkened(.08*r))
	for i in 9: kit.box(Vector3(0,.22+i*.29,-.35),Vector3(.95,.075,.09),STEEL)
	for col in 16:
		var rows=ROWS[col]
		for row in rows:
			var shade=c.wall.darkened(.06*((row+col)%4)) if row!=0 else c.steel
			kit.box(Vector3((col-7.5)*.59,H+.17+row*.34,-3.54),Vector3(.58,.33,.42),shade)
	for x in [-3.54,3.54]:
		kit.box(Vector3(x,H+1.6,-3.54),Vector3(1.5,.15,.46),c.steel)
		kit.box(Vector3(x,H+1.61,-3.29),Vector3(.86,.05,.05),c.light)
	return kit.finish()

static func pick(f,screen):
	var start=f.cam.project_ray_origin(screen)
	var point=Plane(Vector3.UP,H).intersects_ray(start,f.cam.project_ray_normal(screen))
	if point==null: return null
	for house in f.buildings:
		if not house.upper.visible: continue
		var local=house.floor.to_local(point)
		if absf(local.x)<4.6 and local.z>=-3.55 and local.z<=-.45:
			return {"house":house,"point":point}
	return null

static func places(f,hit):
	var slots=[]
	var house=hit.house
	for row in 2:
		for col in 8:
			var q=house.floor.to_global(Vector3((col-3.5)*1.02,H,-2.75+row*1.14))
			var taken=false
			for s in f.squads:
				for i in s.ids.size():
					if f.groups.chosen.has(s.ids[i]): continue
					if f.member_plan(s,i).goal.distance_to(q)<.85: taken=true
			if not taken: slots.append({"goal":q,"idx":-1,"anchor":.5,"upper":house.id})
	slots.sort_custom(func(a,b): return a.goal.distance_to(hit.point)<b.goal.distance_to(hit.point))
	return slots.slice(0,f.groups.chosen.size())

static func step(f,person,route,point,post,speed):
	var target=post.get("upper",-1)
	var current=person.get("level",-1)
	if current>=0:
		var house=f.buildings[current]
		if target==current and point.y>=H-.001: return point.move_toward(post.goal,speed)
		var top=house.ladder+Vector3.UP*H
		if point.y>=H-.001 and point.distance_to(top)>.01: return point.move_toward(top,speed)
		if target==current: return point.move_toward(top,speed*.45)
		var lower=point.move_toward(house.ladder,speed*.45)
		if lower.y<=.001: person.erase("level")
		return lower
	var entry=f.buildings[target].ladder
	if point.distance_to(entry)<.08:
		person.level=target
		return entry
	return f.roads.advance(route,point,entry,speed)

static func collapse(f):
	for house in f.buildings:
		if not house.floor.visible: continue
		var intact=house.edges.filter(func(idx): return not f.debris.weak(f.lines[idx]))
		if house.upper.visible and (intact.size()<=2 or not intact.has(house.edges[0])):
			house.upper.hide()
			var kit=f.kit
			kit.begin()
			for i in 35:
				var pos=Vector3(sin(i*7.1)*4.2,.09+(i%3)*.035,-1.7+cos(i*2.7)*1.58)
				kit.box(pos,Vector3(.32+(i%5)*.11,.16,.34),STONE.darkened(.1*(i%5)),Vector3(.14,i*.87,.18))
			var debris=f.body(kit.finish())
			f.add_child(debris)
			debris.transform=house.floor.transform
			for s in f.squads:
				for i in s.ids.size():
					var person=f.groups.people[s.ids[i]]
					if person.get("level",-1)==house.id:
						person.erase("level")
						s.members[i]=Vector3(s.members[i].x,0,s.members[i].z)
						person.pos=s.members[i]
					if s.posts.has(i) and s.posts[i].get("upper",-1)==house.id:
						s.posts.erase(i)
						s.goal=house.ladder
			if not f.front.building: f.tell("Obergeschoss eingestürzt")
		if intact.is_empty(): house.floor.hide()
