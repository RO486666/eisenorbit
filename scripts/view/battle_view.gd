class_name BattleView
extends Node2D
## Zeigt ein Gefecht an und übersetzt Berührungen in Befehle.
## Logik läuft in BattleSim, hier wird nur interpoliert und gezeichnet.

signal picked_world(cell: int)   ## nach dem Sieg im Weltraum angeklickt, -1: daneben
signal dive                      ## zurück zum laufenden Bodenkampf
signal parked                    ## Spieler geht ins Menü, das Gefecht liegt eingefroren bereit
signal left                      ## Multiplayer: Spieler verlässt das laufende Gefecht
signal ended(outcome: int, left: PackedInt32Array, stats: Dictionary)

## Was von der Anzeige mit eingefroren wird.
const RISE := 11.0                  ## so viel höher auf dem Schirm steht ein Schiff je Flughöhe
const PART_ICONS := [Atlas.IC_ENGINE, Atlas.IC_WEAPON, Atlas.IC_SHIELD, Atlas.IC_SMALL]   ## Zeichen der Trefferzonen, Reihenfolge wie Unit.Part
const SHADOW := Vector2(16, 24)     ## so weit daneben fällt sein Schatten auf den darunter
const SKY_REACH := 750.0         ## so weit um den Ring eines Planeten zählt der Kampf um die Lufthoheit
const SKY_NEED := 0.6            ## so viel Lufthoheit braucht eine Landung
const KEEP := ["cam_pos", "zoom", "speed", "forms", "clock", "sky_time", "_wrecks", "_later", "_beams", "_streaks", "look", "ground"]
## Wert von aiming, während der Spieler einen Sammelpunkt setzt.
const AIM_RALLY := 100
const AIM_MISSION := 200       ## plus Mission.Kind
const ROCK: int = Hulls.NAMES["r_0"]     ## drei Brocken mit Erz
const STONE: int = Hulls.NAMES["r_3"]    ## drei ohne
const LOOK := 7                ## hochzählen, wenn sich die Nummern der Modelle ändern
const AIM_MODULE := 300        ## module ist dann das Modul

var cfg := {}
var frozen := {}                ## eingefrorenes Gefecht, das hier weitergeht, siehe Snapshot
var link: Link                  ## Multiplayer, sonst null
var sim: BattleSim
var ais: Array[AiCommander] = []
var running := false
var halt := false          ## am PC mit der Leertaste angehalten, Befehle gehen trotzdem
var speed := 1.0
var acc := 0.0
var selection: Array[Unit] = []
var squads := Squads.new()
var input := BattleInput.new()
## Formation je Verband, Platz 0 gilt für alle ohne Verband und für gemischte Auswahlen.
var forms := PackedInt32Array([3, 3, 3, 3, 3, 3, 3])
var aiming := -1                ## Knopf, der auf einen Tipp auf die Karte wartet: AIM_RALLY oder ab AIM_MISSION
var module: ModuleDef           ## Modul, für das gerade ein Ziel gesucht wird
var placing := -1               ## Turmart, die gerade gesetzt wird
var enlist := 0                   ## Verband, in den sie dann kommen. 0: in keinen
var warping := PackedInt32Array() ## Schiffe im Hyperraum, für die gerade ein Platz gesucht wird
var box_mode := false
var zoom := 0.6
var cam_pos := Vector2.ZERO
var hud: Hud
var cinema: Cinema
var over := false
var invading := false        ## Der Weltraum ist erobert, jetzt geht es um die Garnisonen am Boden.
var _lands: Array[WorldInfo] = []
var ground := {}             ## Lage am Boden: Platz -> WorldInfo.pack()
## So schnell vergeht die Zeit oben, während man unten kämpft.
const BELOW_PACE := 0.6
var below := false           ## Der Spieler ist gerade am Boden: Hier oben läuft alles weiter, nur ohne Bild und Ton.
var calm := false            ## und dort unten ist Pause
var front := ""              ## Planet, auf dem gerade gekämpft wird
var _skies := {}             ## Lufthoheit je Platz: [eigener Anteil, eigene Stärke, Fregatte da, gerechnet um]
var _rule_t := 0.0
var clock := 0.0
var sky_time := 0.0              ## dreht die Planeten, steht in der Pause still

var _cam := Camera2D.new()
var _space := ColorRect.new()
var _fog_view := SubViewport.new()
var _fog_batch: SpriteBatch
var _fog := ColorRect.new()
var _fog_rev := -1
var _known: ImageTexture   ## siehe known_map()
var _known_img: Image
var _known_rev := -1
var _sectors := SectorLayer.new()
var _sky := Node2D.new()         ## Planeten
var _blaze := Node2D.new()       ## Sonnen: über dem Kampfnebel, denn ein Stern leuchtet hindurch, und unter allen Schiffen
var _worlds: Array[Globe] = []   ## je Platz im System
var _suns: Array[Globe] = []
var _domes: Array[Dome] = []     ## Planetenschilde, null bei den Heimatwelten
var _dome_layer := Node2D.new()
var _ground := SpriteBatch.new(900)
var _rocks := HullBatch.new(900)
var _clouds := SpriteBatch.new(120)
var _glow := SpriteBatch.new(1600, true)
var _ships := HullBatch.new(1500)
var _veil := SpriteBatch.new(80)
var _smoke := FxPool.new(int(420 * maxf(1.0, App.sparks())), false)
var _fire := FxPool.new(260, false, true)
var _shots := SpriteBatch.new(1100, true)
var _sparks := FxPool.new(int(1200 * maxf(1.0, App.sparks())))
var _bars := SpriteBatch.new(1200)
var _overlay := WorldOverlay.new()
var _beams: Array = []          ## [von, nach, Rest, Team]
var _streaks: Array = []        ## Lichtspuren von Sprüngen [Mitte, Drehung, Länge, Breite, Rest, Dauer, Team]
var _later: Array = []          ## verzögerte Folgeexplosionen [Zeit, Ort, Größe, Team]
var look := LOOK                 ## Fassung der Bilder, gehört zum gespeicherten Stand
var _blasts: Array = []         ## Explosionen, die Licht werfen [Ort, Reichweite, Kraft, Rest, Dauer]
var _glare := ColorRect.new()     ## Leuchten, Druckwellen und Farbstimmung, siehe glare.gdshader
var _shocks: Array = []         ## Druckwellen [Ort, Reichweite, Kraft, Alter, Dauer]
var _zaps := {}                 ## Wall (Nummern der Pfeiler) -> wann zuletzt ein Tier hineingeflogen ist
var _traded := false             ## Die ersten Händler sind angekündigt.
var _paid: Array = []            ## Gutschriften über der Werft: [Ort, Text, Uhr]
var _lance_t := -1.0
var _shake := 0.0
var _ids := {}                  ## Bauplan -> Bildnummer
var _stones: Array = []         ## Haufen von Asteroiden [Mitte, Umkreis, [[Ort, Drehung, Größe, Bild], ...]]
var _loose: Array = []          ## Brocken aus _stones, die eine Druckwelle angestoßen hat
var _wrecks: Array[Wreck] = []
var _view_rect := Rect2()
var _end_wait := 0.0
var _glide_to := Vector2.ZERO
var _glide_zoom := 0.0           ## Ziel der Kamerafahrt, 0 heißt: steht
var _before := [Vector2.ZERO, 0.6]  ## Ausschnitt vor der Übersicht
var _slow := 1.0                 ## Zeitlupe, solange der Finger zielt
var _warm := 1.0                ## nach dem Auftauen läuft die Zeit weich wieder an
var _pace := 1.0 / 60.0          ## gleitende Bilddauer
var _native := false             ## Der Rechenkern zeichnet die Schiffe.

class Wreck:
	var idx := 0
	var pos := Vector2.ZERO
	var rot := 0.0
	var vel := Vector2.ZERO
	var kick := Vector2.ZERO   ## Stoß durch die letzte Explosion
	var spin := 0.0
	var wait := 0.0            ## Sekunden, bis das Schiff auseinanderbricht
	var age := 0.0
	var life := 10.0
	var width := 100.0
	var from := 0.0
	var to := 1.0
	var fall := 0.0            ## Sekunden im Sturz auf einen Planeten oder in die Sonne


func _ready() -> void:
	var profile: int = cfg.get("profile", 1)
	if link != null and not link.host:   # Das Gefecht kam vom Gastgeber.
		sim = link.sim
	elif frozen.is_empty():
		sim = BattleSim.new()
		sim.setup(cfg)
		var levels: Array = cfg.get("levels", [])   # Stufe je Gegner und Verbündetem
		for t in range(1, sim.teams.size()) if sim.swarm == null else []:   # Der Schwarm führt sich selbst.
			if t < int(cfg.get("humans", 1)):
				continue
			ais.append(AiCommander.new(sim, t, profile + t - 1, levels[t - 1] if t <= levels.size() else cfg.get("level", 1), cfg.get("seed", 1)))
	else:
		sim = frozen.sim
		ais.assign(frozen.ais)
	Kit.dress(sim.teams.map(func(ts: TeamState) -> int: return ts.side), Swarm.TEAM if sim.swarm != null else -1, sim.me)
	for ts in sim.teams:
		for d: ShipDef in ts.fleet.ships + ts.fleet.towers + ts.fleet.works + [ts.fleet.drone, ts.fleet.station, ts.fleet.builder, ts.fleet.freighter]:
			if d == null:
				continue
			_ids[d] = HullBatch.model(d.sprite)
			if d.wing != null:
				_ids[d.wing] = HullBatch.model(d.wing.sprite)

	var back := CanvasLayer.new()
	back.layer = -5
	_space.set_anchors_preset(Control.PRESET_FULL_RECT)
	_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view/space.gdshader")
	m.set_shader_parameter("nebula", preload("res://assets/nebula.webp"))
	m.set_shader_parameter("stars_far", preload("res://assets/stars_0.png"))
	m.set_shader_parameter("stars_near", preload("res://assets/stars_1.png"))
	m.set_shader_parameter("tint", sim.map.tint)
	_space.material = m
	back.add_child(_space)
	add_child(back)
	_scatter_stones()
	input.setup(self)
	add_child(input)

	_fog_view.size = Vector2i(int(sim.size.x / 32), int(sim.size.y / 32))
	_fog_view.disable_3d = true
	_fog_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_fog_view.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_fog_view.transparent_bg = false
	var fog_root := Node2D.new()
	fog_root.scale = Vector2.ONE / 32.0
	_fog_batch = SpriteBatch.new(420, true)
	fog_root.add_child(_fog_batch)
	_fog_view.add_child(fog_root)
	add_child(_fog_view)
	_fog.position = Vector2(-9000, -9000)
	_fog.size = sim.size + Vector2(18000, 18000)
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://scripts/view/fog.gdshader")
	fm.set_shader_parameter("sight", _fog_view.get_texture())
	fm.set_shader_parameter("known", known_map())
	fm.set_shader_parameter("smoke", preload("res://assets/smoke.png"))
	fm.set_shader_parameter("field", sim.size)
	fm.set_shader_parameter("border", Vector2(9000, 9000))
	_fog.material = fm
	_sectors.sim = sim
	_raise_worlds()
	for n: Node in [_sectors, _sky, _ground, _rocks, _clouds, _fog, _blaze, _glow, _ships, _veil, _smoke, _fire, _shots, _dome_layer, _sparks]:
		add_child(n)
	_overlay.view = self   # hängt weiter unten in einer eigenen Ebene
	add_child(_cam)
	_cam.make_current()
	_cam.ignore_rotation = false
	zoom = 0.62 if sim.map.lone == 0 else 0.40
	cam_pos = sim.teams[sim.me].station.pos + (Vector2(420, 0) if sim.map.lone == 0 else sim.teams[sim.me].front * 300.0)
	if link != null:
		_settings()
	elif frozen.is_empty():
		sim.teams[sim.me].auto = App.settings.auto_jump
		for id: String in App.settings.manual:
			sim.teams[sim.me].manual[id] = true
		sim.teams[sim.me].foreman = Foreman.new()
		sim.teams[sim.me].foreman.on = App.settings.auto_build
		for id: String in App.settings.auto_skip:
			sim.teams[sim.me].foreman.skip[id] = true
	elif sim.teams[sim.me].foreman == null:   # Stand von vor 1.0.0.18
		sim.teams[sim.me].foreman = Foreman.new()
	if link == null:
		sim.teams[sim.me].steady = true
	_native = _ink()
	var lens := CanvasLayer.new()   # gleiche Ebene wie die Anzeige, aber davor eingehängt und darum darunter
	_glare.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://scripts/view/glare.gdshader")
	_glare.material = gm
	lens.add_child(_glare)
	add_child(lens)
	var marks := CanvasLayer.new()   # Balken und Markierungen bleiben scharf und wackeln nicht mit
	marks.follow_viewport_enabled = true
	marks.add_child(_bars)
	marks.add_child(_overlay)
	add_child(marks)
	hud = Hud.new()
	hud.view = self
	add_child(hud)
	cinema = Cinema.new(self)
	add_child(cinema)
	running = true
	if not frozen.is_empty():
		_thaw_view()


## Gibt dem Rechenkern alles, was er zum Zeichnen braucht. Falsch: Es gibt keinen, das Spiel zeichnet selbst.
func _ink() -> bool:
	if not sim._kern_asked:
		sim._start_kern()
	if sim.kern == null:
		return false
	for b: SpriteBatch in [_glow, _ships, _shots, _bars, _fog_batch]:
		b.most = 24000
	for ts in sim.teams:   # auch in einem älteren Stand
		ts.wide = cfg.get("wide", true)
	var ratio := PackedFloat32Array()
	for i in Hulls.RECTS.size():
		ratio.append(HullBatch.ratio(i))
	return sim.kern.ink({"ids": _ids, "sizes": SpriteBatch._sizes, "ratio": ratio, "jets": Hulls.JETS, "turrets": Hulls.TURRETS, "turret": HullBatch.TURRET,
		"shot": Kit.SHOT, "trail": Kit.TRAIL, "warp": Kit.WARP, "bar": Kit.BAR, "gold": Kit.GOLD, "skins": Kit.SKIN, "skin": SpriteBatch.SKIN, "ghost": SpriteBatch.GHOST,
		"rocket": HullBatch.model("n_rocketshot"), "bolt": Atlas.BOLT, "core": Atlas.CORE, "glow": Atlas.GLOW, "ring": Atlas.RING, "streak": Atlas.TRAIL,
		"star": Atlas.IC_STAR, "engine": Atlas.IC_ENGINE, "weapon": Atlas.IC_WEAPON, "shield": Atlas.IC_SHIELD, "wing": Atlas.IC_SMALL})


## Multiplayer: die Vorlieben dieses Spielers. Der Gastgeber legt zugleich fest, wer selbst spielt.
func _settings() -> void:
	if link.host:
		for t in int(cfg.humans):
			sim.option(t, "steady", true)
			sim.option(t, "build", false)
	for o: Array in [["auto", App.settings.auto_jump], ["manual", App.settings.manual], ["build", App.settings.auto_build], ["skip", App.settings.auto_skip], ["steady", true]]:
		sim.tell(&"option", [sim.me, o[0], o[1]])


## Multiplayer: Ein Mitspieler ist weg, seine Flotte führt ab jetzt die KI.
func take_over(t: int) -> void:
	if not sim.teams[t].alive or ais.any(func(a: AiCommander) -> bool: return a.team == t):
		return
	sim.teams[t].steady = false
	sim.option(t, "build", false)
	ais.append(AiCommander.new(sim, t, 1, 1, sim.tick + 1))


## und wieder da
func hand_back(t: int) -> void:
	ais = ais.filter(func(a: AiCommander) -> bool: return a.team != t)
	sim.teams[t].income_factor = 1.0
	sim.teams[t].wit = 1.0
	sim.teams[t].focus = -1
	for u: Unit in sim.team_units[t]:
		u.group = 0


## Hält alles an und legt das Gefecht auf den Speicher des Handys. parked: Der Spieler geht
## selbst ins Menü, das Spiel startet dann beim nächsten Mal auch dort.
func freeze(parked := false) -> void:
	if over or link != null:
		return
	if sim.winner >= 0:   # Entschieden, es läuft nur noch die Explosion.
		_finish.call_deferred(1 if sim.winner == sim.eye else -1)
		return
	running = false
	cinema.stop()
	input.cancel()
	var part := {}
	for k: String in KEEP:
		part[k] = get(k)
	Snapshot.save({"sim": sim, "ais": ais, "cfg": cfg, "view": part, "tip": hud._tip},
		{"title": cfg.get("title", ""), "time": sim.time, "parked": parked, "galaxy": cfg.has("galaxy")})


func _thaw_view() -> void:
	for k: String in KEEP:
		var v: Variant = frozen.view.get(k)
		var have: Variant = get(k)
		if have is Array:
			have.assign(v)
		elif v != null:
			set(k, v)
	if look != LOOK:   # Trümmer aus einer älteren Fassung hätten falsche Bilder
		_wrecks.clear()
		look = LOOK
	hud._tip = frozen.tip
	hud.refresh()
	select(sim.warships(sim.me).filter(func(u: Unit) -> bool: return u.selected))
	frozen = {}
	hud.freeze()


func _exit_tree() -> void:
	if link != null:   # Leitung und Gefecht halten sich sonst gegenseitig fest.
		sim.link = null
		link.sim = null
		link.mirror = Mirror.new()
		link.send = Callable()
		link.lag = Callable()
	sim.dispose()


## Himmelskörper des Systems. Die Heimatwelten liegen groß hinter den Werften.
func _raise_worlds() -> void:
	var kind := sim.map.sun
	for s: Array in sim.system.suns:
		var g := Globe.sun(kind, s[1], s[0])
		_suns.append(g)
		_blaze.add_child(g)
	for c in sim.cells.size():
		var at := sim.center_of(c)
		var sun: Vector2 = sim.system.suns[0][0]
		for s: Array in sim.system.suns:
			if at.distance_to(s[0]) < at.distance_to(sun):
				sun = s[0]
		var cp: ControlPoint = sim.cells[c]
		var raid := sim.swarm as Purge
		if cp == null and raid != null and raid.base != null and raid.base.cell == c:
			cp = raid.base   # Die Werft steht neben ihrem Planeten.
		if cp == null and sim.camp != null and sim.camp.base != null and sim.camp.base.cell == c:
			cp = sim.camp.base
		var look := ""
		var r := 430.0
		if raid != null and c == raid.heart:
			look = "terra"
			r = Purge.LAIR
		elif cp != null:
			look = cp.look
			r = cp.r
		else:
			var t := sim.cell_owner(c)
			look = sim.teams[t].fleet.faction.home_look
			var out := -sim.teams[t].front
			at += out * 350.0 + Vector2(0, 80.0 * signf(out.x))
			if sim.map.lone > 0:   # die Heimatwelt, um die es geht
				at = Siege.world(sim)
				r = Siege.PLANET
		var g := Globe.planet(look, r, at, sun, kind, c * 7 + sim.layout)
		_worlds.append(g)
		_sky.add_child(g)
		var dome: Dome = null
		if sim.cells[c] != null or sim.map.lone > 0:
			dome = Dome.over(at, sim.dome_radius(c))
			_dome_layer.add_child(dome)
		_domes.append(dome)
	var light: Color = {"gelb": Color(1.0, 0.77, 0.50), "rot": Color(1.0, 0.56, 0.36), "blau": Color(0.74, 0.86, 1.10), "loch": Color(1.0, 0.66, 0.34)}[kind]
	for b: HullBatch in [_ships, _rocks]:
		b.shine(sim.system.suns, light)
	var sky: ShaderMaterial = _space.material
	sky.set_shader_parameter("suns", PackedVector2Array([sim.system.suns[0][0], sim.system.suns[-1][0]]))
	sky.set_shader_parameter("sunlight", Vector3(light.r, light.g * light.g, light.b * light.b))
	sky.set_shader_parameter("reach", sim.size.x * 0.24)
	_paint_worlds()
	_spare()


## Schimmer in der Farbe des Besitzers.
func _paint_worlds() -> void:
	_sectors.queue_redraw()
	for c in _worlds.size():
		var t := sim.fog.owner(sim, c)
		_worlds[c].own(Kit.team_color(t), 0.0 if t < 0 else (0.85 if sim.holds(t, c) or sim.cell_owner(c) != t else 0.3))
		_worlds[c].visible = t != Fog.UNKNOWN
	if hud != null:
		hud.mini_map.queue_redraw()


func _scatter_stones() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = sim.layout
	for z in sim.zones:
		if z.kind != Zone.Kind.BELT:
			continue
		var heap := []
		for i in int(z.r / 10.0):
			var far := pow(g.randf(), 0.6) * 1.12
			heap.append([z.pos + Vector2.from_angle(g.randf() * TAU) * z.r * far, g.randf_range(-0.2, 0.2),
				(g.randf_range(14, 40) if i % 4 != 0 else g.randf_range(60, 125)) * (1.2 - far * 0.45), STONE + g.randi() % 3])
		_stones.append([z.pos, z.r * 1.2 + 80.0, heap])
	# Staub und Splitter entlang des ganzen Gürtels, nur zur Zierde
	var belt := sim.system.belt
	for k in 48:
		var heap := []
		var mid := sim.system.center + StarSystem._on(belt, (k + 0.5) / 48.0)
		for i in int((belt.x + belt.y) * 0.0012):
			var p := sim.system.center + StarSystem._on(belt * g.randf_range(0.91, 1.09), (k + g.randf()) / 48.0)
			if sim.points.all(func(cp: ControlPoint) -> bool: return cp.pos.distance_to(p) > cp.r + 90.0):
				heap.append([p, g.randf_range(-0.25, 0.25), g.randf_range(9, 36), STONE + g.randi() % 3])
		_stones.append([mid, (belt.x + belt.y) * 0.1 + 300.0, heap])


# ------------------------------------------------------------------ Ablauf

## Nur rechnen. Was in der Zwischenzeit geschieht, erzählt der Bodenkampf, siehe Main.
func _step_blind(dt: float) -> void:
	if not running or calm or over or sim.winner >= 0:
		return
	acc = minf(acc + dt * BELOW_PACE, 0.1)
	var began := Time.get_ticks_usec()
	while acc >= BattleSim.STEP and sim.winner < 0:
		acc -= BattleSim.STEP
		for a in ais:
			a.step(BattleSim.STEP)
		sim.step()
		sim.events.clear()
		sim.fallen.clear()
		if Time.get_ticks_usec() - began > 9000:   # Der Boden darf nicht ruckeln, dann geht es hier etwas langsamer.
			acc = fmod(acc, BattleSim.STEP)
	_garrisons(dt * BELOW_PACE)


func _process(dt: float) -> void:
	if below:
		_step_blind(dt)
		return
	if running:
		clock += dt
		_warm = minf(1.0, _warm + dt * 1.6)
		_watch_pace(dt)
	var go := running and not halt
	if go and _end_wait <= 0.0 and link != null:
		_step_net(dt)
	elif go and _end_wait <= 0.0:
		_slow = move_toward(_slow, cinema.time_scale if cinema.on else (0.4 if App.settings.slow and input.aiming() and not input.hover and not Desk.on else 1.0), dt * 3.5)
		acc = minf(acc + dt * speed * _warm * _slow, 0.15)
		var began := Time.get_ticks_usec()
		while acc >= BattleSim.STEP:
			acc -= BattleSim.STEP
			if not sim.teams[sim.me].cheats.has("ruhe"):
				for a in ais:
					a.step(BattleSim.STEP)
			sim.step()
			_consume()
			if sim.winner >= 0:
				_station_falls()
				break
			if Time.get_ticks_usec() - began > 26000:   # riesige Schlacht: lieber etwas langsamer als ruckelig
				acc = fmod(acc, BattleSim.STEP)
				break
	if _end_wait > 0.0:
		_end_wait -= dt
		if _end_wait <= 0.0:
			_finish(1 if sim.winner == sim.eye else -1)
	var fx_dt := dt * _warm * _slow if go else 0.0
	if go and not _lands.is_empty():
		_garrisons(dt * speed)
	sky_time += fx_dt
	_sparks.advance(fx_dt)
	_smoke.advance(fx_dt)
	_fire.advance(fx_dt)
	_run_later(fx_dt)
	input.step(dt)
	_update_camera(dt)
	squads.scan(sim)
	_draw_world(clampf(acc / BattleSim.STEP, 0, 1), fx_dt)
	_overlay.tick(dt)
	_run_glare(fx_dt)



## Multiplayer: Alle Geräte rechnen dieselben Schritte. Tempo, Pause und Zeitlupe gibt es hier nicht.
func _step_net(dt: float) -> void:
	acc = minf(acc + dt * link.tempo(), 0.3)
	while acc >= BattleSim.STEP:
		if not link.may_step():
			acc = BattleSim.STEP * 0.999
			link.stall += dt
			return
		link.stall = 0.0
		acc -= BattleSim.STEP
		for a in ais:
			a.step(BattleSim.STEP)
		link.before()
		sim.step()
		link.after()
		_consume()
		if link.repaint:
			link.repaint = false
			_paint_worlds()
		if sim.winner >= 0:
			_station_falls()
			return


## Eine Druckwelle läuft von p aus bis reach und verzerrt, was dahinter liegt.
func _shock(p: Vector2, reach: float, force: float, time: float) -> void:
	if _glare.visible and _view_rect.grow(reach).has_point(p):
		_shocks.append([p, reach, force, 0.0, time])
		if _shocks.size() > 8:   # die schwächste fällt weg
			var least: Array = _shocks.reduce(func(a: Array, b: Array) -> Array: return a if a[1] < b[1] else b)
			_shocks.erase(least)


func _run_glare(dt: float) -> void:
	_glare.visible = App.glare()
	if not _glare.visible:
		_shocks.clear()
		return
	var m: ShaderMaterial = _glare.material
	var vs := get_viewport_rect().size
	var see := get_viewport().get_canvas_transform()
	var list := PackedVector4Array()
	for s: Array in _shocks:
		s[3] += dt
		var x: float = s[3] / s[4]
		var p: Vector2 = see * (s[0] as Vector2)
		var out := 1.0 - (1.0 - x) * (1.0 - x)
		list.append(Vector4(p.x, p.y, s[1] * out * zoom, s[2] * (1.0 - x) * (1.0 - x) * minf(1.0, x * 8.0) * clampf(zoom * 1.6, 0.35, 1.5)))
	_shocks = _shocks.filter(func(s: Array) -> bool: return s[3] < s[4])
	m.set_shader_parameter("count", list.size())
	list.resize(8)
	m.set_shader_parameter("waves", list)
	m.set_shader_parameter("view", vs)


## Unter 42 Bildern pro Sekunde über längere Zeit: Grafik eine Stufe sparsamer.
func _watch_pace(dt: float) -> void:
	_pace = lerpf(_pace, minf(dt, 0.1), 0.012)
	if clock > 4.0 and _pace > 1.0 / 42.0 and App.lite < 2 and running and App.settings.quality == 0:
		App.lite += 1
		_pace = 1.0 / 60.0
		_spare()


## Auf der kleinsten Stufe fallen die Wolken über den Planeten weg, die Schiffe werfen vorher
## schon keine Schatten mehr.
func _spare() -> void:
	_ships.material.set_shader_parameter("detail", 1.0 - App.lite * 0.5)
	_rocks.material.set_shader_parameter("detail", 0.45 if App.lite == 0 else 0.0)
	for g in _worlds:
		g.mat.set_shader_parameter("clouds", 0.0 if App.lite >= 2 else g._clouds)


## Einstellungen, die mitten im Gefecht geändert wurden. Alles andere fragt App.settings laufend ab.
func apply_settings() -> void:
	_pace = 1.0 / 60.0
	_spare()
	if sim.teams[sim.me].auto != App.settings.auto_jump:
		sim.tell(&"option", [sim.me, "auto", App.settings.auto_jump])


func _rich() -> bool:
	return App.lite < 2


## Werft, deren Fall das Gefecht entschieden hat.
func _last_yard() -> Unit:
	if sim.fell >= 0:
		return sim.teams[sim.fell].station
	for ts in sim.teams:
		if ts.side != sim.winner:
			return ts.station
	return sim.teams[sim.me].station


func _station_falls() -> void:
	var st := _last_yard()
	if sim.swarm != null and st.team == Swarm.TEAM:   # Der Schwarm hat keine Werft, die hochgehen könnte.
		_end_wait = 3.0
		aiming = -1
		return
	st.alive = false
	for i in 18:
		_later.append([0.11 * i, st.pos + Vector2.from_angle(randf() * TAU) * randf_range(20, 170), randf_range(90, 210), st.team])
	_later.append([2.0, st.pos, 560.0, st.team, true])
	for i in 4:
		var w := _add_wreck(st, i * 0.25, i * 0.25 + 0.25, 30.0)
		w.wait = 2.0
		w.kick = Vector2.from_angle(st.rot + PI + PI * i / 3.0) * randf_range(26, 50)
	_end_wait = 4.2
	aiming = -1
	cam_pos = cam_pos.lerp(st.pos, 0.6)


## Schiffe je Art, die eine Mannschaft noch hat, samt denen im Hyperraum.
func _survivors(t: int) -> PackedInt32Array:
	var part := PackedInt32Array()
	part.resize(Catalog.SHIPS.size())
	var left := part.duplicate()
	for u in sim.warships(t):
		var i := Catalog.ship_index(u.def.id)
		if i >= 0:
			part[i] += 1
	for i in left.size():
		left[i] = ceili(part[i] / float(Catalog.SHIPS[i].count)) + (sim.teams[t].pool[i] if i < sim.teams[t].pool.size() else 0)
	return left


## outcome: 1 Sieg, 0 Rückzug, -1 Niederlage
func _finish(outcome: int) -> void:
	if over:
		return
	cinema.stop()
	over = true
	running = false
	Snapshot.clear()
	var left := _survivors(sim.me)
	var a := sim.teams[sim.me]
	var foes := PackedInt32Array()   # was dem Gegner blieb, für die Galaxis
	if sim.swarm == null and cfg.has("galaxy"):
		foes = _survivors(1)
	ended.emit(outcome, left, {"foes": foes, "time": sim.time, "built": a.built, "lost": a.lost, "kills": a.kills, "mined": a.mined, "damage": a.damage})


# ------------------------------------------------------------------ Planeten und Landung

## Steckbriefe aller Plätze, leer in Spielarten ohne Landung.
func worlds() -> Array[WorldInfo]:
	if _lands.is_empty() and WorldInfo.allowed(cfg, sim):
		_lands = WorldInfo.survey(sim, cfg)
		for c: int in ground:
			_lands[c].unpack(ground[c])
		for w in _lands:
			remember(w.cell)
	return _lands


## Lufthoheit über einem Planeten: [eigener Anteil von 0 bis 1, eigene Stärke, eigene Fregatte in der Nähe]
func sky(c: int) -> Array:
	if invading:
		return [1.0, 1.0, true]
	var old: Array = _skies.get(c, [])
	if not old.is_empty() and absf(sim.time - float(old[3])) < 0.3:
		return old
	var cp: ControlPoint = sim.cells[c]
	var at := sim.center_of(c)
	var r := (cp.ring if cp != null else 430.0) + SKY_REACH
	var own := 0.0
	var foe := 0.0
	var ship := false
	for u in sim.units:
		if not u.alive or u.warp > 0.0 or u.building > 0.0 or u.pos.distance_squared_to(at) > r * r:
			continue
		var s := 0.0
		if u.def.role == ShipDef.Role.STATION:
			s = 3000.0 * u.hull / u.hull_max
		elif u.def.role == ShipDef.Role.WARSHIP or u.def.role == ShipDef.Role.TOWER:
			s = u.strength()
		if u.side == sim.eye:
			own += s
			ship = ship or u.def.id == "frigate"
		else:
			foe += s
	if cp != null and cp.owner >= 0:   # Der Planet schießt selbst mit.
		if sim.teams[cp.owner].side == sim.eye:
			own += 150.0
		else:
			foe += 150.0
	var now := [own / (own + foe) if own + foe > 0.0 else 0.5, own, ship, sim.time]
	_skies[c] = now
	return now


## Kugel eines Planeten in der Welt.
func world_rect(c: int) -> Rect2:
	var g := _worlds[c]
	var r := g.size.x * 0.5 / g.span
	return Rect2(g.get_rect().get_center() - Vector2(r, r), Vector2(r, r) * 2.0)


## Planet unter diesem Ort oder -1.
func world_at(w: Vector2) -> int:
	for c in worlds().size():
		var r := world_rect(c)
		if sim.fog.owner(sim, c) != Fog.UNKNOWN and r.get_center().distance_to(w) < r.size.x * 0.5 + 10.0 / zoom:
			return c
	return -1


func to_screen(w: Vector2) -> Vector2:
	return (w - cam_pos) * zoom + get_viewport_rect().size * 0.5


## Solange die Raumstation dessen steht, der hier unten sitzt, landet niemand. Bei freien Welten zählen alle Gegner.
func station_shields(c: int) -> bool:
	if invading or sim.winner >= 0:
		return false
	var t := sim.home.find(c) if sim.cells[c] == null else worlds()[c].guard
	if t >= 0 and t < sim.teams.size() and not sim._wild(t) and sim.teams[t].side != sim.eye:
		return sim.teams[t].alive
	return range(sim.teams.size()).any(func(i: int) -> bool: return not sim._wild(i) and sim.teams[i].side != sim.eye and sim.teams[i].alive)


## Warum die Fregatte hier noch nicht landen kann, leer: Der Weg ist frei.
## Erst muss die Raumstation des Gegners weg sein, egal wo. Dann braucht es Lufthoheit und eine Fregatte am Planeten.
func landing_block(c: int) -> String:
	if not WorldInfo.can_land():
		return "Landen geht mit dieser App noch nicht"
	if invading:
		return "" if frigate(c) != null else "Ohne Fregatte keine Landung: Fordere oben eine neue an"
	if front != "" and worlds()[c].name != front:
		return "Auf %s kämpfen schon deine Truppen" % front
	if front != "" or sim.winner >= 0:
		return ""
	var cp: ControlPoint = sim.cells[c]
	if station_shields(c):
		return "Erst die Raumstation des Gegners zerstören, dann landen"
	if cp != null and cp.dome and cp.owner >= 0 and sim.teams[cp.owner].side != sim.eye:
		return "Erst den Schildgenerator zerstören"
	var s := sky(c)
	if s[1] <= 0.0:
		return "Schick eine Fregatte und Begleitschiffe her"
	if s[0] < SKY_NEED:
		return "Lufthoheit %d %%, zum Landen brauchst du %d %%" % [roundi(s[0] * 100.0), roundi(SKY_NEED * 100.0)]
	return "" if s[2] else "Ohne Fregatte keine Landung: Hol eine hierher"


## Eigene Fregatte, die diesem Planeten am nächsten ist, sonst null.
func frigate(c: int) -> Unit:
	var at := sim.center_of(c)
	var best: Unit = null
	for u in sim.warships(sim.me):
		if u.alive and u.def.id == "frigate" and (best == null or u.pos.distance_squared_to(at) < best.pos.distance_squared_to(at)):
			best = u
	return best


## Im Orbit nach dem Sieg kommt die Fregatte zum Planeten, bevor sie landet.
func bring_frigate(c: int) -> void:
	var u := frigate(c)
	var out := world_rect(c).size.x * 0.5 + 160.0
	if u != null and u.pos.distance_to(sim.center_of(c)) > out + 200.0:
		sim._place(u, sim.center_of(c) + Vector2(-out, 0), 0.0)


func frigate_price() -> int:
	return mini(int(sim.teams[sim.me].ore), _frigate_def().cost)


func _frigate_def() -> ShipDef:
	return sim.teams[sim.me].ships.filter(func(d: ShipDef) -> bool: return d.id == "frigate")[0]


## Hat keine Fregatte die Raumschlacht überlebt, schickt die Werft eine neue. Reicht das Erz nicht, nimmt sie, was da ist.
func order_frigate() -> void:
	var ts := sim.teams[sim.me]
	ts.ore -= frigate_price()
	sim._add(_frigate_def(), sim.me, ts.station.pos + Vector2(420, 0), 0.0)


## Was von der eigenen Flotte noch da ist, hilft am Boden.
func drop_supply() -> int:
	return mini(1500, 700 + 20 * sim.warships(sim.me).size())


func fill_card(card: PlanetCard, c: int) -> void:
	var w := worlds()[c]
	var t := sim.cell_owner(c)
	card.owner_name = "Niemandem unterstellt" if t < 0 else "Gehört dir" if t == sim.me else "Gehört %s" % title(t)
	card.owner_col = Kit.team_color(t)
	var cp: ControlPoint = sim.cells[c]
	card.bonus = "%s: %s" % [ControlPoint.TITLES[cp.kind], ControlPoint.EFFECTS[cp.kind]] if cp != null else "Heimatwelt"
	card.supply = drop_supply()
	card.why = landing_block(c)
	card.fighting = front != "" and w.name == front
	card.open(w, (sim.system.suns[0][0] - world_rect(c).get_center()).normalized(), sim.map.sun)


## Sieg im Weltraum: Der Rest der gegnerischen Flotte ist fort, besetzte Welten bleiben beim Gegner.
func invade() -> void:
	invading = true
	sim.fog.off = true
	for t in sim.teams.size():
		if sim.teams[t].side != sim.eye:
			for u: Unit in sim.team_units[t]:
				u.alive = false
	if sim.kern != null:
		sim.kern.sweep()
	else:
		sim._sweep()
	for i in range(sim.fields.size() - 1, -1, -1):
		if sim.teams[sim.fields[i].team].side != sim.eye:
			sim.fields.remove_at(i)
	for cp in sim.points:
		if worlds()[cp.cell].held():
			cp.owner = range(sim.teams.size()).filter(func(t: int) -> bool: return sim.teams[t].side != sim.eye)[0]
		else:
			cp.owner = sim.me
	select([] as Array[Unit])
	_paint_worlds()
	_glide_zoom = 0.0
	overview_all()


func overview_all() -> void:
	glide(sim.size * 0.5, _zoom_min())


## Diese Welt ist auch am Boden genommen.
func conquered(c: int) -> void:
	worlds()[c].taken = true
	worlds()[c].lost_t = 0.0
	remember(c)
	var cp: ControlPoint = sim.cells[c]
	if cp != null:   # Wer unten gewinnt, dem gehört der Planet, und er darf dort bauen.
		cp.owner = sim.me
		cp.by = sim.me
		cp.progress = 1.0
		cp.fresh = true
		sim._link()
	_paint_worlds()


## Auch ein eingefrorenes Gefecht weiß noch, wo schon gelandet wurde.
func remember(c: int) -> void:
	var w := _lands[c]
	ground[c] = w.pack()
	if sim.cells[c] != null:
		sim.cells[c].guard = w.guard if w.held() else -1


## Erobert der Gegner einen Planeten im Orbit zurück, landet er nach einer Weile auch wieder am Boden.
func _garrisons(dt: float) -> void:
	_rule_t += dt
	if _rule_t < 1.0:
		return
	for w in worlds():
		var cp: ControlPoint = sim.cells[w.cell]
		if not w.taken or cp == null:
			continue
		if cp.owner < 0 or sim.teams[cp.owner].side == sim.eye:
			w.lost_t = 0.0
			continue
		w.lost_t += _rule_t
		if w.lost_t > WorldInfo.RETAKE:
			w.retake(sim, cp.owner)
			remember(w.cell)
			hud.alarm(cp.pos, "Der Gegner ist auf %s gelandet und hält den Boden wieder" % w.name)
	_rule_t = 0.0


func look_at_world(c: int) -> void:
	cam_pos = world_rect(c).get_center()
	zoom = 0.5


## Der Spieler ist am Boden: Die Raumschlacht läuft weiter, aber ohne Bild, Ton und Eingabe.
func shelve(on: bool) -> void:
	if below == on:
		return
	below = on
	halt = false
	visible = not on
	for n: Node in [input, hud]:
		n.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if on:
		input.cancel()
	else:
		acc = 0.0
		_warm = 0.0
		_paint_worlds()
		hud.refresh()
		if sim.winner >= 0 and not over and _end_wait <= 0.0:   # Oben ist es inzwischen entschieden.
			_station_falls.call_deferred()
	_fog_view.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
	for l: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		if on:
			l.set_meta("shown", l.visible)
			l.visible = false
		else:
			l.visible = l.get_meta("shown", true)


func thaw() -> void:
	running = true
	_warm = 0.0


func give_up() -> void:
	if link != null:
		sim.tell(&"resign", [sim.me])
		return
	_finish(0)


# ------------------------------------------------------------------ Kamera

func _update_camera(dt: float) -> void:
	var vs := get_viewport_rect().size
	if cinema.on:
		cinema.step(dt)
		_aim_camera(vs, dt, cinema.roll)
		return
	if not input.touching():
		cam_pos += input.inertia * dt
		input.inertia *= pow(0.02, dt)
	if _glide_zoom > 0.0:
		var k := 1.0 - exp(-dt * 9.0)
		cam_pos = cam_pos.lerp(_glide_to, k)
		zoom *= pow(_glide_zoom / zoom, k)
		if cam_pos.distance_to(_glide_to) * zoom < 2.0 and absf(zoom / _glide_zoom - 1.0) < 0.01:
			_glide_zoom = 0.0
	zoom = clampf(zoom, _zoom_min(), 1.7)
	var half := vs * 0.5 / zoom
	# Am Rand darf die Karte unter den Leisten hervorkommen.
	var edge := _frame()
	var low := Vector2(-160, -160) + half - edge.position / zoom
	var high := sim.size + Vector2(160, 160) - half + edge.size / zoom
	var mid := sim.size * 0.5 + (edge.size - edge.position) * 0.5 / zoom
	cam_pos.x = clampf(cam_pos.x, low.x, high.x) if low.x < high.x else mid.x
	cam_pos.y = clampf(cam_pos.y, low.y, high.y) if low.y < high.y else mid.y
	_aim_camera(vs, dt)


func _aim_camera(vs: Vector2, dt: float, roll := 0.0) -> void:
	var half := vs * 0.5 / zoom * (1.0 + absf(roll) * 2.0)
	_shake = maxf(0.0, _shake - dt * 1.6)
	var s := _shake * _shake * 16.0 / zoom * float(App.settings.shake)
	_cam.position = cam_pos + Vector2(randf_range(-s, s), randf_range(-s, s))
	_cam.zoom = Vector2(zoom, zoom)
	_cam.rotation = roll
	_view_rect = Rect2(cam_pos - half, half * 2)
	var m: ShaderMaterial = _space.material
	m.set_shader_parameter("cam", _cam.position)
	m.set_shader_parameter("zoom", zoom)
	m.set_shader_parameter("view_size", vs)
	for g in _suns + _worlds:
		g.visible = _view_rect.intersects(Rect2(g.position, g.size))
		if g.visible:
			g.turn(sky_time)
	if sim.swarm != null:
		for cp in sim.points:
			if (cp.eaten > 0.0 or _worlds[cp.cell].sick) and _worlds[cp.cell].visible:
				_worlds[cp.cell].gnaw(cp.eaten, sky_time)
		if sim.swarm is Siege and _worlds[0].visible and (sim.swarm.life < 0.995 or _worlds[0].sick):
			_worlds[0].gnaw((1.0 - sim.swarm.life) * 0.95 if sim.swarm.life < 0.995 else 0.0, sky_time)
		if sim.swarm is Purge and not sim.swarm.dead_heart and _worlds[sim.swarm.heart].visible:
			_worlds[sim.swarm.heart].gnaw(0.75, sky_time)


## Platz, den die Anzeige links und oben (position), rechts und unten (size) verdeckt.
func _frame() -> Rect2:
	if hud == null:
		return Rect2()
	return Rect2(Vector2(74, 66) * hud.k, Vector2(20, Hud.CARD_H + Hud.SLIM + 24.0) * hud.k)


## So weit heraus, dass das ganze System zwischen die Leisten passt.
func _zoom_min() -> float:
	var vs := get_viewport_rect().size
	if hud == null:
		return minf(maxf(vs.y / (sim.size.y + 500), vs.x / (sim.size.x + 500)), 0.4)
	var edge := _frame()
	vs -= edge.position + edge.size
	return minf(minf(vs.y / (sim.size.y - 300), vs.x / (sim.size.x - 300)), 0.4)


## Kamera gleitet zu einem Ort, bis ein Finger auf die Karte kommt.
func glide(to: Vector2, to_zoom := 0.0) -> void:
	_glide_to = to
	_glide_zoom = to_zoom if to_zoom > 0.0 else zoom
	input.inertia = Vector2.ZERO


func stop_glide() -> void:
	_glide_zoom = 0.0


## Ganzes System zeigen, beim zweiten Mal zurück zur Auswahl oder dorthin, wo man vorher war.
func overview() -> void:
	if zoom > _zoom_min() * 1.15:
		_before = [cam_pos, zoom]
		var edge := _frame()
		glide(sim.size * 0.5 + (edge.size - edge.position) * 0.5 / _zoom_min(), _zoom_min())
		return
	var to: Vector2 = _before[0]
	var sel := selected()
	if not sel.is_empty():
		to = Vector2.ZERO
		for u in sel:
			to += u.pos / sel.size()
	glide(to, maxf(_before[1], 0.4))


func to_world(p: Vector2) -> Vector2:
	return cam_pos + (p - get_viewport_rect().size * 0.5) / zoom


func zoom_at(p: Vector2, factor: float) -> void:
	var before := to_world(p)
	zoom = clampf(zoom * factor, 0.06, 1.7)
	cam_pos += before - to_world(p)


# ------------------------------------------------------------------ Auswahl und Befehle

## Welche wartenden Schiffe als Nächstes gesetzt werden. Leer beendet die Auswahl.
func aim_warp(list: PackedInt32Array) -> void:
	if list.is_empty() or warping.is_empty():
		enlist = 0
	if not list.is_empty():
		if not selected().is_empty():
			enlist = _only_squad(selected())
		drop_selection()
	warping = list
	placing = -1
	aiming = -1


## Graues Abbild eines Schiffs, das noch im Hyperraum steckt.
func _draw_ghost(d: ShipDef, p: Vector2, rot: float, alpha: float, bad := false) -> void:
	var tone := Color(1.0, 0.42, 0.38) if bad else Color(0.90, 0.96, 1.0)
	_glow.sprite(Atlas.GLOW, p, 0, d.length * 1.9, Color(tone, 0.20 * alpha))
	_ships.sprite(_ids[d] + SpriteBatch.GHOST, p, rot, d.length * 1.12, Color(tone, 0.72 * alpha))


func mark(p: Vector2, c: Color) -> void:
	_overlay.marks.append([p, 0.6, c])


func select(list: Array[Unit]) -> void:
	for u in selection:
		u.selected = false
	selection = list
	if list.is_empty() and aiming >= AIM_MISSION:
		aiming = -1
	for u in selection:
		u.selected = true
	if hud != null:
		hud.refresh()


func pick_squad(i: int) -> void:
	select(Squads.members(sim, i))


## Macht aus der Auswahl einen Verband. Liefert seine Nummer ab 0 oder -1.
func form_squad() -> int:
	var list := selected()
	var i := Squads.free_for(sim, list)
	if i >= 0:
		forms[i + 1] = form_of(list)
		sim.tell(&"enlist", [list, i])
		squads.scan(sim)
	return i


func selected() -> Array[Unit]:
	selection = selection.filter(func(u: Unit) -> bool: return u.alive)
	return selection


## Beim Bauen, Ausbauen und Einspringen ist die Auswahl aufgehoben: Wer weiterziehen soll,
## wird danach neu gewählt.
func drop_selection() -> void:
	if not selection.is_empty():
		select([] as Array[Unit])


func form_of(list: Array[Unit]) -> Formation.Type:
	return forms[_only_squad(list)] as Formation.Type


## Nummer des Verbands, zu dem alle diese Schiffe gehören, sonst 0.
func _only_squad(list: Array[Unit]) -> int:
	if list.is_empty():
		return 0
	var g := list[0].group
	return g if list.all(func(u: Unit) -> bool: return u.group == g) else 0


## Merkt sich die Formation für den ausgewählten Verband. Die Schiffe nehmen sie gleich ein.
func set_formation(f: Formation.Type) -> void:
	forms[_only_squad(selected())] = f
	# Wer eine Sperre hält oder begleitet, hat seine eigene Aufstellung.
	var g := selected().filter(func(u: Unit) -> bool: return u.mission == null)
	if g.is_empty():
		return
	# Unterwegs ordnen sie sich am Ziel neu, sonst dort, wo sie gerade stehen.
	var c := Vector2.ZERO
	var look := Vector2.ZERO
	var flying := g.any(func(u: Unit) -> bool: return u.order == Unit.Order.MOVE)
	for u in g:
		c += u.goal if flying else u.pos
		look += Vector2.from_angle(u.goal_rot if flying else u.rot)
	sim.tell(&"order_move", [g, c / g.size(), f, false, look.angle()])


# ------------------------------------------------------------------ Ereignisse

func _loud(p: Vector2) -> float:
	var d := (p - cam_pos).length() * zoom
	return clampf(1.15 - d / 1100.0, 0.0, 1.0) * clampf(zoom * 1.5, 0.35, 1.0)


const IN_FOG := [BattleSim.Ev.SHOT, BattleSim.Ev.HIT, BattleSim.Ev.SHIELD_HIT, BattleSim.Ev.BOOM, BattleSim.Ev.BEAM, BattleSim.Ev.MODULE, BattleSim.Ev.LAND,
	BattleSim.Ev.DOME, BattleSim.Ev.DOME_DOWN, BattleSim.Ev.DOME_UP, BattleSim.Ev.MINE, BattleSim.Ev.BREAK, BattleSim.Ev.STAR, BattleSim.Ev.TOWER, BattleSim.Ev.HATCH]


func _consume() -> void:
	if _native:
		sim.kern.glean(_view_rect.grow(150))
	var e := sim.events
	var fx := _rich()
	var E := BattleSim.Ev
	for i in range(0, e.size(), BattleSim.EV_STRIDE):
		var kind := int(e[i])
		var p := Vector2(e[i + 1], e[i + 2])
		var a := e[i + 3]
		var b := e[i + 4]
		var c := e[i + 5]
		var on := _view_rect.grow(150).has_point(p)
		if kind in IN_FOG and not sim.fog.clear(p):   # Was im Nebel geschieht, bleibt im Nebel.
			continue
		match kind:
			E.SHOT:
				if on:
					var w := int(a)
					if w != WeaponDef.Kind.FLAK:
						_sparks.emit(Atlas.GLOW, p, 0, 46 if w == WeaponDef.Kind.PLASMA else 26, Kit.SHOT[int(b)], 0.14, FxPool.Mode.FLASH)
					Sfx.play(["laser", "plasma", "flak", "rocket", "beam"][w], _loud(p) * [0.28, 0.34, 0.2, 0.32, 0.8][w])
			E.HIT:
				if on:
					_sparks.emit(Atlas.CORE, p, 0, clampf(12 + a * 0.35, 14, 60), Color(1, 0.75, 0.45), 0.2, FxPool.Mode.FLASH)
					if c > 0.5 and a > 6.0:   # Treffer ins Heck
						_sparks.emit(Atlas.GLOW, p, 0, clampf(40 + a, 50, 170), Color(1, 0.72, 0.25), 0.3, FxPool.Mode.FLASH)
					if fx:
						for k in 2:
							_sparks.emit(Atlas.BOLT, p, randf() * TAU, 20, Color(1, 0.6, 0.25), randf_range(0.25, 0.5), FxPool.Mode.SPARK, randf_range(20, 60))
			E.SHIELD_HIT:
				if on:
					if b < 0.0:
						_sparks.emit(Atlas.RING, p, 0, a * 2.4, Color(0.4, 0.9, 1.0), 0.7, FxPool.Mode.WAVE)
					elif randf() < 0.6:
						_sparks.emit(Atlas.SHIELD, p, b, a * 2.0, Color(0.35, 0.8, 1.0) if c < 0.5 else Color(1.0, 0.5, 0.4), 0.32, FxPool.Mode.FLASH)
			E.BOOM:
				var tier := int(c)
				_boom(p, a * (1.25 if tier < 2 else 0.7), int(b))
				if on:
					cinema.fall(p, a, tier)
				if tier >= 2:
					for k in (10 if tier == 2 else 18):
						_later.append([randf_range(0.08, 1.05), p + Vector2.from_angle(randf() * TAU) * randf() * a * 0.42, a * randf_range(0.25, 0.55), int(b)])
					_later.append([1.15, p, a * 1.15, int(b), true])
					_shake = maxf(_shake, 0.9 * clampf(_loud(p) * 1.5, 0, 1))
					if on:
						Sfx.buzz(70)
				Sfx.play("boom_l" if tier >= 2 else ("boom_m" if tier == 1 else "boom_s"), _loud(p) * (0.9 if tier >= 1 else 0.45))
			E.BEAM:
				_beams.append([p, Vector2(a, b), 0.6, int(c)])
				_sparks.emit(Atlas.CORE, Vector2(a, b), 0, 170, Kit.SHOT[int(c)], 0.5, FxPool.Mode.FLASH)
				_sparks.emit(Atlas.CORE, p, 0, 110, Kit.SHOT[int(c)], 0.5, FxPool.Mode.FLASH)
				Sfx.play("beam", _loud(p) * 0.8)
				_shake = maxf(_shake, 0.4 * _loud(p))
			E.STRIKE_WARN:
				Sfx.play("ability", 0.8, 0.8)
			E.MODULE:
				if on:
					_module_flash(p, int(a) as ModuleDef.Kind, int(b), c)
				if int(b) == sim.me or on:
					Sfx.play("ability", _loud(p) * (0.55 if int(b) == sim.me else 0.35), [1.5, 1.7, 1.1, 1.2, 0.9, 1.35, 1.0, 1.45, 1.25, 0.8, 1.0, 0.6, 0.7][int(a)])
				if int(a) == ModuleDef.Kind.EMP and on:
					Sfx.play("emp", _loud(p))
				elif int(a) == ModuleDef.Kind.LANCE:
					Sfx.play("charge", _loud(p) * 0.9, 1.0 if c < 2500.0 else 0.75)
			E.LAND:
				if on:
					_sparks.emit(Atlas.GLOW, p, 0, 60, Color(Kit.WARP[int(a)], 0.7), 0.3, FxPool.Mode.FLASH)
			E.STRIKE:
				_boom(p, 260, int(a))
				_sparks.emit(Atlas.CORE, p, 0, 520, Color(1, 0.8, 0.5), 0.7, FxPool.Mode.FLASH)
				_sparks.emit(Atlas.SHOCK, p, 0, 640, Color(1, 0.55, 0.2), 0.9, FxPool.Mode.WAVE)
				_beams.append([p + Vector2(260, -1500), p, 0.45, 1] if clock > _lance_t else [sim.system.suns[0][0], p, 0.6, 0])
				for k in 26:
					_sparks.emit(Atlas.BOLT, p, randf() * TAU, 60, Color(1, 0.6, 0.25), randf_range(0.5, 1.1), FxPool.Mode.SPARK, randf_range(120, 330))
				_shake = maxf(_shake, clampf(_loud(p) * 1.6, 0.0, 1.0))
				Sfx.play("boom_l", 0.25 + 0.65 * _loud(p))
				if _loud(p) > 0.3:
					Sfx.buzz(60)
			E.JUMP:
				if c < 90.0:
					_arrived(p, a, int(b), c if c < 90.0 else 0.0)
					if a > 500.0:
						_colossus(p, int(b))
					cinema.arrive(p, a, int(b))
			E.DOME:
				_domes[int(b)].hit(a)
				Sfx.play("beam", _loud(p) * 0.12, 1.7)
			E.DOME_DOWN:
				if on:
					_sparks.emit(Atlas.SHOCK, p, 0, 1300, Kit.WARP[int(a)], 0.8, FxPool.Mode.WAVE)
					_sparks.emit(Atlas.CORE, p, 0, 300, Kit.WARP[int(a)], 0.5, FxPool.Mode.FLASH)
					for k in 22:
						_sparks.emit(Atlas.BOLT, p + Vector2.from_angle(randf() * TAU) * randf_range(60, 420), randf() * TAU, randf_range(30, 80), Color(0.6, 0.88, 1.0), randf_range(0.3, 0.9), FxPool.Mode.SPARK, randf_range(60, 220))
				Sfx.play("boom_m", _loud(p) * 0.7, 1.3)
				var name := "der Heimatwelt" if sim.map.lone > 0 and sim.cell_at(p) == 0 else sim.cell_name(sim.cell_at(p))
				if int(a) == sim.me:
					hud.alarm(p, "Der Schild von %s ist zusammengebrochen!" % name)
				elif on:
					hud.toast("Schild von %s ist unten: Jetzt erobern!" % name, Kit.GREEN, 3.0)
			E.DOME_UP:
				if on:
					_sparks.emit(Atlas.RING, p, 0, 420, Kit.WARP[int(a)], 0.9, FxPool.Mode.WAVE)
			E.MINE:
				if b > 0.5:   # geräumt
					_sparks.emit(Atlas.CORE, p, 0, 70, Color(1, 0.7, 0.4), 0.25, FxPool.Mode.FLASH)
					Sfx.play("boom_s", _loud(p) * 0.3)
				else:
					_boom(p, 105, int(a))
					_sparks.emit(Atlas.SHOCK, p, 0, 330, Color(1, 0.6, 0.3), 0.5, FxPool.Mode.WAVE)
					Sfx.play("boom_m", _loud(p) * 0.8, 1.15)
			E.LEAVE:
				if c < 90.0:   # Blickrichtung; 99 heißt: der Spieler sieht es nicht
					_streak(p + Vector2.from_angle(c) * 1300.0, c, 2600.0, a * 0.32, 0.5, int(b))
					_sparks.emit(Atlas.CORE, p, 0, a * 1.6, Kit.WARP[int(b)], 0.35, FxPool.Mode.FLASH)
					Sfx.play("warp_out", _loud(p) * 0.8)
			E.UPGRADE:
				if int(b) == sim.me:
					Sfx.play("upgrade", 0.7)
					_sparks.emit(Atlas.RING, p, 0, 640, Kit.CYAN, 1.0, FxPool.Mode.WAVE)
					hud.toast("%s Stufe %d fertig" % [Catalog.UPGRADES[int(a)].title, int(c)])
					if sim.teams[sim.me].flat and int(a) == Catalog.Up.COMMAND:
						sim._count_supply(sim.me)
						hud.toast("Kommando Stufe %d: Flottenlimit jetzt %d" % [int(c), sim.teams[sim.me].supply_max])
			E.BUILT:
				if int(b) == sim.me:
					Sfx.play("built", 0.4)
					hud.ready_ship(int(a))
			E.WAVE:
				_wave(p, int(a), int(b))
			E.EATEN:
				_devoured(p, int(a), int(b))
			E.GNAW:
				hud.alarm(p, "Der Schwarm frisst deine Heimatwelt! Noch %d %%" % ceili(a * 100.0))
				Sfx.play("roar", 0.5 + 0.4 * _loud(p), 0.9)
				Sfx.buzz(120 if a < 0.5 else 60)
			E.WALL:
				if on:
					_sparks.emit(Atlas.RING if b > 0.5 else Atlas.SHOCK, p, 0, 420, Kit.WARP[int(a)], 0.7, FxPool.Mode.WAVE)
				if b < 0.5:
					hud.alarm(p, "Ein Ionenpfeiler ist leer, der Wall hat eine Lücke!")
					Sfx.play("boom_m", _loud(p) * 0.6, 1.5)
			E.ZAP:
				_zaps[Vector2i(int(a), int(b))] = clock
				if on and _rich():
					_sparks.emit(Atlas.CORE, p, 0, 90, Kit.WARP[0], 0.25, FxPool.Mode.FLASH)
					for k in 3:
						_sparks.emit(Atlas.BOLT, p, randf() * TAU, randf_range(26, 60), Color(0.65, 0.9, 1.0), randf_range(0.15, 0.4), FxPool.Mode.SPARK, randf_range(60, 190))
				if randf() < 0.2:
					Sfx.play("emp", _loud(p) * 0.10, 1.6)
			E.LANCE:
				_lance_t = clock + 2.5
				_beams.append([sim.system.suns[0][0], p, 0.6, 0])
				_shake = maxf(_shake, 0.5 * _loud(p))
				Sfx.play("charge", 0.35 + 0.5 * _loud(p), 0.8)
				hud.toast("Sonnenlanze!", Kit.AMBER, 2.0)
			E.TRADE:
				_trade(p, int(a) as Trade.Ev, b)
			E.HATCH:
				if on:
					_sparks.emit(Atlas.RING, p, 0, a * 3.0, Kit.WARP[Swarm.TEAM], 0.8, FxPool.Mode.WAVE)
					_splat(p, a * 0.5)
			E.FOUND:
				_discovered(p, int(a), int(b))
			E.BASE:
				_paint_worlds()
				_lands.clear()
				worlds()
				_sparks.emit(Atlas.RING, p, 0, 900, Kit.ICE if a > 0.0 else Kit.RED, 1.2, FxPool.Mode.WAVE)
				if a > 0.0:
					hud.toast("Deine Werft steht! Jetzt kannst du ausbauen, und verbundene Planeten bringen Erz", Kit.GREEN, 7.0)
					Sfx.play("upgrade", 0.9, 0.8)
				else:
					hud.alarm(p, "Deine Werft ist gefallen! Bau mit dem Mutterschiff eine neue auf")
			E.AMBUSH:
				hud.alarm(p, "Hinterhalt! %d Tiere haben hier gelauert" % int(a))
				Sfx.play("roar", 0.4 + 0.6 * _loud(p), 1.1)
				Sfx.buzz(60)
			E.FIND:
				_found(p, int(a), int(b))
			E.HIVE:
				if on or sim.fog.knows(sim, int(a)):
					hud.toast("Der letzte Brutstock von %s ist weg. Halte Schiffe in seinem Ring, bis er sauber ist" % sim.cell_name(int(a)), Kit.GREEN, 5.0)
			E.POINT when int(b) != sim.me and int(c) != sim.me and not sim.fog.clear(p):
				pass   # Davon weiß der Spieler nichts.
			E.POINT:
				_paint_worlds()
				var name := sim.cell_name(sim.cell_at(p))
				if sim.swarm is Purge and (int(b) == Swarm.TEAM or int(c) == Swarm.TEAM):
					if int(b) == Swarm.TEAM:
						hud.alarm(p, "Der Schwarm hat %s befallen" % name)
						Sfx.play("roar", 0.3 + 0.5 * _loud(p), 1.2)
					else:
						hud.toast("%s ist wieder sauber! Halte ihn, bis er ganz dir gehört" % name, Kit.GREEN, 4.0)
						Sfx.play("point", 0.7)
				elif sim._wild(int(b)):
					hud.alarm(p, "Der Schwarm frisst %s! Befreie den Planeten, bevor er leer ist" % name)
					Sfx.play("roar", 0.35 + 0.5 * _loud(p), 1.2)
				elif sim.swarm != null and int(b) == sim.me and cp_sick(p):
					hud.toast("%s ist befreit und erholt sich" % name, Kit.GREEN)
					Sfx.play("point", 0.7)
				elif int(b) == sim.me:
					hud.toast("%s erobert! %s: %s" % [name, ControlPoint.TITLES[int(a)], ControlPoint.EFFECTS[int(a)]], Kit.GREEN)
					Sfx.play("point", 0.7)
				elif int(c) == sim.me:
					hud.toast("%s verloren" % name, Kit.RED)
					Sfx.play("alarm", 0.4)
				if int(b) >= 0:
					_sparks.emit(Atlas.RING, p, 0, 560, Kit.TEAM[int(b)], 0.9, FxPool.Mode.WAVE)
					_sparks.emit(Atlas.SHOCK, p, 0, 1100, Color(Kit.TEAM[int(b)], 0.5), 1.1, FxPool.Mode.WAVE)
			E.CUT:
				_paint_worlds()
				if int(a) == sim.me:
					if not (hud.msg_t > 0.0 and hud.msg.begins_with("Raumstation zerstört")):   # die Landung ist wichtiger
						hud.alarm(p, "%s ist abgeschnitten und bringt nichts mehr ein" % sim.cell_name(sim.cell_at(p)))
			E.RANK:
				if int(a) == sim.me:
					var fresh := []
					for d in sim.teams[sim.me].ships:
						if d.rank == int(b) and d.lab == 0:
							fresh.append(d.title)
					hud.toast("Rang %d erreicht! Neu: %s" % [int(b), ", ".join(fresh)], Kit.GOLD, 5.0)
					Sfx.play("upgrade", 0.9, 0.8)
					_sparks.emit(Atlas.RING, p, 0, 760, Kit.GOLD, 1.2, FxPool.Mode.WAVE)
			E.OUT:
				_knock_out(p, int(a))
				var lost := sim.home[int(a)]
				if lost >= 0 and not worlds().is_empty() and worlds()[lost].held() and landing_block(lost) == "":
					hud.toast("Raumstation zerstört! %s anklicken und landen" % worlds()[lost].name, Kit.GREEN, 7.0)
			E.STAR:
				if on and int(b) == sim.me:
					_sparks.emit(Atlas.RING, p, 0, a * 2.0 + 60.0, Kit.GOLD, 0.8, FxPool.Mode.WAVE)
					for k in 7:
						_sparks.emit(Atlas.IC_STAR, p, 0, clampf(a * 0.16, 14, 34), Kit.GOLD, randf_range(0.6, 1.0), FxPool.Mode.SPARK, randf_range(50, 130))
					Sfx.play("point", _loud(p) * 0.45, 1.4)
			E.BREAK when c >= 10.0:
				_part_gone(p, a, int(b), int(c) % 10, c >= 20.0)
			E.BREAK:
				if on:
					_sparks.emit(Atlas.SHOCK, p, 0, a * 1.5, Color(0.5, 0.85, 1.0), 0.4, FxPool.Mode.WAVE)
					for k in 14:
						_sparks.emit(Atlas.BOLT, p, randf() * TAU, randf_range(24, 60), Color(0.55, 0.85, 1.0), randf_range(0.2, 0.6), FxPool.Mode.SPARK, randf_range(40, 150))
				if int(b) == sim.me and a > 200.0:
					hud.alarm(p, ["", "Antrieb eines Großschiffs ausgefallen!", "Geschütze eines Großschiffs ausgefallen!", "Schild eines Großschiffs ausgefallen!"][int(c)])
			E.TOWER:
				if on:
					_sparks.emit(Atlas.RING, p, 0, 220, Kit.TEAM[int(b)], 0.6, FxPool.Mode.WAVE)
				if int(b) == sim.me:
					Sfx.play("built", 0.5)
			E.ALARM:
				if int(a) == sim.me:
					hud.alarm(p, {ShipDef.Role.STATION: "Werft wird angegriffen!", ShipDef.Role.TOWER: "Anlagen unter Beschuss!", ShipDef.Role.FREIGHT: "Händler werden angegriffen!"}.get(int(b), "Bergbaudrohnen unter Beschuss!"))
			E.NET:
				_net(p, int(a), int(b) as Mission.Kind, int(c))
			E.WARD_LOST:
				if int(a) == sim.me:
					hud.toast("Begleitschutz zu Ende: Es ist niemand mehr da, den er schützen kann", Kit.GOLD, 3.5)
	sim.events.clear()
	for u in sim.fallen:
		_break_up(u)
	sim.fallen.clear()


## Eine Trefferzone ist zerschossen (oder wieder geflickt).
func _part_gone(p: Vector2, length: float, team: int, z: int, mended: bool) -> void:
	var on := _view_rect.grow(300).has_point(p) and sim.fog.clear(p)
	var mine := sim.teams[team].side == sim.eye
	var what: String = part_name(team, z)
	if mended:
		if on and mine:
			_sparks.emit(Atlas.RING, p, 0, length * 0.7, Kit.GREEN, 0.6, FxPool.Mode.WAVE)
			_paid.append([p, "%s repariert" % what, clock, Kit.GREEN])
		return
	if on:
		_boom(p, clampf(length * 0.22, 40.0, 110.0), team)
		for k in 6 if _rich() else 2:
			_smoke.emit(Atlas.DEBRIS0 + randi() % 3, p, randf() * TAU, clampf(length * randf_range(0.05, 0.12), 10, 40), Color(0.5, 0.46, 0.44), randf_range(1.0, 2.4), FxPool.Mode.SPARK, length * randf_range(0.2, 0.7))
		_paid.append([p, "%s zerstört" % what, clock, Kit.RED if mine else Kit.AMBER])
		Sfx.play("boom_m", _loud(p) * 0.8, 1.1)
	if team == sim.me:
		hud.alarm(p, "%s eines Großschiffs zerstört!" % what if not is_equal_approx(length, sim.teams[sim.me].fleet.station.length) else "%s deiner Werft zerstört!" % what)


## Wie eine Trefferzone heißt. Tiere haben keine Triebwerke.
func part_name(team: int, z: int) -> String:
	return (["Flossen", "Stacheln", "Panzerdrüse", "Brutsack"] if sim._wild(team) else ["Antrieb", "Geschütze", "Schild", "Hangar"])[z]


## Säuberung: ein Signal geortet (unter null) oder geborgen, was dort lag.
func _found(p: Vector2, what: int, n: int) -> void:
	if what < 0:
		_sparks.emit(Atlas.RING, p, 0, 420, Kit.AMBER, 1.0, FxPool.Mode.WAVE)
		hud.toast("Unbekanntes Signal geortet. Flieg hin und sieh nach, es kann alles sein", Kit.AMBER, 4.0)
		Sfx.play("point", 0.5, 0.9)
		return
	if what == Purge.Find.TRAP:
		hud.alarm(p, "Eine Falle! Aus dem Wrack brechen %d Tiere hervor" % n)
		Sfx.play("roar", 0.5 + 0.5 * _loud(p), 1.0)
		Sfx.buzz(80)
		return
	_sparks.emit(Atlas.RING, p, 0, 520, Kit.GREEN, 1.0, FxPool.Mode.WAVE)
	hud.toast({Purge.Find.ORE: "Frachterwrack geborgen: +%d Erz" % n, Purge.Find.SHIPS: "Verschollene gefunden: %d Schiffe schließen sich dir an" % n,
		Purge.Find.MAP: "Alte Sternkarte gefunden: Die Umgebung ist jetzt bekannt"}[what], Kit.GREEN, 5.0)
	Sfx.play("built", 0.8)


## Handelswege: wer kommt, was er bringt, und ob der Weg wächst.
func _trade(p: Vector2, what: Trade.Ev, n: float) -> void:
	match what:
		Trade.Ev.START:
			if not _traded:
				_traded = true
				hud.toast("Händler sind unterwegs zu dir. Beschütze sie, dann kommen mehr", Kit.AMBER, 5.0)
		Trade.Ev.PAID:
			_paid.append([p, "+%d" % n, clock])
			_sparks.emit(Atlas.RING, p, 0, 260, Kit.AMBER, 0.7, FxPool.Mode.WAVE)
			Sfx.play("point", 0.35 * maxf(0.4, _loud(p)), 1.5)
		Trade.Ev.RISE:
			hud.toast("Handelsweg Stufe %d: Beim nächsten Mal kommt mehr" % (int(n) + 1), Kit.AMBER, 3.0)
		Trade.Ev.DROP:
			hud.toast("Frachter verloren: Der Handelsweg fällt auf Stufe %d" % (int(n) + 1), Kit.RED, 3.5)
		Trade.Ev.OPEN:
			hud.toast("Der Vorposten steht. Hier legen jetzt auch Händler an", Kit.AMBER, 4.0)
		Trade.Ev.CLOSED:
			hud.alarm(p, "Ein Vorposten ist gefallen!")


## Ankunft ohne Werft: die Baustelle am Planeten.
func _draw_yard(camp: Camp) -> void:
	var cp := camp.site
	if cp == null or cp.works <= 0.0:
		return
	var p := Purge.yard(sim, cp)
	var d := sim.teams[camp.team].fleet.station
	_ships.sprite(HullBatch.model(d.sprite) + Kit.SKIN[camp.team], p, (sim.system.center - cp.pos).angle(), d.length * 1.12 * (0.72 + 0.28 * cp.works), Color(1, 1, 1, 0.25 + 0.75 * cp.works).lerp(Color(0.5, 0.75, 1.0, 0.6), 1.0 - cp.works), 0.0, lerpf(0.9, 0.2, cp.works))
	if camp.crew > 0 and randf() < 0.35:
		var q := p + Vector2.from_angle(randf() * TAU) * randf_range(20.0, 170.0)
		_sparks.emit(Atlas.CORE, q, 0, randf_range(24, 60), Color(0.75, 0.9, 1.0), 0.16, FxPool.Mode.FLASH)
		_sparks.emit(Atlas.BOLT, q, randf() * TAU, 22, Color(1.0, 0.75, 0.35), randf_range(0.3, 0.6), FxPool.Mode.SPARK, randf_range(30, 90))


## Säuberung: alte Stationen, die Baustelle und die Signale.
func _draw_ruins(raid: Purge) -> void:
	var old := HullBatch.model(sim.teams[sim.me].fleet.station.sprite)
	for cp in sim.points:
		if not cp.site or not sim.fog.knows(sim, cp.cell):
			continue
		var p := Purge.yard(sim, cp)
		if not _view_rect.grow(400).has_point(p):
			continue
		var done := cp.works
		_ships.sprite(old, p, (sim.system.center - cp.pos).angle() + sin(clock * 0.1 + cp.cell) * 0.04, sim.teams[sim.me].fleet.station.length * 1.12, Color(1, 1, 1).lerp(Color(0.42, 0.40, 0.38), 1.0 - done), 0.0, lerpf(0.95, 0.25, done))
		if raid._site == cp and raid._crew > 0 and randf() < 0.35:   # Es wird geschweißt.
			var q := p + Vector2.from_angle(randf() * TAU) * randf_range(20.0, 170.0)
			_sparks.emit(Atlas.CORE, q, 0, randf_range(24, 60), Color(0.75, 0.9, 1.0), 0.16, FxPool.Mode.FLASH)
			_sparks.emit(Atlas.BOLT, q, randf() * TAU, 22, Color(1.0, 0.75, 0.35), randf_range(0.3, 0.6), FxPool.Mode.SPARK, randf_range(30, 90))
	for f in raid.finds:
		if f[2] == 1 and _view_rect.grow(200).has_point(f[0]):
			_rocks.sprite(HullBatch.model("u_destroyer" if f[1] != Purge.Find.MAP else "n_sat"), f[0], f[0].x + clock * 0.06, 150.0 if f[1] != Purge.Find.MAP else 90.0, Color(0.45, 0.43, 0.42), 0.0, 0.95)
			_glow.sprite(Atlas.GLOW, f[0], 0, 200.0 + 60.0 * sin(clock * 3.0), Color(Kit.AMBER, 0.30))


## Heimatverteidigung: stehende Ionenwälle und das Licht, das die Dyson-Sphäre einfängt.
func _draw_works(w: Siege, dt: float) -> void:
	var tone: Color = Kit.WARP[0]
	var lines := 5 if App.lite == 0 else 3
	for wall: Array in w.walls:
		var a: Vector2 = wall[2]
		var b: Vector2 = wall[3]
		if wall[0].down or wall[1].down or not _view_rect.grow(300).intersects(Rect2(a, Vector2.ZERO).expand(b).grow(1.0)):
			continue
		var d := b - a
		var far := d.length()
		var mid := (a + b) * 0.5
		var turn := d.angle()
		var low := minf(wall[0].shield / wall[0].shield_max, wall[1].shield / wall[1].shield_max)
		var hit := clampf(1.0 - (clock - float(_zaps.get(Vector2i(wall[0].id, wall[1].id), -9.0))) * 3.0, 0.0, 1.0)
		var col := Color(1.0, 0.45, 0.2).lerp(tone, clampf(low * 2.5, 0.0, 1.0)).lerp(Color.WHITE, hit * 0.5)
		if low < 0.3 and fmod(clock * 9.0 + wall[0].id, 1.0) < 0.35:   # kurz vor dem Ausfall flackert er
			col.a = 0.35
		_glow.put(Atlas.BEAM, mid - Vector2(0, 26), turn, far, 130.0 + 40.0 * hit, Color(col, col.a * (0.20 + 0.25 * hit)))
		for i in lines:
			var up := lerpf(2.0, 54.0, i / float(lines - 1))
			var wave := 0.55 + 0.25 * sin(clock * 5.0 - i * 1.3 + a.x * 0.01)
			_glow.put(Atlas.BEAM, mid - Vector2(0, up), turn, far, 13.0 if i % (lines - 1) else 20.0, Color(col, col.a * (wave + 0.4 * hit)))
		for i in 2:   # Funken laufen von Pfeiler zu Pfeiler
			var t := fmod(clock * (0.55 + 0.2 * i) + wall[0].id * 0.37 + i * 0.5, 1.0)
			_shots.put(Atlas.GLOW, (a.lerp(b, t) if i == 0 else b.lerp(a, t)) - Vector2(0, 12 + 30 * i), turn, 90, 26, Color(col.lerp(Color.WHITE, 0.5), 0.8 * sin(t * PI)))
	for id: Vector2i in _zaps.keys():
		if clock - float(_zaps[id]) > 1.0:
			_zaps.erase(id)
	if w.panels == 0:
		return
	var sun: Vector2 = sim.system.suns[0][0]
	var r: float = sim.system.suns[0][1]
	if not _view_rect.grow(1100).has_point(sun):
		return
	for u: Unit in sim.team_units[sim.me]:
		if u.def.duty != ShipDef.Duty.DYSON or u.building > 0.0 or not u.alive:
			continue
		var q := u.pos - sun
		var from := sun + q.normalized() * r * 0.92
		var to := u.pos - q.normalized() * 60.0
		_glow.put(Atlas.BEAM, (from + to) * 0.5, q.angle(), from.distance_to(to), 170.0, Color(1.0, 0.72, 0.30, 0.34 + 0.12 * sin(clock * 3.0 + u.seat * 1.9)))
		_glow.put(Atlas.BEAM, (from + to) * 0.5, q.angle(), from.distance_to(to), 40.0, Color(1.0, 0.92, 0.7, 0.45 + 0.2 * sin(clock * 7.0 + u.seat)))
	if w.panels >= Siege.PANELS:   # geschlossener Ring: Die Lanze lädt
		var full := clampf(1.0 - w.lance / Siege.LANCE, 0.0, 1.0)
		var wide := Siege.ring(sim) * 2.0
		_glow.put(Atlas.RING, sun, 0, wide, wide * HullBatch.FLAT, Color(1.0, 0.75, 0.35, 0.15 + 0.5 * full * (0.8 + 0.2 * sin(clock * 6.0))))


## Der Spieler hat einen Planeten oder eine Werft gefunden.
func _discovered(p: Vector2, c: int, t: int) -> void:
	_sparks.emit(Atlas.RING, p, 0, 760, Kit.ICE, 1.0, FxPool.Mode.WAVE)
	Sfx.play("point", 0.5, 1.25)
	if c < 0:
		hud.toast("Das ist der Brutplanet! Zerstöre erst alle Brutstöcke ringsum" if sim.swarm is Purge else "Gefunden: Hier sitzt %s!" % ("der Gegner" if sim.teams.size() == 2 else title(t)), Kit.GOLD, 5.0)
	else:
		var foe := t >= 0 and sim.teams[t].side != sim.eye
		if sim.swarm is Purge and sim.cells[c].site and sim.swarm.base == null:
			hud.toast("Bei %s schwebt eine alte Station! %s" % [sim.cell_name(c), "Der Planet ist befallen, säubere ihn zuerst" if foe else "Schick deine Bauschiffe hin"], Kit.GOLD, 6.0)
			return
		hud.toast("%s entdeckt: %s%s" % [sim.cell_name(c), ControlPoint.TITLES[sim.cells[c].kind], (", vom Schwarm befallen" if sim.swarm != null else ", vom Gegner besetzt") if foe else ""], Kit.RED if foe else Kit.ICE, 3.0)


## Das erkundete Gebiet als Bild, für den Nebel und die Minikarte.
func known_map() -> Texture2D:
	var f := sim.fog
	if _known == null:
		_known_img = Image.create_from_data(f.cols, f.rows, false, Image.FORMAT_LA8, f.known)
		_known = ImageTexture.create_from_image(_known_img)
	elif _known_rev != f.drawn:
		_known_img.set_data(f.cols, f.rows, false, Image.FORMAT_LA8, f.known)
		_known.update(_known_img)
	_known_rev = f.drawn
	return _known


## Neues auf der Karte: erkundete Felder und Planeten.
func _lift_fog() -> void:
	var f := sim.fog
	(_fog.material as ShaderMaterial).set_shader_parameter("clock", clock)
	if f.rev != _fog_rev:
		_fog_rev = f.rev
		_paint_worlds()
	if f.drawn != _known_rev and Engine.get_process_frames() % 12 == 0:
		known_map()
		hud.mini_map.queue_redraw()


## Ist der Planet an dieser Stelle angefressen?
func cp_sick(p: Vector2) -> bool:
	var cp: ControlPoint = sim.cells[sim.cell_at(p)]
	return cp != null and cp.eaten > 0.02


## Eine Welle des Schwarms bricht herein. many: an so vielen Stellen, unter null in so vielen Asteroiden.
func _wave(p: Vector2, n: int, many: int) -> void:
	if sim.swarm is Purge:
		hud.alarm(p, "Der Schwarm bricht zu deiner Werft auf" if sim.based(sim.me) else "Der Schwarm hat dein Mutterschiff gewittert")
		Sfx.play("roar", 0.8, 0.85)
		return
	var last := sim.swarm.over()
	var what := "Welle %d ist da" % n if many == 1 else ("Welle %d bricht auf breiter Front herein" % n) if sim.swarm is Siege and not sim.swarm.around else "Welle %d kommt von %s Seiten" % [n, ["", "", "zwei", "drei", "vier", "allen"][clampi(many, 0, 5)]]
	if many < 0:
		what = "Asteroidensturm %s! In den Brocken steckt der Schwarm" % where(p)
	elif n % Swarm.CREST == 0:
		what = "%s: Die Brutmutter kommt!" % ("Letzte Welle" if last else "Welle %d" % n)
	elif n % Swarm.CREST == 1 and n > 1:
		what += ". Brutmutter überstanden" + ("" if sim.swarm is Siege else ": Flotte +%d" % Swarm.BONUS)
	hud.alarm(p, what)
	Sfx.play("roar", 1.0, 0.72 if n % Swarm.CREST == 0 else 1.0)
	Sfx.buzz(120 if n % Swarm.CREST == 0 else 50)


## In welcher Himmelsrichtung das liegt, von der Mitte aus.
func where(p: Vector2) -> String:
	var d := (p - sim.system.center) / sim.size
	if absf(d.x) > absf(d.y):
		return "von links" if d.x < 0.0 else "von rechts"
	return "von oben" if d.y < 0.0 else "von unten"


## Ein Planet ist leer gefressen und zerbricht.
func _devoured(p: Vector2, c: int, many: int) -> void:
	_paint_worlds()
	var r: float = sim.cells[c].r
	for i in 12:
		_later.append([0.12 * i, p + Vector2.from_angle(randf() * TAU) * r * randf_range(0.3, 1.0), r * randf_range(0.3, 0.7), Swarm.TEAM])
	_sparks.emit(Atlas.SHOCK, p, 0, r * 7.0, Kit.WARP[Swarm.TEAM], 1.6, FxPool.Mode.WAVE)
	_shake = maxf(_shake, clampf(_loud(p) * 1.4, 0.15, 1.0))
	Sfx.play("boom_l", 0.35 + 0.6 * _loud(p), 0.7)
	Sfx.buzz(140)
	var left := Swarm.LOST - many
	if sim.swarm is Siege:
		hud.alarm(p, "%s ist leer gefressen und für immer verloren" % sim.cell_name(c))
		return
	hud.alarm(p, "%s ist leer gefressen. %s" % [sim.cell_name(c), "Noch einer, dann ist das System verloren!" if left == 1 else ("Das System ist verloren" if left <= 0 else "Noch %d, dann ist das System verloren" % left)])


## Eine Mannschaft ist geschlagen, die anderen kämpfen weiter.
func _knock_out(p: Vector2, t: int) -> void:
	for i in 14:
		_later.append([0.10 * i, p + Vector2.from_angle(randf() * TAU) * randf_range(20, 170), randf_range(90, 200), t])
	_later.append([1.5, p, 520.0, t, true])
	var st := sim.teams[t].station
	for i in 4:
		var w := _add_wreck(st, i * 0.25, i * 0.25 + 0.25, 30.0)
		w.wait = 1.5
		w.kick = Vector2.from_angle(st.rot + PI + PI * i / 3.0) * randf_range(26, 50)
	_paint_worlds()
	hud.knocked_out(t)


## Name einer Mannschaft, wie er auf der Karte und in der Rangliste steht.
func title(t: int) -> String:
	var names: Array = cfg.get("names", [])
	return "Du" if t == sim.me else names[t] if t < names.size() else sim.teams[t].fleet.faction.title


## Eine Sperre steht (cut: neu abgeschnittene Planeten) oder ist gefallen (-1).
func _net(p: Vector2, team: int, kind: Mission.Kind, cut: int) -> void:
	_paint_worlds()
	var col: Color = Kit.TEAM[team]
	if _view_rect.grow(400).has_point(p):
		_sparks.emit(Atlas.RING, p, 0, 900 if cut >= 0 else 500, col, 0.9, FxPool.Mode.WAVE)
	var what := Mission.TITLES[kind]
	if sim.teams[team].side == sim.eye:
		if cut > 0:
			hud.toast("%s steht: %s vom Nachschub abgeschnitten" % [what, "Ein Planet" if cut == 1 else "%d Planeten" % cut], Kit.GREEN, 4.0)
		elif cut == 0:
			hud.toast("%s steht: Hier fliegt kein Gegner mehr einfach durch" % what, Kit.GREEN, 3.0)
		else:
			hud.toast("%s ist aufgelöst" % what, Kit.GOLD, 2.5)
		if cut >= 0:
			Sfx.play("upgrade", _loud(p) * 0.6, 1.2)
	elif cut > 0:
		hud.alarm(p, "Der Gegner sperrt eine Route: Nachschub für %s unterbrochen" % ("einen Planeten" if cut == 1 else "%d Planeten" % cut))


## Zerstörte Schiffe zerbrechen in brennende Teile, große erst nach einer Kette von Explosionen.
func _break_up(u: Unit) -> void:
	if u.def.tier == ShipDef.Tier.SMALL or u.def.role == ShipDef.Role.STATION or u.def.role == ShipDef.Role.WARSHIP and u.def.tier == ShipDef.Tier.LARGE or not _ids.has(u.def) or not u.shown():
		return
	if u.def.role == ShipDef.Role.TOWER:
		var w := _add_wreck(u, 0.0, 1.0, 16.0)
		if u.def.duty != ShipDef.Duty.DIG and u.def.duty < ShipDef.Duty.WALL:
			w.idx = HullBatch.model("n_base") + Kit.SKIN[u.team]
		w.width = u.def.length * 1.5
		w.vel = Vector2.ZERO
		return
	var cut := randf_range(0.36, 0.62)
	var parts := [[0.0, cut], [cut, 1.0]]   # Großschiffe bleiben liegen, siehe _draw_hulk().
	for i in parts.size():
		var w := _add_wreck(u, parts[i][0], parts[i][1], 12.0 * randf_range(0.8, 1.2))
		var along: float = (parts[i][0] + parts[i][1] - 1.0) * 1.4
		w.kick = Vector2.from_angle(u.rot) * along * randf_range(20, 44) + Vector2.from_angle(randf() * TAU) * randf_range(4, 16)
		w.spin = randf_range(-0.35, 0.35)


func _add_wreck(u: Unit, from: float, to: float, life: float) -> Wreck:
	var w := Wreck.new()
	w.idx = _ids[u.def] + Kit.SKIN[u.team]
	w.pos = u.pos
	w.rot = u.rot
	w.vel = u.vel * 0.45
	w.width = u.def.length * 1.12
	w.from = from
	w.to = to
	w.life = life
	_wrecks.append(w)
	if _wrecks.size() > 70:
		_wrecks.pop_front()
	return w


## Säure und Schleim spritzen auseinander, dazu Fetzen von Panzer und Fleisch.
func _splat(p: Vector2, size: float) -> void:
	var acid: Color = Kit.SHOT[Swarm.TEAM]
	_sparks.emit(Atlas.GLOW, p, 0, size * 3.4, Color(acid, 0.7), 0.55, FxPool.Mode.FLASH)
	_sparks.emit(Atlas.CORE, p, 0, size * 1.2, acid.lerp(Color.WHITE, 0.4), 0.22, FxPool.Mode.FLASH)
	if not _rich():
		return
	var part := (1.0 if App.lite == 0 else 0.5) * App.sparks()
	for k in clampi(int(size / 26 * part), 2, 9):
		_smoke.emit(Atlas.CLOUD0 + k % 2, p + Vector2.from_angle(randf() * TAU) * size * 0.3, randf() * TAU, size * randf_range(0.8, 1.7), Color(0.30, 0.46, 0.06) if k % 3 else Color(0.34, 0.07, 0.15), randf_range(0.7, 1.7), FxPool.Mode.SPARK, size * randf_range(0.1, 0.6))
	for k in clampi(int(size / 8 * part), 4, 26):   # Tropfen
		_sparks.emit(Atlas.CORE, p, 0, randf_range(4, 11), acid, randf_range(0.5, 1.6), FxPool.Mode.SPARK, size * randf_range(0.5, 2.2))
	for k in clampi(int(size / 20 * part), 2, 10):
		_smoke.emit(Atlas.DEBRIS0 + randi() % 3, p, randf() * TAU, clampf(size * randf_range(0.10, 0.24), 6, 34), Color(0.40, 0.12, 0.20), randf_range(0.8, 2.2), FxPool.Mode.SPARK, size * randf_range(0.5, 1.8))


func _boom(p: Vector2, size: float, team: int, final := false) -> void:
	if not _view_rect.grow(size * 2.0 + 200.0).has_point(p):
		return
	if sim._wild(team) and not final:
		_splat(p, size)
		if size < 90.0:
			return
		size *= 0.6
	var warm := Color(1.0, 0.62, 0.32)
	_blasts.append([p, size * 5.0 + 120.0, clampf(size / 90.0, 0.5, 2.0) * (1.6 if final else 1.0), 0.9, 0.9])
	_sparks.emit(Atlas.CORE, p, 0, size * 1.7, Color(1.0, 0.80, 0.55), 0.22, FxPool.Mode.FLASH)
	_sparks.emit(Atlas.GLOW, p, 0, size * 5.0, Color(0.62, 0.27, 0.10), 0.7, FxPool.Mode.FLASH)
	var fx := _rich()
	var slow := clampf(size / 95.0, 0.7, 2.0)
	if size > 45.0:
		_blow(p, size * (7.0 if final else 4.0), size * (0.9 if final else 0.45))
	if size > 70.0:
		_shock(p, size * (6.0 if final else 3.6), clampf(size * 0.05, 4.0, 13.0) * (1.5 if final else 1.0), 0.75 * slow)
	if size > 50.0:   # schräg stehender Lichtring, dünn und schnell
		var lean := randf_range(-0.6, 0.6)
		_sparks.emit(Atlas.RING, p, lean, size * 4.6, warm, 0.7 * slow, FxPool.Mode.WAVE, 0.0, size * 4.6 * randf_range(0.42, 0.7))
	for k in (clampi(int(size / 46), 1, 5) if fx else 1):
		var off := Vector2.ZERO if k == 0 else Vector2.from_angle(randf() * TAU) * size * randf_range(0.3, 0.7)
		_fire.blaze(p + off, size * (2.3 if k == 0 else randf_range(0.8, 1.5)), randf_range(1.0, 1.35) * slow, 0.0 if k == 0 else randf() * 0.15, 1.0, 1.0, randf() * TAU)
	if final:
		# Reaktor geht hoch: heller Schein über den Schirm, zweite Welle, Farbe der Besitzer.
		_sparks.emit(Atlas.GLOW, p, 0, size * 8.0, Color(0.52, 0.27, 0.11), 0.6, FxPool.Mode.FLASH)
		_sparks.emit(Atlas.RING, p, 0.3, size * 7.0, Kit.SHOT[team].lerp(Color.WHITE, 0.25), 1.3, FxPool.Mode.WAVE, 0.0, size * 4.0)
		_sparks.emit(Atlas.GLOW, p, 0, size * 13.0, Color(1.0, 0.72, 0.45), 0.6, FxPool.Mode.FLASH, 0.0, size * 0.16)
	if not fx:
		return
	var part := (1.0 if App.lite == 0 else 0.5) * App.sparks()
	for k in clampi(int(size / 6 * part), 5, int(34 * App.sparks())):   # Funkenregen: lange dünne Striche
		var l := clampf(size * randf_range(0.18, 0.55), 12, 80)
		_sparks.emit(Atlas.BOLT, p, randf() * TAU, l, Color(1, 0.60, 0.24), randf_range(0.35, 1.1), FxPool.Mode.SPARK, size * randf_range(0.8, 2.8), clampf(l * 0.09, 2.0, 5.0))
	for k in clampi(int(size / 14 * part), 2, int(14 * App.sparks())):   # Glut, die noch lange treibt
		_sparks.emit(Atlas.CORE, p, randf() * TAU, randf_range(3, 7), Color(1, 0.45, 0.14), randf_range(1.2, 2.8), FxPool.Mode.SPARK, size * randf_range(0.5, 1.9))
	for k in clampi(int(size / 22 * App.sparks()), 1, int(8 * App.sparks())):
		_smoke.emit(Atlas.DEBRIS0 + randi() % 3, p, randf() * TAU, clampf(size * randf_range(0.08, 0.18), 6, 30), Color(0.42, 0.38, 0.36), randf_range(0.8, 2.0), FxPool.Mode.SPARK, size * randf_range(0.5, 1.9))


## Kurz vor der Ankunft: Der Hyperraum reißt auf, das Schiff schießt als Lichtstreifen heran.
func _draw_warp(u: Unit, x: float, vr: Rect2) -> void:
	if u.team == sim.me and vr.has_point(u.pos):   # Platzhalter, bis das Schiff da ist
		_draw_ghost(u.def, u.pos + Vector2.from_angle(u.rot) * BattleSim.GLIDE, u.rot, clampf(x * 2.0, 0.0, 1.0))
	if x > 1.0:
		return
	var dir := Vector2.from_angle(u.rot)
	var c: Color = Kit.WARP[u.team]
	var size := u.def.length
	if vr.grow(200).has_point(u.pos):
		var open := 1.0 - x
		_glow.put(Atlas.GLOW, u.pos - dir * size * 0.4, u.rot, size * (0.5 + 2.2 * open), size * (0.2 + 0.7 * open), Color(c, open * 0.8))
		_glow.put(Atlas.BEAM, u.pos - dir * size * (0.4 + open), u.rot, size * (1.0 + 3.0 * open), 4.0 + size * 0.10 * open, Color(1, 1, 1, open))
	var y := x / 0.36
	if y >= 1.0:
		return
	var far := 3600.0 * pow(y, 1.5)
	var p := u.pos - dir * far
	if not vr.grow(1600).has_point(p):
		return
	var tail := size * 1.2 + 1700.0 * y
	_glow.put(Atlas.BEAM, p - dir * tail * 0.5, u.rot, tail, u.def.radius * 2.2, Color(c, 0.95))
	_glow.put(Atlas.BEAM, p - dir * tail * 0.4, u.rot, tail * 0.8, u.def.radius * 0.8, Color(1, 1, 1, 0.9))
	var idx: int = _ids[u.def] + Kit.SKIN[u.team]
	var w := size * 1.12
	_ships.put(idx, p - dir * size * 1.6 * y, u.rot, w * (1.0 + 3.6 * y), w * HullBatch.ratio(idx) * (1.0 - 0.45 * y), Color(1, 1, 1, 1.0 - 0.5 * y), 0.25 + 0.6 * y)


func _arrived(p: Vector2, size: float, team: int, rot: float) -> void:
	var loud := _loud(p)
	# Der Riss im Raum leuchtet noch nach, als hinge das Schiff an einem Lichtfaden.
	_streak(p - Vector2.from_angle(rot) * 1500.0, rot, 3000.0, size * 0.34, 0.55, team)
	if _view_rect.grow(size + 200.0).has_point(p):
		var c: Color = Kit.WARP[team]
		_sparks.emit(Atlas.CORE, p, 0, size * 1.9, c, 0.34, FxPool.Mode.FLASH)
		if size > 60.0:
			_sparks.emit(Atlas.GLOW, p, 0, size * 3.0, Color(c, 0.6), 0.5, FxPool.Mode.FLASH)
			_sparks.emit(Atlas.SHOCK, p, 0, size * 2.4, c, 0.65, FxPool.Mode.WAVE)
	if size > 200.0:
		_shake = maxf(_shake, 0.55 * clampf(loud * 1.4, 0, 1))
	Sfx.play("jump" if size > 60.0 else "jump_s", loud * (1.0 if size > 200.0 else (0.75 if size > 60.0 else 0.4)), clampf(1.25 - size / 900.0, 0.7, 1.25))


func _streak(mid: Vector2, rot: float, length: float, width: float, time: float, team: int) -> void:
	if _view_rect.grow(length * 0.5).has_point(mid):
		_streaks.append([mid, rot, length, width, time, time, team])


func _run_later(dt: float) -> void:
	for i in range(_later.size() - 1, -1, -1):
		_later[i][0] -= dt
		if _later[i][0] <= 0.0:
			var l: Array = _later[i]
			_later.remove_at(i)
			_boom(l[1], l[2], l[3], l.size() > 4)
			if l.size() > 4:
				var loud := _loud(l[1])
				Sfx.play("boom_l", loud, 0.85)
				_shake = maxf(_shake, 1.25 * clampf(loud * 1.5, 0, 1))
				if loud > 0.4:
					Sfx.buzz(140)
			elif l[2] > 60:
				Sfx.play("boom_m" if l[2] < 400 else "boom_l", _loud(l[1]) * 0.6)


# ------------------------------------------------------------------ Module

## Ein Megaschiff ist angekommen: Das merkt das ganze System.
func _colossus(p: Vector2, team: int) -> void:
	var c: Color = Kit.WARP[team]
	for i in 3:
		_sparks.emit(Atlas.SHOCK, p, 0, 1500.0 + i * 700.0, c, 1.2 + i * 0.5, FxPool.Mode.WAVE)
	_shock(p, 1900.0, 22.0, 1.4)
	_blow(p, 1500.0, 160.0)
	_sparks.emit(Atlas.CORE, p, 0, 1100, Color.WHITE, 0.6, FxPool.Mode.FLASH)
	_shake = maxf(_shake, 0.4 + 0.5 * _loud(p))
	Sfx.play("titan", 0.95)
	Sfx.buzz(160)
	var name: String = sim.teams[team].fleet.faction.titan
	if team == sim.me and sim.camp != null and sim.time < 10.0:
		hud.toast("%s ist angekommen. Bau mit deinen Bauschiffen eine Werft an einem freien Planeten" % name, Kit.GOLD, 8.0)
	elif team == sim.me and sim.swarm is Purge and sim.time < 10.0:
		hud.toast("%s ist angekommen. Fällt sie, bevor eine Werft steht, ist alles verloren" % name, Kit.GOLD, 6.0)
	elif team == sim.me:
		hud.toast("%s ist da! Dein Megaschiff trägt den Weltenstrahl" % name, Kit.GOLD, 6.0)
	elif sim.teams[team].side == sim.eye:
		hud.toast("%s: Das Megaschiff deines Verbündeten ist da!" % name, Kit.GREEN, 5.0)
	else:
		hud.alarm(p, "%s! Der Gegner hat ein Megaschiff gerufen" % name)


## Kurzer Blitz, wenn ein Modul auslöst.
func _module_flash(p: Vector2, kind: ModuleDef.Kind, team: int, reach: float) -> void:
	var c: Color = Kit.WARP[team]
	match kind:
		ModuleDef.Kind.SHIELD:
			_sparks.emit(Atlas.RING, p, 0, reach * 2.3, Color(0.35, 0.8, 1.0), 0.8, FxPool.Mode.WAVE)
			_sparks.emit(Atlas.SHIELD, p, 0, reach * 1.5, Color(0.35, 0.8, 1.0, 0.8), 0.6, FxPool.Mode.FLASH)
		ModuleDef.Kind.COVER, ModuleDef.Kind.REPAIR:
			_sparks.emit(Atlas.RING, p, 0, reach * 2.3, Color(0.4, 1.0, 0.7) if kind == ModuleDef.Kind.REPAIR else c, 0.8, FxPool.Mode.WAVE)
		ModuleDef.Kind.EMP:
			var ion := Color(0.55, 0.75, 1.0)
			_sparks.emit(Atlas.SHOCK, p, 0, reach * 2.6, ion, 0.9, FxPool.Mode.WAVE)
			_sparks.emit(Atlas.RING, p, 0, reach * 2.2, Color.WHITE, 0.6, FxPool.Mode.WAVE)
			_sparks.emit(Atlas.CORE, p, 0, reach * 0.9, ion, 0.45, FxPool.Mode.FLASH)
			for n in 34:
				var a := randf() * TAU
				_sparks.emit(Atlas.BOLT, p + Vector2.from_angle(a) * randf_range(40, reach * 0.8), a + randf_range(-0.5, 0.5), randf_range(40, 110), ion, randf_range(0.3, 0.8), FxPool.Mode.SPARK, randf_range(200, 520))
		ModuleDef.Kind.LANCE:
			pass
		ModuleDef.Kind.BARRAGE, ModuleDef.Kind.SALVO:
			_sparks.emit(Atlas.GLOW, p, 0, 300, Color(1.0, 0.6, 0.25), 0.4, FxPool.Mode.FLASH)
		ModuleDef.Kind.BOOST:
			_sparks.emit(Atlas.CORE, p, 0, 120, c, 0.3, FxPool.Mode.FLASH)
		_:
			_sparks.emit(Atlas.RING, p, 0, 220, c, 0.5, FxPool.Mode.WAVE)


## Was laufende Module am Schiff zeigen. u.mod_on zählt herunter.
func _draw_modules(u: Unit, p: Vector2, rot: float, fx: bool, dt: float) -> void:
	var c: Color = Kit.WARP[u.team]
	var d := u.def
	for i in u.mod_on.size():
		var left := u.mod_on[i]
		if left <= 0.0:
			continue
		var m := d.modules[i]
		var ease := clampf(minf(left, m.time - left) * 3.0, 0.0, 1.0)
		match m.kind:
			ModuleDef.Kind.BOOST:
				var tl := d.length * (1.5 + 0.2 * sin(clock * 40.0 + u.id)) * ease
				_glow.put(Atlas.TRAIL, p - Vector2.from_angle(rot) * (d.length * 0.4 + tl * 0.5), rot, tl, d.radius * 1.5, Color(1, 1, 1, 0.8 * ease))
				if m.armor > 0.3:   # Sturmlauf glüht am Bug
					_glow.put(Atlas.SHIELD, p + Vector2.from_angle(rot) * d.length * 0.12, rot, d.length * 1.3, d.radius * 3.0, Color(1.0, 0.45, 0.15, 0.6 * ease))
			ModuleDef.Kind.BARRAGE:
				_glow.put(Atlas.GLOW, p, rot, d.length * 1.6, d.radius * 3.4, Color(1.0, 0.5, 0.18, (0.32 + 0.12 * sin(clock * 24.0)) * ease))
			ModuleDef.Kind.TRACTOR:
				if u.grip == null or not u.grip.shown():
					continue
				var q := u.grip.pos - p
				var tone := Color(0.45, 1.0, 0.85)
				_shots.put(Atlas.BEAM, p + q * 0.5, q.angle(), q.length(), 40.0 + 8.0 * sin(clock * 18.0), Color(tone, 0.45 * ease))
				_shots.put(Atlas.BEAM, p + q * 0.5, q.angle(), q.length(), 10.0, Color(1, 1, 1, 0.6 * ease))
				for k in 4:   # Ringe laufen zum Schiff zurück
					var t := 1.0 - fmod(clock * 0.9 + k * 0.25, 1.0)
					_glow.put(Atlas.RING, p + q * t, q.angle(), 24.0 + 40.0 * t, 60.0 + 90.0 * t, Color(tone, 0.7 * ease))
				_glow.sprite(Atlas.RING, u.grip.pos, -clock * 2.0, u.grip.def.length * 1.3, Color(tone, 0.8 * ease))
			ModuleDef.Kind.COVER:
				_glow.sprite(Atlas.SHIELD, p, clock * 0.2, m.reach * 2.1, Color(c, 0.30 * ease))
				_glow.sprite(Atlas.RING, p, clock * 0.1, m.reach * 2.1 + 10.0 * sin(clock * 5.0), Color(c, 0.75 * ease))
			ModuleDef.Kind.REPAIR:
				_glow.sprite(Atlas.RING, p, clock * 0.3, m.reach * 2.0, Color(0.4, 1.0, 0.65, 0.35 * ease))
				if not fx:
					continue
				for o: Unit in sim.team_units[u.team]:
					if o.hull < o.hull_max and o.def.role == ShipDef.Role.WARSHIP and randf() < dt * 7.0 and o.pos.distance_squared_to(p) < m.reach * m.reach:
						var at := o.pos + Vector2.from_angle(randf() * TAU) * o.def.radius * randf_range(0.1, 0.9)
						_sparks.emit(Atlas.CORE, at, 0, randf_range(12, 26), Color(0.45, 1.0, 0.65), randf_range(0.25, 0.6), FxPool.Mode.FLASH)


## Lanzen: erst sammelt sich Licht am Bug, dann brennt der Strahl. Er ist länger als das Bild, deshalb eigens.
func _kern_lance(u: Unit, k: float, dt: float) -> void:
	for i in u.mod_on.size():
		var m := u.def.modules[i]
		var left := u.mod_on[i]
		if m.kind != ModuleDef.Kind.LANCE or left <= 0.0:
			continue
		var rot := lerp_angle(u.prev_rot, u.rot, k)
		var dir := Vector2.from_angle(rot)
		var from := u.prev_pos.lerp(u.pos, k) + HullBatch.lay(dir) * u.def.length * 0.47
		var c: Color = Kit.WARP[u.team]
		var w := m.width
		var hot := m.time - Modules.CHARGE
		if left > hot:
			var t := 1.0 - (left - hot) / Modules.CHARGE
			_shots.put(Atlas.BEAM, from + dir * m.reach * 0.5, rot, m.reach, 5.0 + w * 0.10 * t, Color(c, 0.18 + 0.4 * t))
			_shots.sprite(Atlas.GLOW, from, 0, w * (2.0 + 7.0 * t), Color(c, 0.9 * t))
			_shots.sprite(Atlas.CORE, from, 0, w * (0.6 + 2.6 * t), Color(1, 1, 1, t))
			if randf() < dt * 40.0:   # Funken fliegen hinein
				var a := randf() * TAU
				_sparks.emit(Atlas.BOLT, from + Vector2.from_angle(a) * w * 5.0, a + PI, w * 0.9, c, 0.35, FxPool.Mode.SPARK, w * 12.0)
			continue
		var on := clampf(minf(left * 4.0, (hot - left) * 8.0), 0.0, 1.0) * (0.92 + 0.08 * sin(clock * 47.0))
		var at := from + dir * m.reach * 0.5
		_shots.put(Atlas.BEAM, at, rot, m.reach * 1.02, w * 5.4 * on, Color(c, 0.45 * on))
		_shots.put(Atlas.BEAM, at, rot, m.reach, w * 2.6 * on, Color(c, on))
		_shots.put(Atlas.BEAM, at, rot, m.reach, w * 1.2 * on, Color(1, 1, 1, on))
		_shots.sprite(Atlas.CORE, from, clock * 3.0, w * 4.6 * on, Color(1, 1, 1, on))
		_shots.sprite(Atlas.GLOW, from, 0, w * 11.0 * on, Color(c, on))
		for q in 3:   # Wellen laufen den Strahl hinaus
			var t := fmod(clock * 1.5 + q / 3.0, 1.0)
			_glow.put(Atlas.RING, from + dir * m.reach * t, rot, w * 1.4, w * 5.0 * on, Color(c, 0.8 * (1.0 - t)))
		_shake = maxf(_shake, 0.55 * _loud(from) * (1.0 if w > 50.0 else 0.5))
		_blasts.append([from + dir * u.def.length * 0.4, w * 14.0, 0.9, 0.05, 0.05])
		if randf() < dt * 60.0:
			_sparks.emit(Atlas.BOLT, from + dir * randf() * m.reach, rot + randf_range(-0.6, 0.6), w * 0.8, c, randf_range(0.2, 0.6), FxPool.Mode.SPARK, randf_range(100, 400))


## Sonden der eigenen Seite: Anflug, dann ein Radarkreis, der nach und nach erlischt.
func _draw_probes(vr: Rect2) -> void:
	for b: Array in sim.probes:
		if b[2] != 0:
			continue
		var at: Vector2 = b[1]
		var c := Color(0.45, 0.9, 1.0)
		if b[0] < 0.0:
			var q: Vector2 = b[5] - at
			var p := at + q.limit_length(-b[0] * Modules.PROBE_SPEED)
			_glow.put(Atlas.TRAIL, p + q.normalized() * 60.0, q.angle() + PI, 130, 22, c)
			_glow.sprite(Atlas.CORE, p, 0, 40, Color.WHITE)
			continue
		if b[2] == 0:
			_fog_batch.put(Atlas.GLOW, at, 0, b[3] * 2.6, b[3] * 2.6, Color.WHITE)
		if not vr.grow(b[3]).has_point(at):
			continue
		var out := clampf((b[4] - b[0]) * 0.5, 0.0, 1.0)
		_rocks.sprite(HullBatch.model("n_sat"), at, clock * 0.5, 46.0, Color(1, 1, 1, out))
		_glow.sprite(Atlas.GLOW, at, 0, 90.0 + 30.0 * sin(clock * 6.0), Color(c, 0.7 * out))
		var t := fmod(b[0] / 2.6, 1.0)
		_glow.sprite(Atlas.RING, at, 0, b[3] * 2.0 * t, Color(c, 0.5 * (1.0 - t) * out))


# ------------------------------------------------------------------ Zeichnen

func _draw_world(k: float, dt: float) -> void:
	for b: SpriteBatch in [_ground, _rocks, _clouds, _glow, _ships, _veil, _shots, _bars, _fog_batch]:
		b.begin()
	_light_up(dt)
	var vr := _view_rect.grow(170)
	var all := sim.fog.off
	_fog.visible = not all
	_lift_fog()
	_draw_zones(vr)
	_draw_wrecks(vr, dt)
	for r in sim.rocks:
		if not vr.has_point(r.pos):
			continue
		if r.hulk != null:
			_draw_hulk(r, sim.time - (1.0 - k) * BattleSim.STEP - r.born, dt)
			continue
		var f := r.ore / r.ore_max
		var rot := r.spin * clock
		var dim := 0.45 + 0.55 * f
		_rocks.sprite(ROCK + r.look, r.pos, rot, 150.0 * r.size * (0.72 + 0.28 * f), Color(dim, dim, dim))
		if f > 0.05:
			_glow.sprite(Atlas.GLOW, r.pos, 0, 190.0 * r.size, Color(1.0, 0.45, 0.12, 0.16 * f))
	var mine := HullBatch.model("n_mine")
	var sat := HullBatch.model("n_sat")
	for f in sim.fields:
		if (f.shown() or all) and vr.grow(200).has_point(f.pos):
			var ready := f.arm <= 0.0
			for i in f.mines.size():
				var q := f.mines[i] + Vector2.from_angle(clock * 0.4 + i * 1.7) * 5.0
				_rocks.sprite(mine + Kit.SKIN[f.team], q, clock * 0.25 + i, 38.0, Color(1, 1, 1, 1.0 if ready else 0.45))
				if ready and fmod(clock + i * 0.23, 1.6) < 0.16:
					_glow.sprite(Atlas.GLOW, q, 0, 62.0, Color(1.0, 0.25, 0.18, 0.9))
	if sim.camp != null:
		_draw_yard(sim.camp)
	if sim.swarm is Purge:
		_draw_ruins(sim.swarm)
	elif sim.swarm is Siege:
		_draw_works(sim.swarm, dt)
	if sim.map.lone > 0 and (sim.domes[0] != null or _domes[0].show > 0.0):
		_domes[0].tick(sim.domes[0], clock, dt)
	for cp in sim.points:
		if _domes[cp.cell] == null:   # Der Brutplanet ist erst seit eben einer wie alle anderen.
			_domes[cp.cell] = Dome.over(cp.pos, sim.dome_radius(cp.cell))
			_dome_layer.add_child(_domes[cp.cell])
		var dome := _domes[cp.cell]
		var gen := sim.domes[cp.cell]
		if gen != null or dome.show > 0.0:
			dome.tick(gen if gen == null or gen.shown() else null, clock, dt)
		if vr.grow(300).has_point(cp.pos) and not sim._wild(cp.owner) and sim.fog.clear(cp.pos):
			for i in cp.satellites():
				var q := cp.satellite(i, sim.time - (1.0 - k) * BattleSim.STEP)
				_rocks.sprite(sat + Kit.SKIN[cp.owner], q, (q - cp.pos).angle(), 50.0, Color.WHITE if cp.linked else Color(0.45, 0.45, 0.45))
				if cp.linked and fmod(sim.time + i * 0.5, 2.0) < 0.25:
					_glow.sprite(Atlas.GLOW, q, 0, 46.0, Color(Kit.TEAM[cp.owner], 0.9))
		if cp.owner >= 0 and sim.teams[cp.owner].side == sim.eye:
			_fog_batch.put(Atlas.GLOW, cp.pos, 0, 2450, 2450, Color.WHITE)
	_draw_probes(vr)
	var bar_h := clampf(4.2 / zoom, 4.5, 11.0)
	var fx: bool = _rich() and dt > 0.0
	_ships.least = 5.0 / zoom
	_bars.visible = App.settings.bars and not cinema.on
	if _native:
		sim.kern.paint(self, [_glow, _ships, _shots, _bars, _fog_batch], k, dt, clock, zoom, vr, fx)
	else:
		_draw_fleet(vr, k, dt, fx, bar_h)
		_draw_shots(vr, k)
	for g: Array in input.ghosts:
		_draw_ghost(g[0], g[1], g[2], 0.9 + 0.1 * sin(clock * 6.0), input.why != "")
	if _rich():
		_draw_flare()
	for i in range(_streaks.size() - 1, -1, -1):
		var b: Array = _streaks[i]
		b[4] -= dt
		if b[4] <= 0.0:
			_streaks.remove_at(i)
			continue
		var w: float = b[4] / b[5]
		_glow.put(Atlas.BEAM, b[0], b[1], b[2], b[3] * w, Color(Kit.WARP[b[6]], w))
		_glow.put(Atlas.BEAM, b[0], b[1], b[2], b[3] * w * 0.3, Color(1, 1, 1, w * w))
	for i in range(_beams.size() - 1, -1, -1):
		var b: Array = _beams[i]
		b[2] -= dt
		if b[2] <= 0.0:
			_beams.remove_at(i)
			continue
		var q: Vector2 = b[1] - b[0]
		var w: float = b[2] / 0.6
		_shots.put(Atlas.BEAM, b[0] + q * 0.5, q.angle(), q.length(), 60 * w, Color(Kit.SHOT[b[3]], w))
		_shots.put(Atlas.BEAM, b[0] + q * 0.5, q.angle(), q.length(), 20 * w, Color(1, 1, 1, w))
	for b: SpriteBatch in [_ground, _rocks, _clouds, _glow, _ships, _veil, _shots, _bars, _fog_batch]:
		b.end()


## Alle Schiffe. Mit dem Rechenkern macht das Kern.paint(), siehe tools/kern/paint.cpp: Wer hier etwas ändert, ändert beides.
func _draw_fleet(vr: Rect2, k: float, dt: float, fx: bool, bar_h: float) -> void:
	var small_bars := zoom > 0.34
	var beasts := sim.swarm != null
	# Von unten nach oben, auf gleicher Höhe die Großen zuerst: Jäger fliegen sichtbar über allen.
	var layers: Array = []
	for i in BattleSim.DECKS * 8 + 5:
		layers.append([])
	for u in sim.units:
		if u.alive:
			layers[-1 if u.def.row == 0 else (roundi(u.lift) + BattleSim.DECKS) * 4 + 3 - mini(u.def.tier, 3)].append(u)
	for layer: Array in layers:
		for u: Unit in layer:
			var tier := u.def.tier
			if u.warp > 0.0:
				if u.warp_seen:
					_draw_warp(u, (u.warp + (1.0 - k) * BattleSim.STEP) / BattleSim.WARP, vr)
				continue
			var d := u.def
			if u.side == sim.eye:
				var s := d.sight * 2.6
				_fog_batch.put(Atlas.GLOW, u.pos, 0, s, s, Color.WHITE)
			var want := 1.0 if u.shown() else 0.0
			u.fade = move_toward(u.fade, want, dt * 4.0)
			if want > 0.0 and not is_nan(u.aim):
				_kern_lance(u, k, dt)
			if u.fade <= 0.0:
				continue
			var p := u.prev_pos.lerp(u.pos, k)
			if not vr.has_point(p):
				continue
			p.y -= u.lift * RISE
			var rot := lerp_angle(u.prev_rot, u.rot, k)
			var idx: int = _ids[d] + Kit.SKIN[u.team]
			var health := u.hull / u.hull_max
			var harm := clampf(1.0 - health * 1.15, 0.0, 1.0)
			var beast := beasts and u.team == Swarm.TEAM
			if d.role == ShipDef.Role.TOWER:
				_kern_tower(u, p, rot, idx, harm, bar_h)
				continue
			if fx and harm > 0.42 and tier > 0 and randf() < dt * (2.0 + 5.0 * tier) * harm:
				_kern_smolder(u, p, rot)
			if tier < 3:
				var go := minf(u.vel.length() / d.speed, 2.2)
				if go > 0.08 and not beast and u.lost & 1 == 0:
					_draw_jets(u, p, rot, idx, go)
			else:
				_kern_yard(u, p)
			if u.selected:
				var ring := d.length * 1.12 + 14.0
				_glow.put(Atlas.RING, p, 0, ring, ring * HullBatch.FLAT, Color(0.5, 1.0, 0.75, 0.75))
			var veil := 1.0
			if u.hidden:   # getarnt oder im Nebel, der Gegner sieht es nicht
				veil = 0.5 + 0.08 * sin(clock * 3.0 + u.id) if d.stealth else 0.8
			var lit := 1.0 + (0.10 if u.lift > 0.0 else 0.17) * u.lift
			var width := d.length * 1.12 * (1.0 + 0.05 * u.lift)
			if beasts and (d.id == "pod" or d.id == "spore"):
				_kern_odd(u, p, idx, veil, harm)
			else:
				if beast:   # Lebendiges schlängelt sich und atmet
					var beat := clock * (9.0 if tier == 0 else 4.0 / tier) + u.id * 1.7
					rot += sin(beat) * (0.10 if tier == 0 else 0.045 / tier) * clampf(u.vel.length() / maxf(d.speed, 1.0), 0.15, 1.0)
					width *= 1.0 + 0.012 * sin(beat * 0.6)
				if u.over & ((1 << (roundi(u.lift) + BattleSim.DECKS)) - 1) != 0:   # Unter ihm ist einer: Auf den fällt sein Schatten.
					_ships.put(idx, p + SHADOW, rot, width, width * HullBatch.ratio(idx), Color(0, 0, 0, 0.36 * u.fade * veil))
				var at := _train(u, p, rot, k, dt, idx)
				_ships.sprite(idx, p, rot, width, Color(lit, lit, lit, u.fade * veil), u.flash * 0.6, harm, rot + u.gaze, smoothstep(0.0, 1.0, u.trained), at, u.lost)
			if not u.mod_on.is_empty() or u.stun > sim.time or u.covered > 0.0 or d.aura > 0.0 or d.role == ShipDef.Role.DRONE or u.broke != Unit.Broke.NONE or u.lost != 0:
				_kern_extras(u, p, rot, fx, dt)
			if d.role == ShipDef.Role.DRONE or tier == 3 or u.home != null or (tier == 0 and not small_bars and not u.selected):
				continue
			var bw := clampf(d.length * 0.82, 24.0, 170.0)
			var bc: Color = Kit.BAR[u.team]
			bc.a = u.fade
			var split := 0.42 if u.shield_max > 0.0 else 0.0
			var top := p + Vector2(0, -d.radius - 9.0 - bar_h)
			_bars.put(SpriteBatch.BAR, top, 0, bw, bar_h * (1.5 if split > 0.0 else 1.0), bc, split, u.shield / maxf(1.0, u.shield_max), u.hull / u.hull_max)
			var tag := bar_h * 2.9
			for i in u.stars:
				_bars.put(Atlas.IC_STAR, top + Vector2((i - (u.stars - 1) * 0.5) * tag, -bar_h - tag * 0.5), 0, tag, tag, Color(Kit.GOLD, u.fade))
			if u.broke != Unit.Broke.NONE and fmod(clock, 0.7) < 0.5:
				_bars.put([0, Atlas.IC_ENGINE, Atlas.IC_WEAPON, Atlas.IC_SHIELD][u.broke], top + Vector2(bw * 0.5 + tag, 0), 0, tag * 1.35, tag * 1.35, Color(1.0, 0.55, 0.3, u.fade))
			if u.lost != 0:
				var at := top + Vector2(bw * 0.5 + tag, 0)
				for z in 4:
					if u.lost >> z & 1:
						_bars.put(PART_ICONS[z], at, 0, tag * 1.35, tag * 1.35, Color(1.0, 0.45, 0.25, u.fade))
						at.x += tag * 1.4


## Geschütztürme drehen sich zum Ziel und danach langsam wieder in Ruhelage. Ergebnis: wo das Ziel gerade ist.
func _train(u: Unit, p: Vector2, rot: float, k: float, dt: float, idx: int) -> Vector2:
	if (Hulls.TURRETS[idx % 1024 % SpriteBatch.SKIN] as PackedFloat32Array).is_empty():
		return Vector2.INF
	if u.target != null and u.stun <= sim.time:
		var at := u.target.prev_pos.lerp(u.target.pos, k)
		if at.distance_to(p) < u.def.reach() * 1.15:
			var want := angle_difference(rot, (at - p).angle())
			if u.trained <= 0.0:
				u.gaze = want
			u.gaze = rotate_toward(u.gaze, want, dt * [5.0, 3.0, 2.0, 2.0][u.def.tier])
			u.trained = minf(1.0, u.trained + dt * 1.4)
			return at
	u.trained = maxf(0.0, u.trained - dt * 0.35)
	return Vector2.INF


# Seltenes an einzelnen Schiffen. Diese Funktionen ruft auch der Rechenkern auf, darum _kern_.

func _kern_warp(u: Unit, left: float) -> void:
	_draw_warp(u, left / BattleSim.WARP, _view_rect.grow(170))


func _kern_tower(u: Unit, p: Vector2, rot: float, idx: int, harm: float, bar_h: float) -> void:
	_draw_tower(u, p, rot, idx, harm, bar_h)


func _kern_smolder(u: Unit, p: Vector2, rot: float) -> void:
	var at := p + HullBatch.lay(Vector2.from_angle(rot)) * u.def.length * randf_range(-0.36, 0.3)
	if sim.swarm != null and u.team == Swarm.TEAM:   # Es blutet Säure
		_sparks.emit(Atlas.CORE, at, 0, randf_range(6, 14), Kit.SHOT[Swarm.TEAM], randf_range(0.6, 1.4), FxPool.Mode.SPARK, randf_range(6, 30))
	else:
		_burn(at, u.def.length)


## Werft oder Mutterschiff
func _kern_yard(u: Unit, p: Vector2) -> void:
	_glow.sprite(Atlas.GLOW, p, 0, 560.0, Color(Kit.TRAIL[u.team], 0.22))
	var ward := sim.ward(u.team)
	if ward > 0.0:
		_glow.sprite(Atlas.RING, p, sky_time * 0.1, 640.0 + 8.0 * sin(sky_time), Color(Kit.WARP[u.team], 0.55 * ward))


## Was der Schwarm ins All wirft: Asteroiden mit Tieren darin und Sporen.
func _kern_odd(u: Unit, p: Vector2, idx: int, veil: float, harm: float) -> void:
	var rot := 0.0
	var width := u.def.length * 1.12
	if u.def.id == "pod":   # taumelt wie ein Stein und zieht Staub hinter sich her
		rot = clock * 0.35 + u.id
		if _rich() and randf() < _pace * 16.0 and running and not halt:
			_sparks.emit(Atlas.GLOW, p - u.vel.normalized() * 60.0 + Vector2(randf_range(-40, 40), randf_range(-40, 40)), randf() * TAU, randf_range(30, 90), Color(0.5, 0.62, 0.2, 0.35), randf_range(0.8, 1.8), FxPool.Mode.SPARK, randf_range(5, 30))
	else:   # treibt, dreht sich und wird immer größer
		rot = clock * 0.25 + u.id
		var ripe: float = sim.swarm.grown(u.id) if sim.swarm is Purge else 1.0
		width *= lerpf(0.65, 1.9, ripe) * (1.0 + 0.05 * sin(clock * (2.0 + 5.0 * ripe) + u.id))
		_glow.sprite(Atlas.GLOW, p, 0, width * 2.6, Color(0.5, 0.95, 0.1, u.fade * (0.18 + 0.25 * ripe)))
	_ships.sprite(idx, p, rot, width, Color(1, 1, 1, u.fade * veil), u.flash * 0.6, harm)


func _kern_extras(u: Unit, p: Vector2, rot: float, fx: bool, dt: float) -> void:
	var d := u.def
	if u.lost != 0 and fx:   # Wo ein Teil weggeschossen ist, brennt es.
		for z in 4:
			if u.lost >> z & 1 and randf() < dt * 3.5:
				var at: Vector2 = p + HullBatch.lay(Vector2.from_angle(rot)) * d.length * (Unit.PART_AT[z] + randf_range(-0.05, 0.05))
				if sim.swarm != null and u.team == Swarm.TEAM:
					_sparks.emit(Atlas.CORE, at, 0, randf_range(8, 18), Kit.SHOT[Swarm.TEAM], randf_range(0.6, 1.4), FxPool.Mode.SPARK, randf_range(6, 30))
				else:
					_burn(at, minf(d.length * 0.4, 130.0))
	if not u.mod_on.is_empty():
		_draw_modules(u, p, rot, fx, dt)
	if u.stun > sim.time and fx:   # vom Ionenstoß gelähmt: Blitze kriechen über den Rumpf
		_glow.sprite(Atlas.GLOW, p, 0, maxf(90.0, d.length * 1.7), Color(0.45, 0.68, 1.0, 0.75 + 0.25 * sin(clock * 21.0 + u.id)))
		if randf() < dt * 26.0:
			_sparks.emit(Atlas.BOLT, p + HullBatch.lay(Vector2.from_angle(rot)) * d.length * randf_range(-0.45, 0.45), randf() * TAU, randf_range(30, 40 + d.length * 0.3), Color(0.65, 0.85, 1.0), randf_range(0.12, 0.3), FxPool.Mode.SPARK, randf_range(5, 40))
	if u.covered > 0.0:
		_glow.sprite(Atlas.SHIELD, p, rot, d.length * 1.35, Color(Kit.WARP[u.team], 0.35 + 0.1 * sin(clock * 7.0 + u.id)))
	if d.aura > 0.0 and d.tier < 3:
		_glow.sprite(Atlas.RING, p, 0, BattleSim.AURA * (1.6 + 0.4 * fmod(clock * 0.6 + u.id * 0.3, 1.0)), Color(0.35, 0.85, 1.0, 0.16 * (1.0 - fmod(clock * 0.6 + u.id * 0.3, 1.0))))
	if d.role == ShipDef.Role.DRONE:
		if u.drone_state == Unit.DroneState.MINING and u.rock != null:
			var q := u.rock.pos - p
			_shots.put(Atlas.BEAM, p + q * 0.42, q.angle(), q.length() * 0.84, 7, Color(1, 0.6, 0.2, 0.6 + 0.3 * sin(clock * 30 + u.id)))
		elif u.cargo > 0.0:
			_glow.sprite(Atlas.GLOW, p, 0, 34, Color(1, 0.55, 0.15, 0.8))
	elif u.broke != Unit.Broke.NONE and fx and randf() < dt * 9.0:
		_sparks.emit(Atlas.BOLT, p + HullBatch.lay(Vector2.from_angle(rot)) * d.length * (randf_range(-0.5, -0.3) if u.broke == Unit.Broke.ENGINE else randf_range(-0.2, 0.35)), randf() * TAU, randf_range(18, 46), Color(0.5, 0.82, 1.0), randf_range(0.12, 0.3), FxPool.Mode.SPARK, randf_range(10, 50))


func _draw_shots(vr: Rect2, k: float) -> void:
	var back := (1.0 - k) * BattleSim.STEP
	var rocket := HullBatch.model("n_rocketshot")
	for i in sim.shot_n:
		var v := sim.shot_vel[i]
		var p := sim.shot_pos[i] - v * back
		if not vr.has_point(p) or not sim.fog.clear(p):
			continue
		var c: Color = Kit.SHOT[sim.shot_team[i]]
		var a := v.angle()
		match sim.shot_kind[i]:
			WeaponDef.Kind.LASER:
				_shots.put(Atlas.BOLT, p, a, 44, 7, c)
			WeaponDef.Kind.PLASMA:
				_shots.put(Atlas.BOLT, p, a, 46, 17, c)
				_shots.put(Atlas.GLOW, p, a, 40, 34, Color(c, 0.55))
			WeaponDef.Kind.FLAK:
				_shots.put(Atlas.BOLT, p, a, 20, 5, Color(1.0, 0.9, 0.55))
			WeaponDef.Kind.ROCKET when sim._wild(sim.shot_team[i]):   # ein Klumpen Säure, der Fäden zieht
				var fat := 1.0 + 0.15 * sin(clock * 16.0 + i)
				_shots.put(Atlas.CORE, p, a, 26.0 * fat, 22.0 / fat, c)
				_shots.put(Atlas.GLOW, p, a, 74, 60, Color(c, 0.6))
				_glow.put(Atlas.TRAIL, p - v.normalized() * 40, a, 80, 24, Color(c, 0.7))
			WeaponDef.Kind.ROCKET:
				_ships.sprite(rocket + Kit.SKIN[sim.shot_team[i]], p, a, 26)
				_glow.put(Atlas.TRAIL, p - v.normalized() * 34, a, 52, 14, Color(1, 0.65, 0.3, 0.9))


## Die stärksten Explosionen beleuchten die Schiffe ringsum.
func _light_up(dt: float) -> void:
	for i in range(_blasts.size() - 1, -1, -1):
		_blasts[i][3] -= dt
		if _blasts[i][3] <= 0.0:
			_blasts.remove_at(i)
	while _blasts.size() > 24:
		_blasts.pop_front()
	var now := _blasts.filter(func(b: Array) -> bool: return _view_rect.grow(b[1]).has_point(b[0]))
	now.sort_custom(func(a: Array, b: Array) -> bool: return a[2] * a[3] > b[2] * b[3])
	var out := PackedVector4Array()
	for i in HullBatch.LIGHTS:
		if i < now.size():
			var b: Array = now[i]
			var t: float = b[3] / b[4]
			out.append(Vector4(b[0].x, b[0].y, b[1], b[2] * t * t))
		else:
			out.append(Vector4.ZERO)
	for b: HullBatch in [_ships, _rocks]:
		b.material.set_shader_parameter("blasts", out)


## Linsenreflexe wie im Kino: ein waagerechter Strich durch die Sonne und Flecken auf der Achse zur Bildmitte.
func _draw_flare() -> void:
	var mid := _view_rect.get_center()
	var light: Color = Globe.FIRE[sim.map.sun][1]
	for s: Array in sim.system.suns:
		var at: Vector2 = s[0]
		var off := (at - mid) / (_view_rect.size * 0.5)
		var k := clampf(1.35 - maxf(absf(off.x), absf(off.y)), 0.0, 0.35) / 0.35
		if k <= 0.0 or sim.map.sun == "loch":
			continue
		var r: float = s[1]
		var u := 1.0 / zoom
		# Der Strich liegt unter den Schiffen: Die Sonne bleibt immer im Hintergrund.
		_glow.put(Atlas.GLOW, at, 0, r * 9.0 + 900.0 * u, r * 0.10 + 5.0 * u, Color(light.lerp(Color.WHITE, 0.3), 0.42 * k))
		_glow.put(Atlas.GLOW, at, 0, r * 5.0 + 400.0 * u, r * 0.30 + 26.0 * u, Color(light, 0.20 * k))
		var ax := mid - at
		var fade := k * clampf(ax.length() * zoom / 260.0, 0.0, 1.0)
		for g: Array in [[0.45, 42.0, 0.10, 0.0], [0.80, 90.0, 0.06, 0.3], [1.25, 30.0, 0.13, 0.55], [1.55, 150.0, 0.05, 0.7], [1.95, 60.0, 0.08, 0.95]]:
			_shots.put(Atlas.DISC, at + ax * g[0], 0, g[1] * u * 1.3, g[1] * u * 1.3, Color(light.lerp(Color(0.35, 0.75, 1.0), g[3]), g[2] * fade))


## Feuer aus jeder einzelnen Düse, von weitem genügt ein Schweif.
func _draw_jets(u: Unit, p: Vector2, rot: float, idx: int, go: float) -> void:
	var d := u.def
	var side := HullBatch.lay(Vector2.from_angle(rot).orthogonal())
	var dir := HullBatch.lay(Vector2.from_angle(rot))
	var short := dir.length()
	rot = dir.angle()
	var c: Color = Kit.TRAIL[u.team]
	var a := u.fade * minf(1.0, go * 1.4)
	var w := d.length * 1.12
	var jets := Hulls.JETS[idx % 1024 % SpriteBatch.SKIN]
	if jets.is_empty() or d.length * zoom < 34.0:
		var tl := d.length * (0.35 + 0.75 * go) * (1.5 if d.tier == 0 else 1.0)
		_glow.put(Atlas.TRAIL, p - dir * (d.length * 0.44 + tl * 0.5), rot, tl * short, d.radius * 1.15, Color(c, c.a * a))
		return
	var flick := 0.92 + 0.08 * sin(clock * 47.0 + u.id * 3.1)
	for j: Vector3 in jets:
		var r := j.z * w
		var at := p + dir * (j.x * w) + side * (-j.y * w)
		var tl := (r * 6.0 + d.length * 0.16) * (0.35 + 0.8 * go) * flick
		_glow.put(Atlas.TRAIL, at - dir * tl * 0.46, rot, tl * short, r * 4.4, Color(c, minf(1.0, c.a * 1.5) * a))
		_glow.put(Atlas.TRAIL, at - dir * tl * 0.25, rot, tl * short * 0.55, r * 2.2, Color(1, 1, 1, 0.9 * a))
		_shots.sprite(Atlas.GLOW, at, 0, r * 5.0 * flick, Color(c.lerp(Color.WHITE, 0.4), 0.8 * a))


func _draw_zones(vr: Rect2) -> void:
	for z in sim.zones:
		if z.kind != Zone.Kind.NEBULA or not vr.grow(z.r).has_point(z.pos):
			continue
		var tone := Color(0.42, 0.30, 0.72) if z.look % 4 < 2 else Color(0.20, 0.52, 0.58)
		for k in 9 if App.lite == 0 else 5:
			var a := k * 2.399 + z.look
			var far := z.r * 0.78 * sqrt((k + 0.4) / 9.0)
			var q := z.pos + Vector2.from_angle(a + sin(clock * 0.05 + k) * 0.06) * far
			var size := z.r * (1.25 - 0.045 * k)
			var c := tone.lerp(Color(0.75, 0.55, 0.85), 0.25 * (k % 3))
			(_clouds if k % 3 != 2 else _veil).put(Atlas.CLOUD0 + k % 2, q, a + clock * 0.015 * (1 if k % 2 == 0 else -1), size, size, Color(c, 0.62 if k % 3 != 2 else 0.42))
	var least := 5.0 / zoom   # was kleiner als ein paar Bildpunkte wäre, fällt weg
	for heap: Array in _stones:
		if vr.grow(heap[1]).has_point(heap[0]):
			for b: Array in heap[2]:
				if b[2] > least and vr.has_point(b[0]):
					_rocks.sprite(b[3], b[0], b[1] * clock + b[2] + (b[5] if b.size() > 4 else 0.0), b[2])


## Eine Explosion stößt Wrackteile und lose Brocken von sich weg, kleine weiter als große.
func _blow(p: Vector2, reach: float, force: float) -> void:
	for w in _wrecks:
		var d := w.pos.distance_to(p)
		if d < reach and d > 1.0 and w.wait <= 0.0:
			var hit := (1.0 - d / reach) * force * clampf(110.0 / w.width, 0.35, 1.6)
			w.vel += (w.pos - p) / d * hit
			w.spin = clampf(w.spin + randf_range(-0.012, 0.012) * hit, -1.6, 1.6)
	for heap: Array in _stones:
		if p.distance_to(heap[0]) > reach + float(heap[1]):
			continue
		for b: Array in heap[2]:
			var d := p.distance_to(b[0])
			if d > reach or d < 1.0:
				continue
			if b.size() == 4:   # ab jetzt mit Fahrt, Drehung und Drall
				b.append_array([Vector2.ZERO, 0.0, 0.0])
			if b[4] == Vector2.ZERO:
				_loose.append(b)
			var hit := (1.0 - d / reach) * force * clampf(45.0 / b[2], 0.25, 1.5)
			b[4] += (b[0] - p) / d * hit
			b[6] = clampf(b[6] + randf_range(-0.03, 0.03) * hit, -2.5, 2.5)


## Angestoßene Brocken treiben aus. Im All bremst sie kaum etwas, aber der Gürtel soll beisammen bleiben.
func _drift_stones(dt: float) -> void:
	for i in range(_loose.size() - 1, -1, -1):
		var b: Array = _loose[i]
		b[0] += b[4] * dt
		b[5] += b[6] * dt
		b[4] *= 1.0 - 0.45 * dt
		b[6] *= 1.0 - 0.30 * dt
		if b[4].length_squared() < 4.0:
			b[4] = Vector2.ZERO
			_loose.remove_at(i)


## Schwerkraft: Planeten und die Sonne ziehen Wrackteile an. Wer hineinfällt, verglüht.
func _pull(w: Wreck, dt: float) -> void:
	if w.fall > 0.0:
		return
	for s: Array in sim.system.suns:
		var hole := sim.map.sun == "loch"
		var r: float = s[1]
		var d := w.pos.distance_to(s[0])
		if d < r * (0.45 if hole else 0.9):
			w.fall = 0.01
		elif d < r * (6.0 if hole else 3.0):
			w.vel += (s[0] - w.pos) / d * (90.0 if hole else 30.0) * r * r / (d * d) * dt
	for cp in sim.points:
		var d := w.pos.distance_to(cp.pos)
		if d < cp.r * 0.88:
			if w.age > 2.5:
				w.fall = 0.01
		elif d < cp.r * 2.5:
			w.vel += (cp.pos - w.pos) / d * 34.0 * cp.r * cp.r / (d * d) * dt
	if w.fall > 0.0:
		w.life = w.age + FALL


const FALL := 4.5               ## so lange stürzt ein Teil, bis es verglüht ist

func _draw_wrecks(vr: Rect2, dt: float) -> void:
	_drift_stones(dt)
	var fx: bool = _rich() and dt > 0.0
	for i in range(_wrecks.size() - 1, -1, -1):
		var w := _wrecks[i]
		w.age += dt
		if w.age >= w.life:
			_wrecks.remove_at(i)
			continue
		if w.wait > 0.0:
			w.wait -= dt
		elif w.kick != Vector2.ZERO:
			w.vel += w.kick
			w.kick = Vector2.ZERO
		w.pos += w.vel * dt
		w.vel *= 1.0 - 0.12 * dt
		if w.wait <= 0.0:
			w.rot += w.spin * dt
			_pull(w, dt)
		if w.fall > 0.0:
			w.fall += dt
			w.vel *= 1.0 - 0.5 * dt
		if not vr.has_point(w.pos):
			continue
		var heat := clampf(1.4 - w.age / w.life * 2.2, 0.0, 1.2)
		var wide := w.width
		if w.fall > 0.0:
			var x := w.fall / FALL
			heat = maxf(heat, 1.3 * smoothstep(0.1, 0.5, x))
			wide *= 1.0 - 0.72 * x * x   # wird kleiner, weil es tiefer sinkt
			if fx and randf() < dt * 16.0:
				_fire.blaze(w.pos, wide * randf_range(0.3, 0.6), randf_range(0.5, 0.9), 0.1, 0.8, 0.8, randf() * TAU)
		_ships.wreck(w.idx, w.pos, w.rot, wide, clampf((w.life - w.age) * 0.5, 0.0, 1.0), heat, w.from, w.to)
		if fx and heat > 0.25 and randf() < dt * 7.0 * heat and not (sim.swarm != null and w.idx / SpriteBatch.SKIN == Kit.ACID):
			_burn(w.pos + HullBatch.lay(Vector2.from_angle(w.rot)) * w.width * ((w.from + w.to) * 0.5 - 0.5 + randf_range(-0.1, 0.1)), w.width)


## Das Wrack eines Großschiffs: bricht nach der letzten Explosion auseinander, glüht aus und liegt dann da, bis es leer ist.
func _draw_hulk(r: OreField, age: float, dt: float) -> void:
	if not sim.fog.clear(r.pos) or not _ids.has(r.hulk):
		return
	var idx: int = _ids[r.hulk] + Kit.SKIN[r.team]
	var wide := r.hulk.length * 1.12
	var luck := RandomNumberGenerator.new()   # jedes Wrack bricht anders, aber in jedem Bild gleich
	luck.seed = int(r.pos.x * 7.0 + r.pos.y * 13.0)
	var cut := luck.randf_range(0.36, 0.62)
	var away := 1.0 - exp(-maxf(0.0, age - 1.15) * 0.22)
	var heat := clampf(1.3 - age / 22.0, 0.0, 1.2) + 0.10 + 0.05 * sin(clock * 1.7 + r.pos.x)
	var show_ := clampf(r.ore / maxf(r.ore_max, 1.0) * 4.0, 0.0, 1.0) * clampf((BattleSim.HULK_TIME - age) * 0.1, 0.0, 1.0)
	var beast := sim._wild(r.team)
	var mid := r.pos - r.slide * exp(-age * 0.8)   # treibt noch ein Stück in Fahrtrichtung aus
	for span: Array in [[0.0, cut * 0.55], [cut * 0.55, cut + 0.08], [cut + 0.08, 1.0]]:
		var along: float = (span[0] + span[1] - 1.0) * 1.4
		var q := mid + (Vector2.from_angle(r.rot) * along * luck.randf_range(0.10, 0.20) + Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(0.02, 0.06)) * wide * away
		var turn := r.rot + luck.randf_range(-0.5, 0.5) * away + age * luck.randf_range(-0.003, 0.003)
		_ships.wreck(idx, q, turn, wide, show_, heat, span[0], span[1])
		if not beast and dt > 0.0 and age > 1.0 and _rich() and randf() < dt * maxf(0.35, 2.6 - age * 0.12) * show_:
			_burn(q + HullBatch.lay(Vector2.from_angle(turn)) * wide * ((span[0] + span[1]) * 0.5 - 0.5 + randf_range(-0.08, 0.08)), minf(wide, 260.0) * (0.75 if age < 8.0 else 0.5))


## Kleine Flamme mit Rauchfahne auf beschädigten Schiffen und Wracks.
func _burn(p: Vector2, length: float) -> void:
	var s := clampf(length * randf_range(0.14, 0.30), 14, 80)
	_fire.blaze(p, s * 1.5, randf_range(0.9, 1.7), 0.30, 1.0, 0.9, randf() * TAU, s * 0.8)


## Bergwerk: sitzt auf dem Erzbrocken, bohrt Glut heraus und wirft Splitter.
func _dig(u: Unit, p: Vector2) -> void:
	var beat := 0.5 + 0.5 * sin(clock * 7.0 + u.id)
	_glow.sprite(Atlas.GLOW, p, 0, 250.0 + 40.0 * beat, Color(1.0, 0.50, 0.14, (0.30 + 0.25 * beat) * u.fade))
	for i in 4:
		var t := fmod(clock * 0.55 + i * 0.25 + u.id * 0.1, 1.0)
		var out := Vector2.from_angle(i * TAU / 4.0 + u.id + clock * 0.12)
		_glow.sprite(Atlas.GLOW, p + out * (34.0 + 62.0 * t), 0, 24.0 * (1.0 - 0.5 * t), Color(1, 0.70, 0.32, sin(t * PI) * u.fade))


func _draw_tower(u: Unit, p: Vector2, rot: float, idx: int, harm: float, bar_h: float) -> void:
	var skin := Kit.SKIN[u.team]
	var d := u.def
	var done := u.building <= 0.0
	if d.id == "hive":   # Brutstock: wächst heran und pulsiert
		var grow := 1.0 if done else lerpf(1.0, 0.35, u.building / d.build_time)
		_glow.sprite(Atlas.GLOW, p, 0, 330.0 * grow, Color(0.45, 0.85, 0.08, u.fade * (0.22 + 0.10 * sin(clock * 2.0 + u.id))))
		_ships.sprite(idx, p, u.id * 1.3 + sin(clock * 0.5 + u.id) * 0.05, d.length * 1.12 * grow * (1.0 + 0.02 * sin(clock * 1.8 + u.id)), Color(1, 1, 1, u.fade), u.flash * 0.6, harm)
	elif d.duty == ShipDef.Duty.WALL:   # steht frei, der Kern leuchtet, solange er Energie hat
		_ships.sprite(idx, p, rot, d.length * 1.5, Color(1, 1, 1, u.fade * (1.0 if done else 0.5)), u.flash * 0.5, harm if done else 0.0)
		if done:
			_glow.sprite(Atlas.GLOW, p - Vector2(0, 26), 0, 120.0 + 14.0 * sin(clock * 4.0 + u.id), Color(Kit.WARP[u.team] if not u.down else Color(1, 0.3, 0.15), 0.8 * u.fade))
	elif d.duty == ShipDef.Duty.OUTPOST:
		_ships.sprite(idx, p, rot, d.length * 1.25, Color(1, 1, 1, u.fade * (1.0 if done else 0.5)), u.flash * 0.5, harm if done else 0.0)
		if done:
			var t := fmod(clock * 0.35 + u.id * 0.3, 1.0)   # Reparaturwelle
			_glow.sprite(Atlas.RING, p, 0, BattleSim.OUTPOST * 2.0 * (0.3 + 0.7 * t), Color(0.4, 1.0, 0.65, 0.16 * (1.0 - t) * u.fade))
	elif d.duty == ShipDef.Duty.DYSON:
		_ships.sprite(idx, p, rot, Siege.ring(sim) * 0.545, Color(1, 1, 1, u.fade * (1.0 if done else 0.45)), u.flash * 0.4, harm if done else 0.0)
	elif d.duty != ShipDef.Duty.DIG:
		_ships.sprite(HullBatch.model("n_base") + skin, p, 0.0, d.length * 1.5, Color(1, 1, 1, u.fade * (1.0 if done else 0.55)), u.flash * 0.5, harm if done else 0.0)
	if d.id != "hive" and d.duty < ShipDef.Duty.WALL and (done or d.duty == ShipDef.Duty.DIG):
		_ships.sprite(idx, p - Vector2(0, d.length * 0.10), rot, d.length * (1.2 if d.duty == ShipDef.Duty.GUN else 1.35), Color(1, 1, 1, u.fade * (1.0 if done else 0.5)), u.flash * 0.6)
	if done:
		if d.duty == ShipDef.Duty.SHIELD:
			var beat := 0.75 + 0.25 * sin(clock * 5.0)
			_glow.sprite(Atlas.GLOW, p, 0, 190.0 * beat, Color(Kit.WARP[u.team] if not u.down else Color(1, 0.35, 0.2), 0.75 * u.fade))
		elif d.duty == ShipDef.Duty.DIG:
			_dig(u, p)
	var c: Color = Kit.BAR[u.team]
	c.a = u.fade
	if not done:
		_bars.put(SpriteBatch.BAR, p + Vector2(0, -d.radius - 26.0 - bar_h), 0, 86.0, bar_h, Color(Kit.GOLD, u.fade), 0.0, 0.0, 1.0 - u.building / d.build_time)
	elif u.hull < u.hull_max or u.shield < u.shield_max:
		_bars.put(SpriteBatch.BAR, p + Vector2(0, -d.radius - 26.0 - bar_h), 0, 86.0, bar_h * 1.5, c, 0.42, u.shield / u.shield_max, u.hull / u.hull_max)
