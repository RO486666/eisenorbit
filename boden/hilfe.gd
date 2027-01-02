extends RefCounted
## Hilfe für die ersten Runden: ein Satz in dem Moment, in dem man ihn braucht, jeder nur einmal.
## Gesehene Sätze stehen in user://hilfe.cfg, im Menü lässt sich die Hilfe aus- und neu einschalten.

const STORE="user://hilfe.cfg"
const TEXT={
	"move":"Rechtsklick auf den Boden schickt die Auswahl los. Flagge %s liegt an der Straße im Osten.",
	"foe":"Gegner in Sicht! Rechtsklick auf ihn greift an. Hinter Mauern und Sandsäcken leben eure Leute länger.",
	"pinned":"Der Trupp liegt unter Feuer fest. Rauch (Leiste unten rechts) oder ein Panzer holt ihn da raus.",
	"wounded":"Ein Mann ist verwundet. Sanitäter auswählen, dann Rechtsklick auf den Verwundeten.",
	"supply":"Genug Nachschub für Verstärkung. Die Rakete oben rechts öffnet die Fregatte.",
	"drive":"Y drücken, dann steuert ihr diesen Panzer selbst. Noch einmal Y gibt ihn zurück.",
	"flag":"Flagge genommen, gleich kommt der Gegenangriff. E zieht einen Graben, B zieht Sandsäcke.",
	"dig":"Baut B zur Festung aus: E zieht einen Graben, B zieht Sandsäcke. Danach die Leute mit Rechtsklick hineinschicken.",
	"air":"Auf dieser Welt gibt es keine Luft. In den blauen Feldern füllt sich der Anzug, draußen läuft er leer.",
	"empty":"Ein Fahrzeug hat keine Munition mehr. Fahrt es an eine eigene Flagge, dort lädt es langsam nach.",
	"hurt":"Der Panzer ist schwer beschädigt. Zieht ihn zurück und drückt B, dann wird er repariert.",
}
var f
var on=true
var save=true
var seen={}
var text=""
var until=0.0
var calm=3.0
var key=""
## Der Spieler hat selbst schon einen Befehl gegeben.
var ordered=false

func setup(field):
	f=field
	save=DisplayServer.get_name()!="headless"
	if not save: return
	var file=ConfigFile.new()
	if file.load(STORE)!=OK: return
	on=file.get_value("hilfe","an",true)
	for k in file.get_value("hilfe","gesehen",[]): seen[k]=true

func store():
	# Nur das echte Spiel merkt sich etwas, Bilder und Proben nicht.
	if not save or not preload("res://boden/quelle.gd").real(f): return
	var file=ConfigFile.new()
	file.set_value("hilfe","an",on)
	file.set_value("hilfe","gesehen",seen.keys())
	file.save(STORE)

func toggle():
	on=not on
	# Neu einschalten heißt: noch einmal von vorn erklären.
	if on: seen.clear()
	text=""
	key=""
	store()
	return "Hilfe · AN" if on else "Hilfe · AUS"

func tick(dt):
	if f.front.retreat!=null:
		text=""
		key=""
		return
	if not on or f.cinema!=null or f.front.finished: return
	if text!="":
		until-=dt
		if until<=0 or answered():
			text=""
			key=""
			calm=5.0
		return
	calm-=dt
	if calm>0: return
	calm=.5
	for k in TEXT:
		if seen.has(k) or k=="drive" and f.finger!=null or not wanted(k): continue
		seen[k]=true
		key=k
		text=TEXT[k]%f.front.plan.first if k=="move" else TEXT[k]
		if f.finger!=null: text=f.finger.words(text)
		until=14.0
		store()
		return

func answered():
	match key:
		"move": return ordered
		"supply": return f.cockpit.inspect_ship
		"drive": return f.selected!=2
	return false

func wanted(k):
	var mine=f.squads.filter(func(s): return not s.enemy and s.hp>0 and not s.ids.is_empty())
	match k:
		"move": return not ordered
		"foe": return mine.any(func(s): return s.get("aiming",false))
		"pinned": return mine.any(func(s): return s.stress>=1)
		"wounded": return f.rescue.fallen.any(func(b): return b.wounded and not b.person.enemy and b.medic<0) and mine.any(func(s): return s.ids.any(func(id): return f.groups.people[id].role=="Sanitäter"))
		"supply": return f.battle.time>50 and f.docked() and f.supplies>=250
		"drive": return f.selected==2 and f.battle.time>15
		"flag": return f.held>0 and f.front.stand==null
		"air": return f.front.luft.on and f.battle.time>20
		"dig": return f.front.stand!=null and ordered
		"empty": return f.held>0 and f.vehicles.any(func(v): return v.owner==1 and v.hp>0 and v.dry())
		"hurt": return f.vehicles.any(func(v): return v.owner==1 and v.hp>0 and v.hp<55)
	return false
