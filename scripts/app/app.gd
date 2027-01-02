extends Node
## Einstellungen, Bilanz und Abstände für Kamera-Aussparungen.

const SETTINGS := "user://einstellungen.json"
const RECORDS := "user://bilanz.json"

var settings := {"sound": true, "music": true, "haptics": true, "effects": true, "tips": true, "fps": false,
	"vol_music": 0.8, "vol_battle": 0.8, "vol_ui": 0.8, "quality": 0, "rate": 1, "sparks": 1, "glare": true, "shake": 1.0, "bars": true, "pan": 1.0, "wheel": 1.0,
	"map": "helion", "level": 1, "faction": 0, "foe": 0, "mode": 0, "fleet": 2, "ore": 1, "auto_jump": false, "full": true, "edge": true, "slow": true, "series": false, "cheats": true, "tour": 0, "manual": [], "big": true,
	"players": 2, "siege": 1, "siege_waves": 0, "siege_prep": 1, "siege_side": 0, "auto_build": false, "auto_skip": [], "home_top": [0, 0, 0, 0, 0, 0, 0, 0], "purge": 1, "purge_size": 1, "galaxy": 1, "galaxy_open": false, "foe2": 0, "foe3": 0, "level2": 1, "level3": 1, "side1": 1, "side2": 2, "side3": 3,
	"ground": true, "field": "veltheim", "role": 0, "drop_look": 0, "drop_side": 0, "drop_foe": 1, "drop_level": 1, "drop_job": 0}
## "2.2:karte|stufe" -> {"wins", "losses", "best"}; best ist die schnellste Siegzeit in Sekunden.
## Einträge ohne "2.2:" stammen von älteren Karten und zählen nur noch in der Bilanz.
var records := {}
## 0 volle Grafik, 1 weniger Partikel und Wolken, 2 nur das Nötigste. Steigt bei „Auto“ von selbst, wenn das Gerät nicht mitkommt.
var lite := 0


func _enter_tree() -> void:
	var s := _read(SETTINGS)
	if Desk.on:
		settings.big = false
	for k: String in settings:
		if s.has(k):
			settings[k] = type_convert(s[k], typeof(settings[k]))
	if s.has("effects") and not s.has("quality") and not settings.effects:
		settings.quality = 1   # hieß früher „Volle Effekte: aus“
	set_quality()
	if settings.tour < 4:
		settings.fleet = 2   # Schlachten sind seit Version 2.2 größer gedacht
	if settings.tour < 5:   # Version 2.3 hat neue Griffe und Tipps, auch für alte Spieler
		settings.tour = 5
		settings.tips = true
	if not Catalog.MAPS.any(func(m: MapDef) -> bool: return m.id == settings.map):
		settings.map = Catalog.MAPS[0].id   # Karten aus älteren Versionen
	records = _read(RECORDS)
	for r: Dictionary in records.values():   # JSON kennt nur Kommazahlen
		r.wins = int(r.wins)
		r.losses = int(r.losses)


## Grafikstufe aus den Einstellungen: Auto, Niedrig, Mittel, Hoch.
func set_quality() -> void:
	lite = [0, 2, 1, 0][clampi(settings.quality, 0, 3)]


## Leuchten und Druckwellen: am PC solange die Bildrate reicht, am Handy nur auf Grafik Hoch.
func glare() -> bool:
	return settings.glare and lite == 0 and (Desk.on or settings.quality == 3)


## Bilder pro Sekunde: am Handy 30 oder 60, am PC 60, 144 oder so viele, wie gehen.
func set_rate() -> void:
	Engine.max_fps = [60, 144, 0][clampi(settings.rate, 0, 2)] if Desk.on else [30, 60][clampi(settings.rate, 0, 1)]


## Menge der Funken, Rauchfahnen und Trümmer.
func sparks() -> float:
	return [0.5, 1.0, 1.8][clampi(settings.sparks, 0, 2)]


func save_settings() -> void:
	_write(SETTINGS, settings)


func record(map: String, level: int) -> Dictionary:
	return records.get("2.2:%s|%d" % [map, level], {"wins": 0, "losses": 0, "best": 0.0})


## Trägt ein Ergebnis ein. Liefert true bei neuer Bestzeit.
func add_result(map: String, level: int, won: bool, secs: float) -> bool:
	var r := record(map, level).duplicate()
	r["wins" if won else "losses"] += 1
	var fresh: bool = won and (r.best <= 0.0 or secs < r.best)
	if fresh:
		r.best = secs
	records["2.2:%s|%d" % [map, level]] = r
	_write(RECORDS, records)
	return fresh


func total(key: String) -> int:
	var n := 0
	for r: Dictionary in records.values():
		n += int(r[key])
	return n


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


## Bildpunkte der Oberfläche je Millimeter auf dem echten Schirm: Finger sind überall gleich groß.
func px_per_mm() -> float:
	var win := DisplayServer.window_get_size()
	if not OS.has_feature("mobile") or win.y <= 0:
		return 10.0
	return clampf(get_viewport().get_visible_rect().size.y / win.y * DisplayServer.screen_get_dpi() / 25.4, 6.0, 14.0)


## Vergrößerung der Anzeige: Auf dem Handy sollen Knöpfe mindestens 7 mm messen, auf dem Tablet
## reicht die normale Größe. least: So viel Platz braucht die Oberfläche.
func hud_scale(least := Vector2(1240, 590)) -> float:
	if not settings.big:
		return 1.0
	var s := get_viewport().get_visible_rect().size
	return maxf(1.0, minf(clampf(px_per_mm() * 0.118, 1.0, 1.35), minf(s.x / least.x, s.y / least.y)))


## Ränder links, oben, rechts, unten in Oberflächen-Einheiten.
func margins() -> Vector4:
	var base := Vector4(14, 8, 14, 8)
	if not OS.has_feature("mobile"):
		return base
	base.w = 18.0   # Platz für den Strich, mit dem man auf dem Handy nach Hause wischt
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var view := get_viewport().get_visible_rect().size
	if win.x <= 0 or safe.size.x <= 0:
		return base
	var k := view.x / win.x
	return Vector4(maxf(base.x, safe.position.x * k + 4), maxf(base.y, safe.position.y * k + 2),
		maxf(base.z, (win.x - safe.end.x) * k + 4), maxf(base.w, (win.y - safe.end.y) * k + 2))
