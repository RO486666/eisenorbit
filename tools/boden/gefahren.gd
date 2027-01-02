extends RefCounted
## Was einen Planeten gefährlich macht. Das Hauptspiel schickt die Liste in "einsatz":
## "gefahren" aus sturm, nebel, dunkel, truemmer und minen, dazu "staerke" der Garnison (.6 bis 1.5).

const WORDS={
	"sturm":["Stürme","Oft Sturm: kurze Sicht, Schüsse gehen daneben"],
	"nebel":["Dichter Nebel","Meist Nebel: kaum Sicht, gut zum Anschleichen"],
	"dunkel":["Ewige Dämmerung","Es bleibt dunkel, Mündungsfeuer verrät jeden"],
	"truemmer":["Trümmerregen","Wracks der Raumschlacht stürzen ab"],
	"minen":["Minenfelder","Straßen sind vermint, Aufklärer voraus"]}
const STORMS=["Regen","Staubsturm","Schneesturm"]
var list=[]
var strength=1.0
var f

func read(field):
	f=field
	var order=f.get_tree().get_meta("einsatz",{})
	list=order.get("gefahren",[])
	strength=clampf(float(order.get("staerke",1.0)),.5,1.6)

func has(key): return list.has(key)
func pause(): return .34 if has("truemmer") else 1.0

func skies(usual,now):
	# Gefährliche Welten haben öfter schlechtes Wetter, aber nie ohne Pause.
	var bad=[]
	if has("sturm"): bad.append(STORMS[f.weather.land])
	if has("nebel"): bad.append("Nebel")
	if has("dunkel"): return ["Dämmerung"] if bad.is_empty() or now!="Dämmerung" else bad
	if bad.is_empty(): return usual if now=="Klar" else ["Klar"]
	return bad if now=="Klar" else ["Klar"]

func begin():
	# Nach der Landung zeigt sich der Planet sofort von seiner Seite.
	if f.weather.now.is_empty(): return
	if has("dunkel"): f.weather.change("Dämmerung",true)
	elif has("nebel"): f.weather.change("Nebel",true)
	elif has("sturm"): f.weather.next=f.battle.time+50

func prepare(field):
	if f==null: read(field)
	if not has("minen"): return
	var dice=RandomNumberGenerator.new()
	dice.seed=int(f.front.plan.get("wurf",1))+5
	var base=f.headquarters.position
	for e in f.front.links:
		var side=e[0].direction_to(e[1]).cross(Vector3.UP)
		var n=int(e[0].distance_to(e[1])/26)
		for i in range(1,n):
			var p=e[0].lerp(e[1],i/float(n))+side*dice.randf_range(-2.4,2.4)
			if p.distance_to(base)<46 or dice.randf()<.35: continue
			if (f.front.towns+[f.front.factory]).any(func(t): return t.distance_to(p)<15): continue
			f.abilities.add_mine(p,true,dice.randf()<.6)
