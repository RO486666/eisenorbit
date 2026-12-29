class_name MineField
extends RefCounted
## Ein Haufen Minen. Größere Schiffe lösen sie aus, Korvetten räumen sie, Jäger fliegen hindurch.

const R := 165.0
const COUNT := 9

var pos := Vector2.ZERO
var team := 0
var arm := 0.0            ## Sekunden, bis die Minen scharf sind
var seen := false         ## Der Gegner hat sie entdeckt.
var mines := PackedVector2Array()
