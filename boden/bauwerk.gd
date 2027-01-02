extends RefCounted
## Gräben und Sandsackwälle: Linie mit der Maus ziehen, die Leute bauen Abschnitt für Abschnitt.
## Fertige Abschnitte geben sofort Deckung. Mehrere Trupps teilen sich die Arbeit.

const COST={"Graben":8,"Sandsäcke":5}
const WORK={"Graben":13.0,"Sandsäcke":8.0}
## So viele Säcke trägt jeder bei sich, ein Abschnitt Wall braucht zwei. Nachschub gibt es an Munitionskisten und Flaggen.
const BAGS=2
const ENGINEER_BAGS=5
const PER_PART=2
var f
var sites=[]

func full(man): return ENGINEER_BAGS if man.role=="Pioniere" else BAGS
func bags(man): return man.get("bags",full(man))

func limit():
	# Mehr Abschnitte kann die Auswahl gerade nicht bauen.
	var parts=mini(24,f.supplies/cost())
	if f.mode!="Sandsäcke": return parts
	var carried=0
	for team in crew(f.mode): for id in team.ids: carried+=bags(f.groups.people[id])
	return mini(parts,carried/PER_PART)

func take(teams,count):
	# Reihum, damit keiner allein alles schleppt.
	while count>0:
		var left=count
		for team in teams:
			for id in team.ids:
				var man=f.groups.people[id]
				if count>0 and bags(man)>0:
					man.bags=bags(man)-1
					count-=1
		if left==count: return

func crew(kind):
	# Graben können nur Pioniere, Sandsäcke schichtet jeder Infanterist.
	var teams=[]
	for team in f.mouse.chosen_teams():
		if team.enemy or team.hp<=0 or f.busy(team) or team.has("unload"): continue
		if kind=="Graben" and team.title!="Pioniere" and not team.ids.any(func(id): return f.groups.people[id].role=="Pioniere"): continue
		teams.append(team)
	return teams

func begin(kind):
	if f.paused: return
	if f.mode==kind:
		f.mode=""
		return
	if f.supplies<COST[kind]: return f.tell("Zu wenig Nachschub")
	if f.selected==2 or crew(kind).is_empty(): return f.tell("Pioniere auswählen" if kind=="Graben" else "Infanterie auswählen")
	f.clear_draft()
	f.mode=kind
	if limit()<1:
		f.mode=""
		return f.tell("Keine Sandsäcke mehr · Nachschub an Munitionskisten und Flaggen")
	f.tell("Linie mit gedrückter linker Maustaste ziehen")

func cost():
	return COST.get(f.mode,8)

func confirm():
	var kind=f.mode
	f.drawing=false
	var teams=crew(kind)
	if f.draft.size()<2 or teams.is_empty() or not f.battle.spend(f.plans.size()*COST[kind]):
		f.clear_draft()
		f.tell("Linie weiter ziehen")
		return
	if kind=="Sandsäcke": take(teams,f.plans.size()*PER_PART)
	var path=f.draft.duplicate()
	var parts=[]
	for i in path.size()-1:
		var ghost=f.plans[i]
		ghost.material_override=null
		for child in ghost.get_children(): child.queue_free()
		ghost.material_override=f.color_mat(Color(.25,.85,1,.35))
		parts.append({"a":path[i],"b":path[i+1],"ghost":ghost,"done":0.0,"ready":false,"worker":null,"piece":null})
	f.plans.clear()
	f.clear_draft()
	f.mode=""
	var site={"kind":kind,"parts":parts,"teams":teams}
	sites.append(site)
	for team in teams:
		f.mouse.drop(team.ids)
		for other in sites:
			if other!=site: release(other,team)
		assign(site,team)
	f.life.say("order",teams[0].pos)
	f.tell("%d Abschnitte werden gebaut"%parts.size())

func release(site,team):
	for part in site.parts:
		if part.worker!=null and is_same(part.worker,team): part.worker=null
	site.teams=site.teams.filter(func(t): return not is_same(t,team))

func stand(part,side):
	return (part.a+part.b)*.5+(part.b-part.a).normalized().cross(Vector3.UP)*side*1.25

func assign(site,team):
	# Das nächste freie Stück, am liebsten direkt neben dem letzten.
	var best=INF
	var pick=null
	for part in site.parts:
		if part.ready or part.worker!=null: continue
		var d=team.pos.distance_to((part.a+part.b)*.5)
		if d<best:
			best=d
			pick=part
	if pick==null: return false
	pick.worker=team
	var side=1 if stand(pick,1).distance_to(f.headquarters.position)<stand(pick,-1).distance_to(f.headquarters.position) else -1
	team.follow.clear()
	team.posts.clear()
	team.line=-1
	team.cover=-1
	team.goal=f.roads.world(f.roads.free_cell(stand(pick,side)))
	team.building=team.goal
	var along=(pick.b-pick.a).normalized()
	for i in team.ids.size():
		var q=team.goal+along*((i%4)-(mini(team.ids.size(),4)-1)*.5)*.85+(team.goal-(pick.a+pick.b)*.5).normalized()*floori(i/4.0)*1.0
		team.posts[i]={"goal":f.roads.world(f.roads.free_cell(q)) if f.roads.grid.is_point_solid(f.roads.cell(q)) else q,"idx":-1,"anchor":.5,"gap":1.0}
	return true

func tick(dt):
	for site in sites.duplicate():
		for team in site.teams.duplicate():
			if team.hp<=0 or team.goal!=team.building or team.get("broken",false): release(site,team)
		if site.teams.is_empty():
			stop(site)
			continue
		for part in site.parts:
			var team=part.worker
			if team==null or part.ready: continue
			if team.stress>.7 or team.pos.distance_to(team.goal)>1.3: continue
			if part.piece==null:
				part.piece=f.segment(part.a,part.b,site.kind=="Graben")
				part.ghost.queue_free()
			part.done+=dt*team.ids.size()/(WORK[site.kind]*(1.0 if team.title=="Pioniere" else 1.8))
			# Die Säcke wachsen Lage für Lage, Erde fliegt von der Schaufel.
			if site.kind=="Graben":
				part.piece.get_meta("lining").visible=part.done>.75
				f.trenches.dig(part.piece,minf(1,part.done))
			else: part.piece.scale.y=maxf(.13,part.done)
			if f.rng.randf()<dt*3: f.wucht.puff((part.a+part.b)*.5+Vector3(f.rng.randf_range(-1,1),.4,f.rng.randf_range(-.4,.4)),Vector3(0,1.8,0),f.wucht.DUST,.6,.15,.6,2,5)
			if part.done<1: continue
			part.piece.queue_free()
			part.ready=true
			part.worker=null
			part.line=f.lines.size()
			f.build(PackedVector3Array([part.a,part.b]),site.kind=="Graben")
			if not assign(site,team) and site.parts.all(func(p): return p.ready):
				occupy(site)
				sites.erase(site)
				break

func occupy(site):
	# Zum Schluss gehen die Erbauer selbst in Stellung.
	f.tell("Stellung fertig")
	for i in site.teams.size():
		var team=site.teams[i]
		team.erase("building")
		var along=site.parts[int((i+.5)*site.parts.size()/site.teams.size())]
		var chosen=f.groups.chosen
		f.groups.chosen=team.ids.duplicate()
		var slots=f.Search.plan(f,(along.a+along.b)*.5)
		f.groups.chosen=chosen
		for j in mini(slots.size(),team.ids.size()): team.posts[j]=slots[j]

func stop(site):
	var open=0
	for part in site.parts:
		if part.ready: continue
		open+=1
		if part.piece!=null:
			if site.kind=="Graben": f.trenches.dig(part.piece,0.0)
			part.piece.queue_free()
		elif is_instance_valid(part.ghost): part.ghost.queue_free()
	f.deposit_supply(open*COST[site.kind]/2)
	sites.erase(site)
	if open>0: f.tell("Bau abgebrochen")
