class_name OreField
extends RefCounted
## Abbaubarer Asteroid, wächst sehr langsam nach. Oder das Wrack eines Großschiffs, das ist irgendwann leer.

var pos := Vector2.ZERO
var ore := 0.0
var ore_max := 0.0
var look := 0
var size := 1.0
var spin := 0.0
var miners := PackedInt32Array()   ## Drohnen je Mannschaft
var hulk: ShipDef                  ## Wrack von diesem Bauplan, sonst null
var rot := 0.0                     ## Lage des Wracks
var team := 0                      ## wem es gehört hat
var slide := Vector2.ZERO          ## so weit ist das Wrack ausgetrieben, bis es hier lag
var born := 0.0                    ## seit wann es dort liegt
var hot := 0                       ## Seiten, für deren Drohnen es dort gerade zu gefährlich ist, als Bits
var drill: Unit                    ## Bergwerk, das hier steht
