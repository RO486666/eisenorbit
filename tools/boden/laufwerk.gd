extends RefCounted

var node
var phase=[0.0,0.0]
var last
var broken=false
const N=56

func update(v):
	var pose=v.hull.global_transform
	if node==null:
		node=MultiMeshInstance3D.new()
		v.field.kit.begin()
		v.field.kit.box(Vector3.ZERO,Vector3(1,.125,.23),Color("333c46"))
		v.field.kit.box(Vector3(0,-.071,0),Vector3(.96,.04,.055),Color("8b9296"))
		node.multimesh=v.field.batch(v.field.kit.finish(),N*2)
		v.hull.add_child(node)
	elif last==pose and broken==v.track: return
	var length=10.4+TAU*.54
	for i in 2:
		var x=-1.72 if i==0 else 1.72
		var base=Vector3(x,0,0)
		if last!=null and not v.track:
			phase[i]=fposmod(phase[i]-(pose*base-last*base).dot(pose.basis.z),length)
		for j in N:
			var s=fposmod(j*length/N+phase[i],length)
			var pos=Vector3(x,.08,s-2.6)
			var angle=0.0
			if s>10.4+PI*.54:
				angle=PI+(s-10.4-PI*.54)/.54
				pos=Vector3(x,.62-.54*cos(angle),-2.6+.54*sin(angle))
			elif s>5.2+PI*.54:
				angle=PI
				pos=Vector3(x,1.16,2.6-(s-5.2-PI*.54))
			elif s>5.2:
				angle=(s-5.2)/.54
				pos=Vector3(x,.62-.54*cos(angle),2.6+.54*sin(angle))
			if v.track and i==0 and pos.z>1.8:
				pos.x-=.55+(pos.z-1.8)*.62
				pos.y=.12+.08*sin(j)
				pos.z=1.8+(j%15)*.22
				angle=.12*j
			node.multimesh.set_instance_transform(i*N+j,Transform3D(Basis(Vector3.RIGHT,-angle),pos))
	last=pose
	broken=v.track
