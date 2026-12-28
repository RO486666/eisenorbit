extends Node
## Einstellungen, Spielstand und Abstände für Kamera-Aussparungen.

const SAVE := "user://feldzug.json"
const SETTINGS := "user://einstellungen.json"

var settings := {"sound": true, "music": true, "haptics": true, "effects": true, "tips": true, "level": 1}
var campaign: Campaign


func _enter_tree() -> void:
	var s := _read(SETTINGS)
	for k: String in settings:
		if s.has(k):
			settings[k] = int(s[k]) if k == "level" else bool(s[k])
	var c := _read(SAVE)
	if not c.is_empty():
		campaign = Campaign.from_dict(c)


func save_settings() -> void:
	_write(SETTINGS, settings)


func save_campaign() -> void:
	if campaign != null:
		_write(SAVE, campaign.to_dict())


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}


## Erst vollständig in eine Nebendatei, dann tauschen: kein halber Spielstand bei Absturz.
func _write(path: String, d: Dictionary) -> void:
	var f := FileAccess.open(path + ".neu", FileAccess.WRITE)
	if f == null:
		push_warning("Speichern fehlgeschlagen: %s" % path)
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(path + ".neu", path)


## Ränder links, oben, rechts, unten in Oberflächen-Einheiten.
func margins() -> Vector4:
	var base := Vector4(14, 8, 14, 8)
	if not OS.has_feature("mobile"):
		return base
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var view := get_viewport().get_visible_rect().size
	if win.x <= 0 or safe.size.x <= 0:
		return base
	var k := view.x / win.x
	return Vector4(maxf(base.x, safe.position.x * k + 4), maxf(base.y, safe.position.y * k + 2),
		maxf(base.z, (win.x - safe.end.x) * k + 4), maxf(base.w, (win.y - safe.end.y) * k + 2))
