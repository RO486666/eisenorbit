class_name Snapshot
## Friert ein laufendes Gefecht vollständig in eine Datei ein und taut es wieder auf.
## Alle Spielobjekte werden über ihre Skriptvariablen erfasst, Verweise untereinander bleiben
## erhalten. Neue Variablen sind damit von selbst dabei, fehlende behalten ihren Startwert.

## Erhöhen, wenn alte Stände nicht mehr passen, etwa nach Umbauten an Karten oder Regeln.
const FORMAT := 4
const FILE := "user://eingefroren.bin"
const MARK := 0x4f424945

## Skriptklassen, die im Spielstand vorkommen dürfen.
static func _kinds() -> Dictionary:
	return {"sim": BattleSim, "team": TeamState, "job": TeamState.Job, "unit": Unit, "point": ControlPoint, "ore": OreField,
		"zone": Zone, "mission": Mission, "swarm": Swarm, "purge": Purge, "siege": Siege, "trade": Trade, "foreman": Foreman, "fog": Fog, "camp": Camp, "mines": MineField, "ai": AiCommander, "profile": AiCommander.Profile, "wreck": BattleView.Wreck}

## Wird nach dem Laden neu berechnet statt gespeichert.
const SKIP := {"sim": ["system", "_grid", "events", "fallen", "kern", "_kern_asked", "_moored", "_ahead"]}

static var _names := {}    ## Bauplan -> Schlüssel
static var _defs := {}     ## Schlüssel -> Bauplan


## Baupläne, Karten und Fraktionen stehen nicht im Stand, nur ihr Schlüssel.
static func _register(key: String, o: Object) -> void:
	if o == null or _names.has(o):
		return
	_names[o] = key
	_defs[key] = o
	if o is ShipDef:
		for i in (o as ShipDef).weapons.size():
			_register("%s/w%d" % [key, i], (o as ShipDef).weapons[i])
		_register(key + "/wing", (o as ShipDef).wing)


static func _book() -> void:
	if not _names.is_empty():
		return
	for f in Catalog.SWARM + 1:
		var fl := Catalog.fleet(f)
		var id := fl.faction.id
		_register("fraktion/" + id, fl.faction)
		_register("flotte/" + id, fl)
		for d: ShipDef in fl.ships + fl.towers + fl.works:
			_register("%s/%s" % [id, d.id], d)
		_register(id + "/drohne", fl.drone)
		_register(id + "/werft", fl.station)
		_register(id + "/bauschiff", fl.builder)
		_register(id + "/frachter", fl.freighter)
	for m: MapDef in Catalog.MAPS + Catalog.GROUND + Catalog.FRONTIER + Catalog.HOMELAND + [Catalog.DEFENSE]:
		_register("karte/" + m.id, m)
	_register("wache/leicht", BattleSim._GUN_LIGHT)
	_register("wache/schwer", BattleSim._GUN_HEAVY)


static func _vars(s: Script, skip: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for p in s.get_script_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not skip.has(p.name):
			out.append(p.name)
	return out


# ------------------------------------------------------------------ Schreiben

class Freezer:
	var kinds := {}      ## Skript -> Name
	var props := {}      ## Name -> Variablennamen
	var ids := {}
	var list: Array = []
	var out: Array = []

	func _init() -> void:
		var k := Snapshot._kinds()
		for n: String in k:
			kinds[k[n]] = n
			props[n] = Snapshot._vars(k[n], SKIP.get(n, []))

	func run(root: Dictionary) -> Dictionary:
		var top: Variant = pack(root)
		var i := 0
		while i < list.size():   # wächst, solange neue Objekte auftauchen
			var o: Object = list[i]
			var n: String = kinds[o.get_script()]
			var vals := []
			for p: String in props[n]:
				vals.append(pack(o.get(p)))
			out.append([n, vals])
			i += 1
		return {"format": FORMAT, "props": props, "objects": out, "root": top}

	func pack(v: Variant) -> Variant:
		match typeof(v):
			TYPE_OBJECT:
				if v == null or not is_instance_valid(v):
					return null
				if v is MapDef:   # auch gewürfelte Karten, sie entstehen beim Auftauen neu
					return {"d": "karte/" + v.id}
				if Snapshot._names.has(v):
					return {"d": Snapshot._names[v]}
				if v is RandomNumberGenerator:
					return {"r": [v.seed, v.state]}
				if ids.has(v):
					return {"o": ids[v]}
				if not kinds.has((v as Object).get_script()):
					push_warning("Nicht einzufrieren: %s" % v)
					return null
				ids[v] = list.size()
				list.append(v)
				return {"o": ids[v]}
			TYPE_ARRAY:
				var a := []
				for x: Variant in v:
					a.append(pack(x))
				return a
			TYPE_DICTIONARY:
				return {"k": pack(v.keys()), "v": pack(v.values())}
		return v


# ------------------------------------------------------------------ Lesen

class Thawer:
	var objects: Array = []
	var broken := false

	func run(d: Dictionary) -> Variant:
		var k := Snapshot._kinds()
		for e: Array in d.objects:
			objects.append(k[e[0]].new())
		for i in objects.size():
			var names: PackedStringArray = d.props[d.objects[i][0]]
			var vals: Array = d.objects[i][1]
			var o: Object = objects[i]
			for j in names.size():
				var v: Variant = unpack(vals[j])
				var have: Variant = o.get(names[j])
				if have is Array and v is Array:
					have.assign(v)   # behält den Typ der Liste
				elif v != null or typeof(have) == TYPE_NIL or typeof(have) == TYPE_OBJECT:
					o.set(names[j], v)
		return unpack(d.root)

	func unpack(v: Variant) -> Variant:
		if v is Array:
			var a := []
			for x: Variant in v:
				a.append(unpack(x))
			return a
		if v is Dictionary:
			if v.has("o"):
				return objects[v.o]
			if v.has("d"):
				if not Snapshot._defs.has(v.d):
					broken = true
				return Snapshot._defs.get(v.d)
			if v.has("r"):
				var r := RandomNumberGenerator.new()
				r.seed = v.r[0]
				r.state = v.r[1]
				return r
			var out := {}
			var keys: Array = unpack(v.k)
			var vals: Array = unpack(v.v)
			for i in keys.size():
				out[keys[i]] = vals[i]
			return out
		return v


## state ist ein Wörterbuch mit beliebigen Werten und Spielobjekten. head steht lesbar davor,
## damit das Menü nicht alles auftauen muss.
static func save(state: Dictionary, head: Dictionary) -> bool:
	_book()
	var bytes := var_to_bytes(Freezer.new().run(state))
	var f := FileAccess.open(FILE + ".neu", FileAccess.WRITE)
	if f == null:
		push_warning("Einfrieren fehlgeschlagen: %d" % FileAccess.get_open_error())
		return false
	head = head.merged({"format": FORMAT, "size": bytes.size()})
	f.store_32(MARK)
	f.store_var(head)
	var packed := bytes.compress(FileAccess.COMPRESSION_ZSTD)
	f.store_32(packed.size())
	f.store_buffer(packed)
	f.close()
	return DirAccess.rename_absolute(FILE + ".neu", FILE) == OK


## Kopf des Spielstands oder {} ohne brauchbaren Stand.
static func peek() -> Dictionary:
	if not FileAccess.file_exists(FILE):
		return {}
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null or f.get_32() != MARK:
		return {}
	var h: Variant = f.get_var()
	return h if h is Dictionary and h.get("format", 0) == FORMAT else {}


## Liefert den Stand und löscht die Datei: Sollte er das Spiel zum Absturz bringen,
## startet es beim nächsten Mal normal.
static func take() -> Dictionary:
	var h := peek()
	if h.is_empty():
		clear()
		return {}
	var f := FileAccess.open(FILE, FileAccess.READ)
	f.get_32()
	f.get_var()
	var packed := f.get_buffer(f.get_32())
	f.close()
	clear()
	var bytes := packed.decompress(h.size, FileAccess.COMPRESSION_ZSTD)
	if bytes.is_empty():
		return {}
	var d: Variant = bytes_to_var(bytes)
	if not d is Dictionary or d.get("format", 0) != FORMAT:
		return {}
	_book()
	var t := Thawer.new()
	var out: Variant = t.run(d)
	if t.broken or not out is Dictionary:
		return {}
	for ts in (out.sim as BattleSim).teams:   # Stand von vor 1.0.0.14: neue Ausbauten und Schiffe ergänzen
		while ts.levels.size() < Catalog.UPGRADES.size():
			ts.levels.append(1)
		ts.up_left.resize(Catalog.UPGRADES.size())
		if not (out.sim.swarm is Purge and ts.side == 0) and not (out.sim.camp != null and out.sim.teams[out.sim.camp.team] == ts):   # dort kommt das Bauschiff dazu
			ts.ships = ts.fleet.ships
		ts.pool.resize(ts.ships.size())
		if ts.towers.is_empty():   # Stand von vor 1.0.0.17
			ts.towers = ts.fleet.towers
		elif ts.flat:   # Stand von 1.0.0.17: Vorposten und Handel fehlen
			ts.towers = ts.fleet.towers + ts.fleet.works
	for u: Unit in out.sim.units:   # Stand von vor 1.0.0.23: Trefferzonen fehlen
		u.fit_parts()
	(out.sim as BattleSim).rebuild()
	if (out.sim as BattleSim).fog.cols == 0:   # Stand von vor 1.0.0.15: Da kannte man die ganze Karte.
		out.sim.fog = Fog.new()
		out.sim.fog.setup(out.sim)
		out.sim.fog.reveal(out.sim)
	return out


static func clear() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
