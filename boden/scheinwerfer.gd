extends Node
## Licht auf dunklen Welten: Laternen in den Orten, Scheinwerfer an den Fahrzeugen, die der Kamera am nächsten sind.

const BEAMS=5
var f
var beams=[]

func setup(field):
	f=field
	f.add_child(self)
	for spot in f.front.towns+[f.front.factory+Vector3(-9,0,0),f.headquarters_ramp()]:
		for k in 2:
			var lamp=OmniLight3D.new()
			lamp.light_color=Color("ffc98a") if spot!=f.headquarters_ramp() else Color("bfe6ff")
			lamp.light_energy=2.6
			lamp.omni_range=24
			lamp.omni_attenuation=1.3
			f.add_child(lamp)
			lamp.position=spot+Vector3(-9+18*k,6.5,(k*2-1)*5)
	for i in BEAMS:
		var beam=SpotLight3D.new()
		beam.light_color=Color("fff0cf")
		beam.light_energy=7
		beam.spot_range=34
		beam.spot_angle=27
		beam.spot_attenuation=.8
		beam.hide()
		f.add_child(beam)
		beams.append(beam)

func _process(_dt):
	var near=[]
	for v in f.vehicles:
		if v.hp>0 and v.hull.visible and v.owner!=0: near.append([v.hull.position.distance_squared_to(f.focus),v])
	near.sort_custom(func(a,b): return a[0]<b[0])
	for i in BEAMS:
		beams[i].visible=i<near.size()
		if i>=near.size(): continue
		var hull=near[i][1].hull
		var ahead=-hull.global_basis.z
		beams[i].position=hull.position+Vector3.UP*1.9+ahead*3.2
		beams[i].look_at(beams[i].position+ahead*10+Vector3.DOWN*1.6)
