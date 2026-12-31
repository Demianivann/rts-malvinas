class_name Unidad
extends RefCounted

enum Orden { QUIETA, MOVER, AVANZAR, ATACAR }

var id := 0
var tipo := ""
var bando := 0
var pos := Vector2.ZERO
var vida := 0.0
var orden := Orden.QUIETA
var destino := Vector2.ZERO
var camino := PackedVector2Array()
var objetivo := 0
var recarga := 0.0
var supresion := 0.0
## Segundos que lleva detenida (las armas de apoyo necesitan asentarse).
var detenida := 0.0
var municion := 0
var humos := 0
var combustible := 0.0
## Suministros que lleva un camión.
var carga := 0.0
## Segundos que lleva cavando; negativo si no está cavando.
var cavando := -1.0


func ficha() -> Dictionary:
	return Datos.tipos()[tipo]


func viva() -> bool:
	return vida > 0.0


func suprimida() -> bool:
	return supresion >= 60.0
