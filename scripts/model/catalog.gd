class_name Catalog
## Zentrale Liste aller Spieldaten. Neue .tres-Dateien hier eintragen.

const SHIPS: Array[ShipDef] = [
	preload("res://data/ships/fighter.tres"),
	preload("res://data/ships/corvette.tres"),
	preload("res://data/ships/frigate.tres"),
	preload("res://data/ships/missile.tres"),
	preload("res://data/ships/cruiser.tres"),
	preload("res://data/ships/carrier.tres"),
	preload("res://data/ships/battleship.tres"),
	preload("res://data/ships/dreadnought.tres"),
]
const DRONE: ShipDef = preload("res://data/ships/drone.tres")
const STATION: ShipDef = preload("res://data/ships/station.tres")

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
	preload("res://data/maps/rand.tres"),
	preload("res://data/maps/drift.tres"),
	preload("res://data/maps/eisen.tres"),
	preload("res://data/maps/kessel.tres"),
	preload("res://data/maps/anker.tres"),
	preload("res://data/maps/graben.tres"),
	preload("res://data/maps/krone.tres"),
	preload("res://data/maps/thron.tres"),
]

static func map(id: String) -> MapDef:
	for m in MAPS:
		if m.id == id:
			return m
	return MAPS[0]

static func ship_index(id: String) -> int:
	for i in SHIPS.size():
		if SHIPS[i].id == id:
			return i
	return -1
