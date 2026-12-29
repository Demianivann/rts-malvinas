## Terreno del escenario. Geografía estilizada del istmo de Darwin:
## es una aproximación jugable, todavía no sale de un modelo de elevación real.
class_name Mapa
extends RefCounted

enum Terreno { AGUA, PASTO, TURBA, COLINA, MATORRAL, CASAS, PISTA, SENDERO }

const ANCHO := 48
const ALTO := 72

## Costo de movimiento (1 = normal). El agua no se puede cruzar.
const COSTO := {
	Terreno.PASTO: 1.0, Terreno.TURBA: 1.8, Terreno.COLINA: 1.5,
	Terreno.MATORRAL: 1.6, Terreno.CASAS: 1.2, Terreno.PISTA: 0.8, Terreno.SENDERO: 0.7,
}
## Fracción del daño que absorbe la cobertura.
const COBERTURA := {
	Terreno.COLINA: 0.25, Terreno.MATORRAL: 0.3, Terreno.CASAS: 0.45,
}

var celdas := PackedByteArray()
var astar := AStarGrid2D.new()

## Zonas de objetivo: centro y radio, en celdas.
var lugares := {
	"Darwin": {"centro": Vector2(31, 47), "radio": 4.0},
	"Pradera del Ganso": {"centro": Vector2(20, 61), "radio": 5.0},
}
var rotulos := {
	"Darwin": Vector2(31, 45), "Pradera del Ganso": Vector2(20, 58),
	"Aeródromo (BAM Cóndor)": Vector2(16, 51), "Boca House": Vector2(11, 37),
	"Colina Darwin": Vector2(27, 36), "Casa Burntside": Vector2(28, 8),
}

# Costa oeste y este del istmo: pares [fila, columna] interpolados.
const _OESTE := [[0, 9], [10, 7], [22, 12], [36, 6], [46, 9], [54, 6], [66, 10], [71, 16]]
const _ESTE := [[0, 38], [12, 41], [24, 34], [34, 39], [46, 37], [54, 31], [62, 33], [71, 27]]


func _init() -> void:
	celdas.resize(ANCHO * ALTO)
	for y in ALTO:
		var oeste := _interpolar(_OESTE, y)
		var este := _interpolar(_ESTE, y)
		for x in ANCHO:
			celdas[y * ANCHO + x] = Terreno.PASTO if x >= oeste and x <= este else Terreno.AGUA
	_mancha(Vector2(18, 14), 6, 4, Terreno.TURBA)
	_mancha(Vector2(32, 22), 4, 5, Terreno.TURBA)
	_mancha(Vector2(14, 44), 4, 3, Terreno.TURBA)
	_mancha(Vector2(26, 54), 5, 3, Terreno.TURBA)
	_mancha(Vector2(26, 36), 7, 3, Terreno.COLINA)
	_mancha(Vector2(15, 30), 4, 3, Terreno.COLINA)
	_mancha(Vector2(22, 10), 3, 2, Terreno.COLINA)
	# Línea de matorral (aulagas) que cruza el istmo.
	for x in range(18, 36):
		if x % 7 != 3:
			_poner(x, 40 + (1 if x > 27 else 0), Terreno.MATORRAL)
	_mancha(Vector2(31, 30), 2, 2, Terreno.MATORRAL)
	for p in [Vector2(30, 46), Vector2(32, 48), Vector2(33, 46), Vector2(11, 38), Vector2(28, 9),
			Vector2(19, 60), Vector2(21, 60), Vector2(18, 62), Vector2(22, 63), Vector2(20, 64)]:
		_mancha(p, 1, 1, Terreno.CASAS)
	for i in 12:
		_poner(11 + i, 53 - i / 3, Terreno.PISTA)
		_poner(11 + i, 54 - i / 3, Terreno.PISTA)
	_sendero([Vector2(28, 0), Vector2(27, 14), Vector2(23, 24), Vector2(22, 34), Vector2(24, 44),
		Vector2(30, 47), Vector2(25, 55), Vector2(20, 61)])
	_preparar_astar()


func dentro(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < ANCHO and c.y < ALTO


func terreno(c: Vector2i) -> int:
	return celdas[c.y * ANCHO + c.x] if dentro(c) else Terreno.AGUA


func transitable(c: Vector2i) -> bool:
	return terreno(c) != Terreno.AGUA


static func celda_de(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.y))


## Celda transitable más cercana a la pedida.
func cercana(c: Vector2i) -> Vector2i:
	c = c.clamp(Vector2i.ZERO, Vector2i(ANCHO - 1, ALTO - 1))
	if transitable(c):
		return c
	for r in range(1, maxi(ANCHO, ALTO)):
		var mejor := Vector2i(-1, -1)
		var mejor_d := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if transitable(n) and Vector2(dx, dy).length() < mejor_d:
					mejor_d = Vector2(dx, dy).length()
					mejor = n
		if mejor.x >= 0:
			return mejor
	return c


## Puntos (centros de celda) a recorrer desde `desde` hasta `hasta`.
func camino(desde: Vector2, hasta: Vector2) -> PackedVector2Array:
	var a := cercana(celda_de(desde))
	var b := cercana(celda_de(hasta))
	var res := PackedVector2Array()
	for c in astar.get_id_path(a, b):
		res.append(Vector2(c) + Vector2(0.5, 0.5))
	if res.size() > 1:
		res.remove_at(0)
	return res


func _preparar_astar() -> void:
	astar.region = Rect2i(0, 0, ANCHO, ALTO)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in ALTO:
		for x in ANCHO:
			var c := Vector2i(x, y)
			if transitable(c):
				astar.set_point_weight_scale(c, COSTO[terreno(c)])
			else:
				astar.set_point_solid(c)


static func _interpolar(puntos: Array, y: int) -> float:
	for i in puntos.size() - 1:
		if y <= puntos[i + 1][0]:
			var t: float = float(y - puntos[i][0]) / (puntos[i + 1][0] - puntos[i][0])
			return lerpf(puntos[i][1], puntos[i + 1][1], t)
	return puntos[-1][1]


func _poner(x: int, y: int, t: int) -> void:
	if dentro(Vector2i(x, y)) and celdas[y * ANCHO + x] != Terreno.AGUA:
		celdas[y * ANCHO + x] = t


func _mancha(centro: Vector2, rx: int, ry: int, t: int) -> void:
	for dy in range(-ry, ry + 1):
		for dx in range(-rx, rx + 1):
			if Vector2(float(dx) / (rx + 0.3), float(dy) / (ry + 0.3)).length() <= 1.0:
				_poner(int(centro.x) + dx, int(centro.y) + dy, t)


func _sendero(puntos: Array) -> void:
	for i in puntos.size() - 1:
		var a: Vector2 = puntos[i]
		var b: Vector2 = puntos[i + 1]
		var pasos := int(a.distance_to(b) * 2)
		for s in pasos + 1:
			var p := a.lerp(b, float(s) / pasos).round()
			var t: int = terreno(Vector2i(p))
			if t == Terreno.PASTO or t == Terreno.TURBA:
				_poner(int(p.x), int(p.y), Terreno.SENDERO)
