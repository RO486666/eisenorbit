extends RefCounted
## Die Planetenarten am Boden. Eine neue Welt ist ein Eintrag in WORLDS, mehr braucht es nicht.
## Das Hauptspiel wählt sie mit "aussehen" im Einsatz, allein gestartet der Knopf „Planet“ im Menü: set_meta("planet","mars").
##
## land: 0 Gras und Wald, 1 Sand und Staub, 2 Eis und Schnee (steuert Häuser, Wetterfolgen und was die Leute sagen)
## decke/karg: Bodenfarben bewachsen und nackt, kahl: wie viel nackt ist, wellen/risse/hitze/glitzern: siehe boden.gdshader
## wald: Modelle aus pflanzen.gd, blatt/rinde/busch/halme: ihre Farben, gras: Dichte 0 bis 1
## hang: Form der Berge am Rand, see/seen: Art und Zahl der Gewässer, luft: false heißt Atemfelder (atemluft.gd)
## licht: Himmel bei klarem Wetter, himmel: welches Wetter vorkommt, nacht: Sterne auch am Tag, teilchen: was durch die Luft treibt

const WORLDS={
"terra":{"name":"Erdplanet","land":0,"text":"Wälder, Wiesen und verlassene Dörfer",
	"decke":["2f4a22","6f7f3c"],"karg":["5b4631","a68a63"],"kahl":0.0,"fels":"77736a","gras":1.0,
	"wald":["fir","fir","broadleaf","fir","broadleaf","fir"],"see":"wasser","seen":3,"hang":"huegel","berg":"4d5f4c",
	"staub":"4c5a30","erde":"665338","himmel":["Regen","Nebel","Staubsturm","Dämmerung"],"sturm":"Regen","laut":"wald"},
"ocean":{"name":"Ozeanwelt","land":0,"text":"Nasse Inseln, dauernd Regen",
	"decke":["35522f","7c8f52"],"karg":["5f5a48","b3a888"],"kahl":-.08,"fels":"5d686b","gras":1.0,
	"wald":["palm","broadleaf","palm"],"blatt":["4f8a55","5f9a5a","3f7a56"],"see":"wasser","seen":7,"hang":"huegel","berg":"466068",
	"staub":"44603c","erde":"5b5644","himmel":["Regen","Regen","Nebel"],"sturm":"Regen","laut":"meer",
	"licht":{"fog":.0019,"haze":"b0c2c8","top":"3f86ae","low":"d6e4dc","sun":1.45,"tint":"fff2d8","ambient":.46,"shade":"b0d0e4"}},
"jungle":{"name":"Dschungelwelt","land":0,"text":"Dicht bewachsen, Dunst zwischen den Bäumen",
	"decke":["1e4218","57792b"],"karg":["4a3420","7f6440"],"kahl":-.12,"fels":"56604a","gras":1.0,
	"wald":["jungle","palm","broadleaf","jungle"],"blatt":["3d7a2e","5b8f2c","2f6b3a"],"busch":["3c6a2c","4f7f2e","2d5c34","64872f"],"halme":["12300c","3f7a20","7f9a30"],
	"see":"sumpf","seen":5,"hang":"huegel","berg":"31503a","staub":"3c5422","erde":"4c3a24","himmel":["Nebel","Regen","Nebel"],"sturm":"Regen","dichte":1.9,"laut":"dschungel","teilchen":"sporen",
	"licht":{"fog":.0032,"haze":"a2b4a6","top":"4f8a86","low":"dfe6b8","sun":1.35,"tint":"fff0c0","ambient":.44,"shade":"a8ccae"}},
"city":{"name":"Stadtplanet","land":0,"text":"Ruinen, Asphalt und Staub",
	"decke":["4a4f45","7c7d6c"],"karg":["56534e","8f8b82"],"kahl":.22,"fels":"6a6b6c","gras":.25,
	"wald":["dead","broadleaf","dead"],"blatt":["6f7a48","7f8450","5f6c44"],"see":"oel","seen":2,"hang":"stadt","berg":"565b62",
	"staub":"6b675c","erde":"5b564e","himmel":["Nebel","Regen","Staubsturm"],"sturm":"Staubsturm","laut":"wind","homes":5,"dichte":.8,
	"licht":{"fog":.0030,"haze":"a9a89f","top":"66788a","low":"d8c9ae","sun":1.25,"tint":"ffe8cc","ambient":.44,"shade":"b6c0cc"}},
"rust":{"name":"Wüstenplanet","land":1,"text":"Sand bis zum Horizont",
	"decke":["a5713f","dcae74"],"karg":["83583a","b58a5e"],"kahl":-.05,"wellen":1.0,"fels":"a5714a","gras":.14,
	"wald":["cactus","dead","acacia"],"see":"","hang":"duenen","berg":"96643f",
	"staub":"b99368","erde":"94754f","himmel":["Staubsturm","Staubsturm","Dämmerung"],"sturm":"Staubsturm","laut":"wueste"},
"mars":{"name":"Marsplanet","land":1,"text":"Roter Staub, dünne Luft","luft":false,
	"decke":["84452c","b57350"],"karg":["593226","8c5740"],"kahl":.0,"wellen":.45,"risse":.25,"fels":"8c4428","gras":0.0,
	"wald":["spire","needle","spire"],"stein":"86503c","busch":"stein","see":"","hang":"tafel","berg":"7c3a24",
	"staub":"a55a36","erde":"8a4a2c","himmel":["Staubsturm","Dämmerung"],"sturm":"Staubsturm","laut":"wueste",
	"licht":{"fog":.0024,"haze":"c99a7c","top":"8c7468","low":"ecc8a8","sun":1.4,"tint":"ffe8d4","ambient":.46,"shade":"c4b8bc","cover":.18}},
"venus":{"name":"Venusplanet","land":1,"text":"Säureregen, gelber Himmel, kaum Sicht","luft":false,
	"decke":["7d6a42","b09a66"],"karg":["54462e","866f48"],"kahl":.1,"risse":.6,"fels":"8a7038","gras":0.0,
	"wald":["needle","spire","coral"],"stein":"94783e","busch":"stein","blatt":["c8a040","d8b850","b08830"],"see":"saeure","seen":5,"hang":"zacken","berg":"83692e",
	"staub":"b0934c","erde":"7f6a36","himmel":["Säureregen","Nebel","Säureregen"],"sturm":"Säureregen","laut":"hitze",
	"licht":{"fog":.0042,"haze":"c4b084","top":"a08c5c","low":"e6d4a4","sun":1.0,"tint":"fff0cc","ambient":.50,"shade":"d0c8b0","cover":.95}},
"lava":{"name":"Magmaplanet","land":1,"text":"Glut in jeder Spalte, Lava in den Senken","luft":false,
	"decke":["242021","3f3835"],"karg":["1b1718","39302c"],"kahl":.1,"risse":1.0,"hitze":1.0,"glut":"ff5a14","fels":"3a3230","gras":0.0,
	"wald":["charred","needle","charred"],"stein":"3b3331","rinde":"241d1b","busch":"stein","see":"lava","seen":6,"hang":"zacken","berg":"2c1f1e",
	"staub":"4b4240","erde":"2e2725","himmel":["Ascheregen","Dämmerung","Ascheregen"],"sturm":"Ascheregen","laut":"lava","teilchen":"funken",
	"licht":{"fog":.0036,"haze":"54403c","top":"2b2224","low":"b8583a","sun":1.0,"tint":"ffd0b4","ambient":.62,"shade":"a89ca4","cover":.75}},
"ash":{"name":"Aschewelt","land":1,"text":"Graue Ebenen, verbrannte Wälder",
	"decke":["55524e","85817a"],"karg":["3a3735","656059"],"kahl":.0,"wellen":.35,"fels":"5a5652","gras":.05,
	"wald":["charred","charred","dead"],"stein":"5d5955","rinde":"2c2826","halme":["3c3833","6c675c","8a8272"],"busch":["5f5b50","57534a","6a6558","504c45"],"see":"oel","seen":3,"hang":"huegel","berg":"504c4a",
	"staub":"7a756e","erde":"4d4945","himmel":["Ascheregen","Nebel","Dämmerung"],"sturm":"Ascheregen","laut":"wind","teilchen":"asche",
	"licht":{"fog":.0040,"haze":"8d8782","top":"5b5a5e","low":"b8a492","sun":.95,"tint":"ffdcc0","ambient":.46,"shade":"b4b4bc","cover":.85}},
"ice":{"name":"Eisplanet","land":2,"text":"Schneestürme und gefrorene Seen",
	"decke":["8fa9bf","dfe8ee"],"karg":["5f7c95","a6bccc"],"kahl":-.1,"wellen":.45,"glitzern":1.0,"fels":"6d7f90","gras":.16,
	"wald":["fir","fir","dead","fir"],"see":"eis","seen":4,"hang":"gipfel","berg":"8ea2b6",
	"staub":"cdd6de","erde":"b2bcc6","himmel":["Schneesturm","Nebel","Dämmerung"],"sturm":"Schneesturm","laut":"eis","teilchen":"schnee"},
"moon":{"name":"Eismond","land":2,"text":"Kaum Luft, schwarzer Himmel","luft":false,
	"decke":["8796a6","c6d2dc"],"karg":["4e5c6c","8596a6"],"kahl":.05,"risse":.5,"hitze":.35,"glut":"3aa0ff","glitzern":1.0,"fels":"66788a","gras":0.0,
	"wald":["needle","crystal_tree","needle"],"stein":"8ba0b4","busch":"stein","blatt":["9fdcff","7cc4f4","c0ecff"],"see":"eis","seen":5,"hang":"zacken","berg":"53647a",
	"staub":"bcc8d4","erde":"8c9aa8","himmel":["Sonnensturm","Dämmerung"],"sturm":"Schneesturm","laut":"leere",
	"licht":{"fog":.0006,"haze":"3a4a62","top":"05070d","low":"1c2940","sun":1.5,"tint":"f2f6ff","ambient":.34,"shade":"8fa8d4","cover":0.0,"dark":1.0}},
"mond":{"name":"Mond ohne Luft","land":1,"text":"Grauer Staub, Krater, kein Laut","luft":false,
	"decke":["6c6b69","989691"],"karg":["4b4a49","74726e"],"kahl":.0,"fels":"7b7975","gras":0.0,
	"wald":["needle","spire"],"stein":"85827d","busch":"stein","see":"","hang":"krater","berg":"5c5a58",
	"staub":"8d8a85","erde":"6c6a67","himmel":["Sonnensturm"],"sturm":"Sonnensturm","laut":"leere",
	"licht":{"fog":.0004,"haze":"33363d","top":"030406","low":"101319","sun":1.75,"tint":"fffaf0","ambient":.30,"shade":"8c9ab8","cover":0.0,"dark":1.0}},
"eisen":{"name":"Eisenplanet","land":1,"text":"Rostige Ebenen, Magnetstürme","luft":false,
	"decke":["4d3a33","80594a"],"karg":["37373b","66605f"],"kahl":.12,"risse":.45,"glitzern":.7,"fels":"5b5152","gras":0.0,
	"wald":["needle","pylon","needle"],"stein":"6c5650","rinde":"5a4a46","busch":"stein","see":"oel","seen":5,"hang":"tafel","berg":"4b3d3c",
	"staub":"80604f","erde":"54433c","himmel":["Magnetsturm","Dämmerung","Magnetsturm"],"sturm":"Magnetsturm","laut":"metall",
	"licht":{"fog":.0026,"haze":"8c8186","top":"4c5868","low":"d09a78","sun":1.25,"tint":"ffe0cc","ambient":.44,"shade":"a8b0c8","cover":.35}},
"dunkel":{"name":"Finsternisplanet","land":0,"text":"Ewige Nacht, leuchtende Pflanzen",
	"decke":["1c2c36","35505a"],"karg":["252430","464456"],"kahl":-.05,"risse":.3,"hitze":.5,"glut":"2affc8","fels":"3c4252","gras":.7,
	"wald":["pilz","dead","pilz"],"blatt":["38e0c0","6a7cff","b05cff"],"rinde":"39364a","busch":["2f6a68","3a4f7a","2c5c56","4a3f78"],"halme":["0c2026","1f6a64","3a9a98"],"see":"sumpf","seen":4,"hang":"zacken","berg":"171d2b",
	"staub":"2c4650","erde":"2e2c3a","himmel":["Nebel","Regen"],"sturm":"Regen","laut":"nacht","teilchen":"gluehwurm","nacht":true,
	"licht":{"fog":.0030,"haze":"1a2638","top":"070b18","low":"22405c","sun":.75,"tint":"9fc0ff","ambient":.85,"shade":"86a4d8","cover":.25,"dark":1.0}},
"gift":{"name":"Giftwelt","land":0,"text":"Pilzwälder und Säuretümpel","luft":false,
	"decke":["464a2e","7c7a44"],"karg":["4a3a44","7d6470"],"kahl":.05,"risse":.2,"hitze":.3,"glut":"b8ff3a","fels":"6a5d68","gras":.5,
	"wald":["pilz","coral","pilz"],"blatt":["a8487c","c87a3c","8a4aa8"],"rinde":"b0a488","busch":["7a6a34","8a4f6c","6c7a34","70405c"],"halme":["3a3c18","8a8a30","b08a50"],"see":"saeure","seen":6,"hang":"huegel","berg":"5c5a48",
	"staub":"6f7038","erde":"57484c","himmel":["Säureregen","Nebel"],"sturm":"Säureregen","laut":"sumpf","teilchen":"sporen",
	"licht":{"fog":.0034,"haze":"a3a888","top":"6f7c60","low":"d4d2a4","sun":1.05,"tint":"fbffe0","ambient":.46,"shade":"bcc4b4","cover":.7}},
"kristall":{"name":"Kristallwelt","land":2,"text":"Leuchtende Nadeln, singender Wind",
	"decke":["746f92","b0a9c4"],"karg":["463f68","7a70a0"],"kahl":.0,"risse":.5,"hitze":.55,"glut":"9a6cff","glitzern":1.0,"fels":"5d5484","gras":.1,
	"wald":["crystal_tree","needle","crystal_tree"],"stein":"6f6698","blatt":["8fe4ff","b48cff","ff9ce4"],"busch":["7a8ac8","8a74c0","6c94c4","9a7cb8"],"halme":["403a68","8a80c8","c0b0ff"],"see":"eis","seen":3,"hang":"zacken","berg":"5c5286",
	"staub":"a89cc4","erde":"6c6290","himmel":["Nebel","Dämmerung","Magnetsturm"],"sturm":"Magnetsturm","laut":"kristall","teilchen":"gluehwurm",
	"licht":{"fog":.0024,"haze":"aaa2c0","top":"4c4a8c","low":"ecc4d8","sun":1.2,"tint":"ffe4f4","ambient":.48,"shade":"b4b0f0","cover":.3}},
}
const PLAIN=["terra","rust","ice"]
## Bild der Kugel im Anflug, wenn das Hauptspiel für diese Welt noch keins hat.
const BALL={"mars":["rust","ff9a80"],"venus":["rust","ffe890"],"mond":["moon","b0aca6"],"eisen":["rust","a09aa4"],"dunkel":["ash","4060a0"],"gift":["jungle","d0c060"],"kristall":["ice","c0a0ff"]}
const PARTICLES={"sporen":["c8e08a",.55,.07,9],"funken":["ff8a30",1.6,.055,4],"asche":["b8b2aa",-.45,.07,9],"schnee":["f4f8ff",-.7,.055,8],"gluehwurm":["8affe0",.12,.06,8]}

var id="terra"
var now={}
var skin=null

func read(f,land):
	var tree=f.get_tree()
	var order=tree.get_meta("einsatz",{})
	id=str(order.get("aussehen","" if order.has("welt") else tree.get_meta("planet","")))
	if not WORLDS.has(id): id=PLAIN[clampi(land,0,2)]
	now=WORLDS[id]
	hill.seed=486+int(order.get("wurf",tree.get_meta("wurf",0)))%100000
	hill.frequency=.0085
	hill.fractal_octaves=2
	hill.fractal_gain=.34

func tint(key,fallback="808080"): return Color(now.get(key,fallback))
func breath(): return now.get("luft",true)
func barren(): return now.get("busch","") is String and now.get("busch","")=="stein"

func light():
	# Ohne eigenes Licht gilt das der Landschaft, siehe wetter.gd.
	var out=now.get("licht",{}).duplicate()
	for key in ["haze","top","low","tint","shade"]: if out.has(key): out[key]=Color(out[key])
	return out

func globals():
	RenderingServer.global_shader_parameter_set("welt",float(now.land))
	for key in ["staub","erde"]:
		var c=tint(key).srgb_to_linear()
		RenderingServer.global_shader_parameter_set(key,Vector3(c.r,c.g,c.b))

func paint(mat):
	mat.set_shader_parameter("karg1",Color(now.karg[0]))
	mat.set_shader_parameter("karg2",Color(now.karg[1]))
	mat.set_shader_parameter("staub",tint("staub"))
	mat.set_shader_parameter("decke",[.30,.62,.72][now.land])
	if now.land==2: mat.set_shader_parameter("linie",Color("d8a84a"))

func ground(mat):
	mat.set_shader_parameter("weit",more)
	paint(mat)
	mat.set_shader_parameter("decke1",Color(now.decke[0]))
	mat.set_shader_parameter("decke2",Color(now.decke[1]))
	mat.set_shader_parameter("fels",tint("fels"))
	mat.set_shader_parameter("glut",tint("glut","000000"))
	for key in ["kahl","wellen","risse","hitze","glitzern"]: mat.set_shader_parameter(key,now.get(key,0.0))

## Die Berge ringsum. Innen ist alles eben, erst hinter dem Spielfeld steigt das Land.
var more=0.0
var hill=FastNoiseLite.new()
func height(x,z):
	var r=sqrt(x*x+z*z)-more
	if r<137: return 0.0
	var k=smoothstep(137,196,r)
	var n=hill.get_noise_2d(x,z)*.5+.5
	var fine=hill.get_noise_2d(x*3.1+90,z*3.1)*.5+.5
	var far=smoothstep(150,320,r)
	var rise=5*smoothstep(139,165,r)
	match now.hang:
		"duenen":
			var d=1-absf(hill.get_noise_2d(x*1.3+z*.5,z*.7))
			return rise+k*(pow(d,5)*15+n*8*far+fine*.8)
		"tafel":
			var t=smoothstep(.50,.585,n)*.6+smoothstep(.62,.68,n)*.4
			return rise+k*(t*(17+15*far)+fine*2.6)
		"zacken":
			var s=1-absf(hill.get_noise_2d(x*1.7,z*1.7))
			return rise+k*(pow(s,5)*(20+22*far)+fine*4)
		"gipfel":
			var s=1-absf(hill.get_noise_2d(x*1.3,z*1.3))
			return rise+k*(pow(s,4)*(14+34*far)+fine*5)
		"krater":
			var c=absf(n-.5)*2
			return rise+k*(smoothstep(.10,.26,c)*smoothstep(.75,.30,c)*16+fine*2.5)
		"stadt": return rise+k*(n*9+fine*2)
	return rise+k*(pow(n,1.6)*(20+14*far)+fine*3)

func terrain(f,mat):
	# Ringe statt Gitter: nah dicht, fern weit, und der Rand verschwindet im Dunst statt an einer Kante.
	var rings=[0.0]
	for i in int((135+more)/15): rings.append(15.0*(i+1))
	var r=139.0+more
	while r<350+more:
		rings.append(r)
		r+=lerpf(2.4,6.5,(r-139-more)/211.0)
	var around=432
	var grid=[]
	for ring in rings:
		var line=[]
		for i in around+1:
			var a=(i%around)*TAU/around
			var x=cos(a)*ring
			var z=sin(a)*ring
			line.append(Vector3(x,height(x,z),z))
		grid.append(line)
	for part in 12:
		var tool=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wide=around/12
		for j in rings.size():
			for i in wide+1:
				var p=grid[j][part*wide+i]
				var e=1.2
				tool.set_normal(Vector3(height(p.x-e,p.z)-height(p.x+e,p.z),2*e,height(p.x,p.z-e)-height(p.x,p.z+e)).normalized() if rings[j]>130+more else Vector3.UP)
				tool.add_vertex(p)
		for j in rings.size()-1:
			for i in wide:
				var k=j*(wide+1)+i
				for v in [k,k+wide+1,k+1,k+1,k+wide+1,k+wide+2]: tool.add_index(v)
		var node=f.body(tool.commit())
		node.material_override=mat
		node.position.y=-.02
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(node)

func scatter(f,mesh,spots,far):
	# In Kacheln, damit nur gezeichnet wird, was im Bild ist.
	var tiles={}
	for spot in spots:
		var tile=Vector2i(floori(spot.origin.x/45),floori(spot.origin.z/45))
		if not tiles.has(tile): tiles[tile]=[]
		tiles[tile].append(spot)
	for list in tiles.values():
		var node=MultiMeshInstance3D.new()
		node.multimesh=f.batch(mesh,list.size())
		for i in list.size(): node.multimesh.set_instance_transform(i,list[i])
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if far>0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far==0: node.visibility_range_end=75
		f.add_child(node)

func border(f):
	# Der Wald oder die Felsen gehen hinter dem Spielfeld weiter und werden nach außen dünner.
	var rng=RandomNumberGenerator.new()
	rng.seed=hill.seed
	var shapes=preload("res://boden/pflanzen.gd").new().on(self)
	var kinds=[[],[],[]]
	for i in int(560*(1+more/136)):
		var r=135+pow(rng.randf(),1.5)*125+more
		var a=rng.randf()*TAU
		var p=Vector3(cos(a)*r,0,sin(a)*r)
		if hill.get_noise_2d(p.x*2.6,p.z*2.6)<-.12: continue
		p.y=height(p.x,p.z)-.15
		var big=rng.randf_range(.75,1.5)*(1+.5*smoothstep(150,250,r-more))
		kinds[rng.randi()%3].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(big,big*rng.randf_range(.85,1.25),big)),p))
	for k in 3: if not kinds[k].is_empty(): scatter(f,shapes.tree(k),kinds[k],1)
	var pebbles=[]
	for i in int(1500*pow(1+more/136,2)):
		var p=Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))*(134+more)
		if p.length()>134+more or f.front.links.size()>0 and f.front.ways.road(p)<3.2: continue
		var size=pow(rng.randf(),3)*.22+.045
		p.y=height(p.x,p.z)-size*.1
		pebbles.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),p))
	scatter(f,shapes.rock(1),pebbles,0)
