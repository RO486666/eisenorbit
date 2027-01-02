extends RefCounted

const H=2.65
const STEEL=Color("394655")
const STONE=Color("91918c")
const LIGHT=Color("83e1fd")
const GOLD=Color("e5a450")

const ROWS=[6,5,2,2,5,4,3,2,2,1,1,4,2,2,5,6]
const SIDE=[5,4,2,1]

static func surfaces():
	var boxes=[AABB(Vector3(-4.56,H-.2,-3.39),Vector3(9.12,.2,2.8))]
	for i in ROWS.size():
		boxes.append(AABB(Vector3(-4.72+i*.59,H,-3.75),Vector3(.59,ROWS[i]*.34,.42)))
	for sign_side in [-1,1]:
		boxes.append(AABB(Vector3(sign_side*3.54-.75,H+1.525,-3.77),Vector3(1.5,.15,.46)))
		for i in SIDE.size():
			boxes.append(AABB(Vector3(sign_side*4.56-.225,H,-3.4+i*.69),Vector3(.45,SIDE[i]*.34,.69)))
	return boxes

static func decorate(f,line):
	var kit=f.kit
	line.height=2.55
	for i in line.pieces.size():
		var piece=line.pieces[i]
		piece.get_child(0).hide()
		kit.begin()
		for row in 8:
			for col in 4:
				if row>=3 and row<=5 and col in [1,2]: continue
				var shade=STONE.darkened(.055*((row*7+col+i)%4))
				if row in [0,7]: shade=STEEL
				kit.box(Vector3((col-1.5)*.6,.16+row*.32,0),Vector3(.59,.309,.46),shade)
		kit.box(Vector3(-1.12,1.3,0),Vector3(.16,2.6,.58),STEEL)
		kit.box(Vector3(0,.94,0),Vector3(1.38,.1,.63),STEEL)
		kit.box(Vector3(0,1.92,0),Vector3(1.38,.09,.57),STEEL)
		for side in [-1,1]:
			kit.box(Vector3(0,2.13,side*.244),Vector3(.86,.06,.04),LIGHT)
			kit.box(Vector3(-1.12,.62,side*.3),Vector3(.17,.24,.03),GOLD)
		piece.add_child(f.body(kit.finish()))

static func gallery(kit):
	kit.begin()
	for x in 12:
		for z in 4:
			kit.box(Vector3((x-5.5)*.76,H-.1,-3.04+z*.70),Vector3(.752,.20,.69),Color("536371").lightened(.04*((x+z)%3)))
	kit.box(Vector3(0,H-.18,-.56),Vector3(9.3,.28,.16),STEEL)
	for side in [-1,1]:
		kit.box(Vector3(side*.48,H*.5,-.35),Vector3(.09,H+.55,.09),GOLD)
		kit.box(Vector3(side*2.7,H-.18,-.46),Vector3(3.2,.056,.055),LIGHT)
		for j in 4:
			var rows=SIDE[j]
			for r in rows:
				kit.box(Vector3(side*4.56,H+.17+r*.34,-3.06+j*.69),Vector3(.45,.33,.68),STONE.darkened(.08*r))
	for i in 9: kit.box(Vector3(0,.22+i*.29,-.35),Vector3(.95,.075,.09),STEEL)
	for col in 16:
		var rows=ROWS[col]
		for row in rows:
			var shade=STONE.darkened(.06*((row+col)%4)) if row!=0 else STEEL
			kit.box(Vector3((col-7.5)*.59,H+.17+row*.34,-3.54),Vector3(.58,.33,.42),shade)
	for x in [-3.54,3.54]:
		kit.box(Vector3(x,H+1.6,-3.54),Vector3(1.5,.15,.46),STEEL)
		kit.box(Vector3(x,H+1.61,-3.29),Vector3(.86,.05,.05),LIGHT)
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
