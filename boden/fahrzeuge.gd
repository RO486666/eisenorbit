extends "res://boden/modelle.gd"
## Kampffahrzeuge nach den Entwürfen der Union. Dominat bekommt dieselben Teile rostig und rot (volk.gd).
## Maße bleiben wie bei den alten Modellen: Ketten bei x ±1.72, Turmring auf 1.8, Mündung bei (0, .62, -5.84).

func slab(p,bottom,top,height,c,rot=Vector3.ZERO,shift=Vector2.ZERO,cut=.18):
	# Gefräste Platte: unten und oben eigene Breite und Tiefe, oben verschoben, Ecken gebrochen.
	var basis=Basis.from_euler(rot)
	var rings=[]
	for k in 2:
		var s=bottom if k==0 else top
		var x=s.x*.5
		var z=s.y*.5
		var e=minf(s.x,s.y)*cut
		var off=Vector3.ZERO if k==0 else Vector3(shift.x,0,shift.y)
		var ring=[]
		for q in [[x,z-e],[x-e,z],[-x+e,z],[-x,z-e],[-x,-z+e],[-x+e,-z],[x-e,-z],[x,-z+e]]:
			ring.append(p+basis*(Vector3(q[0],(k-.5)*height,q[1])+off))
		rings.append(ring)
	var shade=c.srgb_to_linear()
	var tri=func(a,b,d):
		var n=(d-a).cross(b-a).normalized()
		for v in [a,b,d]:
			surface.set_color(shade)
			surface.set_normal(n)
			surface.add_vertex(v)
	for i in 8:
		var j=(i+1)%8
		tri.call(rings[0][i],rings[0][j],rings[1][j])
		tri.call(rings[0][i],rings[1][j],rings[1][i])
	for i in range(1,7):
		tri.call(rings[1][0],rings[1][i],rings[1][i+1])
		tri.call(rings[0][0],rings[0][i+1],rings[0][i])

func rail(p,dir,length,r,rings):
	# Schienenkanone: dunkles Rohr, gefasst von leuchtenden Ringen.
	var y=dir.normalized()
	var x=Vector3.RIGHT
	var rot=Basis(x,y,x.cross(y)).get_euler()
	tube(p+y*length*.5,r,length,DARK,rot,1.0,10)
	for s in [-1,1]: slabline(p+x*s*r*.95,y,length*.94,r*.55,EDGE,rot)
	for i in rings:
		var at=p+y*length*(.24+.62*float(i)/maxf(1,rings-1))
		tube(at,r*1.75,.20,EDGE,rot,1.0,10)
		tube(at+y*.16,r*1.5,.13,LIGHT,rot,1.0,10)
	tube(p+y*(length+.18),r*1.7,.52,WHITE,rot,.9,8)
	tube(p+y*(length+.47),r*1.2,.08,LIGHT,rot,1.0,8)

func slabline(p,y,length,w,c,rot): box(p+y*length*.5,Vector3(w*.5,length,w),c,rot)

func tank():
	begin()
	# Wanne zwischen den Ketten, Keil vorn, Oberdeck mit schrägen Kanten.
	slab(Vector3(0,.95,0),Vector2(2.5,5.6),Vector2(2.6,6.1),.95,DARK)
	slab(Vector3(0,1.02,-3.05),Vector2(2.5,.5),Vector2(2.6,1.3),.78,EDGE,Vector3.ZERO,Vector2(0,.25))
	slab(Vector3(0,1.52,.08),Vector2(4.25,6.3),Vector2(3.5,5.2),.42,WHITE,Vector3.ZERO,Vector2(0,.28),.12)
	slab(Vector3(0,1.76,.55),Vector2(3.3,4.4),Vector2(2.9,3.9),.14,EDGE)
	for s in [-1,1]:
		var x=s*1.72
		for j in 7:
			var z=j*.84-2.52
			tube(Vector3(x+s*.2,.56,z),.40,.30,EDGE,Vector3(0,0,PI/2),1.0,12)
			tube(Vector3(x+s*.37,.56,z),.25,.07,WHITE,Vector3(0,0,PI/2),.9,10)
			tube(Vector3(x+s*.42,.56,z),.09,.06,DARK,Vector3(0,0,PI/2),1.0,6)
		# Schürze aus einzelnen Platten mit Fugen, unten ausgefranst.
		for j in 6:
			var z=j*.98-2.45
			var deep=[.62,.80,.86,.78,.84,.60][j]
			slab(Vector3(x+s*.52,1.42-deep*.5,z),Vector2(.07,.72 if j%2 else .84),Vector2(.11,.93),deep,BLUE if j==2 else WHITE,Vector3(0,0,-s*.05))
			for u in [-.32,.32]: box(Vector3(x+s*.60,1.27,z+u),Vector3(.05,.07,.07),DARK)
		slab(Vector3(x,1.47,-.0),Vector2(1.06,6.35),Vector2(.95,6.0),.13,EDGE,Vector3.ZERO,Vector2.ZERO,.08)
		# Scheinwerfer, Abschlepphaken, Rücklicht
		slab(Vector3(s*1.28,1.42,-3.10),Vector2(.52,.30),Vector2(.44,.24),.24,DARK)
		box(Vector3(s*1.28,1.43,-3.27),Vector3(.36,.11,.05),LIGHT)
		tube(Vector3(s*.72,.92,-3.38),.11,.12,EDGE,Vector3(PI/2,0,0),1.0,8)
		box(Vector3(s*1.5,1.42,3.22),Vector3(.36,.10,.06),Color.ORANGE_RED)
		# Gepäck und Auspuff am Heck
		tube(Vector3(s*.95,1.38,3.28),.19,.50,DARK,Vector3(PI/2,0,0),1.1,8)
		for j in 6: box(Vector3(.72*s,1.85,1.55+j*.17),Vector3(1.05,.06,.09),DARK)
	slab(Vector3(0,1.95,2.72),Vector2(2.3,.62),Vector2(2.1,.52),.34,TAN)
	for x in [-.7,0,.7]: box(Vector3(x,1.97,2.72),Vector3(.09,.38,.66),DARK)
	# Ersatzkettenglieder auf dem Bug, Fahrerluke
	for i in 4: box(Vector3(-.66+i*.44,1.66,-2.35),Vector3(.38,.09,.42),DARK,Vector3(.20,0,0))
	tube(Vector3(-.75,1.80,-1.9),.34,.10,EDGE,Vector3(.10,0,0),.92,10)
	box(Vector3(-.75,1.88,-2.12),Vector3(.34,.09,.05),LIGHT)
	box(Vector3(-.92,1.35,-3.02),Vector3(.34,.30,.34),DARK)
	tube(Vector3(-.92,1.35,-3.46),.07,.72,EDGE,Vector3(PI/2,0,0))
	return finish()

func turret(with_gun=true):
	begin()
	tube(Vector3(0,.02,0),1.55,.26,DARK,Vector3.ZERO,1.0,16)
	# Flacher Keilturm: breite Wangen, schmale Front, langes Heck.
	slab(Vector3(0,.50,.30),Vector2(3.15,3.9),Vector2(2.2,2.9),.78,WHITE,Vector3.ZERO,Vector2(0,.22),.26)
	slab(Vector3(0,.95,.48),Vector2(2.1,2.7),Vector2(1.9,2.4),.12,EDGE,Vector3.ZERO,Vector2.ZERO,.22)
	slab(Vector3(0,.56,-1.72),Vector2(1.05,.95),Vector2(.86,.75),.72,DARK,Vector3.ZERO,Vector2(0,.1))
	for s in [-1,1]:
		slab(Vector3(s*1.06,.50,-1.15),Vector2(.92,1.35),Vector2(.55,1.0),.66,WHITE,Vector3(0,s*.30,0),Vector2(-s*.1,.16),.24)
		slab(Vector3(s*1.53,.50,.35),Vector2(.14,1.75),Vector2(.10,1.45),.50,BLUE,Vector3(0,0,s*.42),Vector2.ZERO,.1)
		slab(Vector3(s*.92,.48,2.18),Vector2(.95,.55),Vector2(.85,.45),.52,DARK)
		# Nebelwerfer
		for i in 3: tube(Vector3(s*(1.38-.03*i),.86,-.55+i*.24),.075,.34,EDGE,Vector3(-.9,0,-s*.5),1.0,7)
		tube(Vector3(s*.95,1.72,1.5),.02,1.6,BLACK,Vector3(.06,0,-s*.05),.5,5)
	# Luken, Kommandantenoptik, Periskope
	for s in [-1,1]:
		tube(Vector3(s*.58,1.06,.55),.43,.14,DARK,Vector3.ZERO,1.0,12)
		tube(Vector3(s*.58,1.15,.55),.37,.09,WHITE,Vector3.ZERO,.9,12)
		for i in 4:
			var a=i*TAU/4+.4
			box(Vector3(s*.58+cos(a)*.44,1.14,.55+sin(a)*.44),Vector3(.13,.12,.10),DARK,Vector3(0,-a,0))
	slab(Vector3(.84,1.28,-.42),Vector2(.48,.56),Vector2(.40,.46),.46,DARK)
	box(Vector3(.84,1.32,-.70),Vector3(.34,.18,.04),LIGHT)
	for j in 4: box(Vector3(0,1.04,1.1+j*.17),Vector3(.9,.05,.09),DARK)
	if with_gun: gun_tube()
	# Bord-MG auf der Luke und koaxiales MG rechts neben dem Rohr
	slab(Vector3(-.84,1.36,-.22),Vector2(.30,.46),Vector2(.24,.38),.34,DARK)
	tube(Vector3(-.84,1.52,-.87),.06,1.13,DARK,Vector3(PI/2,0,0))
	box(Vector3(-1.06,1.46,-.30),Vector3(.20,.24,.34),EDGE)
	box(Vector3(-.84,1.50,-.48),Vector3(.44,.34,.05),WHITE)
	box(Vector3(.5,.63,-1.95),Vector3(.20,.20,.53),DARK)
	tube(Vector3(.5,.63,-2.36),.065,.62,EDGE,Vector3(PI/2,0,0))
	return finish()

func gun_tube():
	slab(Vector3(0,.62,-2.15),Vector2(.66,.9),Vector2(.56,.8),.52,WHITE)
	rail(Vector3(0,.62,-2.4),Vector3.FORWARD,2.9,.15,4)

func transporter():
	begin()
	# Achtrad mit keilförmigem Bug und Panzerkabine
	slab(Vector3(0,1.05,.1),Vector2(2.5,5.9),Vector2(3.1,6.3),.72,DARK)
	slab(Vector3(0,1.82,.62),Vector2(3.35,5.3),Vector2(2.5,4.3),.98,WHITE,Vector3.ZERO,Vector2(0,.22),.10)
	slab(Vector3(0,1.66,-2.45),Vector2(3.2,1.9),Vector2(2.3,.6),.72,WHITE,Vector3.ZERO,Vector2(0,.62),.14)
	slab(Vector3(0,1.10,-3.02),Vector2(2.2,.5),Vector2(3.0,1.2),.56,EDGE,Vector3.ZERO,Vector2(0,.16))
	slab(Vector3(0,2.36,.85),Vector2(2.3,4.0),Vector2(2.0,3.6),.12,EDGE)
	slab(Vector3(0,1.6,3.30),Vector2(2.2,.16),Vector2(1.9,.12),1.25,DARK)
	for s in [-1,1]:
		slab(Vector3(s*1.55,1.85,.3),Vector2(.10,1.2),Vector2(.08,1.0),.66,BLUE,Vector3(0,0,s*.42))
		for j in [-1.25,1.45,2.35]: box(Vector3(s*1.57,1.95,j),Vector3(.07,.15,.62),LIGHT,Vector3(0,0,s*.42))
		box(Vector3(s*.72,1.72,-2.92),Vector3(.62,.17,.10),LIGHT,Vector3(.5,0,0))
		for j in 4:
			var z=-2.15+j*1.45
			tube(Vector3(s*1.62,.60,z),.60,.52,BLACK,Vector3(0,0,PI/2),1.0,16)
			for q in 8: box(Vector3(s*1.62,.60+sin(q*TAU/8)*.58,z+cos(q*TAU/8)*.58),Vector3(.50,.13,.13),DARK,Vector3(-q*TAU/8,0,0))
			tube(Vector3(s*1.90,.60,z),.33,.08,WHITE,Vector3(0,0,PI/2),.85,10)
			tube(Vector3(s*1.95,.60,z),.11,.07,DARK,Vector3(0,0,PI/2),1.0,6)
			slab(Vector3(s*1.68,1.30,z),Vector2(.62,1.34),Vector2(.50,1.05),.14,EDGE)
	tube(Vector3(.9,2.9,2.3),.02,1.5,BLACK,Vector3.ZERO,.5,5)
	return finish()

func turret_apc():
	begin()
	slab(Vector3(0,.72,.05),Vector2(1.55,1.7),Vector2(1.05,1.15),.52,WHITE)
	slab(Vector3(0,.72,-.78),Vector2(.46,.5),Vector2(.40,.4),.34,BLUE)
	for s in [-1,1]: tube(Vector3(s*.13,.74,-1.5),.05,1.5,DARK,Vector3(PI/2,0,0))
	tube(Vector3(0,.74,-2.1),.17,.14,LIGHT,Vector3(PI/2,0,0),1.0,8)
	slab(Vector3(.5,1.10,.05),Vector2(.32,.34),Vector2(.26,.28),.26,DARK)
	box(Vector3(.5,1.12,-.13),Vector3(.2,.1,.03),LIGHT)
	return finish()

func turret_flak():
	begin()
	tube(Vector3(0,.02,0),1.55,.26,DARK,Vector3.ZERO,1.0,16)
	slab(Vector3(0,.66,.25),Vector2(2.5,2.9),Vector2(1.6,2.0),1.05,WHITE,Vector3.ZERO,Vector2(0,.15),.22)
	slab(Vector3(0,1.24,.55),Vector2(1.3,1.4),Vector2(1.1,1.2),.14,EDGE)
	# Radarschirm
	tube(Vector3(0,1.55,1.05),.09,.6,DARK)
	slab(Vector3(0,2.05,1.05),Vector2(1.9,.14),Vector2(1.8,.12),.78,EDGE,Vector3(-.12,0,0))
	for j in 6: box(Vector3(-.70+j*.28,2.05,.96),Vector3(.13,.56,.05),LIGHT,Vector3(-.12,0,0))
	for s in [-1,1]:
		slab(Vector3(s*1.45,.85,.05),Vector2(.66,1.6),Vector2(.50,1.1),.84,BLUE)
		for x in [-.14,.14]: rail(Vector3(s*1.45+x,1.0,-.55),Vector3(0,.30,-1),2.5,.06,4)
	return finish()

func turret_art():
	begin()
	tube(Vector3(0,.02,0),1.62,.26,DARK,Vector3.ZERO,1.0,16)
	slab(Vector3(0,.98,.72),Vector2(3.3,3.9),Vector2(2.7,3.2),1.72,WHITE,Vector3.ZERO,Vector2(0,.12),.12)
	slab(Vector3(0,.90,-1.25),Vector2(2.6,.9),Vector2(1.9,.5),1.2,EDGE,Vector3.ZERO,Vector2(0,.2))
	for s in [-1,1]:
		slab(Vector3(s*1.53,1.02,.95),Vector2(.10,2.2),Vector2(.08,1.9),.82,BLUE,Vector3(0,0,s*.17))
		for j in 4: box(Vector3(s*.9,1.88,.1+j*.5),Vector3(.5,.05,.12),DARK)
	tube(Vector3(-.75,1.92,1.5),.42,.14,DARK,Vector3.ZERO,.9,12)
	tube(Vector3(1.1,2.5,2.1),.02,1.4,BLACK,Vector3.ZERO,.5,5)
	slab(Vector3(0,1.35,-.95),Vector2(.9,1.2),Vector2(.7,.9),.8,DARK,Vector3(-.5,0,0))
	rail(Vector3(0,1.25,-1.0),Vector3(0,.64,-.77),4.9,.22,4)
	return finish()

func turret_flame():
	begin()
	tube(Vector3(0,.02,0),1.55,.26,DARK,Vector3.ZERO,1.0,16)
	slab(Vector3(0,.48,.0),Vector2(3.0,3.1),Vector2(2.0,2.2),.74,WHITE,Vector3.ZERO,Vector2(0,.2),.26)
	slab(Vector3(0,.92,.1),Vector2(1.7,1.9),Vector2(1.4,1.6),.14,EDGE)
	for s in [-1,1]:
		tube(Vector3(s*.72,.86,1.75),.52,2.0,BLUE,Vector3(PI/2,0,0),1.0,12)
		for z in [1.05,1.75,2.45]: tube(Vector3(s*.72,.86,z),.56,.12,DARK,Vector3(PI/2,0,0),1.0,12)
		tube(Vector3(s*.35,.55,-2.3),.13,1.9,DARK,Vector3(PI/2,0,0))
		tube(Vector3(s*.35,.55,-3.2),.20,.34,EDGE,Vector3(PI/2,0,0),1.15,10)
		tube(Vector3(s*.35,.55,-3.40),.13,.06,Color("ffb04a"),Vector3(PI/2,0,0))
		tube(Vector3(s*.62,.95,.5),.07,1.5,EDGE,Vector3(PI/2-.25,0,0))
	return finish()
