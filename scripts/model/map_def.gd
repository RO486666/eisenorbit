class_name MapDef
extends Resource
## Eine Gefechtskarte: ein Sonnensystem. Die Planeten liegen auf Umlaufbahnen,
## ganz außen links und rechts die Heimatwelten mit den Werften.

@export var id := ""
@export var title := ""
@export var size_name := "Mittel"
@export_multiline var about := ""
## Startwert für Plätze, Planetenarten, Erz und Nebel, wenn das Gefecht keinen eigenen mitbringt.
@export var field_seed := 1
## Auch Sonne, Größe und Zahl der Welten sind jedes Mal andere.
@export var wild := false
## Für die Säuberung: Die Umlaufbahnen bleiben, dafür liegt alles viel weiter auseinander.
@export var frontier := false
## Für die Heimatverteidigung: 1 der Schwarm kommt von einer Seite, 2 von allen. Höchstens drei Planeten.
@export var lone := 0
@export var extent := Vector2(6000, 3600)
## Planeten je Umlaufbahn von innen nach außen, immer gerade. Außen zählen die Heimatwelten mit.
@export var rings := PackedInt32Array([2, 6])
## Sonnenart: gelb, rot, blau, loch
@export var sun := "gelb"
@export var sun_size := 320.0
## Zwei Sonnen, dazwischen ein Planet.
@export var twin := false
@export var ore_fields := 10
@export var ore_amount := 2600
## Paare von Nebeln (verbergen Schiffe) und Asteroidengürteln (bremsen große Schiffe).
@export var nebulas := 1
@export var belts := 1
@export var tint := Color.WHITE
## Heimatwelten. Mehr als zwei entstehen erst in rolled().
@export var homes := 2
## Nur für das Gefecht mit Bodenkampf: So sehen die Planeten reihum aus. Leer: gewürfelt.
@export var looks := PackedStringArray()

func size() -> Vector2:
	return extent

func planets() -> int:
	var n := 1 if twin else 0
	for r in rings:
		n += r
	return n

## Planeten (samt Heimatwelt), die für einen Rang 1..5 nötig sind.
func need(rank: int) -> int:
	if lone > 0:   # Hier kommt der Rang mit der Zeit.
		return 1
	return roundi(1.0 + [0.0, 0.13, 0.25, 0.36, 0.47][clampi(rank, 1, 5) - 1] * share())

## Planeten, um die sich je zwei Mannschaften streiten.
func share() -> float:
	return planets() * 2.0 / homes


const WILD_RINGS: Array = [[2, 6], [4, 6], [4, 8], [6, 8], [2, 4, 8], [2, 6, 10], [4, 8, 10]]

## Das System für diesen Startwert. Feste Karten bleiben für zwei Mannschaften, wie sie sind.
func rolled(layout: int, players := 2) -> MapDef:
	var m := _wild(layout) if wild else self
	return m if players <= 2 else m._widened(players)


## Dieselbe Sonne, aber Platz für drei oder mehr Heimatwelten.
func _widened(players: int) -> MapDef:
	var m: MapDef = duplicate()
	m.homes = players
	var each := clampi(roundi(planets() / 2.0), 4, 6)   # Welten je Mannschaft
	var split: Array = {4: [1, 3], 5: [2, 3], 6: [[1, 2, 3], [2, 4]][field_seed % 2]}[each]
	m.rings = PackedInt32Array(split.map(func(n: int) -> int: return n * players))
	var area := each * players * 7.2e6
	var shape := clampf(extent.x / extent.y, 1.25, 1.5)
	m.extent = Vector2(roundf(sqrt(area * shape) / 100.0) * 100.0, roundf(sqrt(area / shape) / 100.0) * 100.0)
	m.ore_fields = roundi(ore_fields / float(planets()) * each)   # je Mannschaft
	m.nebulas = maxi(1, roundi(nebulas * 2.0 / players))
	m.belts = maxi(1, roundi(belts * 2.0 / players))
	return m


func _wild(layout: int) -> MapDef:
	var g := RandomNumberGenerator.new()
	g.seed = layout * 7919 + 13
	var m: MapDef = duplicate()
	m.rings = rings if frontier else PackedInt32Array(WILD_RINGS[g.randi() % WILD_RINGS.size()])
	m.sun = ["gelb", "rot", "blau", "loch"][g.randi() % 4]
	m.sun_size = {"gelb": 390.0, "rot": 600.0, "blau": 370.0, "loch": 390.0}[m.sun] * g.randf_range(0.9, 1.12)
	m.twin = m.rings.size() == 2 and m.rings[0] >= 4 and m.sun != "loch" and g.randf() < 0.3
	if m.twin:
		m.sun_size = minf(m.sun_size, 330.0)
	var n := m.planets()
	var area := n * (9.0e6 if frontier else 6.9e6)
	var shape := g.randf_range(1.45, 1.95)
	m.extent = Vector2(roundf(sqrt(area * shape) / 100.0) * 100.0, roundf(sqrt(area / shape) / 100.0) * 100.0)
	m.extent = m.extent.max(Vector2(9400, 6000) + Vector2(900, 1500) * (m.rings.size() - 2))
	m.ore_fields = n
	m.nebulas = nebulas if frontier else g.randi_range(1, 4)
	m.belts = belts if frontier else g.randi_range(1, 3)
	m.tint = Color.from_hsv(g.randf(), 0.14, 1.05)
	return m
