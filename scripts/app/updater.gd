extends Node
## Hält das installierte Spiel aktuell: sucht beim Start nach einem neueren Paket, lädt es
## im Hintergrund, prüft die Signatur und legt es bereit. Beim nächsten Start nimmt die Engine
## das neue Paket (tools/engine.patch) und fällt nach zwei Fehlstarts auf das alte zurück.
## Ohne Netz passiert nichts, das Spiel läuft normal weiter.

signal changed

enum State { OFF, IDLE, CHECKING, LOADING, READY, NEEDS_APK }

const RELEASES := "https://github.com/RO486666/eisenorbit/releases/"
const DIR := "user://update/"
## Gehört zum Signaturschlüssel der APK. Nur damit signierte Pakete werden angenommen.
const PUBLIC_KEY := """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA6lvYbUlf0X3zO+2e+JlC
wt1zEtaR/1nDipz7MAkRsyyi8Ml/TSLQVJESlvag/aNoIetvPa2OGVJBUzt3/SFa
m5A45HvSIx7HbRD1KgkV5m/eAwy3HruKcZUpZx43+ncBn1nlLoWRb7NMWDOabpg7
LukpA0vJs+uIpG/FtB9KRq80LJCJ2NbjGPLW/HtP4sH0aE3UBxGVNV82CrC8hpcj
TrfexKQ1L90NaxA9FfRZtEFhYSuG0y3w5ou2fzUo9T8phgG4Q4V1uWRzqSZUdKUT
Xpl0NV1sh4qe+zi+3jDcIuTdg+ItL/gbPLiV9rIWWkQeE5jy8zeXXM+d8hmizOm5
4wIDAQAB
-----END PUBLIC KEY-----
"""
const MAX_SIZE := 60 * 1024 * 1024
const AGAIN_AFTER := 1800.0

var state := State.OFF
var code := 0
var version := ""
var new_version := ""
var _http: HTTPRequest
var _checked_at := -1e9
var _base := ""


func _ready() -> void:
	var info := FileAccess.get_file_as_string("res://build.txt").split("\n") if FileAccess.file_exists("res://build.txt") else PackedStringArray()
	if info.size() >= 2:
		code = int(info[0])
		version = info[1].strip_edges()
	if code <= 0 or not engine().begins_with("eisen"):
		return
	# Nur die Testfassung für den Emulator fragt den eigenen Rechner.
	if OS.has_feature("updatetest"):
		_base = "http://10.0.2.2:8099/"
	elif not OS.has_feature("mobile") and not OS.has_feature("windows"):
		_base = OS.get_environment("EISENORBIT_UPDATE_URL")
		if _base == "":
			return
	state = State.IDLE
	DirAccess.make_dir_recursive_absolute(DIR)
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = 60.0
	add_child(_http)
	await get_tree().create_timer(1.5).timeout
	# So weit gekommen heißt: Diese Version startet.
	_drop("start.txt")
	_tidy()
	check()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and state == State.IDLE and _http != null \
			and Time.get_ticks_msec() / 1000.0 - _checked_at > AGAIN_AFTER:
		check()


static func engine() -> String:
	return Engine.get_version_info().build


func progress() -> float:
	return clampf(_http.get_downloaded_bytes() / float(maxi(_http.get_body_size(), 1)), 0.0, 1.0) if state == State.LOADING else 0.0


func check() -> void:
	if state != State.IDLE:
		return
	_checked_at = Time.get_ticks_msec() / 1000.0
	_enter(State.CHECKING)
	_enter(await _run())


func restart() -> void:
	OS.set_restart_on_exit(true)
	get_tree().quit()


func open_download_page() -> void:
	OS.shell_open(RELEASES + ("latest/download/Eisenorbit.exe" if OS.has_feature("windows") else "latest"))


func _enter(s: State) -> void:
	state = s
	changed.emit()


func _run() -> State:
	_http.download_file = ""
	_http.body_size_limit = 64 * 1024
	var r := await _fetch(_base + "update.json" if _base != "" else RELEASES + "latest/download/update.json")
	if r.is_empty():
		return State.IDLE
	var m: Variant = JSON.parse_string((r[0] as PackedByteArray).get_string_from_utf8())
	if not m is Dictionary:
		return State.IDLE
	var next := int(m.get("code", 0))
	new_version = str(m.get("name", ""))
	if next <= code or next == int(_text("gesperrt.txt")) or not new_version.replace(".", "").is_valid_int():
		return State.IDLE
	if str(m.get("engine", "")) != engine():
		return State.NEEDS_APK
	var file := "spiel_%d.pck" % next
	if _text("active.txt").get_slice("\n", 0) == str(next) and FileAccess.file_exists(DIR + file):
		return State.READY
	if int(m.get("size", 0)) > MAX_SIZE:
		return State.IDLE
	_enter(State.LOADING)
	_http.download_file = DIR + "laden.tmp"
	_http.body_size_limit = MAX_SIZE
	_http.timeout = 900.0
	r = await _fetch(_base + "spiel.pck" if _base != "" else "%sdownload/v%s/spiel.pck" % [RELEASES, new_version])
	_http.download_file = ""
	_http.timeout = 60.0
	if r.is_empty() or not _genuine(DIR + "laden.tmp", next, m):
		_drop("laden.tmp")
		return State.IDLE
	if DirAccess.rename_absolute(DIR + "laden.tmp", DIR + file) != OK:
		return State.IDLE
	# Erst jetzt umschalten, über eine Nebendatei, damit nie ein halber Eintrag entsteht.
	var f := FileAccess.open(DIR + "active.neu", FileAccess.WRITE)
	if f == null:
		return State.IDLE
	f.store_string("%d\n%s\n" % [next, engine()])
	f.close()
	_drop("start.txt")
	return State.READY if DirAccess.rename_absolute(DIR + "active.neu", DIR + "active.txt") == OK else State.IDLE


## Leer bei jedem Fehler, sonst [Inhalt].
func _fetch(url: String) -> Array:
	if _http.request(url) != OK:
		return []
	var a: Array = await _http.request_completed
	if a[0] != HTTPRequest.RESULT_SUCCESS or a[1] != 200:
		print("Update: keine Antwort (%d, %d)" % [a[0], a[1]])
		return []
	return [a[3]]


func _genuine(path: String, next: int, m: Dictionary) -> bool:
	var sha := FileAccess.get_sha256(path)
	if sha == "" or sha != str(m.get("sha256", "")):
		print("Update: Prüfsumme falsch")
		return false
	var key := CryptoKey.new()
	if key.load_from_string(PUBLIC_KEY, true) != OK:
		return false
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(("%d|%s|%s" % [next, engine(), sha]).to_utf8_buffer())
	var ok := Crypto.new().verify(HashingContext.HASH_SHA256, h.finish(), Marshalls.base64_to_raw(str(m.get("signature", ""))), key)
	if not ok:
		print("Update: Signatur falsch")
	return ok


func _text(file: String) -> String:
	return FileAccess.get_file_as_string(DIR + file) if FileAccess.file_exists(DIR + file) else ""


func _drop(file: String) -> void:
	if FileAccess.file_exists(DIR + file):
		DirAccess.remove_absolute(DIR + file)


## Alte Pakete löschen, das laufende und das vorgemerkte bleiben.
func _tidy() -> void:
	var keep := [code, int(_text("active.txt").get_slice("\n", 0))]
	for f in DirAccess.get_files_at(DIR):
		if f == "laden.tmp" or f.begins_with("spiel_") and int(f.trim_prefix("spiel_").trim_suffix(".pck")) not in keep:
			_drop(f)
