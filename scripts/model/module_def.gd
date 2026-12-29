class_name ModuleDef
extends Resource
## Ein Schiffsmodul: Sonderfähigkeit mit Ladezeit. Was es bewirkt, steht in Modules.

enum Kind { BOOST, PROBE, BARRAGE, SALVO, TRACTOR, SHIELD, COVER, REPAIR, HANGAR, STRIKE, JUMP, EMP, LANCE }

@export var id := ""
@export var title := ""
@export_multiline var hint := ""
@export var kind := Kind.BOOST
## Sekunden zum Aufladen nach dem Einsatz. Der Reaktor lädt schneller.
@export var cooldown := 30.0
## So lange wirkt es.
@export var time := 0.0
## Reichweite oder Umkreis.
@export var reach := 0.0
## Stärke: Tempo- oder Feuerfaktor, Anteil am Schild oder an der Hülle, Zahl der Schüsse.
@export var power := 1.0
## Halbe Breite eines Strahls.
@export var width := 0.0
## Anteil des Schadens, den das Schiff dabei abwehrt.
@export_range(0, 1) var armor := 0.0

## Braucht einen Ort auf der Karte.
func aimed() -> bool:
	return kind == Kind.PROBE or kind == Kind.STRIKE or kind == Kind.JUMP or kind == Kind.LANCE
