class_name Unit
extends RefCounted
## Laufzeitzustand eines Schiffs, einer Drohne oder einer Station.

enum Order { IDLE, MOVE, ATTACK, HOLD, RETREAT }
enum Broke { NONE, ENGINE, WEAPONS, SHIELD }
## Trefferzonen großer Schiffe und der Werft.
enum Part { ENGINE, GUNS, SHIELD, HANGAR }
enum DroneState { TO_ROCK, MINING, RETURN }

const PART_AT := [-0.42, 0.27, 0.06, -0.17]   ## Lage der Zonen, vom Bug zum Heck in Schiffslängen von der Mitte
const PART_HP := [0.28, 0.36, 0.25, 0.28]     ## so viel halten sie aus, gemessen an der ganzen Hülle

static var eye := 0         ## Seite, die an diesem Gerät gespielt wird, siehe BattleSim.look_from()

var id := 0
var nr := -1                ## Platz im Rechenkern, siehe BattleSim.kern
var team := 0
var side := 0               ## Bündnis, siehe TeamState.side
var def: ShipDef
var alive := true

var radius := 1.0
var reach_own := 1.0      ## halber Platzbedarf in Längsrichtung
var spine := 0.0          ## halber Kiel: Der Rumpf ist diese Strecke, rundum def.beam dick
var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO
var rot := 0.0
var prev_rot := 0.0
var vel := Vector2.ZERO
var push := Vector2.ZERO
var steer := Vector2.ZERO ## Kurskorrektur, um anderen Schiffen auszuweichen
var dodge := Vector2.ZERO ## dieselbe, noch ungeglättet
var wish := Vector2.ZERO  ## Fahrt, die es ohne die anderen machen würde
var room := 1.0           ## freie Bahn voraus: 1 volle Fahrt, 0 anhalten
var moored := false        ## liegt still auf seinem Platz: Wer fährt, muss außen herum
var asleep := false        ## dazu ohne Berührung mit anderen, siehe BattleSim._separate
var lane := 0.0            ## Umweg um Liegende, Winkel neben dem geraden Weg
var helm := 0.0            ## dahin dreht es gerade
var quarter := 0           ## Himmelsrichtung davon, 0 bis 3: entscheidet über die Vorfahrt
var deck := 0              ## Flughöhe, die es will: 0 ist die Ebene, siehe BattleSim._climb
var lift := 0.0            ## Höhe, auf der es gerade ist
var busy := 0              ## Höhen, die andere mit Vorfahrt gleich brauchen, als Bits
var soft := 0              ## und die, auf denen jemand ist, der ausweichen müsste
var over := 0              ## Höhen, auf denen gerade einer genau darüber oder darunter ist
var calm := 0.0            ## so lange ist die Ebene schon frei
var touch := false         ## es ist über oder unter einem, der liegt
var stuck := false         ## keine Höhe ist frei
var jam := 0.0             ## so lange schwebt es schon im Stillstand über einem anderen

var hull := 1.0
var hull_max := 1.0
var shield := 0.0
var shield_max := 0.0
var shield_wait := 0.0
var flash := 0.0
var hit_dir := 0.0

var order := Order.IDLE
var goal := Vector2.ZERO
var goal_rot := 0.0
var march := 0.0          ## so weit hat es die Aufstellung noch, in der es fliegt. 0: geradewegs zum Ziel
var bear := Vector2.RIGHT ## in diese Richtung
var gait := 1.0           ## sie setzt sich langsam in Gang
var pace := INF           ## Tempolimit, damit Verbände zusammenbleiben
var engage := true        ## unterwegs auf Gegner eingehen
var target: Unit
var target2: Unit
var forced: Unit          ## vom Spieler gewähltes Ziel
var scan := 0.0
var passing := false      ## Jäger fliegt nach dem Angriff durch

var cds := PackedFloat32Array()
var bursts := PackedInt32Array()
var mount := 0

var seers: Array[Unit] = []   ## je Seite, wer dieses Schiff zuletzt gesehen hat
var sight2 := 0.0
var seen := 0             ## Seiten, die es gerade sehen, als Bits
var fade := 0.0           ## weiches Ein- und Ausblenden, nur für die Anzeige
var gaze := 0.0           ## wohin die Geschütztürme zeigen, vom Rumpf aus gemessen, nur für die Anzeige
var trained := 0.0        ## 0 Türme in Ruhelage, 1 aufs Ziel gerichtet
var selected := false
var zone := -1            ## Nebel oder Asteroidenfeld, siehe Zone.Kind
var hidden := false       ## getarnt oder im Nebel
var reveal := 0.0         ## nach dem Feuern kurz sichtbar
var cruise := 0.0         ## Reiseantrieb 0..1
var warp := 0.0           ## Sekunden bis zur Ankunft aus dem Hyperraum, bis dahin unverwundbar
var warp_seen := false    ## Ankunft liegt im Sichtfeld des Gegners
var building := 0.0       ## Türme: Restzeit bis zur Fertigstellung
var down := false         ## Schildgenerator: überlastet, lädt erst wieder auf
var group := 0            ## Spieler: Verband 1..6 (Squads), 0 frei. KI: 0 Hauptflotte, ab 1 Stoßtrupps
var seat := -1               ## Platz eines Segments in der Dyson-Sphäre

var mission: Mission      ## Dauerauftrag: Blockade, Sperrkreis, Begleitschutz oder Patrouille
var slot := Vector2.ZERO  ## Platz im Begleitschutz, von den Begleiteten aus gesehen
var slot_rot := 0.0

var home: Unit            ## Trägerschiff eines gestarteten Jägers
var wing_n := 0           ## eigene Jäger draußen
var wing_t := 0.0
var bay := 0              ## startklare Jäger im Hangar
var landed := 0           ## werden gerade betankt
var launching := 0        ## starten gerade
var fuel := 0.0           ## Jäger: Sekunden bis zum Heimflug

# Module, siehe Modules
var mod_cd := PackedFloat32Array()   ## Ladezeit je Modul
var mod_on := PackedFloat32Array()   ## so lange wirkt es noch
var swift := 1.0          ## Tempofaktor
var rapid := 1.0          ## Feuerfaktor
var armor := 0.0          ## abgewehrter Anteil
var covered := 0.0        ## Sekunden unter einer Schutzkuppel
var held := 0.0           ## Sekunden im Traktorstrahl
var stun := 0.0           ## bis zu dieser Spielzeit von einem Ionenstoß gelähmt
var aim := NAN            ## wohin die Lanze zeigt, solange sie lädt oder brennt
var grip: Unit            ## wen der eigene Traktorstrahl hält

var rock: OreField
var drone_state := DroneState.TO_ROCK
var drone_t := 0.0
var cargo := 0.0

var xp := 0.0             ## ausgeteilter Schaden, gemessen an der eigenen Stärke
var stars := 0            ## Erfahrung 0..3: mehr Schaden, zäher
var broke := Broke.NONE   ## ausgefallenes System
var broke_t := 0.0        ## Sekunden, bis die Mannschaft es geflickt hat
var parts := PackedFloat32Array()   ## je Trefferzone, was von ihr übrig ist: 1 heil, 0 zerschossen, -1 gibt es hier nicht. Leer: keine Zonen
var lost := 0             ## zerschossene Zonen als Bits
var mend_t := 0.0         ## Sekunden ohne Treffer, bis die Mannschaft die nächste Zone wieder flott hat
var pick := -1            ## auf diese Zone von forced wird gezielt, -1: aufs ganze Schiff

func setup(d: ShipDef, t: int, p: Vector2, r: float) -> void:
	def = d
	team = t
	radius = d.radius
	sight2 = d.sight * d.sight
	reach_own = maxf(d.beam, d.length * 0.48)
	spine = maxf(0.0, d.length * 0.48 - d.beam) if d.speed > 0.0 else 0.0
	pos = p
	prev_pos = p
	rot = r
	prev_rot = r
	goal = p
	goal_rot = r
	helm = r
	cds.resize(d.weapons.size())
	bursts.resize(d.weapons.size())
	mod_cd.resize(d.modules.size())
	mod_on.resize(d.modules.size())
	bay = d.wing_max
	fit_parts()
	for i in d.weapons.size():
		cds[i] = randf() * d.weapons[i].cooldown

func fit_parts() -> void:
	if parts.is_empty() and (def.role == ShipDef.Role.STATION or def.role == ShipDef.Role.WARSHIP and def.tier == ShipDef.Tier.LARGE):
		parts = PackedFloat32Array([1.0 if def.speed > 0.0 else -1.0, 1.0 if not def.weapons.is_empty() else -1.0, 1.0 if def.shield > 0.0 else -1.0,
			1.0 if def.wing_max > 0 or def.role == ShipDef.Role.STATION else -1.0])

## Wo diese Zone gerade im Raum ist.
func part_spot(z: int) -> Vector2:
	return pos + Vector2.from_angle(rot) * def.length * PART_AT[z]

func seen_by(s: int) -> bool:
	return seen >> s & 1 == 1

## Sieht der Spieler dieses Schiff?
func shown() -> bool:
	return side == eye or seen >> eye & 1 == 1

func strength() -> float:
	return def.cost / float(def.count) * (0.35 + 0.65 * (hull + shield) / (hull_max + shield_max))

## Löst sich auf Befehl aus dem Kampf: schneller und schwerer zu treffen.
func escaping() -> bool:
	return shield_wait > 0.0 and (order == Order.RETREAT or (order == Order.MOVE and not engage))

## Erfahrene Mannschaften treffen besser.
func skill() -> float:
	return 1.0 + 0.09 * stars
