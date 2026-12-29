class_name TeamState
extends RefCounted
## Wirtschaft, Ausbau und Bauliste einer Mannschaft.

class Job:
	var ship := 0
	var t := 0.0
	var total := 1.0

const QUEUE_MAX := 10
const SUPPLY_HARD_MAX := 260
const FLAT_MAX := 999
const WIDE_MAX := 2500          ## am PC mit Rechenkern: feste Sperre, mehr geht nur mit dem Cheat „Kein Flottenlimit“
const NO_LIMIT := 99999

var side := 0                    ## Bündnis: Wer dieselbe Zahl hat, kämpft zusammen.
var alive := true                ## Die Werft steht noch.
var front := Vector2.RIGHT       ## Blickrichtung der Werft
var fleet: Catalog.Fleet
var ships: Array[ShipDef] = []   ## Baupläne der eigenen Fraktion
var towers: Array[ShipDef] = []  ## Anlagen, die sie bauen kann
var flat := false                ## Jedes Schiff zählt 1, und das Limit geht bis 999.
var focus := -1                 ## KI: Auf diese Trefferzone zielen ihre Schiffe, siehe Unit.Part
var steady := false              ## Mensch: Alles außer Jägern bleibt ohne Befehl stehen und fliegt niemandem entgegen, siehe BattleSim._rigid.
var wide := false                ## PC: Das Limit liegt von Anfang an bei WIDE_MAX, der Ausbau „Kommando“ fällt weg.
var sectors := 1                 ## mit der Werft verbundene Planeten, samt Heimatwelt
var held := 1                    ## alle eigenen Planeten
var rank := 1                    ## höchster je erreichter Rang, bestimmt baubare Schiffe
var rank_t := 0.0                ## Sekunden Forschung am nächsten Rang
var ore := 900.0
var income := 0.0                ## Erz pro Sekunde, geglättet
var earned := 0.0                ## seit der letzten Sekunde
var charge := 1.0                ## So schnell laden Schilde und Module: Reaktor und Energiewelten.
var levels := PackedInt32Array([1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
var up_left := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
var queue: Array[Job] = []
## Fertige Schiffe warten im Hyperraum, bis sie jemand aufs Feld ruft. Anzahl je Bauplan.
var pool := PackedInt32Array()
var auto := true                 ## Neue Schiffe springen von selbst am Sammelpunkt ein.
var supply_used := 0
var supply_queued := 0
var supply_pool := 0             ## davon im Hyperraum
var supply_max := 82
var supply_plan := 82            ## ab wann die KI ihre Flotte für voll hält
var digs := 0                    ## Bergwerke bei verbundenen Planeten
var drones := 0
var drone_t := 0.0
var station: Unit
var rally := Vector2.ZERO
var income_factor := 1.0
var alarm_t := 0.0
## Feste Zuschläge aus der Kampagne.
var mod_damage := 1.0
var mod_hull := 1.0
var mod_income := 1.0
var mod_supply := 0
var bonus_supply := 0             ## kommt auf das Limit obendrauf, auch über die Obergrenze

## So oft nutzen die Mannschaften ihre Module von selbst, wenn es sich lohnt. 1 heißt sofort.
var wit := 1.0
var foreman: Foreman             ## Auto-Bau, nur beim Spieler
var manual := {}                 ## Module, die nur auf Knopfdruck auslösen: Kennung -> true
## Nur zum Testen, siehe Cheats: welche Schummeleien gerade gelten.
var cheats := {}

# Statistik
var built := 0
var lost := 0
var kills := 0
var mined := 0.0
var damage := 0.0

func waiting() -> int:
	var n := 0
	for k in pool:
		n += k
	return n

func damage_factor() -> float:
	return mod_damage * (1.0 + 0.10 * (levels[Catalog.Up.WEAPONS] - 1))

func shield_factor() -> float:
	return 1.0 + 0.15 * (levels[Catalog.Up.SHIELDS] - 1)

func hull_factor() -> float:
	return 1.0 + 0.10 * (levels[Catalog.Up.ARMOR] - 1)

func speed_factor() -> float:
	return 1.0 + 0.08 * (levels[Catalog.Up.ENGINES] - 1)

## Platz, den ein Bauauftrag im Flottenlimit braucht.
func room(d: ShipDef) -> int:
	return mini(1, d.supply) if flat else d.supply

## So viele Schiffe entstehen gleichzeitig: zwei, ab Werftstufe 3 drei. Am PC sind die Flotten größer, dort bringt jede Stufe einen Platz.
func slots() -> int:
	var yard: int = levels[Catalog.Up.YARD]
	return yard + 1 if wide else (3 if yard >= 3 else 2)


func queue_max() -> int:
	return QUEUE_MAX * 4 if wide else QUEUE_MAX

func plan(i: int) -> UpgradeDef:
	return Catalog.COMMAND_LONG if flat and i == Catalog.Up.COMMAND else Catalog.UPGRADES[i]

## Was für den nächsten Schritt dieses Ausbaus fehlt. Leer: nichts.
func upgrade_lock(i: int) -> String:
	var d := plan(i)
	var n := levels[i] - 1
	if n < d.ranks.size() and rank < d.ranks[n]:
		return "Rang %d" % d.ranks[n]
	return "Labor %d" % d.lab if levels[Catalog.Up.LAB] < d.lab else ""

## Was fehlt, um dieses Schiff zu bauen. Leer: nichts, nur noch Erz und Platz.
func ship_lock(d: ShipDef) -> String:
	if d.mega and levels[Catalog.Up.MEGA] < 2:
		return "Megawerft"
	if levels[Catalog.Up.LAB] < d.lab:
		return "Labor %d" % d.lab
	return "Rang %d" % d.rank if rank < d.rank and d.lab == 0 else ""

func drones_max() -> int:
	return 3 + levels[Catalog.Up.MINING]

func upgrade_cost(i: int) -> int:
	if wide and i == Catalog.Up.COMMAND:
		return 0
	var d := plan(i)
	return d.costs[levels[i] - 1] if levels[i] < d.max_level() else 0
