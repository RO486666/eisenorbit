extends SceneTree
## Zugebaute Ziele: niemand sucht die ganze Karte ab, alle kommen so nah heran, wie es geht.

func _initialize():
	var roads=preload("res://wege.gd").new()
	roads.pockets=true
	# Ein geschlossener Ring um (20,0,0)
	for i in range(-6,7):
		for side in [-6,6]:
			roads.grid.set_point_solid(Vector2i(40+i,side),true)
			roads.grid.set_point_solid(Vector2i(40+side,i),true)
	roads.revision+=1
	var goal=Vector3(20,0,0)
	var state={}
	var start=Time.get_ticks_usec()
	var p=roads.advance(state,Vector3.ZERO,goal,.1)
	var spent=(Time.get_ticks_usec()-start)/1000.0
	assert(not state.path.is_empty() and p.x>0)
	for i in 400: p=roads.advance(state,p,goal,.1)
	assert(p.distance_to(goal)>3 and p.distance_to(goal)<4.6)
	# Wer schon drinnen ist, darf drinnen laufen.
	var inside={}
	var q=Vector3(18,0,0)
	for i in 60: q=roads.advance(inside,q,goal,.1)
	assert(q.distance_to(goal)<.1)
	# Geht die Mauer auf, führt der Weg wieder bis ans Ziel.
	roads.grid.set_point_solid(Vector2i(34,0),false)
	roads.revision+=1
	for i in 400: p=roads.advance(state,p,goal,.1)
	assert(p.distance_to(goal)<.1)
	print("WEGE OK  Suche %.2f ms"%spent)
	quit()
