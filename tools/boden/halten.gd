extends RefCounted
## Auftrag „Verteidigen“: Flagge B halten, bis die eigene Flotte zurück ist.
## Erst Zeit zum Eingraben, dann Wellen, die größer werden und auch von den Seiten kommen.
## Einschalten: get_tree().set_meta("auftrag","halten")

const READY=150.0
const LENGTH=720.0
const GRACE=60.0
var f
var post
var wave=0
var next=READY
var rest=GRACE
var last=false
var warned=false

func begin(field):
	f=field
	post=f.sectors[1]
	for i in [0,1]:
		f.sectors[i].owner=1
		f.sectors[i].progress=10
	f.deposit_supply(200)

func safe(p):
	# In diesen Orten stehen am Anfang keine Gegner.
	return p in [f.front.towns[0],f.front.towns[1]]

func left(): return maxf(0,READY+LENGTH-f.battle.time)

func goal():
	if post.owner!=1: return "B zurückholen! %d s"%ceili(rest)
	if f.battle.time<next and wave==0: return "B befestigen, Angriff in %d s"%ceili(next-f.battle.time)
	return "Flagge B halten"

func tick(dt):
	var front=f.front
	if post.owner==1: rest=minf(GRACE,rest+dt*.5)
	else:
		if not warned: f.life.news("Flagge B ist verloren! Holt sie in %d Sekunden zurück"%ceili(rest),Color("ff7a6b"))
		rest-=dt
	warned=post.owner!=1
	if rest<=0:
		front.finished=true
		return f.finish_round("Flagge B ist gefallen",false)
	# Gewonnen ist erst, wenn B am Ende wirklich uns gehört.
	if left()<=0 and post.owner==1:
		front.finished=true
		f.life.news("Die Flotte ist zurück! Der Gegner zieht ab",Color("62e3a7"))
		return f.finish_round("Flagge B gehalten · %d Wellen abgewehrt"%wave)
	if f.battle.time<next or left()<25: return
	var busy=f.squads.filter(func(s): return s.hp>0 and s.has("wave")).size()
	if busy>=15:
		next=f.battle.time+5
		return
	wave+=1
	var late=clampf((f.battle.time-READY)/LENGTH,0,1)
	next=f.battle.time+lerpf(82,50,late)*front.FOE_PAUSE[front.hard]
	var size=mini(3+int(late*4.5),16-busy)
	front.assault(f,post.pos,false,size,false)
	# Erst ein Panzer, am Ende drei nebeneinander.
	for k in 1+int(late*2.5): front.armor_wave(f,post.pos,Vector3(-9*k,0,(k%2)*6),6)
	var side=""
	if wave%3==0 and busy+size<14:
		# Die Zange: ein zweiter Zug kommt über einen der Nachbarorte.
		# Aus einem Ort, den wir selbst genommen haben, kommt niemand mehr.
		for k in [2,3] if wave%2 else [3,2]:
			if f.sectors[k].owner==1: continue
			var town=front.towns[k]
			front.assault(f,post.pos,false,2+int(late*2),false,town+Vector3(-9,0,0))
			side=" und aus dem "+("Norden" if town.z<0 else "Süden")
			break
	if not last and left()<150:
		last=true
		f.life.news("Der letzte Ansturm! Haltet durch",Color("ffb54a"))
	else: f.life.news("Welle %d kommt aus dem Osten%s"%[wave,side],Color("ffb54a"))
	f.wucht.play("alarm",post.pos,-3)
