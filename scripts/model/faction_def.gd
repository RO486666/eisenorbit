class_name FactionDef
extends Resource
## Eine Fraktion: Werte gelten als Faktor auf alle Schiffe, dazu ein eigenes Spezialschiff.

@export var id := ""
@export var title := ""
@export_multiline var about := ""
@export var traits := ""
@export var icon := ""
## Name und Aussehen der Heimatwelt.
@export var home := ""
@export var home_look := "terra"
@export var special: ShipDef
## So heißt ihr Megaschiff.
@export var titan := ""
@export var hull := 1.0
@export var shield := 1.0
@export var damage := 1.0
@export var speed := 1.0
@export var cost := 1.0
@export var build_time := 1.0
## Anteil der Hülle, der pro Sekunde nachwächst.
@export var regen := 0.0
