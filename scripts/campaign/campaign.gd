class_name Campaign
extends RefCounted
## Der Feldzug auf der Galaxiekarte: Besitz, Nachschub, Flotte, Forschung, Runden.

const TECHS := [
	{"title": "Panzerung", "effect": "+4 % Hülle", "icon": "ic_shield"},
	{"title": "Zielrechner", "effect": "+4 % Schaden", "icon": "ic_weapon"},
	{"title": "Logistik", "effect": "+10 % Erz im Gefecht", "icon": "ic_mining"},
	{"title": "Vorräte", "effect": "+250 Erz zum Start", "icon": "ic_ore"},
	{"title": "Admiralität", "effect": "+6 Flotte, +6 Limit im Gefecht", "icon": "ic_command"},
	{"title": "Vorposten", "effect": "Werft startet höher ausgebaut", "icon": "ic_yard"},
]
const TECH_MAX := 5
const BONUS_TITLES := ["", "Erzwelt", "Werftwelt", "Forschungswelt", "Festung"]
const BONUS_TEXTS := ["", "+150 Erz zu Beginn jedes Gefechts", "Schiffe 12 % billiger", "Forschung 10 % billiger", "Nachbarsysteme verteidigen sich besser"]
## So viel Flottenlimit darf ein Gefecht zusätzlich einbringen.
const KEEP_EXTRA := 8
const DEFENSE_MAX := 4
## Ab so vielen eigenen Systemen ist ein Schiffstyp im Feldzug kaufbar.
const SHIP_UNLOCK := [0, 0, 0, 3, 3, 5, 5, 7]

var difficulty := 1
var round_no := 1
var credits := 350
var owner := {}
var defense := {}
var fleet := PackedInt32Array([2, 2, 2, 0, 0, 0, 0, 0])
var tech := PackedInt32Array([0, 0, 0, 0, 0, 0])
var enemy_power := 700.0
## Angriff des Gegners, der auf eine Entscheidung wartet: Zielsystem oder "".
var pending := ""
var pending_power := 0.0
var news: Array = []
var result := 0          ## 0 läuft, 1 gewonnen, -1 verloren
var battles := 0
var rng := RandomNumberGenerator.new()


static func start(level: int) -> Campaign:
	var c := Campaign.new()
	c.difficulty = level
	c.rng.randomize()
	for s in Catalog.SECTORS:
		c.owner[s.id] = s.start_owner
		c.defense[s.id] = s.defense
	c.news = ["Willkommen, Kommandant. Erobere den Blutthron und halte Neu Kiel."]
	return c


static func sector(id: String) -> SectorDef:
	for s in Catalog.SECTORS:
		if s.id == id:
			return s
	return null


func owned(t: int) -> Array:
	return owner.keys().filter(func(k: String) -> bool: return owner[k] == t)


## Systeme mit ununterbrochener Verbindung zur Hauptwelt.
func supplied(t: int) -> Array:
	var cap := "heim" if t == 0 else "thron"
	if owner[cap] != t:
		return []
	var open := [cap]
	var out := [cap]
	while not open.is_empty():
		var id: String = open.pop_back()
		for l in sector(id).links:
			if owner[l] == t and l not in out:
				out.append(l)
				open.append(l)
	return out


func income(t := 0) -> int:
	var ok := supplied(t)
	var sum := 0.0
	for id: String in owned(t):
		sum += sector(id).income * (1.0 if id in ok else 0.25)
	return int(sum)


func bonus_count(b: SectorDef.Bonus) -> int:
	var ok := supplied(0)
	return ok.filter(func(id: String) -> bool: return sector(id).bonus == b).size()


func ship_price(i: int) -> int:
	return int(Catalog.SHIPS[i].cost * 0.26 * pow(0.88, bonus_count(SectorDef.Bonus.SHIPYARD)) / 5.0) * 5


func tech_price(i: int) -> int:
	return int((180 + 190 * tech[i]) * pow(0.9, bonus_count(SectorDef.Bonus.RESEARCH)) / 5.0) * 5


func defense_price(id: String) -> int:
	return 140 * int(defense[id])


func fleet_supply() -> int:
	var s := 0
	for i in 8:
		s += fleet[i] * Catalog.SHIPS[i].supply
	return s


func fleet_max() -> int:
	return 26 + 3 * owned(0).size() + 6 * tech[4]


func ship_unlocked(i: int) -> bool:
	return owned(0).size() >= SHIP_UNLOCK[i]


func can_buy(i: int) -> bool:
	return ship_unlocked(i) and credits >= ship_price(i) and fleet_supply() + Catalog.SHIPS[i].supply <= fleet_max()


func buy(i: int) -> bool:
	if not can_buy(i):
		return false
	credits -= ship_price(i)
	fleet[i] += 1
	return true


func research(i: int) -> bool:
	if tech[i] >= TECH_MAX or credits < tech_price(i):
		return false
	credits -= tech_price(i)
	tech[i] += 1
	return true


func fortify(id: String) -> bool:
	if owner[id] != 0 or defense[id] >= DEFENSE_MAX or credits < defense_price(id):
		return false
	credits -= defense_price(id)
	defense[id] += 1
	return true


func can_attack(id: String) -> bool:
	if owner[id] == 0 or pending != "" or result != 0:
		return false
	var ok := supplied(0)
	for l in sector(id).links:
		if l in ok:
			return true
	return false


func fleet_value() -> float:
	var v := 0.0
	for i in 8:
		v += fleet[i] * Catalog.SHIPS[i].cost
	return v


# ---------------------------------------------------------------- Gefechte

## Einstellungen für BattleSim und die KI.
func battle_config(id: String, defending: bool) -> Dictionary:
	var s := sector(id)
	var d: int = defense[id]
	var pirates: bool = owner[id] == -1
	var mine := {
		"ore": 900.0 + 250.0 * tech[3] + 150.0 * bonus_count(SectorDef.Bonus.MINE),
		"hull": 1.0 + 0.04 * tech[0], "damage": 1.0 + 0.04 * tech[1],
		"income": 1.0 + 0.10 * tech[2], "supply": 6 * tech[4],
		"levels": _levels(maxi(1 + (tech[5] + 1) / 2, d + _fort(id) if defending else 1)),
	}
	var foe_d := (2 + difficulty / 2 if defending else d)
	var power := pending_power if defending else (300.0 + 200.0 * d if pirates else 500.0 * d + enemy_power * 0.4)
	# Der Gegner stellt sich auf deine Flotte ein, je Schwierigkeit und Verteidigung stärker.
	var match_up: float = [0.35, 0.62, 0.85][difficulty] * (0.7 + 0.13 * foe_d) * (0.7 if pirates else 1.0)
	power = maxf(power, fleet_value() * match_up)
	var foe := {"ore": 600.0 + 350.0 * foe_d, "levels": _levels(foe_d), "income": 1.0 + 0.08 * foe_d, "supply": 8 * foe_d}
	if not pirates or defending:   # Das Dominion rüstet mit der Zeit auf.
		var drill: float = 0.02 * mini(round_no, 15) * [0.3, 0.8, 1.2][difficulty]
		foe["hull"] = 1.0 + drill
		foe["damage"] = 1.0 + drill
	return {
		"sector": s, "seed": s.field_seed + round_no, "fleets": [fleet.duplicate(), make_fleet(power, foe_d)],
		"mods": [mine, foe], "profile": s.field_seed % 3,
		"level": maxi(0, difficulty - 1) if pirates else difficulty,
		"title": ("Verteidigung: " if defending else "Angriff: ") + s.title,
	}


func _fort(id: String) -> int:
	for l in sector(id).links:
		if owner[l] == 0 and sector(l).bonus == SectorDef.Bonus.FORTRESS:
			return 1
	return 0


static func _levels(d: int) -> PackedInt32Array:
	return PackedInt32Array([mini(d, 3), maxi(1, d - 1), d, maxi(1, d - 1), maxi(1, d - 1), 1 + d / 2])


func make_fleet(power: float, d: int) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var top: int = [2, 2, 4, 6, 7][clampi(d, 0, 4)]
	for guard in 80:
		var i := rng.randi_range(0, top)
		var c := Catalog.SHIPS[i].cost
		# Bei großem Budget seltener kleine Schiffe, sonst wird der Schwarm zu groß.
		if c < power * 0.06 and rng.randf() < 0.7:
			continue
		if c <= power and c < maxf(power * 0.6, 450.0):
			out[i] += 1
			power -= c
		if power < 120.0:
			break
	return out


## left = überlebende Schiffe je Typ. outcome: 1 Sieg, 0 Rückzug, -1 Niederlage.
func finish_battle(id: String, defending: bool, outcome: int, left: PackedInt32Array) -> Dictionary:
	battles += 1
	var rep := {"credits": 0, "sold": 0}
	var s := sector(id)
	if outcome < 0:
		for i in 8:
			left[i] = left[i] / 2
	# Höchstens etwas mehr Flotte als vorher heimbringen, der Rest wird verkauft.
	var cap := mini(fleet_max(), fleet_supply() + KEEP_EXTRA)
	fleet = left
	for i in range(0, 8):
		while fleet[i] > 0 and fleet_supply() > cap:
			fleet[i] -= 1
			rep.sold += int(ship_price(i) * 0.25)
	credits += rep.sold
	if defending:
		pending = ""
		if outcome > 0:
			rep.credits = 120 + 40 * int(defense[id])
			enemy_power = maxf(300.0, enemy_power - pending_power * 0.6)
			news.push_front("%s gehalten." % s.title)
		else:
			_lose(id)
	elif outcome > 0:
		rep.credits = 150 + s.income
		owner[id] = 0
		defense[id] = 1
		news.push_front("%s erobert." % s.title)
		if id == "thron":
			result = 1
	credits += rep.credits
	if result == 0:
		end_round()
	return rep


func _lose(id: String) -> void:
	owner[id] = 1
	defense[id] = 1
	news.push_front("%s ging verloren." % sector(id).title)
	if id == "heim":
		result = -1


## Chance, einen Angriff ohne eigenes Zutun abzuwehren.
func auto_odds() -> float:
	var mine: float = fleet_value() * (1.0 + 0.05 * (tech[0] + tech[1])) + 550.0 * (defense[pending] + _fort(pending))
	return clampf(mine / (mine + pending_power * 1.15), 0.05, 0.95)


func auto_defend() -> bool:
	var ok := rng.randf() < auto_odds()
	var id := pending
	pending = ""
	var loss := 0.25 if ok else 0.5
	for i in 8:
		for k in fleet[i]:
			if rng.randf() < loss:
				fleet[i] -= 1
	if ok:
		credits += 60
		enemy_power = maxf(300.0, enemy_power - pending_power * 0.5)
		news.push_front("%s wurde gehalten, aber mit Verlusten." % sector(id).title)
	else:
		_lose(id)
	return ok


# ---------------------------------------------------------------- Runde

func end_round() -> void:
	round_no += 1
	credits += income()
	_enemy_turn()
	if news.size() > 6:
		news.resize(6)


func _enemy_turn() -> void:
	enemy_power += income(1) * [0.55, 0.85, 1.15][difficulty]
	if round_no <= [4, 3, 2][difficulty]:
		return
	if rng.randf() > [0.35, 0.5, 0.65][difficulty]:
		return
	var targets := []
	for id: String in supplied(1):
		for l in sector(id).links:
			if owner[l] != 1 and l not in targets:
				targets.append(l)
	if targets.is_empty():
		return
	# Schwach verteidigte und reiche Ziele zuerst.
	var lure := {}
	for id: String in targets:
		lure[id] = _lure(id)
	targets.sort_custom(func(a: String, b: String) -> bool: return lure[a] > lure[b])
	var t: String = targets[0] if rng.randf() < 0.7 else targets[rng.randi() % targets.size()]
	if owner[t] == -1:
		if enemy_power > 350.0 * defense[t]:
			owner[t] = 1
			enemy_power -= 180.0 * defense[t]
			news.push_front("Das Rote Dominion besetzt %s." % sector(t).title)
	else:
		pending = t
		pending_power = clampf(enemy_power * rng.randf_range(0.45, 0.7), 400.0, 12000.0)
		news.push_front("Angriff auf %s!" % sector(t).title)


func _lure(id: String) -> float:
	return sector(id).income - 45.0 * defense[id] + (30.0 if owner[id] == 0 else 0.0) + rng.randf() * 40.0


# ---------------------------------------------------------------- Speichern

const FIELDS := ["difficulty", "round_no", "credits", "owner", "defense", "enemy_power", "pending", "pending_power", "news", "result", "battles"]

func to_dict() -> Dictionary:
	var d := {"version": 1, "fleet": Array(fleet), "tech": Array(tech)}
	for f: String in FIELDS:
		d[f] = get(f)
	return d


static func from_dict(d: Dictionary) -> Campaign:
	if int(d.get("version", 0)) != 1:
		return null
	var c := Campaign.new()
	c.rng.randomize()
	for f: String in FIELDS:
		var v: Variant = d[f]
		if v is float and typeof(c.get(f)) == TYPE_INT:
			v = int(v)
		c.set(f, v)
	for s in Catalog.SECTORS:   # JSON kennt nur Kommazahlen
		c.owner[s.id] = int(c.owner.get(s.id, s.start_owner))
		c.defense[s.id] = int(c.defense.get(s.id, s.defense))
	c.fleet = PackedInt32Array(d.fleet)
	c.tech = PackedInt32Array(d.tech)
	return c
