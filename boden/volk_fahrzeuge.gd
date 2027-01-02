extends "res://boden/volk_modelle.gd"
## Große Einheiten der Vael und des Schwarms nach den Entwürfen.
## UV trägt die Beinbewegung: x ist der Takt des Beins, y wie stark der Punkt mitgeht.

const WHITE_=Color("dcdccd")
const PANEL=Color("b9beb4")
const JADE=Color("38bda3")
const INK=Color("2b3a3c")
const BEAM=Color(.55,1,.86,.2)
const FLESH=Color("b5657f")
const PLUM=Color("80506f")
const NIGHT=Color("51465e")
const HORN=Color("dccfb2")
const SLIME=Color(.74,1,.36,.2)
var beat=0.0
var near=0.0
var far=0.0

func mark(w): surface.set_uv(Vector2(beat,lerpf(near,far,w)))

func part(m,pos,col,angles=Vector3.ZERO):
	var a=m.get_mesh_arrays()
	var basis=Basis.from_euler(angles)
	var shade=Color(col.srgb_to_linear(),col.a)
	for i in a[Mesh.ARRAY_INDEX]:
		surface.set_color(shade)
		mark(0)
		surface.set_normal(basis*a[Mesh.ARRAY_NORMAL][i])
		surface.add_vertex(pos+basis*a[Mesh.ARRAY_VERTEX][i])

func ball(p,size,c,rot=Vector3.ZERO,sides=10):
	var m=SphereMesh.new()
	m.radius=.5
	m.height=1
	m.radial_segments=sides
	m.rings=maxi(4,sides/2)
	lump(m,p,size,c,Basis.from_euler(rot))

func lump(m,p,size,c,basis):
	var a=m.get_mesh_arrays()
	var shade=Color(c.srgb_to_linear(),c.a)
	for i in a[Mesh.ARRAY_INDEX]:
		var v=a[Mesh.ARRAY_VERTEX][i]
		surface.set_color(shade)
		mark(v.y+.5)
		surface.set_normal((basis*(a[Mesh.ARRAY_NORMAL][i]/size)).normalized())
		surface.add_vertex(p+basis*(v*size))

func aim_basis(dir):
	var y=dir.normalized()
	var x=(Vector3.BACK if absf(y.z)<.9 else Vector3.RIGHT).cross(y).normalized()
	return Basis(x,y,x.cross(y))

func bone(a,b,thick,c,sides=7):
	var m=SphereMesh.new()
	m.radius=.5
	m.height=1
	m.radial_segments=sides
	m.rings=5
	lump(m,(a+b)*.5,Vector3(thick,a.distance_to(b)*1.14,thick),c,aim_basis(b-a))

func spike(a,b,thick,c):
	var m=CylinderMesh.new()
	m.top_radius=.01
	m.bottom_radius=.5
	m.height=1
	m.radial_segments=5
	m.rings=1
	lump(m,(a+b)*.5,Vector3(thick,a.distance_to(b),thick),c,aim_basis(b-a))

func curve(points,thick,c,sharp=false):
	# Gebogenes Horn oder Glied aus mehreren Stücken.
	var n=points.size()-1
	for i in n:
		var t=thick*(1-.7*float(i)/n)
		if sharp and i==n-1: spike(points[i],points[i+1],t,c)
		else: bone(points[i],points[i+1],t,c)

func ring(p,r,thick,c,rot=Vector3.ZERO):
	var m=TorusMesh.new()
	m.inner_radius=r-thick
	m.outer_radius=r
	m.rings=14
	m.ring_segments=5
	part(m,p,c,rot)

# ---- Vael ----

func gleiter(fat=1.0):
	begin()
	ball(Vector3(0,1.25,.2),Vector3(3.0,1.5*fat,5.6),WHITE_,Vector3.ZERO,16)
	ball(Vector3(0,1.15,-2.1),Vector3(1.7,1.0,2.6),WHITE_,Vector3(.12,0,0),12)
	ball(Vector3(0,.85,.1),Vector3(2.5,.8,5.0),INK,Vector3.ZERO,12)
	for i in 3: ball(Vector3(0,1.62+.2*(fat-1)*4,-.9+i*1.15),Vector3(2.9-.2*i,.9*fat,1.5),[WHITE_,PANEL,WHITE_][i],Vector3(-.22,0,0),14)
	for s in [-1,1]:
		ball(Vector3(s*1.18,1.72,.2),Vector3(.55,.5,2.1),JADE,Vector3(0,0,-s*.5),10)
		ball(Vector3(s*.42,1.18,-3.1),Vector3(.26,.2,.34),BEAM,Vector3.ZERO,8)
		for z in [-1.75,1.95]:
			bone(Vector3(s*1.1,1.15,z),Vector3(s*2.0,.72,z),.42,WHITE_)
			ring(Vector3(s*2.05,.62,z),.78,.2,WHITE_)
			ring(Vector3(s*2.05,.60,z),.56,.1,BEAM)
			ball(Vector3(s*2.05,.62,z),Vector3(.4,.3,.4),INK,Vector3.ZERO,8)
		if fat>1:
			for i in 4: ball(Vector3(s*1.5,1.5,-.9+i*.85),Vector3(.18,.34,.34),BEAM,Vector3.ZERO,8)
	return finish()

func traeger(): return gleiter(1.5)

func laeufer():
	begin()
	ball(Vector3(0,2.0,.1),Vector3(2.5,1.1,3.0),WHITE_,Vector3.ZERO,14)
	ball(Vector3(0,1.75,0),Vector3(1.9,.8,2.4),INK,Vector3.ZERO,10)
	ball(Vector3(0,2.0,-1.5),Vector3(.5,.5,.5),BEAM,Vector3.ZERO,10)
	for s in [-1,1]:
		for z in [-1,1]:
			beat=0.0 if s*z>0 else .5
			far=.35
			bone(Vector3(s*1.0,2.1,z*.9),Vector3(s*2.3,2.5,z*1.9),.62,WHITE_)
			ring(Vector3(s*2.3,2.5,z*1.9),.44,.12,BEAM,Vector3(0,0,s*1.1))
			near=.35
			far=1.0
			bone(Vector3(s*2.35,2.5,z*1.95),Vector3(s*2.6,.35,z*2.3),.52,WHITE_)
			bone(Vector3(s*2.44,1.9,z*2.05),Vector3(s*2.66,1.1,z*2.25),.5,JADE)
			near=1.0
			for a in 3: spike(Vector3(s*2.6,.45,z*2.3),Vector3(s*2.6+sin(a*2.1)*.5,.0,z*2.3+cos(a*2.1)*.5),.24,INK)
			near=0.0
			far=0.0
	return finish()

func zinken():
	# Kopf des Schwebepanzers, die Zinken liegen als eigenes Rohr daran.
	begin()
	ball(Vector3(0,.25,.2),Vector3(2.0,.9,2.6),WHITE_,Vector3.ZERO,14)
	ball(Vector3(0,.55,.5),Vector3(1.1,.6,1.7),JADE,Vector3(.1,0,0),12)
	ball(Vector3(0,.5,-.8),Vector3(.5,.24,.4),BEAM,Vector3.ZERO,8)
	return finish()

func zinken_rohr():
	begin()
	for s in [-1,1]: curve([Vector3(s*.45,.5,-.6),Vector3(s*.5,.6,-2.0),Vector3(s*.34,.58,-3.6),Vector3(s*.12,.55,-5.0)],.34,WHITE_,true)
	for i in 4: ring(Vector3(0,.58,-1.5-i*.8),.36-.04*i,.09,BEAM,Vector3(PI/2,0,0))
	return finish()

func stern():
	begin()
	ball(Vector3(0,.15,.4),Vector3(2.1,.8,2.6),WHITE_,Vector3.ZERO,12)
	for s in [-1,1]:
		curve([Vector3(s*.8,.3,.6),Vector3(s*1.75,1.5,.5),Vector3(s*1.75,3.0,.2),Vector3(s*1.0,4.3,-.3)],.62,WHITE_,true)
		curve([Vector3(s*.9,.5,.3),Vector3(s*1.5,1.6,.1),Vector3(s*1.45,2.7,-.1)],.34,JADE)
	ball(Vector3(0,2.5,.2),Vector3(1.7,1.7,1.7),BEAM,Vector3.ZERO,14)
	ring(Vector3(0,2.5,.2),1.35,.1,PANEL,Vector3(.35,0,.2))
	return finish()

func nadeln():
	begin()
	ball(Vector3(0,.15,.3),Vector3(1.9,.8,2.4),JADE,Vector3.ZERO,12)
	for i in 5:
		var x=(i-2)*.42
		var tip=Vector3(x*2.1,2.5-absf(x)*.4,-2.6+absf(x)*.5)
		spike(Vector3(x,.35,.2),tip,.26,WHITE_)
		ball(tip,Vector3(.3,.3,.3),BEAM,Vector3.ZERO,8)
	return finish()

func strahler_kopf():
	begin()
	ball(Vector3(0,.55,.1),Vector3(1.0,.7,1.9),JADE,Vector3.ZERO,10)
	tube(Vector3(0,.68,-1.3),.2,2.2,WHITE_,Vector3(PI/2,0,0),.7,8)
	for i in 3: ring(Vector3(0,.68,-.8-i*.55),.42,.1,BEAM,Vector3(PI/2,0,0))
	return finish()

# ---- Schwarm ----

func bein(s,hip,knee,foot,thick,takt):
	beat=takt
	near=0.0
	far=.35
	bone(hip,knee,thick,FLESH)
	spike(knee+Vector3(0,-.1,0),knee+Vector3(s*.15,thick*1.9,.1),thick*.4,HORN)
	near=.35
	far=1.0
	bone(knee,foot+Vector3.UP*.25,thick*.72,FLESH)
	near=1.0
	for a in 3: spike(foot+Vector3.UP*.3,foot+Vector3(sin(a*.9-.9)*.45+s*.1,0,-.45*cos(a*.9-.9)),thick*.3,HORN)
	near=0.0
	far=0.0

func beine(pairs,span,knee,long):
	for i in pairs:
		for s in [-1,1]:
			var z=lerpf(-long,long,float(i)/maxf(1,pairs-1))
			bein(s,Vector3(s*.7,1.9,z*.55),Vector3(s*span*.62,knee,z*.85),Vector3(s*span,0,z*1.15),.5,.5*float((i+int(s>0))%2)+.12*i)

func reisser():
	begin()
	beine(2,2.5,2.9,1.9)
	ball(Vector3(0,1.9,.5),Vector3(1.8,1.3,3.4),FLESH,Vector3(-.1,0,0),12)
	ball(Vector3(0,2.15,.9),Vector3(1.5,1.0,2.2),PLUM,Vector3(-.1,0,0),10)
	for i in 6: spike(Vector3(0,2.5,-.3+i*.45),Vector3(0,3.3-.05*i,.1+i*.45),.24,HORN)
	return finish()

func reisser_kopf():
	# Sitzt auf Turmhöhe: Oberkörper mit zwei mannshohen Sicheln.
	begin()
	ball(Vector3(0,.4,-.6),Vector3(1.5,1.9,1.4),FLESH,Vector3(.3,0,0),12)
	ball(Vector3(0,1.5,-1.1),Vector3(.9,.8,1.1),PLUM,Vector3(.2,0,0),10)
	for s in [-1,1]:
		curve([Vector3(s*.6,.9,-.7),Vector3(s*1.9,1.9,-.9),Vector3(s*2.3,2.9,-1.5)],.52,FLESH)
		curve([Vector3(s*2.3,3.0,-1.4),Vector3(s*2.35,3.1,-2.4),Vector3(s*2.0,2.0,-3.4),Vector3(s*1.5,.2,-3.7)],.42,HORN,true)
		ball(Vector3(s*.26,1.72,-1.55),Vector3(.17,.15,.14),SLIME,Vector3.ZERO,6)
		spike(Vector3(s*.3,1.8,-.9),Vector3(s*.55,2.5,-.5),.2,HORN)
	return finish()

func reisser_maul():
	begin()
	ball(Vector3(0,1.3,-1.6),Vector3(.5,.34,.4),SLIME,Vector3.ZERO,8)
	for s in [-1,1]: spike(Vector3(s*.3,1.25,-1.5),Vector3(s*.1,1.0,-2.1),.2,NIGHT)
	return finish()

func mutter():
	begin()
	beine(4,2.9,2.7,2.3)
	ball(Vector3(0,2.0,.7),Vector3(2.5,1.7,4.6),FLESH,Vector3(-.08,0,0),14)
	ball(Vector3(0,2.0,-1.9),Vector3(1.3,1.0,1.5),PLUM,Vector3(.15,0,0),10)
	for i in 9: ball(Vector3(sin(i*2.4)*.75,2.75+cos(i*1.7)*.12,.1+i*.28),Vector3(.72,.6,.72),SLIME if i%2==0 else PLUM,Vector3.ZERO,8)
	for s in [-1,1]:
		curve([Vector3(s*.4,1.8,-2.5),Vector3(s*.6,1.6,-3.2),Vector3(s*.15,1.5,-3.7)],.26,NIGHT,true)
		ball(Vector3(s*.3,2.3,-2.5),Vector3(.18,.16,.16),SLIME,Vector3.ZERO,6)
	return finish()

func sack():
	# Werfer auf dem Rücken: aufgeblähte Säcke mit einem Schlund nach oben.
	begin()
	ball(Vector3(0,.7,.5),Vector3(2.1,1.5,2.2),PLUM,Vector3.ZERO,12)
	tube(Vector3(0,1.6,-.5),.72,2.2,FLESH,Vector3(-.75,0,0),.7,10)
	ring(Vector3(0,2.35,-1.25),.66,.2,NIGHT,Vector3(-.75,0,0))
	ball(Vector3(0,2.3,-1.2),Vector3(.85,.85,.85),SLIME,Vector3.ZERO,10)
	for i in 6:
		var a=i*TAU/6
		ball(Vector3(cos(a)*1.0,.8,.5+sin(a)*1.0),Vector3(.7,.8,.7),SLIME if i%2 else FLESH,Vector3.ZERO,8)
	return finish()

func stacheln():
	begin()
	ball(Vector3(0,.5,.2),Vector3(1.8,1.2,2.0),PLUM,Vector3.ZERO,12)
	for i in 9:
		var a=(i%5-2)*.34
		spike(Vector3(sin(a)*.6,.7,.3),Vector3(sin(a)*2.2,2.2+.5*(i/5),-2.0+.9*(i/5)),.26,HORN)
	ball(Vector3(0,.8,-.9),Vector3(.5,.4,.4),SLIME,Vector3.ZERO,8)
	return finish()

func schlund():
	begin()
	ball(Vector3(0,.35,-.5),Vector3(1.6,1.2,2.2),PLUM,Vector3.ZERO,12)
	ring(Vector3(0,.5,-1.6),.72,.24,NIGHT,Vector3(PI/2,0,0))
	ball(Vector3(0,.5,-1.5),Vector3(1.0,1.0,.5),SLIME,Vector3.ZERO,10)
	for i in 8:
		var a=i*TAU/8
		spike(Vector3(cos(a)*.6,.5+sin(a)*.6,-1.65),Vector3(cos(a)*.4,.5+sin(a)*.4,-2.3),.18,HORN)
	return finish()

func wurm():
	# Das Grabwesen richtet sich aus dem Boden auf.
	begin()
	var line=[Vector3(0,-3.5,0),Vector3(0,0,0),Vector3(0,2.6,.35),Vector3(0,5.0,.2),Vector3(0,6.6,-.9),Vector3(0,7.1,-2.5)]
	for i in 5:
		bone(line[i],line[i+1],2.3-.16*i,FLESH,10)
		for k in 7:
			var a=k*TAU/7+i*.4
			var at=line[i].lerp(line[i+1],.5)+Vector3(cos(a),0,sin(a))*(1.0-.07*i)
			spike(at,at+Vector3(cos(a)*.8,.45,sin(a)*.8),.3,HORN)
	ball(Vector3(0,7.0,-2.9),Vector3(1.5,1.5,.8),SLIME,Vector3.ZERO,10)
	for k in 6:
		var a=k*TAU/6
		var out=Vector3(cos(a),sin(a),0)
		curve([Vector3(0,7.0,-2.3)+out*.8,Vector3(0,7.0,-3.4)+out*1.5,Vector3(0,7.0,-4.6)+out*1.2,Vector3(0,7.0,-5.2)+out*.3],.46,NIGHT if k%2 else HORN,true)
	return finish()
