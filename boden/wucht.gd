extends RefCounted
## Spürbare Wirkung: Staub, Mündungsfeuer, Leuchtspur, Erschütterung und Klang.
## Alles liegt in festen Vorräten, damit große Gefechte keine Knoten erzeugen.

const PUFFS=420
const BOLTS=260
const MUZZLES=4
const SILENT=-80.0

var f
var cloud: MultiMeshInstance3D
var puffs=[]
var puff_next=0
var bolt_node: MultiMeshInstance3D
var bolts=[]
var lights=[]
var trauma=0.0
var clock=0.0
var voices=[]
var engines=[]
var clips={}
var last_sound={}
var rng=RandomNumberGenerator.new()

func setup(field):
	f=field
	var quad=QuadMesh.new()
	quad.size=Vector2(2,2)
	var material=ShaderMaterial.new()
	material.shader=preload("res://boden/wolke.gdshader")
	quad.material=material
	cloud=pool(quad,PUFFS)
	for i in PUFFS: puffs.append(null)
	var bar=BoxMesh.new()
	bar.size=Vector3(.055,.055,1)
	var glow=f.color_mat(Color.WHITE)
	glow.vertex_color_use_as_albedo=true
	bar.material=glow
	bolt_node=pool(bar,BOLTS)
	for i in MUZZLES:
		var light=OmniLight3D.new()
		light.light_color=Color("ffb765")
		light.omni_range=13
		light.light_energy=0
		f.add_child(light)
		lights.append(light)
	for i in 18:
		var voice=AudioStreamPlayer3D.new()
		voice.unit_size=22
		voice.max_distance=190
		voice.attenuation_filter_cutoff_hz=6500
		f.add_child(voice)
		voices.append(voice)
	make_clips()

func pool(mesh,count):
	var multi=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_colors=true
	multi.mesh=mesh
	multi.instance_count=count
	multi.custom_aabb=AABB(Vector3(-180,-5,-180),Vector3(360,90,360))
	for i in count:
		multi.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO))
		multi.set_instance_color(i,Color.WHITE)
	var node=MultiMeshInstance3D.new()
	node.multimesh=multi
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(node)
	return node

func puff(pos,velocity,color,life,from,to,drag=1.6,gravity=0.0):
	puffs[puff_next]={"p":pos,"v":velocity,"c":color,"age":0.0,"life":life,"a":from,"b":to,"drag":drag,"g":gravity,"turn":rng.randf_range(-1,1)}
	puff_next=(puff_next+1)%PUFFS

func spray(spread): return Vector3(rng.randf_range(-spread,spread),rng.randf_range(0,spread),rng.randf_range(-spread,spread))

var DUST=Color(.60,.50,.37,.42)
const SMOKE=Color(.20,.19,.185,.62)
const FLAME=Color(1,.62,.18,.95)

func wheel_dust(hull,velocity,spin,dt):
	var force=clampf(absf(velocity)/4.0+absf(spin)*.5,0,1)
	if force<.12 or rng.randf()>dt*14*force: return
	for side in [-1,1]:
		var end=2.7 if velocity>=0 else -2.7
		var p=hull.to_global(Vector3(side*1.75,.25,end))
		puff(p,spray(.5)+Vector3.UP*.35,Color(DUST,.13+.24*force),rng.randf_range(1.1,2.0),.4,1.5+1.1*force,1.2)

func cannon(muzzle,direction,laser=false):
	flash(muzzle+direction,7.0,Color("7feaff") if laser else Color("ffb765"))
	var flame=Color(.5,.95,1,.95) if laser else FLAME
	for i in 5: puff(muzzle+direction*(i*.5),direction*(7-i),flame,.09+.02*i,.35,1.25-.15*i,5)
	if not laser:
		for i in 7: puff(muzzle+direction*(.5+i*.3),direction*rng.randf_range(2,8)+spray(.9),Color(.62,.58,.52,.5),rng.randf_range(.8,1.6),.45,1.9,3.4)
	# Der Druck wirbelt Staub unter dem Rohr auf.
	var ground=Vector3(muzzle.x,.15,muzzle.z)
	for i in 12:
		var ray=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)
		puff(ground+ray*.6,ray*rng.randf_range(2.5,5.5)+Vector3.UP*.4,DUST,rng.randf_range(.8,1.5),.4,1.8,2.6)
	shake(muzzle,.42)
	play("cannon",muzzle,2)

func explosion(p,size=1.0):
	flash(p+Vector3.UP*1.4,9.0*size,Color("ffac51"))
	for i in 9: puff(p+Vector3.UP*.5+spray(.6*size),spray(3.6*size)+Vector3.UP*2*size,FLAME.lerp(Color(1,.34,.08,.95),rng.randf()),rng.randf_range(.18,.42),.5*size,1.9*size,3)
	for i in 11: puff(p+Vector3.UP*.8+spray(.8*size),spray(1.9*size)+Vector3.UP*rng.randf_range(1,3.6)*size,SMOKE,rng.randf_range(1.5,3.3),.7*size,2.9*size,1.5)
	# Erdfontäne
	for i in 14: puff(p+Vector3.UP*.3,spray(3.2*size)+Vector3.UP*rng.randf_range(4,10)*size,Color(.24,.18,.12,.85),rng.randf_range(.7,1.3),.17*size,.52*size,.4,13)
	for i in 12:
		var ray=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)
		puff(p+ray*.7+Vector3.UP*.25,ray*rng.randf_range(4,7)*size,DUST,rng.randf_range(.9,1.9),.6*size,2.2*size,2.5)
	shake(p,.62*size)
	if f.klang!=null: f.klang.thud(.09*size)
	play("blast",p,4*size)

func impact(p,hard=false):
	if hard:
		puff(p,spray(1.2),Color(1,.8,.4,.95),.10,.08,.26,1)
		puff(p,spray(.6),Color(.55,.55,.53,.5),.5,.12,.5,2)
	else:
		puff(p,Vector3.UP*rng.randf_range(1.2,2.6)+spray(.3),DUST,rng.randf_range(.35,.65),.10,.50,2.2)

func muzzle(p,direction,mg,foe=false):
	puff(p+direction*.25,direction*2,FLAME,.05,.10,.26 if mg else .32,1)
	if f.klang!=null:
		f.klang.thud(.012)
		var own=f.klang.GUNS.get(f.front.volk.kind)
		if foe and own!=null and clips.has(own[0]): return play(own[0],p,own[1],own[2])
	play("mg" if mg else "rifle",p,-7 if mg else -5,.86 if foe else 1.0)

func bolt(a,b,color,delay=0.0,speed=130.0,length=2.6):
	if bolts.size()>=BOLTS: return
	bolts.append({"a":a,"d":a.direction_to(b),"n":a.distance_to(b),"c":color,"t":-delay,"s":speed,"l":length})

func flash(p,energy,color):
	var best=lights[0]
	for light in lights:
		if light.light_energy<best.light_energy: best=light
	best.position=p
	best.light_color=color
	best.light_energy=energy

func shake(p,force):
	var near=clampf(1.25-p.distance_to(f.cam.position)/85.0,0,1)
	trauma=minf(.9,trauma+force*near)

func shake_camera(dt):
	trauma=maxf(0,trauma-dt*1.5)
	if trauma<=0 or f.paused: return
	clock+=dt
	var amount=trauma*trauma*.022
	f.cam.rotate_object_local(Vector3.RIGHT,amount*sin(clock*41))
	f.cam.rotate_object_local(Vector3.UP,amount*.8*sin(clock*33+1.7))
	f.cam.rotate_object_local(Vector3.BACK,amount*.7*sin(clock*27+.6))

func advance(dt):
	var multi=cloud.multimesh
	for i in PUFFS:
		var q=puffs[i]
		if q==null: continue
		q.age+=dt
		if q.age>=q.life:
			puffs[i]=null
			multi.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO))
			continue
		q.v*=maxf(0,1-q.drag*dt)
		q.v.y-=q.g*dt
		q.p+=q.v*dt
		var t=q.age/q.life
		var size=lerpf(q.a,q.b,sqrt(t))
		# Die zweite Achse trägt die Drehung zum Shader.
		multi.set_instance_transform(i,Transform3D(Basis(Vector3(size,0,0),Vector3(q.turn*size,size,0),Vector3(0,0,size)),q.p))
		var color=q.c
		color.a*=minf(1,t*9)*(1-t) if q.life>.3 else 1-t
		multi.set_instance_color(i,color)
	for light in lights: light.light_energy=maxf(0,light.light_energy-dt*(22+light.light_energy*9))
	var shown=0
	var keep=[]
	for q in bolts:
		q.t+=dt
		if q.t<0:
			keep.append(q)
			continue
		var head=q.t*q.s
		if head-q.l>q.n: continue
		keep.append(q)
		var from=maxf(0,head-q.l)
		var to=minf(q.n,maxf(head,.6))
		if to-from<.05: continue
		var dir=q.d
		var basis=Basis.looking_at(dir,Vector3.RIGHT if absf(dir.y)>.98 else Vector3.UP).scaled_local(Vector3(1,1,to-from))
		bolt_node.multimesh.set_instance_transform(shown,Transform3D(basis,q.a+dir*(from+to)*.5))
		bolt_node.multimesh.set_instance_color(shown,q.c)
		shown+=1
	bolts=keep
	bolt_node.multimesh.visible_instance_count=shown
	motor_sound(dt)

# ---- Klang: eigene, berechnete Geräusche ohne fremde Dateien ----

func wave(seconds,sample,loop=false):
	var rate=22050
	var count=int(seconds*rate)
	var data=PackedByteArray()
	# Das Abspielen greift am Ende ein Stück weiter. Ohne diesen Rand liest es fremden Speicher,
	# auf dem Handy stürzt die App dann ab. Bei Schleifen steht dort wieder der Anfang.
	data.resize((count+32)*2)
	for i in count: data.encode_s16(i*2,int(clampf(sample.call(float(i)/rate),-1,1)*32000))
	if loop: for i in 32: data.encode_s16((count+i)*2,data.decode_s16(i*2))
	var clip=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=rate
	clip.data=data
	if loop:
		clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
		clip.loop_end=count
	return clip

func make_clips():
	if DisplayServer.get_name()=="headless": return
	var noise=RandomNumberGenerator.new()
	noise.seed=486
	var low=[0.0]
	var crack=func(t,tail,body_tone,dull):
		low[0]=lerpf(low[0],noise.randf_range(-1,1),dull)
		return (low[0]*exp(-t*tail)*1.5+sin(TAU*body_tone*t*exp(-t*9))*exp(-t*tail*.7)*.55)*minf(1,t*900)
	clips.rifle=wave(.26,crack.bind(21.0,150.0,.55))
	clips.mg=wave(.15,crack.bind(34.0,115.0,.45))
	clips.cannon=wave(1.5,crack.bind(3.9,62.0,.16))
	clips.blast=wave(2.2,crack.bind(2.5,44.0,.09))
	clips.rocket=wave(.9,crack.bind(4.5,210.0,.42))
	clips.alarm=wave(1.6,func(t): return (sin(TAU*(330+90*signf(sin(TAU*2.5*t)))*t)*.3)*minf(1,t*30)*minf(1,(1.6-t)*6))
	clips.bell=wave(1.8,func(t): return (sin(TAU*220*t)*.5+sin(TAU*277*t)*.25+sin(TAU*330*t)*.2)*exp(-t*2.6)*minf(1,t*60)*.5)
	# Ganze Schwingungen je Sekunde ergeben eine nahtlose Schleife.
	clips.engine=wave(1.0,func(t):
		var beat=.62+.38*sin(TAU*14*t)
		return (sin(TAU*28*t)*.42+sin(TAU*56*t+.6)*.28+sin(TAU*84*t)*.13+sin(TAU*7*t)*.10)*beat,true)

func play(key,p,volume,tone=1.0):
	if not clips.has(key): return
	var now=f.battle.time
	# Gleichzeitige Salven klingen sonst wie ein einziger überlauter Knall.
	if now-last_sound.get(key,-1)<(.045 if key in ["rifle","mg","laser","spit"] else .03): return
	last_sound[key]=now
	var pick=null
	for voice in voices:
		if not voice.playing:
			pick=voice
			break
	if pick==null:
		if key in ["rifle","mg"]: return
		pick=voices[rng.randi_range(0,voices.size()-1)]
	pick.stream=clips[key]
	pick.position=p
	pick.volume_db=volume
	pick.pitch_scale=rng.randf_range(.88,1.13)*tone
	pick.play()

func motor_sound(_dt):
	if not clips.has("engine"): return
	if engines.is_empty():
		for i in 3:
			var voice=AudioStreamPlayer3D.new()
			voice.stream=clips.engine
			voice.unit_size=14
			voice.max_distance=95
			f.add_child(voice)
			engines.append(voice)
	# Nur die drei nächsten laufenden Motoren sind zu hören.
	var near=[]
	for v in f.vehicles:
		if v.hp>0 and v.owner!=0 and v.hull.visible: near.append([v.hull.position.distance_squared_to(f.cam.position),v])
	near.sort_custom(func(a,b): return a[0]<b[0])
	for i in engines.size():
		var voice=engines[i]
		if i>=near.size():
			voice.stop()
			continue
		var v=near[i][1]
		var load_factor=clampf(absf(v.velocity)/4.0+absf(v.spin)*.6,0,1)
		voice.position=v.hull.position
		voice.volume_db=lerpf(-17,-7,load_factor)
		voice.pitch_scale=move_toward(voice.pitch_scale,.8+.75*load_factor,.02)
		if not voice.playing: voice.play()

func silence():
	for voice in voices+engines: voice.stop()
