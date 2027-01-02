class_name Catalog
## Zentrale Liste aller Spieldaten. Neue .tres-Dateien hier eintragen.

## Reihenfolge der Baukarten. Platz SPECIAL füllt jede Fraktion mit ihrem eigenen Schiff.
const SPECIAL := 6
const SHIPS: Array[ShipDef] = [
	preload("res://data/ships/fighter.tres"),
	preload("res://data/ships/corvette.tres"),
	preload("res://data/ships/frigate.tres"),
	preload("res://data/ships/missile.tres"),
	preload("res://data/ships/destroyer.tres"),
	preload("res://data/ships/cruiser.tres"),
	preload("res://data/ships/special_union.tres"),
	preload("res://data/ships/carrier.tres"),
	preload("res://data/ships/battleship.tres"),
	preload("res://data/ships/dreadnought.tres"),
	# Ab hier Forschungsschiffe, sie stehen auf einer eigenen Seite der Bauliste.
	preload("res://data/ships/ion.tres"),
	preload("res://data/ships/siege.tres"),
	preload("res://data/ships/titan.tres"),
]
## So heißen die Admirale der KI, je Fraktion.
const CHIEFS := [["Brandt", "Harlan", "Reyes", "Novak", "Lindner"], ["Drakon", "Morvath", "Szar", "Vargo", "Kahn"], ["Ilyra", "Senna", "Aelis", "Nuvai", "Thalis"]]
const PLAIN := 10            ## so viele gewöhnliche Schiffe, dahinter die Forschungsschiffe
const TOWERS: Array[ShipDef] = [
	preload("res://data/ships/tower_flak.tres"),
	preload("res://data/ships/tower_plasma.tres"),
	preload("res://data/ships/tower_rocket.tres"),
	preload("res://data/ships/tower_shield.tres"),
	preload("res://data/ships/tower_mines.tres"),
	preload("res://data/ships/tower_drill.tres"),
]
const FACTIONS: Array[FactionDef] = [
	preload("res://data/factions/union.tres"),
	preload("res://data/factions/dominat.tres"),
	preload("res://data/factions/vael.tres"),
]
## Nicht spielbar, nur Gegner in der Verteidigung. Baukarten in der Reihenfolge von Swarm.Kind.
const SWARM := 3
const SWARM_FACTION: FactionDef = preload("res://data/factions/swarm.tres")
const SWARM_NEST: ShipDef = preload("res://data/ships/s_nest.tres")
const SWARM_SHIPS: Array[ShipDef] = [
	preload("res://data/ships/s_larva.tres"),
	preload("res://data/ships/s_biter.tres"),
	preload("res://data/ships/s_spiker.tres"),
	preload("res://data/ships/s_spitter.tres"),
	preload("res://data/ships/s_ripper.tres"),
	preload("res://data/ships/s_eater.tres"),
	preload("res://data/ships/s_brood.tres"),
	preload("res://data/ships/s_mother.tres"),
	preload("res://data/ships/s_pod.tres"),
	preload("res://data/ships/s_hive.tres"),
	preload("res://data/ships/s_spore.tres"),
]
const DRONE: ShipDef = preload("res://data/ships/drone.tres")
const BUILDER: ShipDef = preload("res://data/ships/builder.tres")
## Nur in der Heimatverteidigung: Ionenwall und Dyson-Sphäre, dazu ein Kommando, das bis 999 geht.
const WORKS: Array[ShipDef] = [preload("res://data/ships/tower_wall.tres"), preload("res://data/ships/tower_dyson.tres"), preload("res://data/ships/tower_outpost.tres")]
const FREIGHTER: ShipDef = preload("res://data/ships/freighter.tres")
const COMMAND_LONG: UpgradeDef = preload("res://data/upgrades/command_long.tres")
const STATION: ShipDef = preload("res://data/ships/station.tres")

## Alle Baupläne einer Fraktion mit eingerechneten Vor- und Nachteilen.
class Fleet:
	var faction: FactionDef
	var ships: Array[ShipDef] = []
	var towers: Array[ShipDef] = []
	var works: Array[ShipDef] = []   ## Anlagen der Heimatverteidigung
	var freighter: ShipDef           ## Händler auf den Handelswegen
	var drone: ShipDef
	var builder: ShipDef       ## Bauschiff, nur in der Säuberung
	var station: ShipDef

static var _fleets := {}

static func fleet(f: int) -> Fleet:
	f = clampi(f, 0, SWARM)
	if _fleets.has(f):
		return _fleets[f]
	if f == SWARM:
		_fleets[f] = _swarm()
		return _fleets[f]
	var out := Fleet.new()
	var fd := FACTIONS[f]
	out.faction = fd
	for i in SHIPS.size():
		var d := _tuned(fd.special if i == SPECIAL else SHIPS[i], fd)
		d.id = "special" if i == SPECIAL else d.id
		d.sprite = fd.id.left(1) + "_" + d.id
		_fit(d)
		if d.mega:
			d.title = fd.titan
		out.ships.append(d)
	for d in out.ships:
		if d.wing != null:
			d.wing = out.ships[0].duplicate()
			d.wing.count = 1
			d.wing.modules = [] as Array[ModuleDef]
	for d in TOWERS:
		out.towers.append(_tuned(d, fd))
	for d in WORKS:
		out.works.append(_tuned(d, fd))
	out.drone = _tuned(DRONE, fd)
	out.drone.sprite = fd.id.left(1) + "_drone"
	out.builder = _tuned(BUILDER, fd)
	out.freighter = _tuned(FREIGHTER, fd)
	out.station = STATION.duplicate()
	out.station.sprite = fd.id.left(1) + "_station"
	_fleets[f] = out
	return out

static func _swarm() -> Fleet:
	var out := Fleet.new()
	out.faction = SWARM_FACTION
	for d in SWARM_SHIPS:
		out.ships.append(d.duplicate())
	for d in out.ships:
		if d.wing != null:
			d.wing = out.ships[0].duplicate()
			d.wing.count = 1
	for d in TOWERS:
		out.towers.append(d.duplicate())
	out.drone = DRONE.duplicate()
	out.drone.sprite = "u_drone"
	out.station = SWARM_NEST.duplicate()
	return out

static func _tuned(src: ShipDef, fd: FactionDef) -> ShipDef:
	var d: ShipDef = src.duplicate()
	d.hull *= fd.hull
	d.shield *= fd.shield
	d.speed *= fd.speed
	d.turn *= sqrt(fd.speed)
	d.cost = roundi(d.cost * fd.cost / 5.0) * 5
	d.build_time *= fd.build_time
	d.regen += fd.regen
	var ws: Array[WeaponDef] = []
	for w in d.weapons:
		var c: WeaponDef = w.duplicate()
		c.damage *= fd.damage
		ws.append(c)
	d.weapons = ws
	return d

## Geschütze und Rumpfbreite kommen vom Modell der Fraktion.
static func _fit(d: ShipDef) -> void:
	var at: Array = Guns.AT.get(d.sprite, [])
	for i in mini(at.size(), d.weapons.size()):
		d.weapons[i].mounts = at[i]
		d.weapons[i].tube = d.length * float(Guns.TUBE[d.sprite][i])
	d.beam = d.length * float(Guns.BEAM.get(d.sprite, d.beam / d.length))

enum Up { YARD, REACTOR, MINING, WEAPONS, SHIELDS, COMMAND, ENGINES, ARMOR, LAB, MEGA }
const UPGRADES: Array[UpgradeDef] = [
	preload("res://data/upgrades/yard.tres"),
	preload("res://data/upgrades/reactor.tres"),
	preload("res://data/upgrades/mining.tres"),
	preload("res://data/upgrades/weapons.tres"),
	preload("res://data/upgrades/shields.tres"),
	preload("res://data/upgrades/command.tres"),
	preload("res://data/upgrades/engines.tres"),
	preload("res://data/upgrades/armor.tres"),
	preload("res://data/upgrades/lab.tres"),
	preload("res://data/upgrades/mega.tres"),
]

const MAPS: Array[MapDef] = [
	preload("res://data/maps/helion.tres"),
	preload("res://data/maps/frost.tres"),
	preload("res://data/maps/glut.tres"),
	preload("res://data/maps/zwilling.tres"),
	preload("res://data/maps/schlund.tres"),
	preload("res://data/maps/route.tres"),
	preload("res://data/maps/krone.tres"),
	preload("res://data/maps/thron.tres"),
	preload("res://data/maps/zufall.tres"),
]
## Systeme für das Gefecht mit Bodenkampf: immer eins gegen eins, und auf jeder Welt kann man landen.
const GROUND: Array[MapDef] = [
	preload("res://data/maps/veltheim.tres"),
	preload("res://data/maps/kharos.tres"),
	preload("res://data/maps/nifra.tres"),
	preload("res://data/maps/ayndor.tres"),
	preload("res://data/maps/aschekranz.tres"),
	preload("res://data/maps/sarvos.tres"),
]
## Das System für die Verteidigung, steht nicht zur Wahl.
const DEFENSE: MapDef = preload("res://data/maps/kelvara.tres")
## Unerforschte Systeme für die Säuberung, nach Größe.
const FRONTIER: Array[MapDef] = [
	preload("res://data/maps/neuland_0.tres"),
	preload("res://data/maps/neuland_1.tres"),
	preload("res://data/maps/neuland_2.tres"),
	preload("res://data/maps/neuland_3.tres"),
]

const HOMELAND: Array[MapDef] = [preload("res://data/maps/heimat_0.tres"), preload("res://data/maps/heimat_1.tres")]

static func map(id: String) -> MapDef:
	for m: MapDef in MAPS + GROUND + FRONTIER + HOMELAND:
		if m.id == id:
			return m
	return DEFENSE if id == DEFENSE.id else MAPS[0]

static func ship_index(id: String) -> int:
	for i in SHIPS.size():
		if SHIPS[i].id == id or (i == SPECIAL and id == "special"):
			return i
	return -1
