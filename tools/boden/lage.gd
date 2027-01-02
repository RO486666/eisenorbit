extends RefCounted
## Lagebild der Gegner: wo es gerade knallt, wo zuletzt Feinde gesehen wurden und
## welcher Platz im Gelände am meisten taugt. Die Gegner wissen nur, was sie gesehen haben.

var hot=[]
var known=[]

func mark(f,p,weight):
	var now=f.battle.time
	for h in hot:
		if h.p.distance_squared_to(p)<25:
			h.weight=minf(4,h.weight*clampf((h.until-now)/22.0,0,1)+weight)
			h.until=now+22
			return
	hot.append({"p":p,"weight":weight,"until":now+22})
	if hot.size()>40: hot.pop_front()

func heat(f,p):
	# Wie gefährlich ist dieser Fleck? Alte Einschläge verblassen.
	var total=0.0
	for h in hot:
		var d=h.p.distance_to(p)
		if d<11: total+=h.weight*(1-d/11)*clampf((h.until-f.battle.time)/22.0,0,1)
	return total

func look(f):
	var now=f.battle.time
	hot=hot.filter(func(h): return h.until>now)
	known=known.filter(func(k): return k.until>now and (k.unit.hp>0))
	for s in f.squads:
		if s.enemy or s.hp<=0: continue
		var seen=f.vision.visible_members(s,true)
		if not seen.is_empty(): note(s,s.members[seen[0]],now,false)
	for v in f.vehicles:
		if v.owner==1 and v.hp>0 and f.vision.sees_vehicle(v,true): note(v,v.hull.position,now,true)

func note(unit,p,now,tank):
	for k in known:
		if is_same(k.unit,unit):
			k.p=p
			k.until=now+25
			k.seen=now
			return
	known.append({"unit":unit,"p":p,"until":now+25,"seen":now,"tank":tank})

func near(p,reach,tanks_only=false):
	var found=known.filter(func(k): return k.p.distance_to(p)<reach and (k.tank or not tanks_only))
	found.sort_custom(func(a,b): return a.p.distance_squared_to(p)<b.p.distance_squared_to(p))
	return found

func exposed(f,q,eyes):
	var count=0
	for k in eyes:
		if f.vision.clear(k.p+Vector3.UP*(2.2 if k.tank else 1.3),q+Vector3.UP): count+=1
	return count

func taken(f,s,q):
	return f.squads.any(func(t): return not is_same(t,s) and t.enemy and t.hp>0 and t.goal.distance_squared_to(q)<12)

func hide(f,s,reach=24.0):
	# Nächster Platz, den kein bekannter Feind einsehen kann.
	var eyes=near(s.pos,60).slice(0,4)
	var best=INF
	var result=null
	for i in 26:
		var q=s.pos+Vector3.RIGHT.rotated(Vector3.UP,i*2.39996)*(4+(reach-4)*sqrt(i/25.0))
		if q.length()>f.PLAY_RADIUS-4 or not f.Search.available(f,q,[]) or taken(f,s,q): continue
		var score=q.distance_to(s.pos)*.7+heat(f,q)*16+exposed(f,q,eyes)*22
		for k in eyes: score-=minf(q.distance_to(k.p)-s.pos.distance_to(k.p),12)*.5
		if score<best:
			best=score
			result=q
	return result

func step(f,s,target,stride=15.0):
	# Ein Sprung nach vorn: weg vom Feuer, möglichst ungesehen, lieber hinter Deckung.
	var total=s.pos.distance_to(target)
	if total<stride: return target if heat(f,target)<.9 else null
	var eyes=near(s.pos,55).slice(0,4)
	var forward=s.pos.direction_to(target)
	var best=INF
	var result=null
	for angle in [0.0,.35,-.35,.7,-.7,1.1,-1.1,1.5,-1.5]:
		for long in [1.0,.6]:
			var q=s.pos+forward.rotated(Vector3.UP,angle)*stride*long
			if q.length()>f.PLAY_RADIUS-4: continue
			q=f.roads.world(f.roads.free_cell(q))
			if taken(f,s,q): continue
			var danger=heat(f,q)+heat(f,s.pos.lerp(q,.5))*.6
			if danger>1.6: continue
			var score=q.distance_to(target)+danger*18+exposed(f,q,eyes)*6-(5 if f.vision.in_bush(q) else 0)
			if score<best:
				best=score
				result=q
	return result

func behind(f,s,tank,low,high):
	# Seite oder Heck eines Panzers, mit freier Schussbahn und ohne durch sein Rohr zu laufen.
	var back=tank.unit.hull.global_basis.z
	back.y=0
	back=back.normalized()
	var best=INF
	var result=null
	for angle in [0.0,.5,-.5,1.0,-1.0,1.5,-1.5]:
		for d in [low,(low+high)*.5,high]:
			var q=tank.p+back.rotated(Vector3.UP,angle)*d
			if q.length()>f.PLAY_RADIUS-4 or not f.Search.available(f,q,[]) or taken(f,s,q): continue
			if not f.vision.clear(q+Vector3.UP*1.4,tank.p+Vector3.UP*1.3): continue
			var score=q.distance_to(s.pos)*.6+absf(angle)*7+heat(f,q)*14-(6 if f.vision.in_bush(q) else 0)
			if score<best:
				best=score
				result=q
	return result
