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
]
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
const DRONE: ShipDef = preload("res://data/ships/drone.tres")
const STATION: ShipDef = preload("res://data/ships/station.tres")

## Alle Baupläne einer Fraktion mit eingerechneten Vor- und Nachteilen.
class Fleet:
	var faction: FactionDef
	var ships: Array[ShipDef] = []
	var towers: Array[ShipDef] = []
	var drone: ShipDef
	var station: ShipDef

static var _fleets := {}

static func fleet(f: int) -> Fleet:
	f = clampi(f, 0, FACTIONS.size() - 1)
	if _fleets.has(f):
		return _fleets[f]
	var out := Fleet.new()
	var fd := FACTIONS[f]
	out.faction = fd
	for i in SHIPS.size():
		var d := _tuned(fd.special if i == SPECIAL else SHIPS[i], fd)
		d.id = "special" if i == SPECIAL else d.id
		d.sprite = fd.id.left(1) + "_" + d.id
		out.ships.append(d)
	for d in out.ships:
		if d.wing != null:
			d.wing = out.ships[0].duplicate()
			d.wing.count = 1
	for d in TOWERS:
		out.towers.append(_tuned(d, fd))
	out.drone = _tuned(DRONE, fd)
	out.drone.sprite = fd.id.left(1) + "_drone"
	out.station = STATION.duplicate()
	out.station.sprite = fd.id.left(1) + "_station"
	_fleets[f] = out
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

enum Up { YARD, REACTOR, MINING, WEAPONS, SHIELDS, COMMAND }
const UPGRADES: Array[UpgradeDef] = [
	preload("res://data/upgrades/yard.tres"),
	preload("res://data/upgrades/reactor.tres"),
	preload("res://data/upgrades/mining.tres"),
	preload("res://data/upgrades/weapons.tres"),
	preload("res://data/upgrades/shields.tres"),
	preload("res://data/upgrades/command.tres"),
]

enum Ab { VOLLEY, SURGE, STRIKE, JUMP }
const ABILITIES: Array[AbilityDef] = [
	preload("res://data/abilities/volley.tres"),
	preload("res://data/abilities/surge.tres"),
	preload("res://data/abilities/strike.tres"),
	preload("res://data/abilities/jump.tres"),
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

static func map(id: String) -> MapDef:
	for m in MAPS:
		if m.id == id:
			return m
	return MAPS[0]

static func ship_index(id: String) -> int:
	for i in SHIPS.size():
		if SHIPS[i].id == id or (i == SPECIAL and id == "special"):
			return i
	return -1
