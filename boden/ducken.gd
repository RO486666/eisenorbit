extends RefCounted
## Ducken, das sich an die Deckung anpasst.
## Die Höhe der Deckung bestimmt die Haltung: Hinter Baumstämmen kniet man flach, hinter Sandsäcken
## taucht man nur zum Schießen so weit auf, dass der Lauf über die Kante reicht, und an hohen Wänden
## steht man und tritt seitlich heraus. Nach jedem Feuerstoß verschwindet der Mann zum Nachladen.

const Search=preload("res://boden/stellungssuche.gd")
# Aus haltung_ducken.py: Lauf und Scheitel in tiefer Hocke, dazu der Weg nach oben.
const GUN=.85
const TOP=1.28
const RISE=.35
const LOW=.72
const TALL=1.3
const BURST={"MG":16,"Scharfschütze":1}
const PAUSE=1.1
var f
var ghosts={}
var glass

func setup(field): f=field

func height(post,point):
	# Wie hoch ist das, wohinter jemand an diesem Platz steckt? 0 heißt freies Feld.
	if post.get("idx",-1)>=0:
		var line=f.lines[post.idx]
		if line.broken or not f.debris.standing(line,point): return 0.0
		if line.deep and f.front.enabled: return f.trenches.TALL
		var tall=line.get("height",1.72 if line.get("house",false) else 1.04)
		return tall*.62 if f.debris.half(line,point) else tall
	if post.has("upper"): return 1.0
	if post.has("tank"): return 1.9
	var obj=Search.nearby(f,post.get("goal",point) if post.has("prop") else point)
	return Search.SIZE[obj.kind].y if obj!=null else 0.0

func shelter(person,post,point):
	# Gemerkt, solange der Mann stehen bleibt. Einmal je Sekunde neu, weil Deckung zerbricht.
	var now=f.battle.time
	if person.get("shelter_at",Vector3.INF)!=point or now>person.get("shelter_due",0.0):
		person.shelter_at=point
		person.shelter_due=now+1.0
		person.shelter=height(post,point)
	return person.shelter

func hidden(person): return person.get("duck",-9.0)>f.battle.time

func shot(person,role,point,post):
	# Zählt den Feuerstoß mit. Ist er vorbei, verschwindet der Mann kurz hinter der Deckung.
	person.fired=f.battle.time
	if not person.crouched and post.get("idx",-1)<0: return
	if shelter(person,post,point)<=0: return
	var size=BURST.get(role,5)
	person.burst=person.get("burst",person.id%size)+1
	if person.burst<size: return
	person.burst=0
	person.duck=f.battle.time+PAUSE+.4*fposmod(person.id*.618,1.0)
	person.next_round=maxf(person.next_round,person.duck)

func exposed(person,stress,aiming):
	# Oben ist nur, wer gerade schießt und nicht niedergehalten wird.
	return aiming and not person.hold_fire and stress<1.35 and not hidden(person) and f.battle.time-person.get("fired",-9.0)<1.5

func stance(tall,up):
	# Liefert, wie weit jemand aufgerichtet ist (0 bis 1), oder -1 für flaches Knien.
	if tall>=TALL: return 1.0 if up else clampf((tall-TOP-.08)/RISE,0,1)
	if up: return clampf((tall+.10-GUN)/RISE,0,1) if tall>=LOW else -1.0
	return -1.0

func ghost(clip,t):
	# Vorschau in der echten Haltung, jede Haltung wird nur einmal gebaut.
	var key="%s %.1f"%[clip,t]
	if not ghosts.has(key): ghosts[key]=f.Figure.statue(f.front.volk.figure("",false),clip,snappedf(t,.1))
	return ghosts[key]

func show_ghost(mark,spot):
	# Farbe sagt, was der Platz taugt: Grün sicher, Blau ordentlich, Orange offenes Feld.
	var tall=0.0 if spot.get("down",false) or spot.get("bush",false) else height(spot,spot.goal)
	var model=mark.get_child(0)
	var rise=stance(tall,true)
	if spot.get("down",false) or spot.get("bush",false): model.mesh=ghost("liegen",.3)
	elif tall<=0: model.mesh=ghost("zielen",.3)
	elif rise<0: model.mesh=ghost("knien",.3)
	else: model.mesh=ghost("hocke",rise)
	var color=Color("58e08a") if tall>=1.0 or spot.get("bush",false) else Color("46c8ff") if tall>0 else Color("ffb04a")
	if not model.has_meta("glass"):
		model.set_meta("glass",true)
		var coat=ShaderMaterial.new()
		if glass==null: glass=load("res://boden/vorschau.gdshader")
		coat.shader=glass
		model.material_override=coat
	model.material_override.set_shader_parameter("tint",color)
	mark.material_override.albedo_color=Color(color,.75)
