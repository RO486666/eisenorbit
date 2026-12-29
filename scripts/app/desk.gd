class_name Desk
extends RefCounted
## Alles, was am PC anders ist als am Handy: Maus und Tastatur statt Finger, Fenster statt Vollbild-App.
## Zum Ausprobieren unter Linux: EISENORBIT_PC=1.

static var on := OS.has_feature("windows") or OS.has_environment("EISENORBIT_PC")

const ROOM := Vector2i(1440, 810)   ## Oberfläche etwas feiner als am Handy, die Maus trifft genauer

## Ganze Sätze, die am PC etwas anderes sagen müssen.
const INSTEAD := {
	"Halte ein eigenes Schiff kurz und zieh es: Du siehst grau, wo es hinfliegt. Auf einen Gegner gezogen greift es ihn an.": "Zieh mit der linken Maustaste einen Rahmen um deine Schiffe. Ein Rechtsklick schickt sie los, auf einen Gegner greift er an.",
	"Bleib beim Ziehen kurz stehen: Der Platz rastet ein, und dein Finger dreht die Front. Bug zum Gegner hält mehr aus.": "Halte die rechte Maustaste gedrückt und zieh: So drehst du die Front. Bug zum Gegner hält mehr aus.",
	"Tippe links auf „Alle“ und dann auf die Karte: Die Flotte fliegt dorthin. Beim Bauen hebt sich die Auswahl von selbst auf.": "Strg und A wählt die ganze Flotte, ein Rechtsklick schickt sie los. Beim Bauen hebt sich die Auswahl von selbst auf.",
	"Auf freier Fläche halten und ziehen wählt mit einem Rahmen aus. Zwei Finger zoomen.": "Das Mausrad zoomt. Die Karte bewegst du mit W, A, S, D, am Bildrand oder mit gedrückter mittlerer Maustaste.",
	"Zieh einen Verband von oben links auf die Karte, um ihn loszuschicken. Lass ihn auf einem Gegner los, und er greift ihn an.": "Strg und eine Zahl macht aus der Auswahl einen Verband. Die Zahl allein wählt ihn, zweimal gedrückt springt sie zu ihm.",
	"Zweimal auf freie Fläche tippen holt den Ort heran. Die Taste mit den vier Ecken unter der Karte zeigt das ganze System.": "Die Leertaste hält das Gefecht an, befehlen kannst du trotzdem. M zeigt das ganze System.",
	"Verstärkung wartet im Hyperraum. Zieh ein Schiff von unten aufs Schlachtfeld: Genau dort springt es ein.": "Verstärkung wartet im Hyperraum. Klicke unten auf ein Schiff und dann aufs Schlachtfeld: Genau dort springt es ein.",
	"Ort antippen": "Ort anklicken", "Ziel antippen": "Ziel anklicken",
	"Knöpfe und Schrift fürs Handy": "Größere Knöpfe und Schrift", "Aus spart Akku": "Aus schont langsame PCs", "Solange dein Finger zielt": "Solange du ein Ziel aussuchst",
	"Dieses Update braucht eine neue APK": "Dieses Update braucht eine neue exe",
}
const WORDS := [["mit dem Finger", "mit der Maus"], ["antippen", "anklicken"], ["Tippen", "Klicken"], ["tippen", "klicken"], ["Ein Tipp behält", "Ein Klick behält"], ["ein Tipp", "ein Klick"],
	["langes Drücken", "ein Rechtsklick"], ["Lange drücken", "Ein Rechtsklick"], ["Zieh die Karte aufs Schlachtfeld", "Karte anklicken, dann den Ort"], ["Loslassen: ", "Klick: "], [". Ziehen: losschicken", ""], ["Finger bewegen", "Maus bewegen"]]

const KEYS := [["Linke Maustaste", "Auswählen, Rahmen ziehen"], ["Umschalt dazu", "Zur Auswahl hinzufügen"], ["Umschalt beim Bauen", "Zehn Schiffe, mehrere Anlagen. Ziehen setzt eine Reihe"], ["Rechte Maustaste", "Hinfliegen, angreifen. Ziehen dreht die Front"],
	["Rechts auf eine Karte", "Erklärung, bei Modulen Automatik an und aus"], ["Mausrad, mittlere Taste", "Zoomen, Karte ziehen"], ["W A S D, Pfeile, Bildrand", "Karte bewegen"],
	["1 bis 6, mit Strg", "Verband wählen, zuweisen"], ["Strg + A", "Alle Schiffe"], ["Q E R F", "Module der Auswahl"], ["C V B N", "Schiffe, Anlagen, Ausbau, Spezial"],
	["Leertaste, T", "Anhalten, Tempo"], ["H, M, K", "Zur Werft, ganzes System, Kinomodus"], ["Esc, F11", "Zurück und Pause, Vollbild"]]


## Text für diesen Rechner: Am PC wird geklickt, nicht getippt.
static func say(s: String) -> String:
	if not on or s.length() < 8:
		return s
	if INSTEAD.has(s):
		return INSTEAD[s]
	if not (s.contains("ipp") or s.contains("Finger") or s.contains("rück") or s.contains("ieh") or s.contains("oslassen")):
		return s
	for w: Array in WORDS:
		s = s.replace(w[0], w[1])
	s = s.replace("Tippe ", "Klicke ").replace("tippe ", "klicke ").replace("Tippe,", "Klicke,")
	return s


static func fullscreen(full: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)


## Karte schieben: W A S D, Pfeile und der Bildrand. Einheitsvektor oder null.
static func push(vp: Viewport, edge: bool) -> Vector2:
	var v := Vector2.ZERO
	if not Input.is_key_pressed(KEY_CTRL):
		v = Vector2(float(_down(KEY_D, KEY_RIGHT)) - float(_down(KEY_A, KEY_LEFT)), float(_down(KEY_S, KEY_DOWN)) - float(_down(KEY_W, KEY_UP)))
	if edge and v == Vector2.ZERO and DisplayServer.window_is_focused():
		var p := vp.get_mouse_position()
		var s := vp.get_visible_rect().size
		if Rect2(-2, -2, s.x + 4, s.y + 4).has_point(p):
			v = Vector2(float(p.x >= s.x - 3) - float(p.x <= 2), float(p.y >= s.y - 3) - float(p.y <= 2))
	return v.normalized()


static func _down(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)
