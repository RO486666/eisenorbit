extends RefCounted

const NAMES = ["Grasland","Wüste","Eis"]
var number:int
var climate:int
var phase:float
var bend:float
var sites=[]
var ruins=[]
var groves=[]
var hills=[]
var dice=RandomNumberGenerator.new()

func _init(seed_id:int,biome:int):
	number=seed_id
	climate=biome
	dice.seed=number
	phase=dice.randf_range(-PI,PI)
	bend=dice.randf_range(3.0,7.0)
	var a=Vector3(-dice.randf_range(14,19),0,dice.randf_range(14,19))
	var b=Vector3(dice.randf_range(17,23),0,dice.randf_range(7,12))
	sites=[a,b,Vector3.ZERO,-b,-a]
	for i in 7:
		var angle=phase+i*PI/7
		var point=Vector3(cos(angle),0,sin(angle))
		var hill=point*dice.randf_range(44,56)
		var rise=dice.randf_range(3,10)
		var grove=point*dice.randf_range(32,40)
		for signum in [-1,1]:
			hills.append(Vector3(hill.x*signum,rise,hill.z*signum))
			groves.append(grove*signum)
	var anchors=[Vector3(-9,0,9),Vector3(10,0,15),Vector3(-23,0,1),Vector3(1,0,22)]
	for i in [4,3,2][climate]:
		var center=anchors[i]+Vector3(dice.randf_range(-2,2),0,dice.randf_range(-2,2))
		var axis=Vector3.RIGHT.rotated(Vector3.UP,dice.randf_range(-.65,.65))
		var path=PackedVector3Array()
		for j in 5: path.append(center+axis*(j-2)*2.4)
		ruins.append(path)
		var opposite=PackedVector3Array()
		for j in 5: opposite.append(-path[4-j])
		ruins.append(opposite)

func height_at(x,z):
	var r=x*x+z*z
	if r<1444 or r>5200: return 0.0
	var h=0.0
	for hill in hills:
		var d=(hill.x-x)*(hill.x-x)+(hill.z-z)*(hill.z-z)
		if d<256: h+=hill.y*(1-smoothstep(0,256,d))
	return h*smoothstep(1444,2050,r)

func decorate(field):
	var kit=field.kit
	for i in ruins.size():
		field.build(ruins[i],false)
		var pieces=field.lines.back().pieces
		for j in [0,3]:
			kit.begin()
			var stone=Color("858179") if climate!=1 else Color("b78361")
			for k in 3:
				var tall=1+(i/2+j+k+number)%4
				for y in tall:
					kit.box(Vector3((k-1)*.79,1.14+y*.39,0),Vector3(.765,.37,.44),stone.darkened(.07*y))
			pieces[j].add_child(field.body(kit.finish()))
	if climate==1: return
	kit.begin()
	kit.tube(Vector3.UP*.95,.18,1.9,Color("584637"))
	for i in 4:
		kit.tube(Vector3.UP*(1.9+i*.84),1.32-.21*i,2.4,Color("315941") if climate==0 else Color("809a9e"),Vector3.ZERO,.05,8)
	var trees=MultiMeshInstance3D.new()
	field.add_child(trees)
	var transforms=[]
	for center in groves:
		for i in (15 if climate==0 else 4):
			var p=center+Vector3(dice.randf_range(-6,6),0,dice.randf_range(-5,5))
			if p.length()<30 or absf(p.x-bend*sin(p.z*.12))<5: continue
			if p.distance_to(Vector3(-25,0,9))<7 or p.distance_to(Vector3(25,0,-9))<7: continue
			p.y=field.height(p.x,p.z)
			transforms.append(Transform3D(Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3.ONE*dice.randf_range(.55,1.3)),p))
	trees.multimesh=field.batch(kit.finish(),transforms.size())
	for i in transforms.size(): trees.multimesh.set_instance_transform(i,transforms[i])
