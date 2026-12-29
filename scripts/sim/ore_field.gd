class_name OreField
extends RefCounted
## Abbaubarer Asteroid. Wächst sehr langsam nach.

var pos := Vector2.ZERO
var ore := 0.0
var ore_max := 0.0
var look := 0
var size := 1.0
var spin := 0.0
var miners := PackedInt32Array()   ## Drohnen je Mannschaft
var drill: Unit                    ## Bergwerk, das hier steht
