class_name Mirror
extends RefCounted
## Übersetzt Spielobjekte in Nummern und zurück, damit zwei Geräte über dieselben Schiffe reden können.
## Erfasst werden wie beim Einfrieren alle Skriptvariablen, siehe Snapshot.

const REF := 1               ## Vector3i(Nummer, REF, 0): ein Spielobjekt
const DEF := 2               ## Vector3i(Nummer, DEF, 0): ein Bauplan, eine Karte oder eine Fraktion

## „kern“ ist das Gefecht ohne die langen Listen. Es geht mehrmals je Sekunde hinüber, „sim“ nur zu Beginn.
const _LOCAL := ["_grid", "events", "fallen", "kern", "_kern_asked", "_moored", "_ahead", "fog", "me", "eye", "link", "echo", "sure"]
const _LONG := ["system", "map", "units", "team_units", "foes", "by_id", "zones", "cells", "shot_n", "shot_pos", "shot_vel", "shot_ttl", "shot_dmg", "shot_kind", "shot_team", "shot_weapon", "shot_target", "shot_by"]
## Gehört nur der Anzeige oder dem Rechenkern eines Geräts.
const _UNIT := ["selected", "fade", "gaze", "trained", "nr", "seers", "warp_seen"]

static var _scripts: Array = []        ## Art -> Skript
static var _props: Array = []          ## Art -> Variablennamen
static var _kind := {}                 ## Skript -> Art
static var _defs: Array = []
static var _def_nr := {}
static var _core := 0

var ids := {}                ## Objekt -> Nummer
var objs := {}               ## Nummer -> Objekt
var out: Array = []          ## Einträge fürs nächste Paket: [Nummer, Art, Werte]
var _next := 1
var _fresh: Array = []       ## noch zu beschreiben
var _whole := {}             ## beim Gesamtbild: schon beschrieben
var _all := false


static func _prepare() -> void:
	if not _scripts.is_empty():
		return
	Snapshot._book()
	for key: String in Snapshot._defs:
		_def_nr[key] = _defs.size()
		_defs.append(Snapshot._defs[key])
	var list := {"sim": BattleSim, "kern": BattleSim, "team": TeamState, "job": TeamState.Job, "unit": Unit, "point": ControlPoint, "ore": OreField,
		"zone": Zone, "mission": Mission, "foreman": Foreman, "mines": MineField, "system": StarSystem}
	for key: String in list:
		var skip: Array = {"sim": _LOCAL, "kern": _LOCAL + _LONG, "unit": _UNIT}.get(key, [])
		if key == "kern":
			_core = _scripts.size()
		else:
			_kind[list[key]] = _scripts.size()
		_scripts.append(list[key])
		_props.append(Snapshot._vars(list[key], skip))


func _init() -> void:
	_prepare()


# ------------------------------------------------------------------ Hinüber

func pack(v: Variant) -> Variant:
	var ty := typeof(v)
	if ty < TYPE_OBJECT or ty > TYPE_ARRAY:
		return v
	if ty == TYPE_OBJECT:
		return _pack_object(v) if v != null and is_instance_valid(v) else null
	if ty == TYPE_ARRAY:
		var a := []
		for x: Variant in v:
			a.append(pack(x))
		return a
	if ty == TYPE_DICTIONARY:
		var d := {}
		for x: Variant in v:
			d[pack(x)] = pack(v[x])
		return d
	return null


func _pack_object(o: Object) -> Variant:
	if o is Unit and not o.alive and o.def.role != ShipDef.Role.STATION:   # Gefallene Werften braucht die Anzeige noch.
		return null
	if ids.has(o):
		if _all and not _whole.has(o):
			_whole[o] = true
			_fresh.append(o)
		return Vector3i(ids[o], REF, 0)
	var key: String = "karte/" + o.id if o is MapDef else Snapshot._names.get(o, "")   # Gewürfelte Karten entstehen drüben neu.
	if key != "":
		return Vector3i(_def_nr[key], DEF, 0)
	if o is RandomNumberGenerator:
		return PackedInt64Array([o.seed, o.state])
	if not _kind.has(o.get_script()):
		return null
	name_it(o, _next)
	_next += 1
	_whole[o] = true
	_fresh.append(o)
	return Vector3i(ids[o], REF, 0)


func name_it(o: Object, nr: int) -> void:
	ids[o] = nr
	objs[nr] = o


## Beschreibt ein Objekt fürs nächste Paket.
func describe(o: Object, core := false) -> void:
	if not ids.has(o):
		pack(o)   # steht damit in _fresh
		return
	_write(o, _core if core else _kind[o.get_script()])


func _write(o: Object, k: int) -> void:
	var vals := []
	for p: String in _props[k]:
		vals.append(pack(o.get(p)))
	out.append([ids[o], k, vals])


## Alle Einträge samt dem, worauf sie zeigen und was drüben noch keiner kennt.
func flush() -> Array:
	while not _fresh.is_empty():
		var o: Object = _fresh.pop_back()
		_write(o, _kind[o.get_script()])
	var done := out
	out = []
	return done


## Gesamtbild für jemanden, der neu dazukommt.
func whole(root: Variant) -> Array:
	var before := out
	out = []
	_all = true
	_whole.clear()
	var top: Variant = pack(root)
	var list := flush()
	_all = false
	_whole.clear()
	out = before
	return [top, list]


## Vergisst zerstörte Schiffe und Erledigtes. keep: was es außer Schiffen noch gibt.
func tidy(keep: Dictionary) -> void:
	for o: Object in ids.keys():
		if o is Unit and not o.alive and o.def.role != ShipDef.Role.STATION or not keep.is_empty() and (o is TeamState.Job or o is Mission or o is MineField) and not keep.has(o):
			objs.erase(ids[o])
			ids.erase(o)


# ------------------------------------------------------------------ Herüber

func unpack(v: Variant) -> Variant:
	var ty := typeof(v)
	if ty == TYPE_VECTOR3I:
		return objs.get(v.x) if v.y == REF else (_defs[v.x] if v.x >= 0 and v.x < _defs.size() else null)
	if ty == TYPE_ARRAY:
		var a := []
		for x: Variant in v:
			a.append(unpack(x))
		return a
	if ty == TYPE_DICTIONARY:
		var d := {}
		for x: Variant in v:
			d[unpack(x)] = unpack(v[x])
		return d
	if ty == TYPE_PACKED_INT64_ARRAY:
		var r := RandomNumberGenerator.new()
		r.seed = v[0]
		r.state = v[1]
		return r
	return v


func apply(list: Array) -> void:
	for e: Array in list:
		if not objs.has(e[0]):
			name_it(_scripts[e[1]].new(), e[0])
	for e: Array in list:
		var o: Object = objs[e[0]]
		var names: PackedStringArray = _props[e[1]]
		var vals: Array = e[2]
		var seen: int = o.seen if o is Unit and o.def != null and o.def.role == ShipDef.Role.STATION else 0
		for i in names.size():
			var v: Variant = unpack(vals[i])
			var have: Variant = o.get(names[i])
			var ty := typeof(have)
			if ty == TYPE_ARRAY:
				if v is Array:
					have.assign(v if not o is Mission else v.filter(func(x: Variant) -> bool: return x != null))   # Tote stehen nicht mehr auf der Liste.
			elif v != null or ty == TYPE_NIL or ty == TYPE_OBJECT:
				o.set(names[i], v)
		if seen != 0:   # Welche Werften entdeckt sind, weiß jedes Gerät für seine Seite selbst.
			o.seen = seen
