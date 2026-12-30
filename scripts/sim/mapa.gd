## Terreno del escenario. La costa es la real del istmo de Darwin (OpenStreetMap),
## a 125 m por celda. Relieve, matorral y turba siguen siendo aproximados.
class_name Mapa
extends RefCounted

enum Terreno { AGUA, PASTO, TURBA, COLINA, MATORRAL, CASAS, PISTA, SENDERO }

const ANCHO := 48
const ALTO := 72
## Recorte geográfico del escenario, en grados. Las celdas resultan cuadradas.
const OESTE := -59.02
const ESTE := -58.933
const NORTE := -51.757
const SUR := -51.838
## Subdivisiones por celda de la máscara de costa (para dibujarla con detalle).
const FINO := 3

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
var lugares := {}
var rotulos := {}
## Máscara de tierra con FINO subdivisiones por celda.
var tierra_fina := PackedByteArray()
## Recorrido del sendero principal, para dibujarlo.
var sendero := PackedVector2Array()
static var _cache_fina := PackedByteArray()


func _init() -> void:
	celdas.resize(ANCHO * ALTO)
	tierra_fina = _mascara_costa()
	for y in ALTO:
		for x in ANCHO:
			var secas := 0
			for dy in FINO:
				for dx in FINO:
					secas += tierra_fina[(y * FINO + dy) * ANCHO * FINO + x * FINO + dx]
			celdas[y * ANCHO + x] = Terreno.PASTO if secas * 2 >= FINO * FINO else Terreno.AGUA
	var darwin := en_grilla("Darwin")
	var pradera := en_grilla("Pradera del Ganso")
	lugares = {
		"Darwin": {"centro": darwin, "radio": 4.0},
		"Pradera del Ganso": {"centro": pradera, "radio": 5.0},
	}
	# Los que no tienen coordenada documentada van ubicados a ojo.
	rotulos = {
		"Darwin": darwin, "Pradera del Ganso": pradera,
		"Aeródromo (BAM Cóndor)": Vector2(20, 57), "Boca House (aprox.)": Vector2(18, 40),
		"Colina Darwin (aprox.)": Vector2(30, 36), "Casa Burntside (aprox.)": Vector2(30, 7),
	}
	_mancha(Vector2(24, 14), 6, 4, Terreno.TURBA)
	_mancha(Vector2(38, 22), 4, 5, Terreno.TURBA)
	_mancha(Vector2(24, 46), 4, 3, Terreno.TURBA)
	_mancha(Vector2(22, 58), 4, 2, Terreno.TURBA)
	_mancha(Vector2(31, 36), 5, 3, Terreno.COLINA)
	_mancha(Vector2(22, 30), 4, 3, Terreno.COLINA)
	_mancha(Vector2(34, 10), 3, 2, Terreno.COLINA)
	# Línea de matorral (aulagas) que cruza el istmo.
	for x in range(18, 40):
		if x % 7 != 3:
			_poner(x, 41 + (1 if x > 30 else 0), Terreno.MATORRAL)
	_mancha(Vector2(38, 30), 2, 2, Terreno.MATORRAL)
	for p in [darwin, darwin + Vector2(-1, 2), darwin + Vector2(1, -2), Vector2(18, 40), Vector2(30, 8),
			pradera, pradera + Vector2(-2, 0), pradera + Vector2(-3, 2), pradera + Vector2(0, -2),
			pradera + Vector2(-2, 3)]:
		_mancha(p, 1, 1, Terreno.CASAS)
	for i in 12:
		_poner(15 + i, 59 - i / 3, Terreno.PISTA)
		_poner(15 + i, 60 - i / 3, Terreno.PISTA)
	sendero = PackedVector2Array([Vector2(30, 0), Vector2(31, 14), Vector2(27, 26), Vector2(26, 34), Vector2(27, 42),
		darwin, Vector2(29, 52), pradera])
	_sendero(sendero)
	_preparar_astar()


## Posición de un lugar real en celdas del escenario.
static func en_grilla(nombre: String) -> Vector2:
	var c: Array = Geo.lugares()[nombre]
	return Vector2((c[1] - OESTE) / (ESTE - OESTE) * ANCHO, (NORTE - c[0]) / (NORTE - SUR) * ALTO)


static func _mascara_costa() -> PackedByteArray:
	if _cache_fina.is_empty():
		_cache_fina = mascara(Rect2i(0, 0, ANCHO, ALTO), FINO)
	return _cache_fina


## Máscara de tierra de una zona, dada en celdas, con `sub` muestras por celda.
static func mascara(zona: Rect2i, sub: int) -> PackedByteArray:
	var paso_lon := (ESTE - OESTE) / ANCHO
	var paso_lat := (NORTE - SUR) / ALTO
	var oeste := OESTE + zona.position.x * paso_lon
	var norte := NORTE - zona.position.y * paso_lat
	var limites := Rect2(oeste, norte - zona.size.y * paso_lat, zona.size.x * paso_lon, zona.size.y * paso_lat)
	var an := zona.size.x * sub
	var al := zona.size.y * sub
	var m := PackedByteArray()
	m.resize(an * al)
	for isla in Geo.islas():
		var r := Rect2(isla[0], Vector2.ZERO)
		for p in isla:
			r = r.expand(p)
		if not r.intersects(limites):
			continue
		# Barrido por filas: se llena entre cruces alternos del contorno.
		for y in al:
			var lat: float = norte - (y + 0.5) / sub * paso_lat
			var cruces := PackedFloat64Array()
			for i in isla.size():
				var a := isla[i]
				var b := isla[(i + 1) % isla.size()]
				if (a.y > lat) != (b.y > lat):
					cruces.append((a.x + (lat - a.y) / (b.y - a.y) * (b.x - a.x) - oeste) / paso_lon * sub)
			cruces.sort()
			for i in range(0, cruces.size() - 1, 2):
				for x in range(maxi(0, ceili(cruces[i] - 0.5)), mini(an, floori(cruces[i + 1] - 0.5) + 1)):
					m[y * an + x] = 1
	return m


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


func _poner(x: int, y: int, t: int) -> void:
	if dentro(Vector2i(x, y)) and celdas[y * ANCHO + x] != Terreno.AGUA:
		celdas[y * ANCHO + x] = t


func _mancha(centro: Vector2, rx: int, ry: int, t: int) -> void:
	for dy in range(-ry, ry + 1):
		for dx in range(-rx, rx + 1):
			if Vector2(float(dx) / (rx + 0.3), float(dy) / (ry + 0.3)).length() <= 1.0:
				_poner(int(centro.x) + dx, int(centro.y) + dy, t)


func _sendero(puntos: PackedVector2Array) -> void:
	for i in puntos.size() - 1:
		var a: Vector2 = puntos[i]
		var b: Vector2 = puntos[i + 1]
		var pasos := int(a.distance_to(b) * 2)
		for s in pasos + 1:
			var p := a.lerp(b, float(s) / pasos).round()
			var t: int = terreno(Vector2i(p))
			if t == Terreno.PASTO or t == Terreno.TURBA:
				_poner(int(p.x), int(p.y), Terreno.SENDERO)
