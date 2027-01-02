extends SceneTree
# Ducken passt sich an: Haltung nach Höhe der Deckung, Feuerstoß und Abtauchen, Ecken an hohen Wänden.
func _initialize(): call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	assert(f.front.enabled)
	var d=f.ducken
	# Je höher die Deckung, desto weiter richtet er sich zum Schießen auf.
	assert(d.stance(.62,true)<0)
	assert(d.stance(1.04,true)>d.stance(.83,true) and d.stance(.83,true)>=0)
	assert(d.stance(1.04,false)<0 and d.stance(1.9,false)>.9)
	# Der Lauf liegt beim Schießen über der Kante, der Kopf beim Ducken darunter.
	for tall in [.78,.83,.94,1.04,1.15]: assert(d.GUN+d.stance(tall,true)*d.RISE>=tall+.03)
	var team=f.squads[0]
	f.groups.choose(team.ids.duplicate())
	var goal=null
	for obj in f.sandbox.props:
		if obj.kind=="container" and obj.position.length()<100: goal=obj
	assert(goal!=null)
	var plans=f.Search.plan(f,goal.position+goal.node.basis.z*1.5)
	assert(plans.size()==team.ids.size())
	var seen={}
	for spot in plans:
		for other in seen: assert(spot.goal.distance_to(other)>.85)
		seen[spot.goal]=true
	var real=plans.filter(func(a): return not a.get("down",false)).size()
	print("In echter Deckung ",real," von ",plans.size())
	# Nach einem Feuerstoß taucht er ab und ist danach wieder da.
	var man=f.groups.people[team.ids[0]]
	var center=team.members[0]+Vector3(0,0,-.9)
	f.wall(center)
	man.crouched=true
	for i in 6:
		man.next_round=f.battle.time
		d.shot(man,"Schützen",team.members[0],{"idx":f.lines.size()-1})
		if d.hidden(man): break
	assert(d.hidden(man) and man.next_round>f.battle.time+.9)
	assert(not d.exposed(man,0,true))
	man.duck=-9
	assert(d.exposed(man,0,true) and not d.exposed(man,1.6,true))
	# Im freien Feld schießt er ohne diese Pausen weiter.
	var free_man=f.groups.people[team.ids[1]]
	for i in 12:
		free_man.next_round=f.battle.time
		d.shot(free_man,"Schützen",Vector3(-60,0,60),{"idx":-1})
	assert(not d.hidden(free_man))
	# Über verwundeten Gegnern steht nichts, über eigenen ein Zeichen.
	f.reveal_map=true
	for s in f.squads.duplicate():
		if s.hp>0 and s.ids.size()>1: f.groups.hurt(s,0,105)
	var counts=[0,0]
	for i in 30: f.fight(.05)
	for body in f.rescue.fallen:
		if not body.wounded: continue
		counts[int(body.person.enemy)]+=1
		assert(body.mark.visible!=body.person.enemy)
	print("Verwundete eigene und Gegner ",counts)
	assert(counts[0]>0 and counts[1]>0)
	print("DUCKEN OK")
	quit()
