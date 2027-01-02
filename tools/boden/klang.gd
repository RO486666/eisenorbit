extends Node
## Musik und Stimmung: dieselben Klänge wie im Hauptspiel, dazu Wind, Regen, Donner und Funk.
## Die Musik hört auf den Kampf: leise beim Anmarsch, laut, wenn es knallt.

const FILES={"laser":"laser","spit":"plasma","roar":"roar","win":"win","lose":"lose","point":"point","click":"click","deny":"deny","jump":"jump","engine_big":"warp_out","shieldfall":"emp","call":"upgrade"}
# Was beim Feuern der Gegner zu hören ist: Klang, Lautstärke, Tonhöhe
const GUNS={"vael":["laser",-13,1.25],"schwarm":["spit",-13,1.45]}
var f
var song=AudioStreamPlayer.new()
var wind=AudioStreamPlayer.new()
var rain=AudioStreamPlayer.new()
var near=AudioStreamPlayer.new()
var heat=0.0
var silent=false
var bolt_at=8.0
var rng=RandomNumberGenerator.new()

static func file(name):
	var path=ProjectSettings.globalize_path("res://../../assets/audio/"+name+".ogg").simplify_path()
	return AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else null

func setup(field):
	f=field
	f.add_child(self)
	rng.randomize()
	for key in FILES:
		var clip=file(FILES[key])
		if clip!=null: f.wucht.clips[key]=clip
	for player in [song,wind,rain,near]: add_child(player)
	song.stream=file("music")
	if song.stream!=null:
		song.stream.loop=true
		song.volume_db=-34
		song.play()
	wind.stream=f.wucht.wave(4.0,hiss(.035,.5),true)
	rain.stream=f.wucht.wave(3.0,hiss(.55,0.0),true)
	for player in [wind,rain]:
		player.volume_db=-60
		player.play()
	near.volume_db=-12

func hiss(dull,swell):
	# Rauschen, dessen Ende nahtlos in den Anfang übergeht.
	var low=[0.0]
	var noise=RandomNumberGenerator.new()
	noise.seed=486
	var long=4.0 if swell>0 else 3.0
	return func(t):
		low[0]=lerpf(low[0],noise.randf_range(-1,1),dull)
		var edge=minf(1,minf(t,long-t)*6)
		return low[0]*(2.2 if swell>0 else .7)*(1-swell+swell*(.5+.5*sin(TAU*t/long*2)))*(.55+.45*edge)

func ui(key,volume=-12.0):
	# Meldungen klingen direkt am Ohr, nicht auf dem Feld.
	if not f.wucht.clips.has(key) or silent: return
	near.stream=f.wucht.clips[key]
	near.volume_db=volume
	near.play()

func toggle():
	silent=not silent
	AudioServer.set_bus_mute(0,silent)
	f.tell("Ton aus · M schaltet ihn wieder an" if silent else "Ton an")

func thud(amount): heat=minf(1,heat+amount)

func _exit_tree(): AudioServer.set_bus_mute(0,false)

func _process(dt):
	if f==null: return
	heat=maxf(0,heat-dt*.045)
	var loud=-25.0+12.0*heat
	if f.cinema!=null: loud=-16
	if f.paused: loud=-32
	if song.playing: song.volume_db=move_toward(song.volume_db,loud,dt*5)
	var w=f.weather.goal if not f.weather.goal.is_empty() else {"wind":1.0}
	var space=f.cinema!=null and f.cinema.stage!=null
	wind.volume_db=move_toward(wind.volume_db,-60.0 if space else -33.0+6.0*w.wind,dt*14)
	rain.volume_db=move_toward(rain.volume_db,-60.0 if space or f.weather.kind!="Regen" else -21.0,dt*12)
	if f.paused or f.cinema!=null or f.weather.kind!="Regen": return
	bolt_at-=dt
	if bolt_at>0: return
	# Donner: erst das Licht, dann der Schlag.
	bolt_at=rng.randf_range(9,24)
	var sun=f.scene_sun
	var normal=f.weather.now.sun
	var tween=create_tween()
	tween.tween_property(sun,"light_energy",normal+2.6,.04)
	tween.tween_property(sun,"light_energy",normal+.3,.09)
	tween.tween_property(sun,"light_energy",normal+1.9,.05)
	tween.tween_property(sun,"light_energy",normal,.35)
	var at=f.focus+Vector3(rng.randf_range(-70,70),30,-80)
	get_tree().create_timer(rng.randf_range(.5,1.8)).timeout.connect(func(): if is_inside_tree(): f.wucht.play("blast",at,1))
