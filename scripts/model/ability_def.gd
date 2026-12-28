class_name AbilityDef
extends Resource
## Kommandofähigkeit oben links. Kostet Energie und hat eine Abklingzeit.

@export var id := ""
@export var title := ""
@export var hint := ""
@export var icon := ""
@export var energy := 30.0
@export var cooldown := 20.0
@export var reactor_level := 1
## Braucht einen Zielpunkt auf der Karte.
@export var targeted := false
