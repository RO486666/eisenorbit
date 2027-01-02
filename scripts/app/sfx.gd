extends Node
## Töne mit begrenzter Stimmenzahl, Musik und Vibration.

const NAMES := ["laser", "plasma", "flak", "rocket", "beam", "boom_s", "boom_m", "boom_l", "click", "deny", "built",
	"upgrade", "point", "ability", "win", "lose", "alarm", "jump", "jump_s", "warp_out", "roar", "charge", "emp", "titan"]
const VOICES := 28
## So viele gleiche Waffentöne klingen höchstens zugleich, sonst bleibt für Explosionen keine Stimme übrig.
const MOST := {"laser": 6, "plasma": 5, "flak": 3, "rocket": 6, "beam": 3}
## Kürzester Abstand zwischen zwei gleichen Tönen in ms.
const GAP := {"laser": 55, "plasma": 60, "flak": 50, "rocket": 90, "boom_s": 60, "boom_m": 90, "boom_l": 250, "jump": 170, "jump_s": 90, "warp_out": 260, "beam": 200, "roar": 900, "charge": 700, "emp": 400, "titan": 1500}

## Töne der Oberfläche haben einen eigenen Regler.
const UI := ["click", "deny", "built", "upgrade", "point", "alarm", "win", "lose"]

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
## Lieder: "menu" für Hauptmenü und Sternkarte, "music" fürs Gefecht. Lautstärke in dB, menu.ogg ist viel leiser aufgenommen.
const SONGS := {"menu": -4.0, "music": -13.0}
const QUIET := -50.0
var _songs := {}
var _song := "menu"
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in NAMES:
		_streams[n] = load("res://assets/audio/%s.ogg" % n)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for n: String in SONGS:
		var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
		s.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = SONGS[n]
		add_child(p)
		_songs[n] = p
	music()


## Lautstärke eines Liedes in dB nach dem Regler.
func _level(n: String) -> float:
	return SONGS[n] + linear_to_db(maxf(float(App.settings.vol_music) / 0.8, 0.001))


## Schaltet die Musik nach den Einstellungen ein, aus, lauter oder leiser.
func music() -> void:
	for n: String in _songs:
		var p: AudioStreamPlayer = _songs[n]
		if n == _song and p.playing:
			if _fade != null:
				_fade.kill()
				for o: String in _songs:   # ein angefangener Übergang ist damit fertig
					if o != n and _songs[o].playing:
						_songs[o].stream_paused = true
			p.volume_db = _level(n)
		if not App.settings.music:
			p.stop()
		elif n == _song and not p.playing:
			p.stream_paused = false
			p.volume_db = _level(n)
			p.play()


## Am Boden spielt der Bodenkampf seine eigene Musik, so lange schweigt diese hier.
func hush(on: bool) -> void:
	if on:
		if _fade != null:
			_fade.kill()
		for n: String in _songs:
			_songs[n].stop()
		for p in _players:
			p.stop()
	else:
		music()


## Blendet weich zum anderen Lied über. Jedes macht später da weiter, wo es aufgehört hat.
func song(n: String) -> void:
	if n == _song:
		return
	var old: AudioStreamPlayer = _songs[_song]
	var now: AudioStreamPlayer = _songs[n]
	_song = n
	if _fade != null:
		_fade.kill()
	if not App.settings.music:
		return
	if now.stream_paused:
		now.stream_paused = false
	elif not now.playing:
		now.volume_db = QUIET
		now.play()
	_fade = create_tween().set_parallel().set_ignore_time_scale()
	_fade.tween_property(now, "volume_db", _level(n), 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade.tween_property(old, "volume_db", QUIET, 1.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	_fade.chain().tween_callback(old.set_stream_paused.bind(true))


func play(n: String, volume := 1.0, pitch := 1.0) -> void:
	volume *= float(App.settings.vol_ui if n in UI else App.settings.vol_battle) / 0.8   # 80 % ist die gewohnte Lautstärke
	if not App.settings.sound or volume < 0.03:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -1000)) < int(GAP.get(n, 30)):
		return
	var p := _voice(n)
	if p == null:
		return
	_last[n] = now
	p.stream = _streams[n]
	p.volume_db = linear_to_db(volume)
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()


## Eine freie Stimme, sonst die, die am längsten spielt. Nichts, wenn dieser Ton schon oft genug klingt.
func _voice(n: String) -> AudioStreamPlayer:
	var free := -1
	var same := 0
	for i in VOICES:
		var k := (_next + i) % VOICES
		if not _players[k].playing:
			if free < 0:
				free = k
		elif _players[k].stream == _streams[n]:
			same += 1
	if same >= int(MOST.get(n, VOICES)):
		return null
	var pick := free if free >= 0 else _next
	_next = (pick + 1) % VOICES
	return _players[pick]


func buzz(ms: int) -> void:
	if App.settings.haptics:
		Input.vibrate_handheld(ms)
