extends RefCounted
## Örtliche Zerstörung: nur das getroffene Stück einer Mauer bricht.
## Brocken fliegen mit Schwung und Gewicht, prallen ab und bleiben liegen.

const COUNT=320
const SAND=Color("8d7a58")
const STONE=Color("85857f")
const STEEL=Color("4b5661")
var f
var multi
var chunks=[]
var next=0
var rng=RandomNumberGenerator.new()

func setup(field):
	f=field
	var mesh=BoxMesh.new()
	mesh.size=Vector3.ONE
	var material=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.roughness=1
	mesh.material=material
	var node=f.wucht.pool(mesh,COUNT)
	multi=node.multimesh
	chunks.resize(COUNT)

func throw(p,direction,color,count,size=.3,force=5.0):
	if multi==null: return
	for i in count:
		var q={"p":p+Vector3(rng.randf_range(-.8,.8),rng.randf_range(.1,.9),rng.randf_range(-.8,.8)),
			"v":direction*force*rng.randf_range(.4,1.2)+Vector3(rng.randf_range(-2,2),rng.randf_range(2,6),rng.randf_range(-2,2)),
			"r":Vector3(rng.randf()*6,rng.randf()*6,rng.randf()*6),"w":Vector3(rng.randf_range(-9,9),rng.randf_range(-4,4),rng.randf_range(-9,9)),
			"s":Vector3(rng.randf_range(.5,1.4),rng.randf_range(.4,.8),rng.randf_range(.5,1.1))*size}
		chunks[next]=q
		multi.set_instance_color(next,color.darkened(rng.randf()*.35))
		next=(next+1)%COUNT

func tick(dt):
	if multi==null: return
	for i in COUNT:
		var q=chunks[i]
		if q==null: continue
		q.v.y-=14*dt
		q.p+=q.v*dt
		q.r+=q.w*dt
		var ground=q.s.y*.5
		if q.p.y<ground:
			q.p.y=ground
			if absf(q.v.y)<1.4:
				# Liegt ruhig und kostet ab jetzt keine Rechenzeit mehr.
				q.r=Vector3(0,q.r.y,0)
				chunks[i]=null
			else:
				q.v=Vector3(q.v.x*.5,-q.v.y*.32,q.v.z*.5)
				q.w*=.45
		multi.set_instance_transform(i,Transform3D(Basis.from_euler(q.r).scaled_local(q.s),q.p))

static func index_at(line,p):
	var best=INF
	var found=0
	for i in line.pieces.size():
		var d=line.pieces[i].position.distance_squared_to(p)
		if d<best:
			best=d
			found=i
	return found

static func gone(line,i):
	return line.has("state") and line.state[i]<=0

func standing(line,p):
	return not line.broken and not gone(line,index_at(line,p))

func half(line,p):
	return line.has("state") and line.state[index_at(line,p)]<line.hp*.55

func weak(line):
	# Ein Haus hält, solange die Hälfte der Wand steht.
	if line.broken: return true
	if not line.has("state"): return false
	return line.state.filter(func(v): return v<=0).size()*2>=line.state.size()

func walls(hit,damage,only_line=null):
	var opened=false
	for idx in f.lines.size():
		var line=f.lines[idx]
		if only_line!=null and line!=only_line: continue
		if line.broken or (line.deep and damage<95): continue
		var ground=Vector3(hit.x,0,hit.z)
		if line.curve.get_closest_point(ground).distance_to(ground)>3.5: continue
		var house=line.get("house",false)
		if house: f.front.defense.alarm(f,hit)
		if not line.has("state"):
			line.state=[]
			for piece in line.pieces: line.state.append(float(line.hp))
		var changed=false
		for i in line.pieces.size():
			if line.state[i]<=0: continue
			var piece=line.pieces[i]
			var local=piece.to_local(ground)
			# Abstand zum Stück selbst, nicht zur ganzen Mauer.
			var d=Vector2(maxf(0,absf(local.x)-1.2),local.z).length()
			var share=1.0 if d<.9 else clampf(1.45-d*.5,0,1)
			if share<=0: continue
			var before=line.state[i]
			line.state[i]-=damage*share
			var color=f.Ruin.LOOKS[line.get("style",0)].wall.darkened(.45) if house else SAND
			var away=(piece.position-ground).normalized() if piece.position.distance_to(ground)>.1 else Vector3.ZERO
			if line.state[i]>0:
				if before>=line.hp*.55 and line.state[i]<line.hp*.55:
					if house:
						f.houses.damage(line,piece,1)
						f.houses.wound(line,piece,share)
					else:
						piece.scale.y=.62
						piece.rotation.x=rng.randf_range(-.05,.05)
					throw(piece.position+Vector3.UP*.7,away,color,9 if house else 3,.38 if house else .3,4 if house else 3)
				continue
			changed=true
			if line.deep:
				f.trenches.ruin(piece)
				if not f.front.building: f.wucht.puff(piece.position+Vector3.UP*.5,Vector3.UP*2,Color(.36,.28,.2,.6),1.6,.8,2.8,1.4)
				for s in f.squads:
					for key in s.posts:
						if s.posts[key].get("idx",-1)==idx and index_at(line,s.posts[key].goal)==i: s.posts[key].idx=-1
				continue
			piece.scale.y=.13
			piece.rotation.x=.09
			if house: f.houses.damage(line,piece,2)
			if line.has("model"): line.model.hide()
			if not f.front.building:
				throw(piece.position+Vector3.UP*(.9 if house else .3),away,color,9 if house else 6,.46 if house else .34,5)
				if house: throw(piece.position+Vector3.UP,away,STEEL,2,.4,4)
				f.wucht.puff(piece.position+Vector3.UP*.5,Vector3.UP,Color(color,.5),2.2,.8,3.2,1.2)
			for s in f.squads:
				for key in s.posts:
					if s.posts[key].get("idx",-1)==idx and index_at(line,s.posts[key].goal)==i: s.posts[key].idx=-1
		if not changed: continue
		opened=true
		line.broken=line.state.all(func(v): return v<=0)
		if line.broken:
			for s in f.squads:
				if s.line==idx or s.cover==idx:
					s.line=-1
					s.cover=-1
		if not f.front.building: reopen(line)
	if opened:
		f.Ruin.collapse(f)
		if not f.front.building: f.tell("Durchbruch   /   Dort ist jetzt eine Lücke")

func reopen(line):
	# Nur die Felder unter zerstörten Stücken werden frei.
	var old=line.get("route_cells",{}).keys()
	f.roads.unblock(line)
	if line.broken: return
	line.route_cells={}
	for id in old:
		var p=f.roads.world(id)
		if not gone(line,index_at(line,p)): f.roads.block(line,id)
