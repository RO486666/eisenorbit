extends RefCounted
## Liegen gebliebene Schwebewagen: Limousine, Pritsche und Kastenwagen. Alle passen in dieselbe Deckung.

const PAINT=[Color("5f7f90"),Color("8f7b58"),Color("6f5a52"),Color("b3b6ae"),Color("4c6a55"),Color("55627a")]
const DARK=Color("222b34")
const GLASS=Color("18242c")
const STEEL=Color("4a5661")
const RUST=Color("7c5340")
const LAMP=Color(1,.72,.35,.3)
const PAD=Color(.45,.92,1,.3)

static func build(kit,turn):
	var c=PAINT[turn%PAINT.size()]
	var tilt=Vector3(.02,0,.05 if turn%2 else -.05)
	# Rahmen mit vier Schwebetellern, einer davon ist abgerissen.
	kit.box(Vector3(0,.34,0),Vector3(1.55,.18,4.1),DARK,tilt)
	for i in 4:
		var x=-.86 if i%2 else .86
		var z=-1.4 if i<2 else 1.42
		if i==turn%4:
			kit.tube(Vector3(x*1.08,.1,z+.25),.43,.14,STEEL,Vector3(.16,0,.1),.8,10)
			continue
		kit.tube(Vector3(x,.24,z),.45,.26,DARK,Vector3.ZERO,.78,10)
		kit.tube(Vector3(x,.12,z),.3,.05,PAD if i==(turn+1)%4 else STEEL,Vector3.ZERO,1.0,10)
	match turn%3:
		0: saloon(kit,c,tilt)
		1: pickup(kit,c,tilt)
		2: van(kit,c,tilt)
	for x in [-.62,.62]:
		kit.box(Vector3(x,.62,-2.2),Vector3(.34,.12,.06),LAMP if x>0 else DARK,tilt)
		kit.box(Vector3(x,.66,2.2),Vector3(.3,.1,.06),Color("7a2018"),tilt)
	# Rostflecken und ein loses Blech
	kit.box(Vector3(-.97,.6,.5),Vector3(.03,.26,.7),RUST,tilt)
	kit.box(Vector3(.97,.55,-1.1),Vector3(.03,.2,.5),RUST,tilt)

static func saloon(kit,c,tilt):
	kit.box(Vector3(0,.6,0),Vector3(1.9,.36,4.3),c,tilt)
	kit.box(Vector3(0,.81,-1.5),Vector3(1.66,.12,1.25),c.darkened(.12),tilt+Vector3(.16,0,0))
	kit.box(Vector3(0,.82,1.75),Vector3(1.66,.12,.8),c.darkened(.12),tilt)
	kit.box(Vector3(0,1.0,.3),Vector3(1.5,.36,1.7),GLASS,tilt)
	kit.box(Vector3(0,1.02,-.66),Vector3(1.44,.05,.62),GLASS,Vector3(.72,0,tilt.z))
	kit.box(Vector3(0,1.02,1.27),Vector3(1.44,.05,.56),GLASS,Vector3(-.72,0,tilt.z))
	kit.box(Vector3(0,1.2,.3),Vector3(1.42,.07,1.5),c,tilt)
	for x in [-.76,.76]:
		for z in [-.5,.32,1.1]: kit.box(Vector3(x,1.0,z),Vector3(.05,.38,.08),c,tilt)

static func pickup(kit,c,tilt):
	kit.box(Vector3(0,.6,0),Vector3(1.9,.34,4.3),c.darkened(.1),tilt)
	kit.box(Vector3(0,.84,-1.7),Vector3(1.7,.2,.8),c,tilt)
	kit.box(Vector3(0,1.06,-.72),Vector3(1.68,.6,1.15),c,tilt)
	kit.box(Vector3(0,1.14,-1.31),Vector3(1.44,.34,.06),GLASS,tilt)
	for x in [-.85,.85]:
		kit.box(Vector3(x,1.14,-.72),Vector3(.05,.32,.8),GLASS,tilt)
		kit.box(Vector3(x*1.04,.94,1.05),Vector3(.09,.36,2.2),c,tilt)
	kit.box(Vector3(0,.92,2.12),Vector3(1.7,.32,.08),c.darkened(.2),tilt+Vector3(.25,0,0))
	kit.box(Vector3(-.3,1.0,.7),Vector3(.8,.42,.8),Color("736848"),Vector3(0,.3,0))
	kit.tube(Vector3(.45,1.0,1.4),.26,.55,Color("9d5940"),Vector3(0,0,.2),1.0,9)

static func van(kit,c,tilt):
	kit.box(Vector3(0,.58,0),Vector3(1.9,.34,4.3),DARK,tilt)
	kit.box(Vector3(0,1.08,.45),Vector3(1.86,.84,3.2),c,tilt)
	kit.box(Vector3(0,.95,-1.55),Vector3(1.8,.5,1.0),c,tilt)
	kit.box(Vector3(0,1.24,-1.3),Vector3(1.6,.05,.78),GLASS,Vector3(.66,0,tilt.z))
	kit.box(Vector3(0,1.53,.45),Vector3(1.6,.08,2.9),c.darkened(.2),tilt)
	for x in [-.945,.945]:
		kit.box(Vector3(x,1.2,-.72),Vector3(.04,.34,.6),GLASS,tilt)
		kit.box(Vector3(x,1.12,.9),Vector3(.03,.22,1.9),Color("d9d6c8"),tilt)
	kit.box(Vector3(.45,1.1,2.1),Vector3(.86,.78,.06),c.darkened(.3),Vector3(0,-.7,0))
