extends SceneTree
## Die Hilfe meldet sich im richtigen Moment, jeder Satz nur einmal, und lässt sich abschalten.

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	var h=f.helper
	for i in 50: h.tick(.1)
	assert(h.key=="move")
	# Wer losläuft, hat es verstanden.
	h.ordered=true
	h.tick(.1)
	assert(h.text=="")
	f.held=1
	for i in 80: h.tick(.1)
	assert(h.key=="flag")
	for i in 160: h.tick(.1)
	assert(h.text=="")
	for i in 100: h.tick(.1)
	assert(h.key!="flag" and h.key!="move")
	assert(h.toggle()=="Hilfe · AUS")
	for i in 100: h.tick(.1)
	assert(h.text=="")
	assert(h.toggle()=="Hilfe · AN" and h.seen.is_empty())
	print("HILFE OK")
	quit()
