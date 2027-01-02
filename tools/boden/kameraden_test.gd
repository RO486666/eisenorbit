extends SceneTree
## Zwei gehören zusammen: fällt einer, trauert der andere und kämpft eine Weile verbissener. In Ruhe wird geredet.

func _initialize():
	call_deferred("run")

func run():
	set_meta("welt",2)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	var team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	var a=f.groups.people[team.ids[0]]
	var b=f.groups.people[team.ids[1]]
	assert(a.mate==b.id and b.mate==a.id)
	var before=f.life.skill(b)
	f.life.dead(a,a.pos)
	assert(is_equal_approx(f.life.skill(b),before+.2))
	assert(f.life.calls.any(func(c): return a.name.get_slice(" ",0) in c.text and c.p==b.pos))
	assert(f.life.feed.any(func(n): return b.name in n.text and "verloren" in n.text))
	# Die Wut hält nicht ewig, und der Schmerz trifft nur einmal.
	f.battle.time+=80
	assert(is_equal_approx(f.life.skill(b),before) and not b.has("mate"))
	# Wer allein ist, stirbt ohne Fehler.
	var medic=f.squads.filter(func(s): return not s.enemy and s.title=="Sanitäter")[0]
	f.life.dead(f.groups.people[medic.ids[0]],medic.pos)
	# Ruhe: irgendwann redet jemand, im Eis über die Kälte.
	f.life.calls=[]
	f.life.quiet=0
	f.life.talk=0
	f.focus=team.pos
	for s in f.squads: s.stress=0
	f.life.chatter()
	assert(f.life.calls.size()==1 and f.life.calls[0].text in f.life.LINES.snow)
	print("KAMERADEN OK")
	quit()
