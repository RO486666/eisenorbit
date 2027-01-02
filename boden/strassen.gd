extends RefCounted
## Straßen und Plätze: geschwungene Bänder mit weichem Rand, runde Kreuzungen, Kies an der Seite, Erde unter den Häusern.
## Drei Lagen übereinander (Erde, Kies, Asphalt) in fester Reihenfolge, darum überlappt nichts und nichts flimmert.

const HALF=3.0
const LANE=1.9
var grid=300
const FAR=24.0
var ways=[]
## Die Oberflächen der Straßen, der Befall färbt sie mit ein
var skins=[]
var near=PackedFloat32Array()
var side_near=PackedFloat32Array()

func plan(front):
	grid=300+int(front.more)*2
	ways=front.links.map(func(e): return bend(e[0],e[1],front.plan.has("wurf")))
	near=field(ways)

func bend(a,b,wild):
	# An beiden Enden gerade, dazwischen ein Bogen oder ein Schwung. Derselbe Ort ergibt immer denselben Weg.
	var long=a.distance_to(b)
	var n=maxi(2,ceili(long/3.0))
	var side=a.direction_to(b).cross(Vector3.UP)
	var luck=absi(hash(Vector2i(roundi(a.x*3+b.x),roundi(a.z*3+b.z))))
	var wide=clampf(long*.085,0,7.0)*(1 if luck%2 else -1) if wild and long>34 else 0.0
	var out=PackedVector3Array()
	for i in n+1:
		var t=float(i)/n
		var off=pow(sin(PI*t),2)*wide
		if luck%5<3: off*=sin(TAU*t)*1.25
		out.append(a.lerp(b,t)+side*off)
	return out

func field(paths):
	# Abstand zum nächsten Weg für jeden Meter der Karte, damit niemand lange rechnen muss.
	var out=PackedFloat32Array()
	out.resize(grid*grid)
	out.fill(FAR)
	for path in paths:
		var i=0
		while i<path.size()-1:
			var j=mini(i+2,path.size()-1)
			var a=Vector2(path[i].x,path[i].z)
			var b=Vector2(path[j].x,path[j].z)
			var way=b-a
			var l=maxf(.0001,way.length_squared())
			for z in range(maxi(0,floori(minf(a.y,b.y)-12)+grid/2),mini(grid,ceili(maxf(a.y,b.y)+13)+grid/2)):
				for x in range(maxi(0,floori(minf(a.x,b.x)-12)+grid/2),mini(grid,ceili(maxf(a.x,b.x)+13)+grid/2)):
					var p=Vector2(x-grid/2,z-grid/2)
					var d=p.distance_to(a+way*clampf((p-a).dot(way)/l,0,1))
					var k=z*grid+x
					if d<out[k]: out[k]=d
			i=j
	return out

func look(table,p):
	var x=p.x+grid/2
	var z=p.z+grid/2
	if x<0 or z<0 or x>=grid-1 or z>=grid-1: return FAR
	var i=int(x)
	var j=int(z)
	var k=j*grid+i
	return lerpf(lerpf(table[k],table[k+1],x-i),lerpf(table[k+grid],table[k+grid+1],x-i),z-j)

func road(p): return look(near,p)
func lane(p): return look(side_near,p) if not side_near.is_empty() else FAR

# ---- Bänder ----

func ribbon(tool,path,half,reach,ends,clear):
	# UV: quer in Metern und längs in Metern. UV2: halbe Breite, Sichtbarkeit der Linien. Farbe R: Deckkraft.
	var along=0.0
	var total=0.0
	for i in path.size()-1: total+=path[i].distance_to(path[i+1])
	var rows=[]
	for i in path.size():
		var dir=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var side=dir.cross(Vector3.UP)
		if i>0: along+=path[i].distance_to(path[i-1])
		var show=1.0
		if ends[0]>0: show=minf(show,along/ends[0])
		if ends[1]>0: show=minf(show,(total-along)/ends[1])
		var line=clampf((minf(along-clear[0],total-along-clear[1]))/5.0,0,1)
		rows.append([path[i],side,along,show,line])
	var steps=[-1.0,-.33,.33,1.0]
	for i in rows.size()-1:
		for k in 3:
			for c in [[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]:
				var r=rows[i+c[0]]
				var q=steps[k+c[1]]*(half+reach)
				point(tool,r[0]+r[1]*q,q,r[2],half,r[4],r[3])

func point(tool,p,lat,along,half,line,show):
	tool.set_normal(Vector3.UP)
	tool.set_uv(Vector2(lat,along))
	tool.set_uv2(Vector2(half,line))
	tool.set_color(Color(show,0,0,1))
	tool.add_vertex(Vector3(p.x,0,p.z))

func disc(tool,center,radius,half,reach):
	for i in 28:
		var a=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/28)
		var b=Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/28)
		var inner=radius-half
		for v in [[Vector3.ZERO,0.0],[b*inner,0.0],[a*inner,0.0]]: point(tool,center+v[0],v[1],0,half,0,1)
		for v in [[a*inner,0.0],[b*inner,0.0],[b*(radius+reach),half+reach],[a*inner,0.0],[b*(radius+reach),half+reach],[a*(radius+reach),half+reach]]:
			point(tool,center+v[0],v[1],0,half,0,1)

func corners(tool,node,dirs,half,reach):
	# Zwischen zwei Straßen wird die Ecke ausgerundet, damit man abbiegen kann.
	dirs.sort_custom(func(a,b): return atan2(a.z,a.x)<atan2(b.z,b.x))
	for i in dirs.size():
		var u=dirs[i]
		var v=dirs[(i+1)%dirs.size()]
		var turn=fposmod(atan2(v.z,v.x)-atan2(u.z,u.x),TAU)
		if turn<.3 or turn>2.75 or dirs.size()<2: continue
		var corner=node+(u+v)*(half/sin(turn))
		var long=clampf(7.0*(PI-turn)/PI+2.0,2,8)
		var a=corner+u*long
		var b=corner+v*long
		var heart=node+(u+v).normalized()*maxf(0,node.distance_to(corner)-half*.5)
		var last=a
		for k in range(1,9):
			var t=k/8.0
			var p=a.lerp(corner,t).lerp(corner.lerp(b,t),t)
			var out=(p-heart).normalized()*reach
			var was=(last-heart).normalized()*reach
			point(tool,heart,0,0,half,0,1)
			point(tool,last,half,0,half,0,1)
			point(tool,p,half,0,half,0,1)
			for c in [[last,half],[last+was,half+reach],[p+out,half+reach],[last,half],[p+out,half+reach],[p,half]]: point(tool,c[0],c[1],0,half,0,1)
			last=p

func layer(f,parts,mat,high):
	# Je Straße ein eigenes Netz, dann reicht das Licht der Lampen überallhin.
	for make in parts:
		var tool=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		make.call(tool)
		var node=f.body(tool.commit())
		node.material_override=mat
		node.position.y=high
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(node)

func build(f):
	var front=f.front
	side_near=field(front.lanes.map(func(e): return PackedVector3Array([e[0],e[1]])))
	if DisplayServer.get_name()=="headless": return
	var noise=ImageTexture.create_from_image(f.soil)
	var spots={}
	for w in ways:
		for k in 2:
			var at=w[0] if k==0 else w[-1]
			var key=Vector2i(roundi(at.x),roundi(at.z))
			if not spots.has(key): spots[key]={"at":at,"dirs":[]}
			var next=w[3] if k==0 else w[-4]
			if w.size()<5: next=w[1] if k==0 else w[-2]
			spots[key].dirs.append(at.direction_to(next))
	for e in front.lanes:
		var key=Vector2i(roundi(e[0].x),roundi(e[0].z))
		if spots.has(key): spots[key].dirs.append(e[0].direction_to(e[1]))
	var gate=ways[0][0]
	for w in ways: if w[0].distance_to(f.headquarters.position)<gate.distance_to(f.headquarters.position): gate=w[0]
	for shape in [[1.7,1.6,-11,.028,preload("res://boden/kies.gdshader")],[0.0,.7,-10,.034,preload("res://boden/asphalt.gdshader")]]:
		var mat=ShaderMaterial.new()
		mat.shader=shape[4]
		mat.render_priority=shape[2]
		mat.set_shader_parameter("noise",noise)
		f.planet.paint(mat)
		skins.append(mat)
		var parts=[]
		var more=shape[0]
		var reach=shape[1]
		for w in ways:
			var open=[7.0 if w[0]==gate else 0.0,0.0]
			parts.append(func(tool): ribbon(tool,w,HALF+more,reach,open,[13.0 if open[0]==0 else 3.0,13.0]))
		for e in front.lanes:
			var path=PackedVector3Array()
			for i in 11: path.append(e[0].lerp(e[1]+e[0].direction_to(e[1])*2,i/10.0))
			parts.append(func(tool): ribbon(tool,path,LANE+more*.7,reach,[0.0,9.0],[13.0,7.0]))
		for spot in spots.values():
			if spot.at==gate: continue
			parts.append(func(tool):
				disc(tool,spot.at,(11.5 if spot.at.distance_to(front.factory)<2 else 6.2)+more,HALF+more,reach)
				corners(tool,spot.at,spot.dirs,HALF+more,reach))
		f.trenches.cover(mat)
		layer(f,parts,mat,shape[3])
	earth(f,noise)

func earth(f,noise):
	# Festgetretene Erde, wo gewohnt, gelandet und gearbeitet wird.
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/erdfleck.gdshader")
	f.trenches.cover(mat)
	mat.render_priority=-12
	mat.set_shader_parameter("noise",noise)
	f.planet.paint(mat)
	var spots=[[f.headquarters.position+Vector3(2,0,0),30.0,1.0],[f.front.factory,31.0,.95]]
	for t in f.front.towns: spots.append([t,19.0,.75])
	for b in f.buildings: spots.append([b.center,10.5,.9])
	for s in spots:
		layer(f,[func(tool):
			for c in [[-1,-1],[1,-1],[1,1],[-1,-1],[1,1],[-1,1]]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(c[0],c[1]))
				tool.set_color(Color(s[2],0,0,1))
				tool.add_vertex(s[0]*Vector3(1,0,1)+Vector3(c[0],0,c[1])*s[1])],mat,.022)
