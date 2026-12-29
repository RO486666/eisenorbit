class_name WeaponDef
extends Resource
## Eine Waffe eines Schiffs. Ein Schiff kann mehrere tragen.

enum Kind { LASER, PLASMA, FLAK, ROCKET, BEAM }

@export var kind := Kind.LASER
@export var damage := 10.0
## Pause nach einer kompletten Salve in Sekunden.
@export var cooldown := 1.0
## Schüsse je Salve, verteilt auf die Türme.
@export var burst := 1
@export var burst_gap := 0.12
@export var reach := 300.0
@export var shot_speed := 900.0
## Schadensfaktor gegen kleine, mittlere, große Ziele und Stationen.
@export var versus := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
## Turmpositionen, relativ zur Schiffslänge (0,0 = Mitte, x nach vorn).
@export var mounts := PackedVector2Array([Vector2.ZERO])
## Nebenwaffen suchen sich eigene, möglichst kleine Ziele.
@export var secondary := false
## Länge des Rohrs, das sich zum Ziel dreht. Steht nicht in der Datei, sondern kommt mit den Türmen aus Guns.
var tube := 0.0
