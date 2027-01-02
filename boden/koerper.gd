extends RefCounted

var wounds={}
var last=""
var disabled=false
var fatal=false

func strike(zone,power):
	last=zone
	wounds[zone]=wounds.get(zone,0.0)+power
	match zone:
		"Kopf": fatal=true
		"Bauch":
			fatal=power>=55
			disabled=not fatal and wounds[zone]>=48
		"Arm","Bein": disabled=wounds[zone]>=18
	if fatal or disabled: return 100
	return power*(1.3 if zone=="Bauch" else .45)

func recover():
	wounds.clear()
	disabled=false
	fatal=false
	last=""
