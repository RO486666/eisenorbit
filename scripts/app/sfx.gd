extends Node
## Töne mit begrenzter Stimmenzahl, Musik und Vibration.

const NAMES := ["laser", "plasma", "flak", "rocket", "beam", "boom_s", "boom_m", "boom_l", "click", "deny", "built",
	"upgrade", "point", "ability", "win", "lose", "alarm", "jump", "jump_s", "warp_out", "roar", "charge", "emp", "titan"]
const VOICES := 14
## Kürzester Abstand zwischen zwei gleichen Tönen in ms.
const GAP := {"laser": 55, "plasma": 60, "flak": 50, "rocket": 90, "boom_s": 60, "boom_m": 90, "boom_l": 250, "jump": 170, "jump_s": 90, "warp_out": 260, "beam": 200, "roar": 900, "charge": 700, "emp": 400, "titan": 1500}

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in NAMES:
		_streams[n] = load("res://assets/audio/%s.ogg" % n)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load("res://assets/audio/music.ogg")
	s.loop = true
	_music.stream = s
	_music.volume_db = -13.0
	add_child(_music)
	music()


func music() -> void:
	if App.settings.music and not _music.playing:
		_music.play()
	elif not App.settings.music:
		_music.stop()


func play(n: String, volume := 1.0, pitch := 1.0) -> void:
	if not App.settings.sound or volume < 0.03:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -1000)) < int(GAP.get(n, 30)):
		return
	_last[n] = now
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[n]
	p.volume_db = linear_to_db(volume)
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()


func buzz(ms: int) -> void:
	if App.settings.haptics:
		Input.vibrate_handheld(ms)
