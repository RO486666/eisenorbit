extends Node
## Waffentöne: Alle Dateien da, in der größten Schlacht bleibt für Explosionen immer eine Stimme frei.
##   godot --headless --path . res://test/sound.tscn

var bad := 0


func ok(what: String, yes: bool) -> void:
	print(("ok    " if yes else "FEHLT ") + what)
	bad += 0 if yes else 1


func _ready() -> void:
	App.settings.sound = true
	ok("Alle Töne geladen", Sfx.NAMES.all(func(n: String) -> bool: return Sfx._streams[n] is AudioStreamOggVorbis))
	var most := 0
	var full := 0
	var silent := 0
	for i in 180:   # drei Sekunden lang feuert alles, was geht
		for n: String in Sfx.MOST:
			Sfx.play(n, 0.4)
		var busy: Array = Sfx._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing)
		most = maxi(most, busy.size())
		full += int(busy.size() == Sfx.VOICES)
		for n: String in Sfx.MOST:
			if busy.filter(func(p: AudioStreamPlayer) -> bool: return p.stream == Sfx._streams[n]).size() > Sfx.MOST[n]:
				bad += 1
		if i % 40 == 20:
			Sfx._last.erase("boom_l")
			Sfx.play("boom_l", 1.0)
			silent += int(not Sfx._players.any(func(p: AudioStreamPlayer) -> bool: return p.playing and p.stream == Sfx._streams["boom_l"]))
		await get_tree().process_frame
		OS.delay_msec(12)
	print("  höchstens %d von %d Stimmen, %d mal alle belegt" % [most, Sfx.VOICES, full])
	ok("Keine Waffe klingt öfter als erlaubt", bad == 0)
	ok("Explosionen kommen durch", silent == 0)
	App.settings.music = true
	Sfx.music()
	var menu: AudioStreamPlayer = Sfx._songs["menu"]
	var war: AudioStreamPlayer = Sfx._songs["music"]
	ok("Im Menü läuft das Menülied", menu.playing and not war.playing)
	Sfx.song("music")
	await get_tree().create_timer(2.2).timeout
	ok("Im Gefecht nur das andere", war.playing and not war.stream_paused and menu.stream_paused and is_equal_approx(war.volume_db, Sfx.SONGS["music"]))
	Sfx.song("menu")
	await get_tree().create_timer(0.3).timeout
	Sfx.song("music")
	Sfx.song("menu")
	await get_tree().create_timer(2.2).timeout
	ok("Schnell hin und her: wieder nur das Menülied", menu.playing and not menu.stream_paused and war.stream_paused and is_equal_approx(menu.volume_db, Sfx.SONGS["menu"]))
	App.settings.music = false
	Sfx.music()
	ok("Musik aus: beide still", not menu.playing and not war.playing)
	Sfx.song("music")
	App.settings.music = true
	Sfx.music()
	ok("Wieder an: das Lied, das hierher gehört", war.playing and not war.stream_paused and not menu.playing and is_equal_approx(war.volume_db, Sfx.SONGS["music"]))
	print("Ende %d" % bad)
	get_tree().quit(mini(bad, 1))
