class_name WorldInfo
extends RefCounted
## Was es auf den Planeten eines Gefechts gibt: Landschaft, Gefahren und wer am Boden sitzt.
## Alles folgt aus der Zahl des Sonnensystems, derselbe Planet ist also immer gleich.
## Gilt nur für das Gefecht mit Bodenkampf, nicht für Galaxis, Verteidigung, Säuberung und Mehrspieler.

enum Land { NONE = -1, GREEN, DESERT, ICE }

## Aussehen: [Name, Landschaft am Boden, Grad von, Grad bis, Luft, feste Gefahren, mögliche Gefahren, Satz dazu]
const TYPES := {
	"terra": ["Grüner Planet", Land.GREEN, 4, 26, "Atembar", [], ["minen", "nebel", "truemmer"], "Wälder, Wiesen und verlassene Dörfer"],
	"ocean": ["Ozeanwelt", Land.GREEN, 9, 24, "Atembar, feucht", ["sturm"], ["nebel", "minen"], "Ein einziger Kontinent, dauernd Regen"],
	"jungle": ["Dschungelwelt", Land.GREEN, 22, 38, "Atembar, schwül", ["nebel"], ["sturm", "minen"], "Dicht bewachsen, der Dunst steht zwischen den Bäumen"],
	"city": ["Stadtplanet", Land.GREEN, 2, 21, "Gefiltert", ["minen"], ["truemmer", "nebel"], "Straßen, Ruinen und vermintes Gelände"],
	"rust": ["Wüstenplanet", Land.DESERT, 31, 58, "Dünn, staubig", ["sturm"], ["minen", "truemmer"], "Sand bis zum Horizont, Stürme ohne Vorwarnung"],
	"lava": ["Lavawelt", Land.DESERT, 64, 110, "Giftig", ["dunkel"], ["truemmer", "sturm"], "Glut am Horizont, Asche in der Luft"],
	"ash": ["Aschewelt", Land.DESERT, 18, 47, "Rauchig", ["dunkel"], ["minen", "sturm"], "Graue Ebenen, es wird nie richtig hell"],
	"ice": ["Eisplanet", Land.ICE, -71, -38, "Atembar, eisig", ["sturm"], ["nebel", "minen"], "Schneestürme, Fahrzeuge kommen schwer voran"],
	"moon": ["Eismond", Land.ICE, -140, -60, "Hauchdünn", ["truemmer"], ["dunkel", "minen"], "Kaum Luft: Jedes Wrackteil kommt bis zum Boden"],
	"gas": ["Gasriese", Land.NONE, -160, -110, "Wasserstoff", [], [], "Kein fester Boden, hier kann niemand landen"],
	"storm": ["Sturmriese", Land.NONE, -190, -130, "Ammoniak", [], [], "Ein einziger Orkan, hier kann niemand landen"],
}
## Gefahr: [Name, was sie am Boden bedeutet]. Die Wirkung steht in tools/boden/gefahren.gd.
const DANGERS := {
	"sturm": ["Stürme", "Kurze Sicht, Schüsse gehen daneben"],
	"nebel": ["Dichter Nebel", "Kaum Sicht, gut zum Anschleichen"],
	"dunkel": ["Ewige Dämmerung", "Mündungsfeuer verrät jeden"],
	"truemmer": ["Trümmerregen", "Wracks stürzen vom Himmel"],
	"minen": ["Minenfelder", "Straßen vermint, Aufklärer voraus"],
}
const FOLK := {"dominat": "Dominat", "vael": "Vael", "schwarm": "Mutanten-Schwarm"}
## So viele Köpfe stehen am Boden: fester Teil und je Stärke 1. Gemessen an der gebauten Karte, geprüft von test/landing.gd.
const HEADS := {"dominat": [27, 91], "vael": [25, 89], "schwarm": [39, 184]}

var cell := 0
var name := ""
var look := "terra"
var number := 1                ## daraus würfelt der Boden seine Karte
var heat := 0
var gravity := 1.0
var dangers: Array[String] = []
var folk := ""                 ## wer am Boden sitzt, leer: niemand
var strength := 0.0
var level := 1
var mine := false              ## eigene Heimatwelt
var capital := false           ## Heimatwelt eines Gegners
var taken := false             ## am Boden erobert
var tries := 0                 ## so oft ist die Landung schon gescheitert


static func allowed(cfg: Dictionary, sim: BattleSim) -> bool:
	return cfg.get("ground", false) and sim.swarm == null and not cfg.has("galaxy") and not cfg.has("humans") and not cfg.has("swarm") and not cfg.has("purge")


## Läuft der Bodenkampf auf diesem Gerät? Das Handy ist noch nicht so weit, und die kleine Engine
## der fertigen Pakete ist ohne 3D gebaut.
static func can_land() -> bool:
	return Desk.on and ClassDB.can_instantiate(&"Camera3D") and ResourceLoader.exists("res://boden/gefecht.tscn")


## Ein Eintrag je Platz im Sonnensystem.
static func survey(sim: BattleSim, cfg: Dictionary) -> Array[WorldInfo]:
	var out: Array[WorldInfo] = []
	var foes := range(sim.teams.size()).filter(func(t: int) -> bool: return sim.teams[t].side != sim.eye)
	var level: int = cfg.get("level", 1)
	for c in sim.cells.size():
		var w := WorldInfo.new()
		var g := RandomNumberGenerator.new()
		g.seed = sim.layout * 131 + c * 7907 + 17
		w.cell = c
		w.number = 1 + absi(sim.layout * 131 + c * 7907) % 900000
		w.name = sim.cell_name(c)
		var cp: ControlPoint = sim.cells[c]
		var t := sim.home.find(c) if cp == null else -1
		w.look = cp.look if cp != null else sim.teams[t].fleet.faction.home_look
		var d: Array = TYPES[w.look]
		w.heat = g.randi_range(d[2], d[3])
		w.gravity = snappedf(g.randf_range(0.6, 1.4) if d[1] != Land.NONE else g.randf_range(1.9, 2.8), 0.1)
		w.dangers.assign(d[5])
		if not d[6].is_empty() and g.randf() < 0.55:
			w.dangers.append(d[6][g.randi() % d[6].size()])
		w.level = level
		if t >= 0:
			w.mine = sim.teams[t].side == sim.eye
			w.capital = not w.mine
			if w.capital:
				w._man(sim, t, 1.35)
		out.append(w)
	# Was der Gegner am Anfang besitzt, ist auch am Boden besetzt, nah an seiner Heimat am stärksten.
	# Auf einer Welt haben sich Mutanten eingenistet. Mehr als vier solche Welten wären zu viel Arbeit.
	var held: Array = cfg.get("held", [])
	for t: int in foes:
		var n := 0
		for cp in sim.claim(t, held[t]) if t < held.size() else []:
			var w := out[cp.cell]
			if n == 4 or w.land() == Land.NONE:
				continue
			w._man(sim, t, [1.1, 0.95, 0.8, 0.7][n])
			if n == 2:
				w.folk = "schwarm"
				w.strength = 0.8
			n += 1
	return out


## Eine Garnison dieser Mannschaft. Am Boden kämpft man selbst für die Union, als Gegner stehen dann Söldner des Dominats dort.
func _man(sim: BattleSim, t: int, power: float) -> void:
	folk = "vael" if sim.teams[t].fleet.faction.id == "vael" else "dominat"
	strength = power + (0.15 if level > 2 else 0.0)


func type() -> String:
	return TYPES[look][0]


func land() -> int:
	return TYPES[look][1]


func air() -> String:
	return TYPES[look][4]


func about() -> String:
	return TYPES[look][7]


func held() -> bool:
	return folk != "" and not taken


## Nach einer gescheiterten Landung fehlen dem Gegner Leute.
func power() -> float:
	return maxf(0.55, strength * pow(0.85, tries))


func heads() -> int:
	return roundi((HEADS[folk][0] + HEADS[folk][1] * power()) / 5.0) * 5 if held() else 0


func tanks() -> int:
	return 0 if not held() else 14 if power() >= 1.25 else 12


func grade() -> String:
	var p := power()
	return "schwach" if p < 0.8 else "mittel" if p < 1.2 else "stark"


## Der Auftrag für den Boden, siehe tools/boden/kompanie.gd.
func order(supply: int) -> Dictionary:
	return {"volk": folk, "haerte": clampi(level, 0, 2), "welt": land(), "wurf": number, "auftrag": "angriff", "nachschub": supply,
		"name": name, "aussehen": look, "gefahren": dangers.duplicate(), "staerke": power()}


## Eine einzelne Welt für den reinen Bodenkampf aus dem Menü.
static func single(look_: String, number_: int, folk_: String, level_: int) -> WorldInfo:
	var w := WorldInfo.new()
	var g := RandomNumberGenerator.new()
	g.seed = number_
	w.number = number_
	w.look = look_
	w.name = BattleSim.NAMES[g.randi() % BattleSim.NAMES.size()]
	var d: Array = TYPES[look_]
	w.heat = g.randi_range(d[2], d[3])
	w.gravity = snappedf(g.randf_range(0.6, 1.4), 0.1)
	w.dangers.assign(d[5])
	if not d[6].is_empty() and g.randf() < 0.55:
		w.dangers.append(d[6][g.randi() % d[6].size()])
	w.folk = folk_
	w.strength = [0.8, 1.0, 1.25][level_]
	w.level = level_
	return w
