class_name Hud
extends CanvasLayer
## Gefechtsanzeige. Oben: Verbände, Erz mit Flotte und Planeten, die Karte. Links am Rand die Auswahl nach Größe.
## Unten zwei Reihen: Ist nichts gewählt, wählt die schmale mit drei Reitern, was die Karten darunter zeigen
## (Schiffe, Anlagen, Ausbau). Sind Schiffe gewählt, stehen dort ihre Module, darunter die Schiffe, rechts die Befehle.
## Formationen und Aufträge klappen erst auf, wenn man sie braucht. Auf dem Handy ist alles größer, siehe App.hud_scale().

const CARD_H := 86.0
const SLIM := 44.0                ## schmale Reihe über den Karten
const TAB_W := 108.0
const MAP := Vector2(204, 112)
const BAR_W := 480.0              ## Erz, Flotte und Planeten oben in der Mitte
const GATE_LEAD := 36.0           ## Platz für das Zeichen vor den wartenden Schiffen
const PICKS := 10
const SPEEDS := [1.0, 2.0, 0.5]
## Knöpfe für Daueraufträge, in der Reihenfolge von Mission.Kind.
const MISSIONS: Array[String] = ["Blockade", "Sperrkreis", "Begleiten", "Patrouille", "Planet", "Sektoren", "Eingreifen"]
const MISSION_HINTS: Array[String] = [
	"Blockade: Tippe auf eine Hyperraumroute. Die Linie schneidet dem Gegner den Nachschub ab und hält seine Schiffe auf.",
	"Sperrkreis: Tippe auf einen Planeten. Deine Schiffe umstellen ihn, nichts kommt mehr durch.",
	"Begleiten: Tippe auf ein eigenes Schiff oder einen anderen Verband. Die Auswahl fliegt als Schirm mit.",
	"Patrouille: Tippe auf den zweiten Punkt. Die Auswahl fliegt zwischen hier und dort hin und her.",
	"Planet verteidigen: Tippe auf einen Planeten. Die Auswahl hält Wache und stürzt sich auf alles, was ihm zu nahe kommt.",
	"Sektoren verteidigen: Tippe nacheinander alle Sektoren an. Die Auswahl fliegt immer dorthin, wo es brennt. Nochmal antippen nimmt einen heraus.",
	"",
]

## Aufträge im Gefecht und in der Heimatverteidigung. Dort gibt es keine Routen zu sperren.
const JOBS: Array[Array] = [[0, 1, 2, 3], [4, 5, 6, 2, 3]]

enum Tray { SHIPS, TOWERS, UPGRADES, SPECIAL }

var view: BattleView
var k := 1.0                      ## Vergrößerung der ganzen Anzeige
var tray := Tray.SHIPS            ## was die untere Leiste zeigt, solange nichts gewählt ist
var picked := false               ## Es sind Schiffe gewählt, die Leiste zeigt sie.
var picks: Array[UiButton] = []   ## gewählte Schiffe, eine Karte je Bauplan
var pick_defs: Array[ShipDef] = []
var pick_info: Array = []         ## je Karte [Anzahl, Hülle, Schild, Summe beider Höchstwerte, meiste Sterne]
var ship_btn: UiButton
var root := Control.new()
var shade := Control.new()
var chip_box := Control.new()     ## Glas hinter der Leiste links
var missions: Array[UiButton] = []   ## Aufträge für die Auswahl, in job_box, siehe JOBS
var modules: ModulePanel              ## Module der gewählten Schiffe
var cards: Array[UiButton] = []
var tower_cards: Array[UiButton] = []
var checks: Array[UiButton] = []  ## Haken auf den Anlagen: Darf Auto-Bau die bauen?
var auto_btn: UiButton            ## Schalter Auto-Bau, solange die Anlagen offen sind
var gates: Array[UiButton] = []   ## fertige Schiffe im Hyperraum, je Bauplan eine Karte
var gate_all: UiButton            ## alle auf einmal
var gate_box := Control.new()
var tower_btn: UiButton
var rally_btn: UiButton
var rank_box: UiButton
var chips: Array[UiButton] = []
var squads: Array[UiButton] = []  ## Verbände oben links
var squad_new: UiButton           ## macht aus der Auswahl einen Verband
var res := Control.new()
var note := Control.new()
var mini := Control.new()
var board := Control.new()      ## Planeten je Mannschaft, ab dreien
var mini_map := Control.new()   ## Sonnensystem darunter, ändert sich nur beim Erobern
var up_btn: UiButton
var film_btn: UiButton            ## Kinomodus
var up_tiles: Array[UiButton] = []
var info := Control.new()
var form_btn: UiButton
var form_box := Control.new()     ## Auswahl der Formationen
var forms: Array[UiButton] = []
var job_btn: UiButton
var job_box := Control.new()      ## Auswahl der Aufträge
var box_btn: UiButton
var specials: Array[UiButton] = []   ## Forschungsschiffe und Megaschiff
var special_btn: UiButton
var speed_btn: UiButton
var whole_btn: UiButton       ## ganzes System zeigen und zurück
var drop_sel: UiButton        ## Auswahl aufheben
var pause_btn: UiButton
var dive_btn: UiButton          ## zurück zu den Truppen am Boden, zeigt die Lufthoheit dort
var cheat_btn: UiButton       ## nur zum Testen, siehe Cheats
var cheats: Cheats
var card := PlanetCard.new()   ## Steckbrief des angeklickten Planeten
var pause_box: Control
var options: Menu             ## Einstellungen über dem Pausenfenster
var ice := false              ## pause_box ist das Eis nach dem Verlassen der App
var msg := ""
var msg_t := 0.0
var msg_col := Kit.TEXT
var info_ship: ShipDef
var info_unit: Unit
var info_t := 0.0
var alarm_pos := Vector2.ZERO
var alarm_t := 0.0
var _beat := 0.0
var _m := Vector4.ZERO
var _tip := 0
var _tip_wait := 2.5
var _siege := 0               ## Tipps zur Verteidigung, kommen vor den anderen
var _squad_w := 78.0
var _squad_last := -1
var _squad_at := 0

const SIEGE_TIPS: Array[String] = [
	"Das ganze System gehört dir. Nutze die Zeit: Baue Schiffe, Ausbauten und unter „Anlagen“ Geschütze, bevor der Schwarm kommt.",
	"Erst kurz vorher zeigt ein grüner Pfeil am Rand und auf der Minikarte, wo die nächste Welle hereinbricht. Sie kann von überall kommen.",
	"Manche Wellen stecken in Asteroiden. Schieß die Brocken ab, bevor sie einen Planeten erreichen, dann überlebt nur ein Teil der Brut.",
	"Befallene Planeten werden leer gefressen. Schicke Schiffe in ihren Ring und hole sie zurück, dann erholen sie sich.",
	"Planetenfresser sind die mit dem runden Maul. Schieß sie zuerst ab, sonst geht es dreimal so schnell.",
	"Ein Schildgenerator hält den Schwarm von einem Planeten fern, bis er zerstört ist.",
	"Jede zehnte Welle führt eine Brutmutter an. Heb dir dafür deine größten Schiffe auf.",
]

const HOME_TIPS: Array[String] = [
	"Das ist deine Heimatwelt. Frisst der Schwarm sie leer oder fällt deine Werft, ist alles verloren.",
	"Du darfst überall bauen, auch weit draußen. Fang mit Bergwerken an, dann hast du bald genug Erz für eine richtige Festung.",
	"Ionenwall: unter „Anlagen“ antippen und mit dem Finger eine Linie ziehen. Kein Tier kommt durch, deine Schiffe schon.",
	"Stell Geschütze hinter die Wälle. Der Schwarm staut sich davor und nagt an den Pfeilern, das ist deine Zeit zum Schießen.",
	"Um die Sonne kannst du eine Dyson-Sphäre bauen. Jedes Segment bringt Erz und lädt Schilde und Wälle schneller, das fünfte schaltet die Sonnenlanze frei.",
	"Keine Zeit zum Bauen? Unter „Anlagen“ gibt es den Schalter „Auto-Bau“. Mit den Haken bestimmst du, was entsteht.",
	"Händler bringen dir Erz, solange sie heil ankommen. Jeder Vorposten eröffnet einen eigenen Handelsweg.",
	"Unter „Aufträge“ können deine Schiffe einen Planeten oder mehrere Sektoren halten. „Eingreifen“ hilft überall.",
	"Hier zählt jedes Schiff nur 1, auch das größte. Mit dem Ausbau „Kommando“ geht das Flottenlimit bis 999.",
	"Jede dritte Welle steckt in Asteroiden, und über einen Wall kommen auch die nicht hinweg.",
	"Ein Schildgenerator an der Heimatwelt hält die Fresser fern, bis er zerstört ist.",
]

const PURGE_TIPS: Array[String] = [
	"Niemand weiß, was in diesem System ist. Schick Korvetten los und such eine alte Station, aber pass auf dein Mutterschiff auf.",
	"Hast du eine alte Station gefunden, schick deine Bauschiffe hin. Mehrere zusammen sind schneller. Kommt ein Gegner zu nah, warten sie.",
	"Gelbe Signale können Erz, verschollene Schiffe oder eine alte Sternkarte sein. Oder eine Falle.",
	"Befallene Planeten setzen Sporen aus. Schieß sie ab: Reife Sporen vermehren sich und werden zu einem Rudel.",
	"Einen Planeten säubern: erst alle Brutstöcke zerstören, dann Schiffe in seinem Ring halten.",
	"In Nebeln und Asteroidenfeldern kann der Schwarm auf der Lauer liegen. Schick zuerst jemanden Kleines hinein.",
	"Der Brutplanet hält fast alles aus, solange seine Brutstöcke leben. Zerstöre zuerst alle ringsum.",
	"Fällt dein Mutterschiff, bevor die Werft steht, ist alles verloren. Steht sie, hast du zwei Leben.",
]
const TIPS := [
	"Das System ist unerforscht. Schicke eine Korvette ins Dunkle: Sie findet Planeten, und ihre Sonde schaut noch weiter voraus.",
	"Verstärkung wartet im Hyperraum. Zieh ein Schiff von unten aufs Schlachtfeld: Genau dort springt es ein.",
	"Halte ein eigenes Schiff kurz und zieh es: Du siehst grau, wo es hinfliegt. Auf einen Gegner gezogen greift es ihn an.",
	"Bleib beim Ziehen kurz stehen: Der Platz rastet ein, und dein Finger dreht die Front. Bug zum Gegner hält mehr aus.",
	"Greif ein Großschiff oder die Werft an: Darunter stehen ihre Teile. Tippe auf eines, und alle schießen genau darauf. Ohne Antrieb treibt es nur noch.",
	"Zerstörte Großschiffe bleiben als Wrack liegen. Deine Drohnen holen Erz heraus, sobald kein Gegner mehr daneben steht.",
	"Tippe unten auf ein Schiff, um es zu bauen. Danach wartet es im Hyperraum auf dich. Hast du Schiffe gewählt, holt das Kreuz links unten die Bauliste zurück.",
	"Tippe links auf „Alle“ und dann auf die Karte: Die Flotte fliegt dorthin. Beim Bauen hebt sich die Auswahl von selbst auf.",
	"Der Reiter „Ausbau“ macht die Werft besser. Bergbau lohnt sich zuerst.",
	"Erobere Planeten: Halte Schiffe in seinem Ring, bis er ganz in deiner Farbe leuchtet.",
	"Mehr verbundene Planeten heißt höherer Rang. Damit werden bessere Schiffe frei.",
	"Planeten schirmen auch die Werft ab. Nimm dem Gegner erst sein System, dann seine Werft.",
	"Der Reiter „Anlagen“: Geschütze, Schilde und Minen für deine Planeten. Bergwerke stehen auf Erzbrocken.",
	"Ein Schildgenerator macht den Planeten uneinnehmbar. Beim Gegner heißt das: Erst den Schild zerschießen.",
	"Wähle Schiffe aus und tippe oben links auf „+ Verband“: So teilst du die Flotte in bis zu sechs Gruppen auf.",
	"Ist ein Verband gewählt, kommen neue Schiffe aus dem Hyperraum gleich in ihn und übernehmen seinen Befehl.",
	"Unten stehen deine gewählten Schiffe: Ein Tipp behält nur diese Sorte, langes Drücken nimmt sie aus der Auswahl.",
	"Über deinen gewählten Schiffen stehen klein ihre Module: Tippe auf eines, und alle bereiten Schiffe setzen es ein.",
	"Ein grünes A heißt: Die Mannschaft nutzt das Modul von selbst. Lange drücken schaltet das um und erklärt es.",
	"Träger, Kreuzer und Großschiffe schicken Jäger los. Die kommen zum Auftanken zurück und starten dann wieder.",
	"Rechts unten klappst du die Aufträge auf: Blockade, Sperrkreis, Begleiten, Patrouille. Wähle einen und tippe dann auf die Karte.",
	"Eine Blockade auf einer Route schneidet dem Gegner Planeten ab. Ohne Verbindung bringen sie ihm nichts.",
	"Gleich daneben klappst du die Formationen auf: Linie, Kolonne, Keil, Reihen oder Block. Jeder Verband merkt sich seine eigene.",
	"Gegner siehst du nur, wo eigene Schiffe oder Planeten hinschauen. Eine Korvette vorneweg verrät dir den Hinterhalt.",
	"Einspringen geht nur dort, wo du schon warst und gerade Sicht hast.",
	"Baue ab Rang 3 das Labor aus: Dann stehen im Reiter „Spezial“ Ionenkreuzer und Artillerieschiff bereit.",
	"Mit Rang 5 und vollem Labor geht die Megawerft auf. Sie baut dein Megaschiff, davon gibt es nur eines je Seite.",
	"„Auto-Sprung“ an: Neue Schiffe springen von selbst ein. Aus: Du setzt jedes selbst.",
	"Schwere Schiffe laufen auf Minen. Korvetten räumen sie gefahrlos.",
	"Schneide den Gegner ab: Planeten ohne Route zu seiner Werft bringen ihm nichts.",
	"Auf freier Fläche halten und ziehen wählt mit einem Rahmen aus. Zwei Finger zoomen.",
	"Zieh einen Verband von oben links auf die Karte, um ihn loszuschicken. Lass ihn auf einem Gegner los, und er greift ihn an.",
	"Zweimal auf freie Fläche tippen holt den Ort heran. Die Taste mit den vier Ecken unter der Karte zeigt das ganze System.",
	"Greif von hinten an: Treffer ins Heck richten 40 % mehr Schaden an und legen oft den Antrieb lahm.",
	"Schiffe mit goldenen Sternen treffen besser und halten mehr aus. Bring sie zum Reparieren zurück.",
	"Zu dritt oder viert steht unter der Karte, wer wie viele Planeten hält. Tippe auf eine Farbe, und du siehst die Werft dazu.",
	"Zerstöre alle feindlichen Werften, um zu gewinnen.",
]


func _ready() -> void:
	layer = 5
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for c: Control in [shade, chip_box, gate_box]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
	shade.draw.connect(_draw_shade)
	chip_box.draw.connect(func() -> void: Kit.glass(chip_box, Rect2(Vector2.ZERO, chip_box.size), Kit.ICE))
	gate_box.draw.connect(_draw_gate_box)
	modules = ModulePanel.new(self)
	root.add_child(modules)
	var sorts := view.sim.teams[view.sim.me].ships.size()   # in der Säuberung kommt das Bauschiff dazu
	for i in sorts:
		var extra := i >= Catalog.PLAIN
		var b := _add(UiButton.new("", -1, _card.bind(i)), (_paint_special if extra else _paint_card).bind(i), not extra)
		b.held.connect(_card_held.bind(i))
		(specials if extra else cards).append(b)
		if i == Catalog.SHIPS.size():
			specials.push_front(specials.pop_back())
	for i in view.sim.teams[view.sim.me].towers.size():
		var b := _add(UiButton.new("", -1, _tower.bind(i)), _paint_tower.bind(i), false)
		b.held.connect(func() -> void:
			info_ship = view.sim.teams[view.sim.me].towers[i]
			info_unit = null
			info_t = 6.0
			info.queue_redraw())
		tower_cards.append(b)
	for i in tower_cards.size():
		checks.append(_add(UiButton.new("", -1, _check.bind(i)), _paint_check.bind(i), false))
	for i in Catalog.UPGRADES.size():
		up_tiles.append(_add(UiButton.new("", -1, _upgrade.bind(i)), _paint_upgrade.bind(i), false))
	for i in sorts:
		var b := _add(UiButton.new("", -1, _gate.bind(i)), _paint_gate.bind(i), false)
		b.pull = _gate_pull.bind(i)
		gates.append(b)
	gate_all = _add(UiButton.new("", -1, _gate.bind(gates.size())), _paint_gate_all, false)
	gate_all.pull = _gate_pull.bind(gates.size())
	for i in PICKS:
		var b := _add(UiButton.new("", -1, _pick.bind(i)), _paint_pick.bind(i), false)
		b.held.connect(_pick_held.bind(i))
		picks.append(b)
	ship_btn = _add(UiButton.new("Schiffe", Atlas.IC_SHIP, func() -> void: _show_tray(Tray.SHIPS)), _paint_tab.bind(0))
	tower_btn = _add(UiButton.new("Anlagen", Atlas.IC_TOWER, toggle_towers), _paint_tab.bind(1))
	up_btn = _add(UiButton.new("Ausbau", Atlas.IC_YARD, toggle_upgrades), _paint_tab.bind(2))
	special_btn = _add(UiButton.new("Spezial", Atlas.IC_CROWN, func() -> void: _show_tray(Tray.SPECIAL)), _paint_tab.bind(3))
	var kinds := [Atlas.IC_ALL, Atlas.IC_SMALL, Atlas.IC_MID, Atlas.IC_LARGE]
	for i in 4:
		var b := _add(UiButton.new("", kinds[i], _chip.bind(i)), _paint_chip.bind(i))
		b.held.connect(_chip_held.bind(i))
		chips.append(b)
	box_btn = _add(UiButton.new("", Atlas.IC_SELECT, func() -> void:
		view.box_mode = not view.box_mode
		if view.box_mode:
			toast("Ziehe einen Rahmen um deine Schiffe")
		refresh()), _paint_box)
	for i in Squads.MAX:
		var b := _add(UiButton.new("", -1, _squad.bind(i)), _paint_squad.bind(i), false)
		b.held.connect(_squad_held.bind(i))
		b.ripe.connect(_squad_ripe.bind(i))
		b.late = true
		b.pull = _squad_pull.bind(i)
		squads.append(b)
	squad_new = _add(UiButton.new("", -1, _squad_new), _paint_squad_new, false)
	drop_sel = _add(UiButton.new("", -1, func() -> void: view.select([] as Array[Unit])), _paint_drop_sel)
	form_btn = _add(UiButton.new("", -1, _fold.bind(form_box)), _paint_form_btn)
	job_btn = _add(UiButton.new("", -1, _fold.bind(job_box)), _paint_job_btn)
	rally_btn = _add(UiButton.new("", -1, _rally), _paint_auto)
	auto_btn = _add(UiButton.new("", -1, _auto_build), _paint_auto_build, false)
	whole_btn = _add(UiButton.new("", -1, func() -> void: view.overview()), _paint_whole)
	film_btn = _add(UiButton.new("", -1, func() -> void: view.cinema.start()), _paint_film)
	speed_btn = _add(UiButton.new("", -1, func() -> void:
		view.speed = SPEEDS[(SPEEDS.find(view.speed) + 1) % SPEEDS.size()]
		speed_btn.queue_redraw()), _paint_speed)
	pause_btn = _add(UiButton.new("", Atlas.IC_PAUSE, pause), Callable())
	pause_btn.accent = Kit.LINE
	dive_btn = _add(UiButton.new("", -1, func() -> void: view.dive.emit()), _paint_dive, false)
	cheats = Cheats.new(self)
	cheat_btn = _add(UiButton.new("", -1, func() -> void:
		cheats.visible = not cheats.visible
		cheats.show_rules()), _paint_cheat, App.settings.cheats and view.link == null)
	for c: Control in [res, note, info]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
	rank_box = _add(UiButton.new("", -1, _rank_info), func(_b: UiButton, _r: Rect2, _down: bool) -> void: _draw_rank())
	mini.gui_input.connect(_mini_input)
	mini_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	mini_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_map.show_behind_parent = true
	mini_map.draw.connect(_draw_mini_map)
	mini.add_child(mini_map)
	root.add_child(mini)
	board.visible = view.sim.teams.size() > 2
	board.draw.connect(_draw_board)
	board.gui_input.connect(_board_input)
	root.add_child(board)
	res.draw.connect(_draw_res)
	note.draw.connect(_draw_note)
	info.draw.connect(_draw_info)
	mini.draw.connect(_draw_mini)
	# Aufklappbar über den Befehlen: Formationen und Aufträge.
	for box: Control in [form_box, job_box]:
		box.visible = false
		box.draw.connect(func() -> void: Kit.glass(box, Rect2(Vector2.ZERO, box.size), Kit.ICE))
		root.add_child(box)
	for i in Formation.TITLES.size():
		forms.append(_leaf(form_box, UiButton.new("", -1, _pick_formation.bind(i)), _paint_form.bind(i), i, 86.0))
	var jobs := JOBS[1 if view.sim.swarm is Siege else 0]
	for n in jobs.size():
		var i: int = jobs[n]
		missions.append(_leaf(job_box, UiButton.new("", -1, _mission.bind(i)), _paint_mission.bind(i), n, 100.0))
		if i != Mission.Kind.REACT:
			missions[n].pull = _mission_pull.bind(i)
	root.add_child(cheats)
	root.add_child(card)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _add(b: UiButton, paint: Callable, shown := true) -> UiButton:
	b.painter = paint
	b.visible = shown
	root.add_child(b)
	return b


## Taste in einem aufklappbaren Feld.
func _leaf(box: Control, b: UiButton, paint: Callable, i: int, w: float) -> UiButton:
	b.painter = paint
	b.position = Vector2(8 + i * (w + 6), 8)
	b.size = Vector2(w, 74)
	box.add_child(b)
	box.size = Vector2((i + 1) * (w + 6) + 10, 90)
	return b


## Klappt Formationen oder Aufträge auf und zu, nie beide zugleich.
func _fold(box: Control) -> void:
	var on := not box.visible
	form_box.visible = false
	job_box.visible = false
	box.visible = on
	refresh()


func _layout() -> void:
	k = App.hud_scale()
	scale = Vector2(k, k)
	var s := room()
	_m = App.margins() / k
	var l := _m.x
	var r := s.x - _m.z
	var b := s.y - _m.w
	var t := _m.y
	_place(shade, Rect2(Vector2.ZERO, s))
	# Oben: Verbände, in der Mitte Erz, Flotte und Planeten, rechts die Karte.
	_place(mini, Rect2(r - MAP.x, t, MAP.x, MAP.y))
	_squad_w = clampf((r - MAP.x - l - BAR_W - 24.0) / Squads.MAX - 5.0, 50.0, 64.0)
	var free := l + Squads.MAX * (_squad_w + 5.0) + 8.0
	var x := clampf((s.x - BAR_W) * 0.5, free, maxf(free, r - MAP.x - 8.0 - BAR_W))
	_place(res, Rect2(x, t, 298, 44))
	_place(rank_box, Rect2(x + 298, t, BAR_W - 298, 44))
	_place(dive_btn, Rect2(x, t + 50, BAR_W, 38))
	_place(note, Rect2(s.x * 0.5 - 340, t + (74 if view.sim.domination else (90 if view.sim.swarm != null or view.cfg.get("ground", false) else 56)), 680, 70))
	# Unter der Karte: Planeten je Mannschaft und vier kleine Tasten.
	var y := t + MAP.y + 5.0
	if board.visible:
		_place(board, Rect2(r - MAP.x, y, MAP.x, 30))
		y += 35.0
	var tools: Array[UiButton] = [film_btn, whole_btn, speed_btn, pause_btn]
	if view.link != null:   # Tempo gilt für alle, das stellt keiner allein um.
		tools.erase(speed_btn)
		speed_btn.visible = false
	if cheat_btn.visible:
		tools.push_front(cheat_btn)
	var tw := (MAP.x - (tools.size() - 1) * 5.0) / tools.size()
	for i in tools.size():
		_place(tools[i], Rect2(r - MAP.x + i * (tw + 5.0), y, tw, 44))
	cheats.position = Vector2((s.x - cheats.size.x) * 0.5, t + 100)
	# Links: Auswahl nach Größe und der Rahmen.
	var ch := minf(50.0, (b - CARD_H - SLIM - 22.0 - t - 64.0) / 5.0)
	_place(chip_box, Rect2(l, t + 64, 52, ch * 5))
	for i in 5:
		_place(chips[i] if i < 4 else box_btn, Rect2(l, t + 64 + i * ch, 52, ch))
	# Unten zwei Reihen: Karten, darüber eine schmale mit Reitern oder Modulen.
	var up := b - CARD_H - 7.0 - SLIM
	for i in 4:
		_place([ship_btn, tower_btn, up_btn, special_btn][i], Rect2(l + i * (TAB_W + 5.0), up, TAB_W, SLIM))
	_place(rally_btn, Rect2(r - 158, up, 158, SLIM))
	_place(auto_btn, Rect2(r - 158, up, 158, SLIM))
	_place(drop_sel, Rect2(l, up, 50, SLIM))
	var fw := 128.5
	_place(form_btn, Rect2(r - fw * 2 - 5, up, fw, SLIM))
	_place(job_btn, Rect2(r - fw, up, fw, SLIM))
	for box: Control in [form_box, job_box]:
		box.position = Vector2(r - box.size.x, up - box.size.y - 6)
	_row(cards, 150.0, r)
	_row(tower_cards, 230.0, r)
	for i in checks.size():
		_place(checks[i], Rect2(tower_cards[i].position + Vector2(0, CARD_H - 46), Vector2(48, 46)))
	_row(up_tiles.filter(func(b: UiButton) -> bool: return up_tiles.find(b) != Catalog.Up.COMMAND or not view.sim.teams[view.sim.me].wide), 230.0, r)
	_row(specials, 380.0, r)
	_place(info, Rect2(clampf(s.x * 0.5 - 230, l, r), up - 184, 460, 176))


## Verteilt Karten in der unteren Reihe von links bis to.
func _row(list: Array[UiButton], widest: float, to: float) -> void:
	var n := list.size()
	if n == 0:
		return
	var w := minf(widest, (to - _m.x - (n - 1) * 5) / n)
	for i in n:
		_place(list[i], Rect2(_m.x + i * (w + 5), room().y - _m.w - CARD_H, w, CARD_H))


## Platz für die Anzeige in ihren eigenen Maßen.
func room() -> Vector2:
	return get_viewport().get_visible_rect().size / k


func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size
	c.queue_redraw()


## Berührt dieser Punkt ein Bedienelement?
func covers(p: Vector2) -> bool:
	if pause_box != null:
		return true
	p /= k
	var list: Array = [rank_box, ship_btn, up_btn, tower_btn, special_btn, mini, pause_btn, speed_btn, whole_btn, film_btn, board, dive_btn, cheat_btn, cheats, card, drop_sel, form_btn, job_btn, form_box, job_box, box_btn, rally_btn, auto_btn] + cards + tower_cards + up_tiles + picks + chips + squads + gates + [gate_all, squad_new] + modules.shown_controls()
	for c: Control in list:
		if c.visible and c.get_global_rect().grow(3).has_point(p):
			return true
	return false


func _process(dt: float) -> void:
	if view.over:
		root.visible = false
		return
	msg_t = maxf(0.0, msg_t - dt)
	if view.link != null and view.link.stall > 0.6 and msg_t <= 0.2:
		toast("Warte auf %s" % ("den Gastgeber" if not view.link.host else "deinen Mitspieler"), Kit.GOLD, 0.8)
	if view.halt and msg_t <= 0.0:
		toast("Angehalten. Leertaste: weiter", Kit.ICE, 1.0)
	alarm_t = maxf(0.0, alarm_t - dt)
	if info_t > 0.0:
		info_t -= dt
		if info_t <= 0.0:
			info_ship = null
			info_unit = null
			info.queue_redraw()
	if App.settings.tips and view.running and _tip < TIPS.size():
		_tip_wait -= dt
		if _tip_wait <= 0.0 and msg_t <= 0.0:
			var own: Array[String] = PURGE_TIPS if view.sim.swarm is Purge else (HOME_TIPS if view.sim.swarm is Siege else SIEGE_TIPS)
			if view.sim.swarm != null and _siege < own.size():
				toast(own[_siege] if not view.sim.teams[view.sim.me].wide else own[_siege].replace(" Mit dem Ausbau „Kommando“ geht das Flottenlimit bis 999.", " Bis zu %d dürfen es werden." % TeamState.WIDE_MAX), Kit.TEXT, 7.0)
				_siege += 1
				_tip_wait = 11.0
				return
			toast(TIPS[_tip] if _tip < TIPS.size() - 1 or not view.sim.domination else "Halte mehr Planeten als der Gegner, dann laufen seine Punkte ab.", Kit.TEXT, 6.5)
			_tip += 1
			_tip_wait = 13.0
			if _tip == TIPS.size():
				App.settings.tips = false
				App.save_settings()
	_beat -= dt
	if _beat <= 0.0:
		_beat = 0.12
		refresh()


func refresh() -> void:
	_arrange_tray()
	dive_btn.visible = view.front != ""
	if card.visible and card.info != null:
		card.renew(view.landing_block(card.info.cell))
	dive_btn.queue_redraw()
	for c: Control in [res, rank_box, note, mini, board, box_btn, ship_btn, tower_btn, up_btn, special_btn] + chips:
		c.queue_redraw()
	_arrange_squads()
	for b: UiButton in [form_btn, job_btn, drop_sel]:
		b.visible = picked
		b.queue_redraw()
	for b: UiButton in [ship_btn, tower_btn, up_btn, special_btn]:
		b.visible = not picked
	auto_btn.visible = not picked and tray == Tray.TOWERS
	rally_btn.visible = not picked and not auto_btn.visible
	rally_btn.queue_redraw()
	auto_btn.queue_redraw()
	for b in checks:
		b.visible = auto_btn.visible and view.sim.teams[view.sim.me].foreman.on
		b.queue_redraw()
	form_box.visible = form_box.visible and picked
	job_box.visible = job_box.visible and picked
	for b in (forms if form_box.visible else []) + (missions if job_box.visible else []):
		b.queue_redraw()
	if info_unit != null:
		info.queue_redraw()


## Steckbrief eines Planeten zeigen, -1 schließt ihn.
func show_world(c: int) -> void:
	if c < 0:
		card.visible = false
		return
	Sfx.play("click", 0.5)
	view.fill_card(card, c)
	_place_card()


func _place_card() -> void:
	var s := room()
	# Links neben der Karte, damit Übersicht und Pause erreichbar bleiben.
	card.position = Vector2(s.x - _m.z - MAP.x - 10.0 - card.size.x, clampf(_m.y + 52.0, 8.0, maxf(8.0, s.y - _m.w - card.size.y - CARD_H - SLIM - 12.0)))


func toast(s: String, col := Kit.TEXT, secs := 3.0) -> void:
	msg = s
	msg_col = col
	msg_t = secs
	note.queue_redraw()


func alarm(p: Vector2, s: String) -> void:
	alarm_pos = p
	alarm_t = 5.0
	toast(s, Kit.RED, 3.0)
	Sfx.play("alarm", 0.5)
	Sfx.buzz(60)


# ------------------------------------------------------------------ Aktionen

func _mission(i: int) -> void:
	if i == Mission.Kind.REACT:   # braucht keinen Ort
		view.aiming = -1
		view.input.pick_job(i as Mission.Kind)
	elif view.aiming == BattleView.AIM_MISSION + i:
		view.aiming = -1
	else:
		var sel := view.selected().duplicate()
		view.aim_warp(PackedInt32Array())
		view.box_mode = false
		view.select(sel)
		view.aiming = BattleView.AIM_MISSION + i
		toast(MISSION_HINTS[i], Kit.GOLD, 7.0)
	job_box.visible = false
	refresh()


## Oder die Taste gleich dorthin ziehen.
func _mission_pull(p: Vector2, phase: UiButton.Pull, i: int) -> void:
	_pull(phase, p, func() -> void: view.input.pull_order(view.selected().duplicate(), BattleInput.Aim.BLOCK + i as BattleInput.Aim, p))
	if phase != UiButton.Pull.MOVE:
		job_box.set_deferred("visible", false)


## Bestätigt, was die Schiffe jetzt vorhaben.
func sent(kind: Mission.Kind, p: Dictionary, guarded: Array[Unit]) -> void:
	var sim := view.sim
	match kind:
		Mission.Kind.BLOCK, Mission.Kind.RING:
			var where := "Sperrkreis um %s" % sim.cell_name(p.cell) if kind == Mission.Kind.RING else \
				("Blockade zwischen %s und %s" % [sim.cell_name(p.lane.x), sim.cell_name(p.lane.y)] if p.lane.x >= 0 else "Blockade in Linie")
			if p.weak:
				toast("%s. Zum Sperren sind es zu wenige, es braucht Schiffe für Limit %d" % [where, int(Mission.CREW)], Kit.GOLD, 4.5)
			else:
				toast("%s: Schiffe gehen auf ihre Plätze" % where, Kit.ICE, 3.0)
		Mission.Kind.GUARD:
			toast("Begleitschutz für %s" % name_of(guarded), Kit.ICE, 2.5)
		Mission.Kind.PATROL:
			toast("Patrouille fliegt hin und her und greift an, was ihr begegnet", Kit.ICE, 3.0)
		Mission.Kind.PLANET:
			toast("Sie halten Wache und werfen sich auf alles, was dem Planeten zu nahe kommt", Kit.ICE, 3.5)
		Mission.Kind.SECTORS:
			toast("Ein Sektor. Tippe weitere an, oder auf „Sektoren“, wenn das alle sind" if p.areas.size() == 1 else "%d Sektoren. Der Verband fliegt immer dorthin, wo es brennt" % p.areas.size(), Kit.ICE, 5.0)
		Mission.Kind.REACT:
			toast("Sie eilen überall hin, wo etwas von dir angegriffen wird", Kit.ICE, 3.5)


func name_of(list: Array[Unit]) -> String:
	return "Verband %d" % list[0].group if list[0].group > 0 else list[0].def.title


## Wechselt die untere Leiste zwischen Schiffen und Anlagen.
func toggle_towers() -> void:
	_show_tray(Tray.SHIPS if tray == Tray.TOWERS and not picked else Tray.TOWERS)


## Reiter gewählt: Die Auswahl wird aufgehoben, die Leiste zeigt wieder, was man bauen kann.
func _show_tray(what: Tray) -> void:
	view.drop_selection()
	view.placing = -1
	tray = what
	refresh()


## Unten: gewählte Schiffe mit ihren Modulen darüber, oder der Inhalt des Reiters.
func _arrange_tray() -> void:
	_scan_picks()
	for list: Array in [[cards, Tray.SHIPS], [tower_cards, Tray.TOWERS], [up_tiles, Tray.UPGRADES], [specials, Tray.SPECIAL]]:
		var on: bool = not picked and tray == list[1]
		for b: UiButton in list[0]:
			b.visible = on
			if on:
				b.queue_redraw()
	if view.sim.teams[view.sim.me].wide:
		up_tiles[Catalog.Up.COMMAND].visible = false
	var shown: Array[UiButton] = []
	for i in PICKS:
		picks[i].visible = i < pick_defs.size()
		if picks[i].visible:
			shown.append(picks[i])
	# Rechts unter dem Daumen liegen die Module, links daneben die gewählten Schiffe.
	var right := room().x - _m.z
	modules.position = Vector2(_m.x, room().y - _m.w - CARD_H)
	var used := modules.arrange(right - _m.x, shown.size() * 78.0 + 12.0)
	_row(shown, 118.0, right - used - (12.0 if used > 0.0 else 0.0))
	# Die schmale Reihe: Schiffe, die im Hyperraum warten.
	var last := drop_sel if picked else special_btn
	var from := last.position.x + last.size.x + 7.0
	var to := (form_btn if picked else rally_btn).position.x - 9.0
	var y := drop_sel.position.y
	_arrange_gates(from, to, y)


## Fasst die Auswahl nach Bauplan zusammen, teure Schiffe zuerst.
func _scan_picks() -> void:
	pick_defs.clear()
	pick_info.clear()
	var by := {}
	for u: Unit in view.selected():
		if u.def.role != ShipDef.Role.WARSHIP:
			continue
		var e: Array = by.get(u.def, [0, 0.0, 0.0, 0.0, 0])   # Zahl, Hülle, Schild, Summe, Sterne
		e[0] += 1
		e[1] += u.hull
		e[2] += u.shield
		e[3] += u.hull_max + u.shield_max
		e[4] = maxi(e[4], u.stars)
		by[u.def] = e
	var defs := by.keys()
	defs.sort_custom(func(a: ShipDef, b: ShipDef) -> bool: return a.cost > b.cost)
	for d: ShipDef in defs.slice(0, PICKS):
		pick_defs.append(d)
		pick_info.append(by[d])
	picked = not pick_defs.is_empty()


## Nur diese Sorte behalten. Ist es die einzige, holt ein Tipp sie ins Bild.
func _pick(i: int) -> void:
	if i >= pick_defs.size():
		return
	var d := pick_defs[i]
	if pick_defs.size() == 1:
		_look()
		return
	view.select(view.selected().filter(func(u: Unit) -> bool: return u.def == d))
	refresh()


## Holt die gewählten Schiffe ins Bild.
func _look() -> void:
	var c := Vector2.ZERO
	var sel := view.selected()
	for u in sel:
		c += u.pos / sel.size()
	if not sel.is_empty():
		view.glide(c, maxf(view.zoom, 0.5))


## Lange drücken: diese Sorte aus der Auswahl nehmen.
func _pick_held(i: int) -> void:
	if i >= pick_defs.size():
		return
	var d := pick_defs[i]
	view.select(view.selected().filter(func(u: Unit) -> bool: return u.def != d))
	toast("%s abgewählt" % d.title, Kit.GOLD, 1.5)
	refresh()


func _tower(i: int) -> void:
	view.drop_selection()
	var d := view.sim.teams[view.sim.me].towers[i]
	if view.placing == i:
		view.placing = -1
	elif view.sim.teams[view.sim.me].ore < d.cost:
		toast("Zu wenig Erz für %s" % d.title)
		Sfx.play("deny", 0.6)
	else:
		view.aim_warp(PackedInt32Array())
		view.placing = i
		toast("%s %s" % [d.hint, "Lege sie auf den Weg des Gegners." if d.duty == ShipDef.Duty.MINES else _place_hint(d)], Kit.GREEN, 6.0)
	refresh()


func _place_hint(d: ShipDef) -> String:
	if not view.sim.teams[view.sim.me].flat:
		return "Tippe in ein grünes Gebiet."
	match d.duty:
		ShipDef.Duty.WALL:
			return ""
		ShipDef.Duty.DYSON:
			return "Tippe auf die Sonne."
		ShipDef.Duty.DIG:
			return "Tippe auf einen grünen Erzbrocken."
		ShipDef.Duty.SHIELD:
			return "Tippe neben einen Planeten."
		ShipDef.Duty.OUTPOST:
			return "Tippe weit draußen auf die Karte."
	return "Tippe irgendwohin."


## Schalter „Auto-Bau“: Anlagen entstehen von selbst.
func _auto_build() -> void:
	var f := view.sim.teams[view.sim.me].foreman
	view.sim.tell(&"option", [view.sim.me, "build", not f.on])
	view.placing = -1
	App.settings.auto_build = f.on
	App.save_settings()
	if f.on:
		toast("Auto-Bau an: Deine Leute bauen Anlagen von selbst. Der Haken auf der Karte sagt, welche", Kit.GREEN, 6.0)
	else:
		toast("Auto-Bau aus: Du setzt jede Anlage selbst", Kit.TEXT, 3.0)
	refresh()


## Haken auf einer Anlage: Diese Sorte darf Auto-Bau bauen oder nicht.
func _check(i: int) -> void:
	var ts := view.sim.teams[view.sim.me]
	var d := ts.towers[i]
	var skip := ts.foreman.skip.keys()
	if skip.has(d.id):
		skip.erase(d.id)
	else:
		skip.append(d.id)
	view.sim.tell(&"option", [view.sim.me, "skip", skip])
	App.settings.auto_skip = skip
	App.save_settings()
	toast("Auto-Bau: %s %s" % [d.title, "nicht mehr" if ts.foreman.skip.has(d.id) else "ist dabei"], Kit.TEXT, 2.0)
	refresh()


## Erklärt, was für den nächsten Rang fehlt.
func _rank_info() -> void:
	var sim := view.sim
	var ts := sim.teams[sim.me]
	if ts.rank >= 5:
		toast("Höchster Rang erreicht, alle Schiffe sind frei", Kit.GOLD, 4.0)
		return
	var fresh := []
	for d in ts.ships:
		if d.rank == ts.rank + 1 and d.lab == 0:
			fresh.append(d.title)
	var need := sim.map.need(ts.rank + 1)
	if ts.flat:
		toast("Rang %d. Neue Schiffe kommen mit der Zeit dazu, eigene Planeten machen es schneller." % ts.rank, Kit.GOLD, 5.0)
		return
	var how := "Halte %d verbundene Planeten, du hast %d." % [need, ts.sectors] if ts.sectors < need else "Läuft, halte deine Planeten."
	toast("Rang %d bringt %s. %s" % [ts.rank + 1, " und ".join(fresh), how], Kit.GOLD, 6.0)


## Schalter „Auto-Sprung“. Aus: Der Spieler setzt jedes Schiff selbst ein.
func _rally() -> void:
	if view.aiming == BattleView.AIM_RALLY:
		view.aiming = -1
	elif view.sim.teams[view.sim.me].auto:
		set_auto(false)
		toast("Auto-Sprung aus: Neue Schiffe warten, bis du sie aufs Schlachtfeld ziehst", Kit.TEXT, 4.0)
	else:
		view.aim_warp(PackedInt32Array())
		view.aiming = BattleView.AIM_RALLY
		toast("Tippe auf die Karte: Dorthin springen fertige Schiffe dann von selbst", Kit.GREEN, 5.0)
	refresh()


func set_auto(on: bool) -> void:
	view.sim.tell(&"option", [view.sim.me, "auto", on])
	App.settings.auto_jump = on
	App.save_settings()


# ------------------------------------------------------------------ Hyperraum

## Welche Schiffe diese Karte setzt: eins vom gewählten Typ oder alle, die warten.
func _gate_list(i: int) -> PackedInt32Array:
	var pool := view.sim.teams[view.sim.me].pool
	if i < pool.size():
		return PackedInt32Array([i]) if pool[i] > 0 else PackedInt32Array()
	var out := PackedInt32Array()
	for k in pool.size():
		for n in pool[k]:
			out.append(k)
	return out


## Verstärkung ist in einen Verband gekommen: sagen, was sie jetzt tut.
func enlisted(squad: int, list: PackedInt32Array) -> void:
	var u := Squads.members(view.sim, squad - 1).back() as Unit
	var job := "stellt sich dazu"
	if u.mission != null:
		job = "macht mit: %s" % Mission.TITLES[u.mission.kind]
	elif u.order == Unit.Order.ATTACK:
		job = "greift mit an"
	elif u.order == Unit.Order.RETREAT:
		job = "zieht sich mit zurück"
	elif u.order == Unit.Order.HOLD:
		job = "hält mit die Position"
	toast("%s kommt in Verband %d und %s" % [view.sim.teams[view.sim.me].ships[list[0]].title if list.size() == 1 else "Verstärkung", squad, job], Squads.TINT[squad - 1], 3.5)


## In welchen Verband Schiffe aus dem Hyperraum gerade kämen, 0: in keinen.
func _gate_squad() -> int:
	return view.enlist if not view.warping.is_empty() else view._only_squad(view.selected())


## Angetippt: Der nächste Tipp auf die Karte setzt das Schiff.
func _gate(i: int) -> void:
	var list := _gate_list(i)
	if view.warping == list:
		list = PackedInt32Array()
	view.aim_warp(list)
	if not list.is_empty():
		toast("Tippe auf die Karte: Genau dort kommt %s aus dem Hyperraum" % (view.sim.teams[view.sim.me].ships[i].title if i < gates.size() else "die ganze Verstärkung"), Kit.ICE, 4.0)
	refresh()


## Von der Leiste direkt aufs Schlachtfeld ziehen.
func _gate_pull(p: Vector2, phase: UiButton.Pull, i: int) -> void:
	_pull(phase, p, func() -> void: view.input.pull_warp(_gate_list(i), p))
	if phase != UiButton.Pull.MOVE:
		view.aim_warp(PackedInt32Array())
		refresh()


## Verband auf die Karte ziehen: Dorthin fliegt er.
func _squad_pull(p: Vector2, phase: UiButton.Pull, i: int) -> void:
	_pull(phase, p, func() -> void: view.input.pull_order(Squads.members(view.sim, i), BattleInput.Aim.MOVE, p))


func _pull(phase: UiButton.Pull, p: Vector2, move: Callable) -> void:
	match phase:
		UiButton.Pull.MOVE:
			move.call()
		UiButton.Pull.DROP:
			view.input.drop(p)
		UiButton.Pull.STOP:
			view.input.cancel()


## Neu fertig: Beim ersten Mal erklären, was zu tun ist.
func ready_ship(i: int) -> void:
	if view.sim.teams[view.sim.me].auto:
		return
	var d := view.sim.teams[view.sim.me].ships[i]
	toast("%s wartet im Hyperraum: Zieh die Karte aufs Schlachtfeld" % d.title, Kit.ICE, 3.0)


## Wartende Schiffe zwischen from und to. Reicht der Platz nicht für alle Sorten, bleibt „Alle“.
func _arrange_gates(from: float, to: float, y: float) -> void:
	var pool := view.sim.teams[view.sim.me].pool
	var n := view.sim.teams[view.sim.me].waiting()
	var shown: Array[UiButton] = []
	for i in gates.size():
		if pool[i] > 0:
			shown.append(gates[i])
	if n > 1:
		shown.append(gate_all)
	if shown.size() > 1 and GATE_LEAD + shown.size() * 50.0 > to - from:
		shown = [gate_all]
	for b: UiButton in gates + [gate_all]:
		b.visible = shown.has(b)
	gate_box.visible = n > 0
	if n == 0:
		if not view.warping.is_empty():
			view.aim_warp(PackedInt32Array())
		return
	var w := minf(72.0, (to - from - GATE_LEAD) / shown.size() - 4.0)
	_place(gate_box, Rect2(from, y, GATE_LEAD + shown.size() * (w + 4.0), SLIM))
	for i in shown.size():
		_place(shown[i], Rect2(from + GATE_LEAD + i * (w + 4.0), y + 2, w, SLIM - 4))


## Glas hinter den wartenden Schiffen. Vorn steht, wohin sie kommen: eine Zahl heißt in diesen Verband.
func _draw_gate_box() -> void:
	var g := _gate_squad()
	var tone := Squads.TINT[g - 1] if g > 0 else Kit.ICE
	Kit.glass(gate_box, Rect2(Vector2.ZERO, gate_box.size), tone)
	var c := Vector2(GATE_LEAD * 0.5 + 1.0, SLIM * 0.5)
	if g > 0:
		Kit.badge(gate_box, c, str(g), tone, 17)
		return
	var on := fmod(view.clock * 2.2, 3.0)
	for i in 3:   # drei Winkel laufen ins Bild: der Sprung
		var x := c.x - 9.0 + i * 7.0
		var a := 0.35 + 0.65 * clampf(1.0 - absf(on - i), 0.0, 1.0)
		gate_box.draw_polyline(PackedVector2Array([Vector2(x - 3, c.y - 8), Vector2(x + 4, c.y), Vector2(x - 3, c.y + 8)]), Color(tone, a), 2.4, true)


func _paint_gate(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[view.sim.me]
	var on := view.warping.size() == 1 and view.warping[0] == i
	var glow := 0.5 + 0.5 * sin(view.clock * 4.0)
	Kit.key(b, r, down, on, Kit.ICE)
	_ship_icon(b, ts.ships[i], r.size * 0.5 + Vector2(0, 1), r.size.x - 6, 32, Color(0.86, 0.94, 1.0, 0.72 + 0.28 * glow))
	if ts.pool[i] > 1:
		Kit.badge(b, Vector2(r.size.x - 9, 9), str(ts.pool[i]), Kit.ICE, 13)


func _paint_gate_all(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, view.warping.size() > 1, Kit.AMBER)
	Kit.text(b, "Alle", Vector2(r.size.x * 0.5, 18), 14, Kit.TEXT, 1, Kit.BOLD)
	Kit.text(b, str(view.sim.teams[view.sim.me].waiting()), Vector2(r.size.x * 0.5, 34), 15, Kit.AMBER, 1, Kit.BOLD)


func _card(i: int) -> void:
	view.drop_selection()
	var sim := view.sim
	var d := sim.teams[sim.me].ships[i]
	if sim.tell(&"build", [sim.me, i]):
		Sfx.buzz(12)
		for k in 9 if Desk.on and Input.is_key_pressed(KEY_SHIFT) and not d.mega else 0:   # gleich zehn
			if not sim.tell(&"build", [sim.me, i]):
				break
	else:
		var ts := sim.teams[sim.me]
		var lock := ts.ship_lock(d)
		if lock.begins_with("Labor") or lock == "Megawerft":
			toast("%s braucht %s. Das baust du unter „Ausbau“" % [d.title, "die Megawerft" if d.mega else "das " + lock.replace("Labor ", "Labor auf Stufe ")], Kit.GOLD, 4.0)
		elif d.mega and sim.megas(sim.me) > 0:
			toast("Du hast schon ein Megaschiff. Mehr als eines gibt es nicht", Kit.GOLD, 3.5)
		elif lock != "":
			toast("%s braucht Rang %d: Halte %d verbundene Planeten" % [d.title, d.rank, sim.map.need(d.rank)], Kit.GOLD, 4.0)
		elif ts.ore < d.cost:
			toast("Zu wenig Erz für %s" % d.title)
		elif ts.queue.size() >= ts.queue_max():
			toast("Bauliste ist voll")
		else:
			toast("Flottenlimit erreicht" + ("" if ts.wide else ": Kommando ausbauen"))
		Sfx.play("deny", 0.6)
	refresh()


## Lange drücken: laufenden Auftrag abbrechen, sonst Details zeigen.
func _card_held(i: int) -> void:
	if view.sim.tell(&"cancel_build", [view.sim.me, i]):
		toast("%s abgebrochen, Erz erstattet" % view.sim.teams[view.sim.me].ships[i].title)
		refresh()
		return
	info_ship = view.sim.teams[view.sim.me].ships[i]
	info_unit = null
	info_t = 6.0
	info.queue_redraw()


func show_unit(u: Unit) -> void:
	info_unit = u
	info_ship = u.def
	info_t = 4.0
	info.queue_redraw()


func _chip(i: int) -> void:
	var list: Array[Unit] = []
	for u in view.sim.warships(view.sim.me):
		if i == 0 or u.def.tier == i - 1:
			list.append(u)
	var same := list.size() > 0 and list.size() == view.selected().size() and list[0].selected
	view.select([] as Array[Unit] if same else list)


## Vorhandene Verbände nebeneinander, dahinter die Taste für einen neuen.
func _arrange_squads() -> void:
	var x := _m.x
	for i in Squads.MAX:
		var b := squads[i]
		b.visible = view.squads.infos[i].n > 0
		if b.visible:
			_place(b, Rect2(x, _m.y, _squad_w, 56))
			x += _squad_w + 5
	squad_new.visible = Squads.free_for(view.sim, view.selected()) >= 0
	if squad_new.visible:
		_place(squad_new, Rect2(x, _m.y, _squad_w, 56))


## Tippen wählt den Verband, zweimal kurz springt zu ihm, später nochmal hebt die Auswahl auf.
func _squad(i: int) -> void:
	var f := view.squads.infos[i]
	var now := Time.get_ticks_msec()
	var twice := _squad_last == i and now - _squad_at < 450
	_squad_last = i
	_squad_at = now
	if twice:
		view.glide(f.pos, maxf(view.zoom, 0.45))
		view.pick_squad(i)
	elif f.picked == f.n and view.selected().size() == f.n:
		view.select([] as Array[Unit])
	else:
		view.pick_squad(i)


func _squad_new() -> void:
	var i := view.form_squad()
	if i < 0:
		return
	Sfx.buzz(20)
	toast("Verband %d steht: %d Schiffe. Tippe oben links auf die %d, um ihn zu wählen" % [i + 1, view.squads.infos[i].n, i + 1], Squads.TINT[i], 3.5)
	refresh()


## Strg und Zahl: Die Auswahl wird genau dieser Verband.
func set_squad(i: int) -> void:
	var list := view.selected()
	if list.is_empty():
		return
	view.sim.tell(&"enlist", [Squads.members(view.sim, i), -1])
	view.forms[i + 1] = view.form_of(list)
	view.sim.tell(&"enlist", [list, i])
	view.squads.scan(view.sim)
	Sfx.play("click", 0.5, 1.2)
	toast("Verband %d: %d %s" % [i + 1, list.size(), "Schiff" if list.size() == 1 else "Schiffe"], Squads.TINT[i], 2.0)
	refresh()


func _squad_ripe(i: int) -> void:
	var n := view.selected().filter(func(u: Unit) -> bool: return u.group != i + 1).size()
	toast("Loslassen: %s. Ziehen: losschicken" % ("Verband %d auflösen" % (i + 1) if n == 0 else "%d %s in Verband %d aufnehmen" % [n, "Schiff" if n == 1 else "Schiffe", i + 1]), Squads.TINT[i], 2.0)


## Lange drücken: Ausgewählte Schiffe kommen dazu. Gibt es keine anderen, löst er sich auf.
func _squad_held(i: int) -> void:
	var list := view.selected().filter(func(u: Unit) -> bool: return u.group != i + 1)
	if list.is_empty():
		var old := Squads.members(view.sim, i)
		view.sim.tell(&"enlist", [old, -1])
		view.select(old)
		toast("Verband %d aufgelöst" % (i + 1), Kit.GOLD)
	else:
		view.sim.tell(&"enlist", [list, i])
		view.pick_squad(i)
		toast("%d %s zu Verband %d" % [list.size(), "Schiff kommt" if list.size() == 1 else "Schiffe kommen", i + 1], Squads.TINT[i])
	view.squads.scan(view.sim)
	refresh()


## Lange drücken: nur die, die gerade im Bild sind.
func _chip_held(i: int) -> void:
	var seen := view._view_rect
	var list: Array[Unit] = view.sim.warships(view.sim.me).filter(func(u: Unit) -> bool: return (i == 0 or u.def.tier == i - 1) and seen.has_point(u.pos))
	view.select(list)
	toast("%d %s im Bild ausgewählt" % [list.size(), "Schiff" if list.size() == 1 else "Schiffe"], Kit.GREEN, 2.0)


## Auswahl der Formation über den Knöpfen rechts unten.
func _pick_formation(i: int) -> void:
	view.set_formation(i as Formation.Type)
	form_box.visible = false
	var squad := view._only_squad(view.selected())
	toast("%s%s. %s" % ["Verband %d: " % squad if squad > 0 else "", Formation.TITLES[i], Formation.HINTS[i]], Squads.TINT[squad - 1] if squad > 0 else Kit.ICE, 3.0)
	Sfx.buzz(15)
	refresh()


## Schalter für das Einspringen von selbst.
func _paint_auto(b: UiButton, r: Rect2, down: bool) -> void:
	var on := view.sim.teams[view.sim.me].auto
	var pick := view.aiming == BattleView.AIM_RALLY
	Kit.key(b, r, down, pick, Kit.AMBER if pick else Kit.LINE)
	if pick:
		Kit.icon(b, Atlas.IC_FLAG, Vector2(24, r.size.y * 0.5), 26, Kit.AMBER)
		Kit.text(b, "Ort antippen", Vector2(46, r.size.y * 0.5 + 6), 17, Kit.AMBER, 0, Kit.BOLD)
		return
	Kit.toggle(b, Vector2(33, r.size.y * 0.5), on, 0.92)
	Kit.text(b, "Auto-Sprung", Vector2(65, r.size.y * 0.5 + 6), 16, Kit.TEXT if on else Kit.DIM, 0, Kit.BOLD)


func _paint_auto_build(b: UiButton, r: Rect2, down: bool) -> void:
	var on := view.sim.teams[view.sim.me].foreman.on
	Kit.key(b, r, down, false, Kit.LINE)
	Kit.toggle(b, Vector2(33, r.size.y * 0.5), on, 0.92)
	Kit.text(b, "Auto-Bau", Vector2(65, r.size.y * 0.5 + 6), 16, Kit.TEXT if on else Kit.DIM, 0, Kit.BOLD)


func _paint_check(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[view.sim.me]
	var on := not ts.foreman.skip.has(ts.towers[i].id)
	var q := Rect2(8, r.size.y - 32, 24, 24)
	b.draw_rect(q.grow(2), Color(0.01, 0.04, 0.08, 0.85))
	b.draw_rect(q, Color(Kit.GREEN, 0.22 if on else 0.0).lightened(0.2 if down else 0.0))
	b.draw_rect(q, Kit.GREEN if on else Kit.DIM, false, 2.0)
	if on:
		b.draw_polyline(PackedVector2Array([q.position + Vector2(5, 12), q.position + Vector2(10, 18), q.position + Vector2(19, 6)]), Kit.GREEN, 3.4, true)


func _paint_form_btn(b: UiButton, r: Rect2, down: bool) -> void:
	var f := view.form_of(view.selected())
	Kit.key(b, r, down, form_box.visible, Kit.ICE)
	Kit.formation(b, f, Vector2(23, r.size.y * 0.5), 26.0, Kit.ICE)
	Kit.text(b, Formation.TITLES[f], Vector2(43, r.size.y * 0.5 + 6), 16, Kit.TEXT, 0, Kit.BOLD)
	_caret(b, r, form_box.visible)


func _paint_job_btn(b: UiButton, r: Rect2, down: bool) -> void:
	var aim := view.aiming - BattleView.AIM_MISSION
	var pick := aim >= 0 and aim < MISSIONS.size()
	var job := _job()
	var i := aim if pick else maxi(job, 0)
	Kit.key(b, r, down, pick or job_box.visible or job >= 0, Kit.AMBER if pick else (Kit.GREEN if job >= 0 else Kit.ICE))
	Kit.mission(b, i, Vector2(23, r.size.y * 0.5), 26.0, Kit.AMBER if pick else (Kit.GREEN if job >= 0 else Kit.ICE))
	Kit.text(b, MISSIONS[i] if pick or job >= 0 else "Aufträge", Vector2(43, r.size.y * 0.5 + 6), 16, Kit.TEXT, 0, Kit.BOLD)
	if not pick and job < 0:
		_caret(b, r, job_box.visible)


## Dauerauftrag, den alle gewählten Schiffe gerade ausführen, oder -1.
func _job() -> int:
	var sel := view.selected()
	if sel.is_empty() or sel[0].mission == null:
		return -1
	var kind := sel[0].mission.kind
	return kind if sel.all(func(u: Unit) -> bool: return u.mission != null and u.mission.kind == kind) else -1


func _caret(b: UiButton, r: Rect2, open: bool) -> void:
	var c := Vector2(r.size.x - 13, r.size.y * 0.5)
	var h := 3.0 if open else -3.0
	b.draw_polyline(PackedVector2Array([c + Vector2(-5, -h), c + Vector2(0, h), c + Vector2(5, -h)]), Kit.DIM, 2.0, true)


func _paint_form(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var on := view.form_of(view.selected()) == i
	Kit.key(b, r, down, on, Kit.ICE if on else Kit.LINE)
	Kit.formation(b, i, Vector2(r.size.x * 0.5, r.size.y * 0.40), 38.0, Color.WHITE if on else Kit.ICE)
	Kit.text(b, Formation.TITLES[i], Vector2(r.size.x * 0.5, r.size.y - 9), 15, Kit.TEXT, 1, Kit.BOLD)


func toggle_upgrades() -> void:
	_show_tray(Tray.SHIPS if tray == Tray.UPGRADES and not picked else Tray.UPGRADES)


func _upgrade(i: int) -> void:
	view.drop_selection()
	var ts := view.sim.teams[view.sim.me]
	if view.sim.tell(&"upgrade", [view.sim.me, i]):
		Sfx.buzz(20)
	elif not view.sim.based(view.sim.me):
		toast("Ausbauen geht erst, wenn deine Werft steht", Kit.GOLD, 4.0)
		Sfx.play("deny", 0.6)
	elif ts.upgrade_cost(i) == 0:
		toast("Höchste Stufe erreicht")
	elif ts.upgrade_lock(i) != "":
		var lock := ts.upgrade_lock(i)
		toast("%s braucht %s" % [Catalog.UPGRADES[i].title, "Rang %s: Halte mehr verbundene Planeten" % lock.right(1) if lock.begins_with("Rang") else "zuerst das Labor auf Stufe %s" % lock.right(1)], Kit.GOLD, 4.0)
		Sfx.play("deny", 0.6)
	elif ts.up_left[i] > 0:
		toast("Ausbau läuft schon")
	else:
		toast("Zu wenig Erz")
		Sfx.play("deny", 0.6)
	refresh()


func pause() -> void:
	if pause_box != null or view.over:
		return
	if view.link != null:
		var out := ["Aufgeben", Kit.RED, func() -> void:
			_resume()
			view.give_up()]
		var keys := [["Weiter", Kit.AMBER, _resume], ["Optionen", Kit.LINE, _options], ["Spiel für alle beenden" if view.link.host else "Verlassen", Kit.LINE, _leave]]
		if view.sim.teams[view.sim.me].alive:
			keys.append(out)
		pause_box = Dialog.make("Multiplayer", "Das Gefecht läuft weiter, solange dieses Fenster offen ist.", keys)
		add_child(pause_box)
		return
	view.running = false
	pause_box = Dialog.make("Pause", view.cfg.get("title", ""), [
		["Weiter", Kit.AMBER, _resume],
		["Optionen", Kit.LINE, _options],
		["Zum Menü (Gefecht bleibt eingefroren)", Kit.LINE, _park],
		["Aufgeben", Kit.RED, func() -> void:
			_resume()
			view.give_up()],
	])
	add_child(pause_box)


func _leave() -> void:
	_resume()
	view.left.emit()


func _park() -> void:
	view.freeze(true)
	view.parked.emit()


## Eis über allem: Das Bild steht, ein Tipp und es geht genau hier weiter.
func freeze() -> void:
	if view.over or view.link != null:
		return
	view.cinema.stop()
	view.running = false
	if pause_box != null:
		if ice:
			return
		_options_done()
		pause_box.queue_free()
	ice = true
	pause_box = Control.new()
	pause_box.size = room()
	pause_box.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_box.draw.connect(_paint_ice.bind(pause_box))
	pause_box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed:
			_resume()
			view.thaw())
	var menu := UiButton.new("Zum Menü", -1, _park)
	menu.accent = Kit.LINE
	var s := room()
	menu.position = Vector2(s.x * 0.5 - 90, s.y * 0.5 + 30)
	menu.size = Vector2(180, 54)
	pause_box.add_child(menu)
	add_child(pause_box)


func _paint_ice(c: Control) -> void:
	var s := c.size
	c.draw_rect(Rect2(-20, -20, s.x + 40, s.y + 40), Color(0.08, 0.20, 0.30, 0.34))
	for i in 12:   # Raureif an den Rändern
		var w := 9.0
		var col := Color(0.75, 0.93, 1.0, 0.20 * pow(1.0 - i / 12.0, 1.6))
		c.draw_rect(Rect2(i * w, i * w, s.x - i * w * 2.0, s.y - i * w * 2.0), col, false, w)
	var r := Rect2(s.x * 0.5 - 270, s.y * 0.5 - 104, 540, 208)
	Kit.glass(c, r, Kit.ICE)
	Kit.text(c, "EINGEFROREN", Vector2(s.x * 0.5, r.position.y + 72), 56, Color(0.86, 0.96, 1.0), 1, Kit.TITLE)
	Kit.text(c, "Tippe, und es geht genau hier weiter", Vector2(s.x * 0.5, r.position.y + 106), 20, Kit.TEXT, 1)


## Alle Einstellungen aus dem Hauptmenü, das Pausenfenster wartet dahinter.
func _options() -> void:
	if options != null:
		return
	pause_box.hide()
	options = Menu.options(_options_done)
	add_child(options)


func _options_done() -> void:
	if options == null:
		return
	options.queue_free()
	options = null
	if pause_box != null:
		pause_box.show()
	view.apply_settings()
	cheat_btn.visible = App.settings.cheats and view.link == null
	cheats.visible = cheats.visible and cheat_btn.visible
	_layout()
	refresh()


func _resume() -> void:
	_options_done()
	if pause_box != null:
		pause_box.queue_free()
		pause_box = null
	ice = false
	view.running = true


func _notification(what: int) -> void:
	# Während einer Benachrichtigung nimmt der Baum keine neuen Knoten an, darum aufgeschoben.
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back.call_deferred()
		NOTIFICATION_APPLICATION_PAUSED:   # App verlassen: Android darf sie ab jetzt jederzeit beenden
			view.freeze()
			freeze.call_deferred()
		NOTIFICATION_WM_CLOSE_REQUEST:   # Fenster geschlossen: Beim nächsten Start geht es hier weiter
			if not view.over:
				view.freeze()
		NOTIFICATION_APPLICATION_FOCUS_OUT:   # etwa die Benachrichtigungen heruntergezogen
			if view.link != null:
				pass   # Die anderen spielen weiter.
			elif OS.has_feature("mobile"):
				view.running = false
				freeze.call_deferred()
			elif Desk.on and not view.over and pause_box == null and not view.cinema.on:
				view.halt = true


## Zurück-Taste oder Zurück-Geste: erst das Angefangene abbrechen, dann Pause.
func _back() -> void:
	if view.cinema.on:
		view.cinema.stop()
	elif options != null:
		_options_done()
	elif pause_box != null:
		_resume()
	elif view.input.cancel():
		view.aim_warp(PackedInt32Array())
	elif not view.warping.is_empty() or view.placing >= 0 or view.aiming >= 0 or view.box_mode:
		view.aim_warp(PackedInt32Array())
		view.box_mode = false
	elif form_box.visible or job_box.visible:
		form_box.visible = false
		job_box.visible = false
	elif cheats.visible:
		cheats.visible = false
	elif card.visible:
		card.visible = false
	elif tray == Tray.UPGRADES and not picked:
		toggle_upgrades()
	elif tray == Tray.TOWERS and not picked:
		toggle_towers()
	else:
		pause()
		return
	refresh()


# ------------------------------------------------------------------ Zeichnen

func _paint_mission(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var on := view.aiming == BattleView.AIM_MISSION + i or view.input.aim == BattleInput.Aim.BLOCK + i
	var busy := _job() == i
	Kit.key(b, r, down, on or busy, Kit.AMBER if on else (Kit.GREEN if busy else Kit.LINE))
	Kit.mission(b, i, Vector2(r.size.x * 0.5, r.size.y * 0.40), 38.0, Kit.AMBER if on else (Kit.GREEN if busy else Kit.ICE))
	Kit.text(b, MISSIONS[i], Vector2(r.size.x * 0.5, r.size.y - 9), 15, Kit.TEXT, 1, Kit.BOLD)


## Der Rand oben und unten ist etwas dunkler, damit Schrift über hellen Planeten lesbar bleibt.
func _draw_shade() -> void:
	var s := shade.size
	for e: Array in [[0.0, 74.0, 0.50, 0.0], [s.y - 190.0, s.y, 0.0, 0.62]]:
		shade.draw_polygon(PackedVector2Array([Vector2(0, e[0]), Vector2(s.x, e[0]), Vector2(s.x, e[1]), Vector2(0, e[1])]),
			PackedColorArray([Color(0, 0.01, 0.02, e[2]), Color(0, 0.01, 0.02, e[2]), Color(0, 0.01, 0.02, e[3]), Color(0, 0.01, 0.02, e[3])]))


## Erz und Flotte, das Glas reicht bis unter Planeten und Rang.
func _draw_res() -> void:
	var ts := view.sim.teams[view.sim.me]
	Kit.glass(res, Rect2(0, 0, BAR_W, res.size.y), Kit.ICE)
	Kit.icon(res, Atlas.IC_ORE, Vector2(25, 22), 27)
	Kit.text(res, Kit.num(ts.ore), Vector2(44, 31), 25, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(res, "+%d/s" % roundi(ts.income), Vector2(167, 30), 17, Kit.GREEN, 2, Kit.BOLD)
	Kit.icon(res, Atlas.IC_CAP, Vector2(203, 22), 24, Kit.ICE)
	var used := view.sim.supply(view.sim.me)
	var full := "%d/%d" % [used, ts.supply_max] if ts.supply_max < TeamState.NO_LIMIT else str(used)
	var big := 22
	while big > 14 and Kit.text_w(full, big, Kit.BOLD) > 74.0:   # „2500/2500“ ist breiter als „46/82“
		big -= 1
	Kit.text(res, full, Vector2(220, 30), big, Kit.GOLD if used >= ts.supply_max - 2 else Kit.TEXT, 0, Kit.BOLD)
	for x: float in [180.0, 298.0]:
		res.draw_rect(Rect2(x, 10, 1, 24), Color(1, 1, 1, 0.16))
	if view.sim.camp != null and view.sim.camp.base == null and not dive_btn.visible:
		var job := view.sim.camp.task()
		var bar := Rect2(0, 50, BAR_W, 34)
		Kit.glass(res, bar, Kit.GOLD)
		Kit.text(res, job[0], Vector2(14, 74), 18, Kit.GOLD, 0, Kit.BOLD)
		Kit.text(res, job[1], Vector2(24 + Kit.text_w(job[0], 18, Kit.BOLD), 74), 16, Kit.TEXT, 0, Kit.FONT, BAR_W - 40 - Kit.text_w(job[0], 18, Kit.BOLD))
		if job[2] >= 0.0:
			res.draw_rect(Rect2(8, 80, (BAR_W - 16) * float(job[2]), 3), Kit.GOLD)
	if view.sim.swarm != null:
		_draw_siege(view.sim.swarm)
	if view.sim.domination:   # Punkte der Vorherrschaft: wer leer ist, verliert
		var n := view.sim.sides
		var w := (BAR_W + 8.0) / n - 8.0
		for s in n:
			var f := view.sim.tickets[s] / BattleSim.TICKETS
			var x := s * (w + 8.0)
			var right := s == 0 and n == 2   # Zu zweit treffen sich die Balken in der Mitte.
			var col := Kit.TEAM[view.sim.teams.find_custom(func(o: TeamState) -> bool: return o.side == s)]
			res.draw_rect(Rect2(x - 1, 51, w + 2, 15), Color(0, 0.01, 0.02, 0.75))
			res.draw_rect(Rect2(x + w * (1.0 - f) if right else x, 52, w * f, 13), Color(col.darkened(0.18), 0.9))
			res.draw_rect(Rect2(x + w * (1.0 - f) if right else x, 52, w * f, 2), Color(1, 1, 1, 0.35))
			Kit.text(res, str(ceili(view.sim.tickets[s])), Vector2(x + w - 6 if right else x + 6, 63), 13, Color.WHITE, 2 if right else 0, Kit.BOLD)


## Knopf nach unten: Dort warten die Truppen. Der Balken zeigt, wem der Himmel über ihnen gehört.
func _paint_dive(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, true, Kit.AMBER)
	var c := -1
	for w in view.worlds():
		if w.name == view.front:
			c = w.cell
	if c < 0:
		return
	var s: float = view.sky(c)[0]
	var col := sky_col(s)
	Kit.text(b, "Zum Boden: %s" % view.front, Vector2(14, 25), 19, Kit.TEXT, 0, Kit.BOLD, r.size.x - 200)
	Kit.text(b, "Lufthoheit %d %%" % roundi(s * 100.0), Vector2(r.size.x - 14, 21), 16, col, 2, Kit.BOLD)
	Kit.meter(b, Rect2(r.size.x - 132, 27, 118, 5), s, col)


static func sky_col(s: float) -> Color:
	return Kit.GREEN if s >= BattleView.SKY_NEED else Kit.GOLD if s >= 0.4 else Kit.RED


## Verteidigung: Welle, Zeit bis zur nächsten und wie viele Planeten noch fallen dürfen.
func _draw_siege(w: Swarm) -> void:
	var r := Rect2(0, 50, BAR_W, 34)
	if w is Purge:
		var job: Array = w.task(view.sim)
		var done: bool = w.base != null
		var tone: Color = Kit.TEAM[Swarm.TEAM] if done else Kit.GOLD
		Kit.glass(res, r, tone)
		Kit.text(res, job[0], Vector2(14, r.position.y + 24.0), 18, tone, 0, Kit.BOLD)
		Kit.text(res, job[1], Vector2(24 + Kit.text_w(job[0], 18, Kit.BOLD), r.position.y + 24.0), 17, Kit.TEXT)
		if job[2] >= 0.0:
			Kit.meter(res, Rect2(BAR_W - 118, r.position.y + 15, 104, 6), job[2], Kit.GOLD)
		return
	var hot := w.over() or w.wait < 12.0
	var home := w as Siege
	Kit.glass(res, r, Kit.RED if hot else Kit.TEAM[Swarm.TEAM])
	var y := r.position.y + 24.0
	var acid: Color = Kit.TEAM[Swarm.TEAM]
	var head := "Aufrüsten" if w.wave == 0 else ("Welle %d/%d" % [w.wave, w.waves] if w.waves > 0 else "Welle %d" % w.wave)
	Kit.text(res, head, Vector2(14, y), 18, acid, 0, Kit.BOLD)
	var next := "Letzte Welle, halte durch!" if w.over() else ("%s in %s" % ["Asteroiden" if w.storm and w.warned() else ("der Schwarm kommt" if w.wave == 0 else "nächste"), Kit.clock(ceilf(w.wait))])
	Kit.text(res, next, Vector2(122, y), 17, Kit.RED if hot and fmod(view.clock, 0.8) < 0.5 else Kit.TEXT)
	# Ein Planet je erlaubtem Verlust: heil, gerade befallen oder gefressen
	if home != null:
		var pain := home.gnawed and fmod(view.clock, 0.6) < 0.3
		Kit.icon(res, Atlas.IC_PLANET, Vector2(BAR_W - 150, r.position.y + 17), 21, Kit.RED if pain else Kit.ICE)
		Kit.meter(res, Rect2(BAR_W - 134, r.position.y + 14, 70, 6), home.life, Kit.RED if pain else Kit.health(home.life))
		Kit.text(res, "%d %%" % ceili(home.life * 100.0), Vector2(BAR_W - 14, y), 17, Kit.RED if pain else Kit.TEXT, 2, Kit.BOLD)
		return
	var sick := w.infested(view.sim)
	for i in Swarm.LOST:
		var c := Vector2(BAR_W - 20 - (Swarm.LOST - 1 - i) * 23.0, r.position.y + 17.0)
		if i < w.eaten:
			res.draw_circle(c, 7.5, Color(Kit.RED, 0.30))
			for q: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
				res.draw_line(c - q * 5.0, c + q * 5.0, Kit.RED, 2.5, true)
		elif i < w.eaten + sick:
			res.draw_circle(c, 7.5, Color(acid, 0.45 + 0.4 * sin(view.clock * 6.0)))
		else:
			res.draw_circle(c, 7.5, Color(Kit.ICE, 0.22))
			res.draw_arc(c, 7.5, 0, TAU, 20, Color(Kit.ICE, 0.75), 1.5, true)


func _draw_note() -> void:
	if msg_t <= 0.0:
		return
	var a := minf(1.0, msg_t * 3.0)
	var rows := PackedStringArray([msg])
	if Kit.text_w(msg, 18) > 620.0:   # in der Mitte umbrechen
		var cut := -1
		for i in msg.length():
			if msg[i] == " " and (cut < 0 or absi(i - msg.length() / 2) < absi(cut - msg.length() / 2)):
				cut = i
		rows = PackedStringArray([msg.left(cut), msg.substr(cut + 1)])
	var w := 0.0
	for s in rows:
		w = maxf(w, Kit.text_w(s, 18))
	var c := note.size.x * 0.5
	Kit.glass(note, Rect2(c - w * 0.5 - 18, 0, w + 36, 13 + 22 * rows.size()), Color(msg_col, a), a)
	for i in rows.size():
		Kit.text(note, rows[i], Vector2(c, 24 + 22 * i), 18, Color(msg_col.lerp(Kit.TEXT, 0.45), a), 1)


## Schiffsbild so groß, dass Klassen unterscheidbar bleiben und in die Karte passen.
func _ship_icon(b: Control, d: ShipDef, c: Vector2, w: float, h: float, tint: Color, skin := 0) -> void:
	var want := w * lerpf(0.46, 0.95, clampf(sqrt(d.length / 290.0), 0.0, 1.0))
	Portraits.draw(b, d.sprite, c, want, h * 1.12, tint, skin)


func _paint_card(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[view.sim.me]
	var d := ts.ships[i]
	var open := ts.rank >= d.rank
	var ok := view.sim.can_build(view.sim.me, i)
	Kit.key(b, r, down, false, Kit.ICE, not ok)
	var tint := Color.WHITE if ok else (Color(0.66, 0.72, 0.78, 0.85) if open else Color(0.46, 0.53, 0.60, 0.5))
	_ship_icon(b, d, Vector2(r.size.x * 0.5, 43), r.size.x - 6, 46, tint)
	Kit.text(b, _short(d.title, r.size.x, 15, 14.0, Kit.BOLD), Vector2(9, 18), 15, Color(Kit.TEXT, 1.0 if ok else (0.75 if open else 0.45)), 0, Kit.BOLD)
	if not open:
		Kit.icon(b, Atlas.IC_LOCK, Vector2(16, r.size.y - 14), 15, Kit.GOLD)
		Kit.text(b, "Rang %d" % d.rank, Vector2(27, r.size.y - 9), 15, Kit.GOLD, 0, Kit.BOLD)
		return
	Kit.price(b, Vector2(r.size.x - 12, r.size.y - 9), d.cost, 18, ts.ore >= d.cost)
	var n := 0
	var best := 0.0
	for j in ts.queue:
		if j.ship == i:
			n += 1
			best = maxf(best, j.t / j.total)
	if n > 0:
		Kit.meter(b, Rect2(9, r.size.y - 13, r.size.x - 68, 4), best, Kit.GREEN)
		Kit.badge(b, Vector2(r.size.x - 14, 34), str(n), Kit.GREEN, 15)


## Forschungsschiff: breite Karte mit Bild, was es kann und was noch fehlt.
func _paint_special(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[view.sim.me]
	var d := ts.ships[i]
	var lock := ts.ship_lock(d)
	var have := d.mega and view.sim.megas(view.sim.me) > 0
	var ok := view.sim.can_build(view.sim.me, i)
	var tone := Kit.AMBER if d.mega else Kit.ICE
	Kit.key(b, r, down, false, tone, not ok)
	var pw := minf(r.size.x * 0.40, 140.0)
	_ship_icon(b, d, Vector2(8 + pw * 0.5, 45), pw / (0.95 if d.mega else 0.82), 70, Color.WHITE if ok else (Color(0.72, 0.78, 0.84, 0.9) if lock == "" else Color(0.50, 0.57, 0.64, 0.65)))
	var x := pw + 16.0
	Kit.text(b, _short(d.title, r.size.x - x, 18, 14.0, Kit.BOLD), Vector2(x, 21), 18, Kit.AMBER if d.mega else Kit.TEXT, 0, Kit.BOLD)
	Kit.paragraph(b, ["lähmt alle Gegner ringsum", "schießt am weitesten", "nur eines je Seite", "macht aus alten Stationen eine Werft"][i - Catalog.PLAIN], Rect2(x, 24, r.size.x - x - 8, 36), 14)
	var n := 0
	var best := 0.0
	for j in ts.queue:
		if j.ship == i:
			n += 1
			best = maxf(best, j.t / j.total)
	if lock != "":
		Kit.icon(b, Atlas.IC_LOCK, Vector2(x + 7, r.size.y - 14), 15, Kit.GOLD)
		Kit.text(b, lock, Vector2(x + 18, r.size.y - 9), 15, Kit.GOLD, 0, Kit.BOLD)
	elif n > 0:
		Kit.meter(b, Rect2(x, r.size.y - 14, r.size.x - x - 26, 5), best, Kit.GREEN)
		if n > 1:
			Kit.badge(b, Vector2(r.size.x - 14, 34), str(n), Kit.GREEN, 15)
	elif have:
		Kit.text(b, "im Einsatz", Vector2(r.size.x - 14, r.size.y - 9), 15, Kit.GREEN, 2, Kit.BOLD)
	else:
		Kit.price(b, Vector2(r.size.x - 12, r.size.y - 9), d.cost, 18, ts.ore >= d.cost)


func _paint_tower(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[view.sim.me]
	var d := ts.towers[i]
	var ok := ts.ore >= d.cost
	var on := view.placing == i
	Kit.key(b, r, down, on, Kit.AMBER if on else Kit.ICE, not ok)
	Portraits.draw(b, d.sprite, Vector2(37, 51), 62, 56, Color.WHITE if ok else Color(0.6, 0.67, 0.74, 0.7))
	Kit.text(b, _short(d.title, r.size.x, 16, 14.0, Kit.BOLD), Vector2(10, 19), 16, Kit.TEXT if ok else Color(Kit.TEXT, 0.7), 0, Kit.BOLD)
	_fit(b, ["gegen Jäger", "gegen Kreuzer", "sehr weit", "sperrt Planeten" if not ts.flat else "schirmt ab", "Falle", "+4 Erz/s", "Linie ziehen", "%d von %d" % [_panels(), Siege.PANELS], "Handelsweg"][i], Vector2(70, 42), 14, r.size.x - 76, Kit.DIM)
	Kit.price(b, Vector2(r.size.x - 12, r.size.y - 9), d.cost, 18, ok)


## Segmente der Dyson-Sphäre, fertig oder im Bau.
func _panels() -> int:
	var n := 0
	for u: Unit in view.sim.team_units[view.sim.me]:
		n += 1 if u.def.duty == ShipDef.Duty.DYSON else 0
	return n


## Eroberte Planeten und Fortschritt zum nächsten Rang.
func _draw_rank() -> void:
	var sim := view.sim
	var ts := sim.teams[sim.me]
	Kit.icon(rank_box, Atlas.IC_PLANET, Vector2(24, 22), 23, Kit.ICE)
	var x := 92.0
	if ts.rank >= 5:
		Kit.text(rank_box, str(ts.sectors), Vector2(42, 30), 22, Kit.TEXT, 0, Kit.BOLD)
		Kit.text(rank_box, "Rang 5", Vector2(x - 22, 20), 16, Kit.GOLD, 0, Kit.BOLD)
		Kit.text(rank_box, "alle Schiffe frei", Vector2(x - 22, 35), 14, Kit.DIM)
		return
	var need := sim.map.need(ts.rank + 1)
	var going := ts.sectors >= need
	Kit.text(rank_box, "%d/%d" % [ts.sectors, need] if not ts.flat else str(ts.sectors), Vector2(42, 30), 22, Kit.GREEN if going else Kit.TEXT, 0, Kit.BOLD)
	Kit.text(rank_box, "Rang %d" % ts.rank, Vector2(x, 20), 16, Kit.GOLD, 0, Kit.BOLD)
	var w := rank_box.size.x - x - 16
	if going:
		Kit.text(rank_box, "%d s" % ceili((BattleSim.RANK_TIME[ts.rank] - ts.rank_t) / (1.0 + 0.12 * (ts.sectors - need))), Vector2(rank_box.size.x - 16, 20), 14, Kit.GREEN, 2)
	Kit.meter(rank_box, Rect2(x, 28, w, 5), ts.rank_t / BattleSim.RANK_TIME[ts.rank], Kit.GREEN if going else Kit.GOLD)


## Schreibt eine Zeile so klein, dass sie in die Breite passt.
func _fit(on: CanvasItem, s: String, p: Vector2, fs: int, w: float, col: Color, font := Kit.FONT) -> void:
	while fs > 11 and Kit.text_w(s, fs, font) > w:
		fs -= 1
	Kit.text(on, _short(s, w, fs, 0.0, font), p, fs, col, 0, font)


func _short(s: String, w: float, fs := 11, pad := 14.0, font := Kit.FONT) -> String:
	if Kit.text_w(s, fs, font) <= w - pad:
		return s
	var n := s.length() - 1
	while n > 3 and Kit.text_w(s.left(n) + ".", fs, font) > w - pad:
		n -= 1
	return s.left(n) + "."


## Reiter über den Karten. Beim Ausbau steht dabei, wie viel gerade geht und was läuft.
func _paint_tab(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var on := tray == i
	Kit.key(b, r, down, on, Kit.ICE if on else Kit.LINE)
	Kit.icon(b, b.icon_idx, Vector2(20, r.size.y * 0.5), 23, Color.WHITE if on else Kit.ICE)
	Kit.text(b, b.caption, Vector2(36, r.size.y * 0.5 + 6), 17, Kit.TEXT if on else Color(Kit.TEXT, 0.82), 0, Kit.BOLD)
	if i < Tray.UPGRADES:
		return
	var ts := view.sim.teams[view.sim.me]
	if i == Tray.SPECIAL:   # Zahl der Forschungsschiffe, die gerade gebaut werden könnten
		var can := 0
		for q in specials.size():
			can += 1 if view.sim.can_build(view.sim.me, Catalog.PLAIN + q) else 0
		if can > 0:
			Kit.badge(b, Vector2(r.size.x - 9, 8), str(can), Kit.AMBER, 14)
		return
	var ok := 0
	var run := 0.0
	for u in Catalog.UPGRADES.size():
		if view.sim.can_upgrade(view.sim.me, u):
			ok += 1
		if ts.up_left[u] > 0:
			run = maxf(run, 1.0 - ts.up_left[u] / ts.plan(u).times[ts.levels[u] - 1])
	if run > 0.0:
		Kit.meter(b, Rect2(9, r.size.y - 7, r.size.x - 26, 3), run, Kit.GREEN)
	if ok > 0:
		Kit.badge(b, Vector2(r.size.x - 9, 8), str(ok), Kit.AMBER, 14)


## Gewählte Schiffe eines Bauplans: Bild, Anzahl, Schild und Hülle.
func _paint_pick(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	if i >= pick_defs.size():
		return
	var d := pick_defs[i]
	var e: Array = pick_info[i]
	Kit.key(b, r, down, false, Kit.GREEN)
	_ship_icon(b, d, Vector2(r.size.x * 0.5, 41), r.size.x - 6, 42, Color.WHITE)
	Kit.text(b, _short(d.title, r.size.x, 14, 14.0, Kit.BOLD), Vector2(9, 18), 14, Kit.TEXT, 0, Kit.BOLD)
	var x := 9.0
	if e[0] > 1:
		var n := "%d×" % e[0]
		Kit.text(b, n, Vector2(9, r.size.y - 9), 20, Kit.TEXT, 0, Kit.BOLD)
		x += Kit.text_w(n, 20, Kit.BOLD) + 7
	else:
		for q in int(e[4]):
			Kit.icon(b, Atlas.IC_STAR, Vector2(r.size.x - 14 - q * 14, 30), 13, Kit.GOLD)
	var w := r.size.x - x - 13
	var full: float = d.hull / maxf(1.0, d.hull + d.shield)
	Kit.meter(b, Rect2(x, r.size.y - 21, w, 3), e[2] / maxf(1.0, e[3] * (1.0 - full)) if full < 1.0 else 0.0, Color("6fd0ff"))
	var hull: float = e[1] / maxf(1.0, e[3] * full)
	Kit.meter(b, Rect2(x, r.size.y - 15, w, 4), hull, Kit.health(hull))


func _paint_upgrade(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[view.sim.me]
	var d := ts.plan(i)
	var c := ts.upgrade_cost(i)
	var ok := view.sim.can_upgrade(view.sim.me, i)
	var run := ts.up_left[i] > 0.0
	Kit.key(b, r, down, run, Kit.GREEN if run else Kit.ICE, not ok and not run)
	Kit.icon(b, Atlas.NAMES[d.icon], Vector2(22, 21), 25, Kit.ICE if ok or run else Kit.DIM)
	_fit(b, d.title, Vector2(41, 20), 17, r.size.x - 49, Kit.TEXT, Kit.BOLD)
	if d.max_level() > 8:   # zu viele Stufen für einzelne Striche
		Kit.meter(b, Rect2(41, 27, r.size.x - 55, 4), (ts.levels[i] - 1.0) / (d.max_level() - 1.0), Kit.ICE)
	else:
		for n in d.max_level():
			b.draw_rect(Rect2(41 + n * 13, 27, 10, 4), Kit.ICE if n < ts.levels[i] else Color(1, 1, 1, 0.16))
	_fit(b, d.effect, Vector2(11, 49), 14, r.size.x - 20, Kit.DIM)
	if run:
		Kit.meter(b, Rect2(11, r.size.y - 13, r.size.x - 30, 5), 1.0 - ts.up_left[i] / d.times[ts.levels[i] - 1], Kit.GREEN)
	elif c > 0 and ts.upgrade_lock(i) != "":
		Kit.icon(b, Atlas.IC_LOCK, Vector2(17, r.size.y - 14), 15, Kit.GOLD)
		Kit.text(b, ts.upgrade_lock(i), Vector2(28, r.size.y - 9), 15, Kit.GOLD, 0, Kit.BOLD)
	elif c == 0:
		Kit.text(b, "voll ausgebaut", Vector2(r.size.x - 14, r.size.y - 9), 14, Kit.GREEN, 2)
	else:
		Kit.price(b, Vector2(r.size.x - 13, r.size.y - 9), c, 18, ts.ore >= c)


## Links am Rand: Alle, kleine, mittlere, große Schiffe. Leuchtet, wenn alle davon gewählt sind.
func _paint_chip(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var n := 0
	var sel := 0
	for u in view.sim.warships(view.sim.me):
		if i == 0 or u.def.tier == i - 1:
			n += 1
			if u.selected:
				sel += 1
	_cell(b, r, down, n > 0 and sel == n, Kit.GREEN, i)
	if sel > 0 and sel < n:
		b.draw_rect(Rect2(2, 6, 2, r.size.y - 12), Kit.GREEN)
	Kit.icon(b, b.icon_idx, Vector2(r.size.x * 0.5, r.size.y * 0.5 - 8), 25, Color(1, 1, 1, 0.95 if n > 0 else 0.3))
	Kit.text(b, str(n), Vector2(r.size.x * 0.5, r.size.y - 5), 15, Color(Kit.TEXT, 1.0 if n > 0 else 0.35), 1, Kit.BOLD)


## Ein Feld der Leiste links, sie hat eine gemeinsame Glasplatte.
func _cell(b: UiButton, r: Rect2, down: bool, on: bool, lead: Color, i: int) -> void:
	if i > 0:
		b.draw_rect(Rect2(9, 0, r.size.x - 18, 1), Color(1, 1, 1, 0.12))
	if down or on:
		Kit.plate(b, r.grow(-2), Kit.RIM if on else Kit.DOWN, lead if on else Color.WHITE)


func _paint_box(b: UiButton, r: Rect2, down: bool) -> void:
	_cell(b, r, down, view.box_mode, Kit.AMBER, 4)
	Kit.icon(b, b.icon_idx, r.size * 0.5, 27, Kit.AMBER if view.box_mode else Color.WHITE)


func _paint_drop_sel(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, false, Kit.LINE)
	for d: Vector2 in [Vector2(8, 8), Vector2(8, -8)]:
		b.draw_line(r.size * 0.5 - d, r.size * 0.5 + d, Kit.TEXT, 3.0, true)


func _paint_whole(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, false, Kit.LINE)
	var c := r.get_center()
	for i in 4:   # vier Ecken eines Rahmens um eine kleine Welt
		var q := Vector2(-1 if i % 2 == 0 else 1, -1 if i < 2 else 1) * 11.0
		b.draw_polyline(PackedVector2Array([c + Vector2(q.x * 0.4, q.y), c + q, c + Vector2(q.x, q.y * 0.4)]), Kit.TEXT, 2.4)
	b.draw_circle(c, 4.0, Kit.ICE)


## Filmkamera: zwei Spulen, Gehäuse, Objektiv.
func _paint_film(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, false, Kit.LINE)
	var c := r.get_center() + Vector2(-2, 3)
	for x: float in [-6.0, 4.0]:
		b.draw_arc(c + Vector2(x, -9), 4.0, 0, TAU, 20, Kit.TEXT, 2.2, true)
	b.draw_rect(Rect2(c + Vector2(-12, -4), Vector2(18, 12)), Kit.TEXT)
	b.draw_colored_polygon(PackedVector2Array([c + Vector2(8, 1), c + Vector2(15, -4), c + Vector2(15, 8), c + Vector2(8, 4)]), Kit.ICE)


func _paint_cheat(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, cheats.visible or not view.sim.teams[view.sim.me].cheats.is_empty(), Kit.GOLD)
	Kit.icon(b, Atlas.IC_STAR, r.size * 0.5, 24, Kit.GOLD)


func _paint_speed(b: UiButton, r: Rect2, down: bool) -> void:
	var on := view.speed != 1.0
	Kit.key(b, r, down, on, Kit.AMBER if on else Kit.LINE)
	Kit.text(b, "½×" if view.speed < 1.0 else "%d×" % int(view.speed), Vector2(r.size.x * 0.5, r.size.y * 0.5 + 7), 20, Kit.AMBER if on else Kit.TEXT, 1, Kit.BOLD)


func _paint_squad(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var f := view.squads.infos[i]
	if f.lead == null:
		return
	var col := Squads.TINT[i]
	Kit.key(b, r, down, f.picked == f.n, Kit.GREEN if f.picked == f.n else col)
	if f.hot and fmod(view.clock, 0.6) < 0.3:
		Kit.plate(b, r, Kit.RIM, Kit.RED)
	_ship_icon(b, f.lead, Vector2(r.size.x * 0.5 + 8, 23), r.size.x - 16, 32, Color.WHITE)
	Kit.badge(b, Vector2(13, 14), str(i + 1), col, 15)
	if f.job >= 0:
		Kit.mission(b, f.job, Vector2(15, r.size.y - 18), 18, Kit.GOLD)
	Kit.text(b, str(f.n), Vector2(r.size.x - 11, r.size.y - 12), 15, Kit.TEXT, 2, Kit.BOLD)
	Kit.meter(b, Rect2(8, r.size.y - 8, r.size.x - 24, 3), f.life, Kit.health(f.life))


func _paint_squad_new(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, false, Kit.AMBER)
	var c := Vector2(r.size.x * 0.5, 21)
	b.draw_rect(Rect2(c.x - 9, c.y - 2, 18, 4), Kit.AMBER)
	b.draw_rect(Rect2(c.x - 2, c.y - 9, 4, 18), Kit.AMBER)
	Kit.text(b, "Verband", Vector2(r.size.x * 0.5, r.size.y - 9), 14, Kit.TEXT, 1, Kit.BOLD)


## Ab drei Mannschaften: Farbe und Zahl der Planeten. Ein Tipp zeigt ihre Werft.
func _draw_board() -> void:
	var sim := view.sim
	Kit.glass(board, Rect2(Vector2.ZERO, board.size))
	var w := board.size.x / sim.teams.size()
	for t in sim.teams.size():
		var ts := sim.teams[t]
		var a := 1.0 if ts.alive else 0.3
		var c := Vector2((t + 0.5) * w, 15)
		board.draw_circle(c - Vector2(9, 0), 6.0, Color(Kit.TEAM[t], a))
		if ts.side == view.sim.eye:   # du und deine Verbündeten
			board.draw_arc(c - Vector2(9, 0), 9.0, 0, TAU, 24, Color(1, 1, 1, 0.7 * a), 1.5, true)
		Kit.text(board, str(sim.fog.count(sim, t)) if ts.alive else "×", c + Vector2(4, 6), 18, Color(Kit.TEXT, a), 0, Kit.BOLD)


func _board_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		var t := clampi(int(e.position.x / board.size.x * view.sim.teams.size()), 0, view.sim.teams.size() - 1)
		var ts := view.sim.teams[t]
		toast("%s, %s: %s" % [view.title(t), ts.fleet.faction.title, "%d Planeten%s" % [view.sim.fog.count(view.sim, t), "" if ts.side == view.sim.eye or view.sim.fog.off else " entdeckt"] if ts.alive else "geschlagen"], Kit.TEAM[t], 3.0)
		if view.sim.fog.knows(view.sim, view.sim.home[t]):
			view.glide(ts.station.pos, maxf(view.zoom, 0.45))


## Jemand ist ausgeschieden, das Gefecht läuft weiter.
func knocked_out(t: int) -> void:
	board.queue_redraw()
	if t != view.sim.me:
		var mate := view.sim.teams[t].side == view.sim.eye
		toast("%s ist geschlagen%s" % [view.title(t), "" if mate else "! Seine Planeten sind frei"], Kit.RED if mate else Kit.GOLD, 5.0)
		Sfx.play("lose" if mate else "win", 0.7)
		return
	view.select([] as Array[Unit])
	if view.link != null:
		if pause_box != null:
			_resume()
		var ally := view.sim.teams.any(func(ts: TeamState) -> bool: return ts.alive and ts.side == view.sim.eye)
		pause_box = Dialog.make("DEINE WERFT IST GEFALLEN", "Dein Verbündeter kämpft weiter. Gewinnt er, hast du auch gewonnen." if ally else "Die anderen kämpfen weiter, du kannst zusehen.", [
			["Zuschauen", Kit.AMBER, _resume],
			["Verlassen", Kit.RED, _leave],
		], [], Kit.RED)
		add_child(pause_box)
		return
	view.running = false
	pause_box = Dialog.make("DEINE WERFT IST GEFALLEN", "Dein Verbündeter kämpft weiter. Gewinnt er, hast du auch gewonnen.", [
		["Zuschauen", Kit.AMBER, _resume],
		["Aufgeben", Kit.RED, func() -> void:
			_resume()
			view.give_up()],
	], [], Kit.RED)
	add_child(pause_box)


func _draw_mini_map() -> void:
	var sim := view.sim
	var r := Rect2(Vector2.ZERO, mini.size)
	Kit.glass(mini_map, r, Kit.ICE)
	var k := minf((r.size.x - 10) / sim.size.x, (r.size.y - 10) / sim.size.y)
	var o := (r.size - sim.size * k) * 0.5
	if not sim.fog.off:
		mini_map.draw_texture_rect(view.known_map(), Rect2(o, sim.size * k), false, Color(0.45, 0.68, 0.9, 0.20))
	SectorLayer.paint(mini_map, sim, k, o, false)
	var fire: Array = Globe.FIRE[sim.map.sun]
	for s: Array in sim.system.suns:
		mini_map.draw_circle(o + s[0] * k, s[1] * k + 3.0, Color(fire[1], 0.35))
		mini_map.draw_circle(o + s[0] * k, s[1] * k, fire[1] if sim.map.sun != "loch" else Color.BLACK)
	if sim.map.lone > 0:
		mini_map.draw_circle(o + Siege.world(sim) * k, 6.0, Color(Kit.TEAM[0], 0.35))
		mini_map.draw_circle(o + Siege.world(sim) * k, 4.0, Kit.TEAM[0].lightened(0.3))
	for cp in sim.points:
		var own := sim.fog.owner(sim, cp.cell)
		if own == Fog.UNKNOWN:
			continue
		if cp.dead:
			mini_map.draw_line(o + cp.pos * k - Vector2(3, 3), o + cp.pos * k + Vector2(3, 3), Kit.RED, 1.6, true)
			mini_map.draw_line(o + cp.pos * k - Vector2(3, -3), o + cp.pos * k + Vector2(3, -3), Kit.RED, 1.6, true)
			continue
		mini_map.draw_circle(o + cp.pos * k, 3.4, Kit.team_color(own).lightened(0.15))
		if cp.site and sim.swarm is Purge and sim.swarm.base == null:
			mini_map.draw_arc(o + cp.pos * k, 7.0, 0, TAU, 20, Kit.GOLD, 2.0, true)


func _draw_mini() -> void:
	var sim := view.sim
	var r := Rect2(Vector2.ZERO, mini.size)
	var k := minf((r.size.x - 10) / sim.size.x, (r.size.y - 10) / sim.size.y)
	var o := (r.size - sim.size * k) * 0.5
	for cp in sim.points:
		if (cp.contested or cp.progress < 0.999 and cp.progress > 0.02) and sim.fog.clear(cp.pos):
			mini.draw_arc(o + cp.pos * k, 5, 0, TAU, 14, Kit.GOLD if cp.contested else Kit.team_color(cp.by), 2, true)
	if sim.kern != null:
		sim.kern.blips(mini.get_canvas_item(), o, k, Kit.TEAM, Color("9dffce"))
	for u in sim.units if sim.kern == null else []:
		if not u.shown():
			continue
		var s: float = [2.0, 3.2, 5.0, 10.0][u.def.tier]
		if u.def.role == ShipDef.Role.DRONE:
			continue
		if u.def.role == ShipDef.Role.FREIGHT:
			mini.draw_circle(o + u.pos * k, 2.4, Kit.AMBER)
			continue
		if u.def.role == ShipDef.Role.TOWER:
			mini.draw_circle(o + u.pos * k, 1.8, Kit.TEAM[u.team].lightened(0.4))
			continue
		mini.draw_rect(Rect2(o + u.pos * k - Vector2(s, s) * 0.5, Vector2(s, s)), Color("9dffce") if u.selected else Kit.TEAM[u.team])
	var v := view._view_rect
	mini.draw_rect(Rect2(o + v.position * k, v.size * k).intersection(r.grow(-3)), Color(1, 1, 1, 0.7), false, 1.5)
	if App.settings.fps:
		Kit.text(mini, "%d FPS" % Engine.get_frames_per_second() + ("" if App.lite == 0 else "  Sparstufe %d" % App.lite), Vector2(8, r.size.y - 7), 13, Kit.DIM)
	if sim.swarm is Siege:
		for w: Array in sim.swarm.walls:
			mini.draw_line(o + w[2] * k, o + w[3] * k, Kit.WARP[0], 1.6, true)
	if sim.swarm is Purge:
		for f: Array in sim.swarm.finds:
			if f[2] == 1:
				var q: Vector2 = o + f[0] * k
				mini.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -4), q + Vector2(4, 0), q + Vector2(0, 4), q + Vector2(-4, 0)]), Color(Kit.AMBER, 0.6 + 0.4 * sin(view.clock * 4.0)))
	if sim.swarm != null:   # Hier kommt die nächste Welle.
		for g in sim.swarm.gates if sim.swarm.warned() else PackedVector2Array():
			var q := (o + g * k).clamp(Vector2(9, 9), r.size - Vector2(9, 9))
			var d := (sim.system.center - g).normalized()
			var big := 7.0 + 2.0 * sin(view.clock * (4.0 if sim.swarm.wait > 10.0 else 11.0))
			mini.draw_colored_polygon(PackedVector2Array([q + d * big, q + d.rotated(2.4) * big, q + d.rotated(-2.4) * big]), Kit.TEAM[Swarm.TEAM])
	if alarm_t > 0.0 and fmod(alarm_t, 0.5) > 0.2:
		mini.draw_arc(o + alarm_pos * k, 11, 0, TAU, 20, Kit.RED, 3, true)


func _mini_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventMouseMotion and e.button_mask != 0):
		var sim := view.sim
		var k := minf((mini.size.x - 10) / sim.size.x, (mini.size.y - 10) / sim.size.y)
		var o := (mini.size - sim.size * k) * 0.5
		view.cam_pos = (e.position - o) / k
		view.stop_glide()
		view.input.inertia = Vector2.ZERO


func _draw_info() -> void:
	if info_ship == null:
		return
	var d := info_ship
	var r := Rect2(Vector2.ZERO, info.size)
	var foe := info_unit != null
	r.size.y -= 22.0 if d.modules.is_empty() else 0.0
	Kit.glass(info, r, Kit.RED if foe and info_unit.side != view.sim.eye else Kit.ICE)
	_info_icon(info)
	Kit.text(info, d.title, Vector2(152, 32), 24, Kit.TEXT, 0, Kit.BOLD)
	for i in info_unit.stars if foe else 0:
		Kit.icon(info, Atlas.IC_STAR, Vector2(r.size.x - 24 - i * 24, 23), 20, Kit.GOLD)
	Kit.paragraph(info, d.hint, Rect2(152, 38, 296, 50), 16)
	var hull := info_unit.hull if foe else d.hull
	var sh := info_unit.shield if foe else d.shield
	if d.duty == ShipDef.Duty.MINES:
		return
	if not d.modules.is_empty():
		Kit.text(info, "Module: " + ", ".join(d.modules.map(func(m: ModuleDef) -> String: return m.title)), Vector2(18, 162), 16, Kit.ICE)
	Kit.text(info, "Hülle %s   Schild %s%s" % [Kit.num(maxf(0, hull)), Kit.num(sh), "   Schaden/s %d" % d.dps() if d.weapons else ""], Vector2(18, 118), 16, Kit.TEXT, 0, Kit.BOLD)
	if d.weapons.is_empty():
		return
	var good := []
	if not d.weapons.is_empty():
		var v := d.weapons[0].versus
		for i in 3:
			if v[i] >= 1.0:
				good.append(["kleine", "mittlere", "große"][i])
	Kit.text(info, "Stark gegen: %s   Reichweite %d%s" % [", ".join(good) if good else "nichts", d.reach(), "   Limit %d" % view.sim.teams[view.sim.me].room(d) if d.supply > 0 else ""], Vector2(18, 140), 16, Kit.DIM)


func _info_icon(on: Control) -> void:
	var skin: int = Kit.SKIN[info_unit.team] if info_unit != null else 0
	if info_ship.role == ShipDef.Role.TOWER or info_ship.duty == ShipDef.Duty.MINES:
		Portraits.draw(on, info_ship.sprite, Vector2(74, 62), 100, 96, Color.WHITE, skin)
	else:
		_ship_icon(on, info_ship, Vector2(74, 62), 130, 88, Color.WHITE, skin)
