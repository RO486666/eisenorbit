extends RefCounted
## Die Schlachtfelder: wo die vier Flaggen liegen und welche Straßen sie verbinden.
## "first" nennt die Flagge, die man zuerst angreift.
## "S" ist die Rampe der Fregatte, "F" die Fabrik, Zahlen sind Flaggen (0 = A), Punkte sind Kreuzungen.
## Das Hauptspiel wählt mit set_meta("karte",0 bis 2), sonst der Knopf im Menü.
## Steht set_meta("wurf",Zahl) auf mehr als 0, würfelt wuerfel.gd die Karte aus dieser Zahl.

const PLANS=[
	{"name":"Kreuzung","first":"B","hint":"Flagge B in der Mitte ist der Schlüssel",
		"towns":[Vector3(-48,0,-66),Vector3(5,0,0),Vector3(66,0,-40),Vector3(68,0,48)],
		"roads":[["S",1],[0,1],[1,2],[1,3],[2,Vector3(66,0,0)],[Vector3(66,0,0),3],[1,Vector3(66,0,0)],[Vector3(66,0,0),"F"]]},
	{"name":"Zwei Wege","first":"B","hint":"Nord oder Süd: Wer nur einen Weg sichert, wird von der anderen Seite getroffen",
		"towns":[Vector3(-34,0,-76),Vector3(-12,0,36),Vector3(46,0,-58),Vector3(56,0,46)],
		"roads":[["S",Vector3(-52,0,-20)],[Vector3(-52,0,-20),0],[Vector3(-52,0,-20),1],[0,2],[1,3],[2,"F"],[3,"F"],[1,2]]},
	{"name":"Serpentine","first":"A","hint":"Eine Straße, vier Riegel hintereinander, dazwischen offenes Feld",
		"towns":[Vector3(-36,0,22),Vector3(2,0,-46),Vector3(34,0,38),Vector3(66,0,-46)],
		"roads":[["S",0],[0,1],[1,2],[2,3],[3,"F"]]},
]

static func pick(f):
	var tree=f.get_tree()
	var number=int(tree.get_meta("einsatz",{}).get("wurf",tree.get_meta("wurf",0)))
	if number>0:
		var rolled=preload("res://boden/wuerfel.gd").roll(number,f.headquarters.to_global(Vector3(0,0,20)))
		if not rolled.is_empty(): return rolled
	return PLANS[clampi(int(tree.get_meta("einsatz",{}).get("karte",tree.get_meta("karte",0))),0,PLANS.size()-1)]

static func apply(f,plan):
	var front=f.front
	front.towns=plan.towns.duplicate()
	var spot=func(key):
		if key is Vector3: return key
		if key is String: return front.factory if key=="F" else f.headquarters.to_global(Vector3(0,0,20))
		return front.towns[key]
	front.links=plan.roads.map(func(e): return [spot.call(e[0]),spot.call(e[1])])
