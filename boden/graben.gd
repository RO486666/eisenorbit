extends RefCounted
## Gräben sind Löcher im Boden, keine Mauern: Der Boden wird dort ausgeschnitten, darin steht ein eigenes Erdgitter
## mit Wall, Wänden und Laufbrettern. Wer hineingeht, steht wirklich tiefer.
## Die Linie selbst ist die Kante zum Feind, die Mitte des Grabens liegt einen Meter dahinter (wie gefecht.gd, post).

const DEPTH=.92
const HALF=.78
## Höhe des Erdwalls am Rand
const BERM=.20
const MID=1.0
const TILE=6.0
const CELL=.2
const MASK=1024
## Ab hier ist der Boden offen, das Gitter reicht etwas weiter und verdeckt den Schnitt.
const CUT=.34
const EDGE=1.15
## Haltung im Graben: zum Schießen ganz aufrecht, sonst geduckt (siehe ducken.gd, stance)
const TALL=1.4

var f
var digs={}
var cells={}
var tiles={}
var skins=[]
var image
var texture
var reach=0.0
var skin

func setup(field): f=field

func key(p): return Vector2i(roundi(p.x*4),roundi(p.z*4))

func tiles_of(d):
	var out={}
	for p in [d.a,d.b,(d.a+d.b)*.5]:
		for x in [-1,1]:
			for z in [-1,1]: out[Vector2i(floori((p.x+x*(HALF+EDGE))/TILE),floori((p.z+z*(HALF+EDGE))/TILE))]=true
	return out.keys()

func dig(piece,part):
	# part: 0 bis 1, so weit ist das Stück ausgehoben. Nur ein spürbarer Fortschritt baut das Gitter neu.
	var step=roundf(part*5)/5
	var id=key(piece.position)
	if digs.has(id) and digs[id].part==step: return
	var along=piece.basis.x.normalized()*1.2*piece.scale.x
	var mid=piece.position+piece.basis.z.normalized()*MID
	var d={"a":mid-along,"b":mid+along,"part":step}
	if step<=0: digs.erase(id)
	else: digs[id]=d
	for tile in tiles_of(d):
		if not cells.has(tile): cells[tile]={}
		if step<=0: cells[tile].erase(id)
		else: cells[tile][id]=d
		rebuild(tile)
	cut(d)

func span(d,x,z):
	# Abstand zur Mittellinie eines Stücks
	var ax=d.a.x
	var az=d.a.z
	var dx=d.b.x-ax
	var dz=d.b.z-az
	var t=clampf(((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz),0,1)
	return Vector2(x-ax-dx*t,z-az-dz*t).length()-HALF

func probe(list,x,z):
	# Abstand zum Rand (innen negativ) und wie tief dort gegraben ist
	var near=9.0
	var part=0.0
	for d in list:
		var s=span(d,x,z)
		if s<near-.05 or s<0: part=maxf(part if near<0 else 0.0,d.part)
		near=minf(near,s)
	return Vector2(near,part)

func shape(q):
	var deep=DEPTH*q.y*(1-smoothstep(-.30,.02,q.x))
	var hill=BERM*q.y*smoothstep(-.02,.22,q.x)*(1-smoothstep(.34,EDGE-.1,q.x))
	return hill-deep

func depth(p):
	# So tief steht jemand an dieser Stelle.
	if digs.is_empty(): return 0.0
	var list=cells.get(Vector2i(floori(p.x/TILE),floori(p.z/TILE)))
	if list==null or list.is_empty(): return 0.0
	return -shape(probe(list.values(),p.x,p.z))

func near(p,r):
	# Panzer stellen sich nicht von selbst auf einen Graben.
	for d in digs.values(): if span(d,p.x,p.z)<r-HALF: return true
	return false

func garrison(s,index):
	# Ein Trupp steht von Anfang an im Graben.
	var n=s.ids.size()
	for i in n:
		var t=(i+.5)/n
		s.posts[i]={"goal":f.post(index,t),"idx":index,"anchor":t,"gap":1.25}
		s.members[i]=s.posts[i].goal
	s.pos=f.post(index,.5)
	s.goal=s.pos
	var out=f.lines[index].curve.sample_baked(f.lines[index].curve.get_baked_length()*.5)-s.pos
	s.yaw=atan2(-out.x,-out.z)

func sink(person,p,dt):
	# Hinein und heraus geht es in einem Schritt, nicht im Sprung.
	if digs.is_empty() and not person.has("sink"): return 0.0
	var goal=depth(p)
	person.sink=move_toward(person.get("sink",goal),goal,dt*3.2)
	if absf(goal)<.01 and absf(person.sink)<.01: person.erase("sink")
	return person.get("sink",0.0)

func inside(person): return person.get("sink",0.0)>.5

func rebuild(tile):
	if DisplayServer.get_name()=="headless" and not f.has_meta("graben_pruefen"): return
	var list=cells[tile].values()
	if not tiles.has(tile):
		var node=MeshInstance3D.new()
		node.material_override=coat()
		f.add_child(node)
		tiles[tile]=node
	if list.is_empty():
		tiles[tile].mesh=null
		return
	var n=int(TILE/CELL)
	var w=n+1
	var spots=[]
	var heights=PackedFloat32Array()
	# Ein Rand mehr, damit die Normalen über die Kachelgrenze passen.
	for j in range(-1,w+1):
		for i in range(-1,w+1):
			var q=probe(list,tile.x*TILE+i*CELL,tile.y*TILE+j*CELL)
			spots.append(q)
			# Ganz außen taucht das Gitter unter den Boden, sonst flimmert die Kante.
			heights.append(shape(q)-.05*smoothstep(EDGE-.3,EDGE,q.x))
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in w:
		for i in w:
			var at=(j+1)*(w+2)+i+1
			tool.set_normal(Vector3(heights[at-1]-heights[at+1],2*CELL,heights[at-w-2]-heights[at+w+2]).normalized())
			tool.set_uv(Vector2(spots[at].x,spots[at].y))
			tool.add_vertex(Vector3(tile.x*TILE+i*CELL,heights[at],tile.y*TILE+j*CELL))
	var any=false
	for j in n:
		for i in n:
			var at=(j+1)*(w+2)+i+1
			if minf(minf(spots[at].x,spots[at+1].x),minf(spots[at+w+2].x,spots[at+w+3].x))>EDGE: continue
			any=true
			var v=j*w+i
			for k in [v,v+1,v+w,v+1,v+w+1,v+w]: tool.add_index(k)
	tiles[tile].mesh=tool.commit() if any else null

func coat():
	if skin!=null: return skin
	skin=ShaderMaterial.new()
	skin.shader=preload("res://boden/graben.gdshader")
	for name in ["flecken","karg1","karg2"]: skin.set_shader_parameter(name,f.planet.skin.get_shader_parameter(name))
	return skin

func cover(mat):
	# Alles, was auf dem Boden liegt, bekommt das gleiche Loch.
	skins.append(mat)
	if texture!=null: hand(mat)

func hand(mat):
	mat.set_shader_parameter("graben",texture)
	mat.set_shader_parameter("graben_weit",reach)

func cut(d):
	if DisplayServer.get_name()=="headless": return
	if image==null:
		reach=f.PLAY_RADIUS+12
		image=Image.create_empty(MASK,MASK,false,Image.FORMAT_R8)
		image.fill(Color.WHITE)
		texture=ImageTexture.create_from_image(image)
		cover(f.planet.skin)
		for mat in skins: hand(mat)
	# Im Bild steht der Abstand zum Loch, so bleibt die Kante auch mit wenigen Punkten scharf.
	var size=2*reach/MASK
	var far=HALF+2.5
	var x0=clampi(int((minf(d.a.x,d.b.x)-far+reach)/size),0,MASK-1)
	var x1=clampi(int((maxf(d.a.x,d.b.x)+far+reach)/size)+1,0,MASK-1)
	var z0=clampi(int((minf(d.a.z,d.b.z)-far+reach)/size),0,MASK-1)
	var z1=clampi(int((maxf(d.a.z,d.b.z)+far+reach)/size)+1,0,MASK-1)
	for j in range(z0,z1+1):
		for i in range(x0,x1+1):
			var x=(i+.5)*size-reach
			var z=(j+.5)*size-reach
			var list=cells.get(Vector2i(floori(x/TILE),floori(z/TILE)),{})
			var near=probe(list.values(),x,z).x if not list.is_empty() else 9.0
			image.set_pixel(i,j,Color(clampf(.5+(near-CUT)/5.0,0,1),0,0))
	texture.update(image)

func lining(part,wide):
	# Bohlen an den Wänden und Bretter am Boden
	f.kit.begin()
	for i in 5:
		var x=(i-2)*.49
		for side in [-1,1]:
			var h=.74+.07*((i*7+(2 if side>0 else 0))%3)
			f.kit.box(Vector3(x,-DEPTH+h*.5,MID+side*(HALF-.17)),Vector3(.44,h,.05),Color("5b4733") if (i+side)%2 else Color("4d3c2b"),Vector3(side*.10,0,0))
	for side in [-1,1]:
		f.kit.box(Vector3(0,-DEPTH+.60,MID+side*(HALF-.22)),Vector3(2.42,.09,.06),Color("3c3026"))
	for i in 6: f.kit.box(Vector3(-1.02+i*.41,-DEPTH+.05,MID),Vector3(.33,.05,.86),Color("6a563e") if i%2 else Color("5c4a35"))
	var node=f.body(f.kit.finish())
	part.add_child(node)
	part.set_meta("lining",node)

func ruin(piece):
	# Ein schwerer Treffer verschüttet das Stück, zurück bleibt eine flache Mulde.
	if piece.has_meta("lining"): piece.get_meta("lining").hide()
	dig(piece,.4)
