extends SceneTree
## Überlebende kommen mit Namen und Erfahrung wieder, Gefallene nicht, und das Hauptspiel bekommt einen Bericht.

func _initialize():
	call_deferred("run")

func begin():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	return f

func run():
	var hero={"name":"Mila Falk","rolle":"Schützen","erfahrung":50,"abschuesse":7,"schlachten":2}
	set_meta("einsatz",{"volk":"vael","haerte":2,"nachschub":555,"leute":[hero]})
	var f=await begin()
	assert(f.front.volk.kind=="vael" and f.front.hard==2 and f.supplies==555)
	var mila=f.groups.people.values().filter(func(p): return p.get("name","")=="Mila Falk" and p.has("past"))
	assert(mila.size()==1 and f.life.level(mila[0])==2)
	# Mila fällt, der Rest gewinnt.
	var heard=[]
	f.round_over.connect(func(r): heard.append(r))
	var count=f.groups.ids().size()
	f.life.dead(mila[0],mila[0].pos)
	for s in f.squads: if s.ids.has(mila[0].id): s.ids.erase(mila[0].id)
	f.finish_round("Fabrik zerstört")
	assert(heard.size()==1 and heard[0].sieg and get_meta("bericht")==heard[0])
	assert(heard[0].leute.size()==count-1 and heard[0].gefallen.size()==1 and "Mila Falk" in heard[0].gefallen[0].name)
	assert(not heard[0].leute.any(func(p): return p.name=="Mila Falk" and p.schlachten==3))
	var names=heard[0].leute.map(func(p): return p.name)
	f.queue_free()
	await process_frame
	# Nächste Schlacht mit denselben Leuten, diesmal verloren.
	set_meta("einsatz",{"leute":heard[0].leute})
	f=await begin()
	assert(f.company.joined>20)
	assert(f.groups.people.values().any(func(p): return not p.enemy and p.get("battles",0)==1 and p.name in names))
	assert(f.company.muster().size()>20 and f.company.muster().any(func(t): return "1 Schlacht" in t))
	f.cockpit.show_company()
	f.finish_round("Niemand ist zurückgekommen",false)
	assert(f.company.memorial().size()>20)
	assert(not f.company.report.sieg and f.company.report.leute.is_empty() and f.company.report.gefallen.size()>20)
	print("KOMPANIE OK")
	quit()
