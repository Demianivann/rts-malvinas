## Rival controlado por la máquina. Solo actúa sobre lo que su bando puede ver.
class_name IA
extends RefCounted

const RUTA := [Vector2(30, 26), Vector2(28, 36), Vector2(33, 45), Vector2(29, 53), Vector2(26, 62)]
const APOYO := ["mortero", "artilleria", "camion"]

## Segundos mínimos en cada etapa del avance.
const ESPERA := 60.0

var bando: int
var _reloj := 3.0
var _etapa := 0
var _inicio_etapa := 0.0


func _init(que_bando: int) -> void:
	bando = que_bando


func paso(juego: Juego, dt: float) -> void:
	_reloj -= dt
	if _reloj > 0.0 or juego.ganador >= 0:
		return
	_reloj = 2.0
	var propias := juego.de_bando(bando)
	var vistas := juego.de_bando(Datos.rival(bando)).filter(func(v): return juego.se_ve(bando, v))
	_apoyo_aereo(juego, vistas)
	_logistica(juego, propias)
	if bando == Juego.ATACANTE:
		_cubrirse(juego, propias, vistas)
	if bando == Juego.ATACANTE:
		_atacar(juego, propias)
	else:
		_defender(juego, propias, vistas)


## Avanza agrupado: espera a la mayoría y deja que morteros y artillería ablanden.
func _atacar(juego: Juego, propias: Array[Unidad]) -> void:
	var combate := propias.filter(func(u): return not APOYO.has(u.tipo))
	if combate.is_empty():
		return
	var meta: Vector2 = RUTA[_etapa]
	var llegadas := combate.filter(func(u): return u.pos.distance_to(meta) < 6.0).size()
	var en_etapa := juego.tiempo - _inicio_etapa
	if _etapa < RUTA.size() - 1 and ((llegadas * 10 >= combate.size() * 7 and en_etapa > ESPERA) or en_etapa > ESPERA * 2.5):
		_etapa += 1
		_inicio_etapa = juego.tiempo
		meta = RUTA[_etapa]
	var libres := combate.filter(func(u): return u.orden == Unidad.Orden.QUIETA and u.pos.distance_to(meta) > 3.0)
	juego.ordenar_mover(libres.map(func(u): return u.id), meta)
	# El apoyo sigue detrás, sin meterse en el frente.
	var atras: Vector2 = RUTA[maxi(0, _etapa - 1)] + Vector2(0, -4)
	for u in propias:
		if (u.tipo == "mortero" or u.tipo == "artilleria") and u.orden == Unidad.Orden.QUIETA and u.pos.distance_to(atras) > 7.0:
			juego.ordenar_mover([u.id], atras, false)


## Cada unidad mantiene su puesto; las reservas acuden al enemigo más adelantado.
func _defender(juego: Juego, propias: Array[Unidad], vistas: Array) -> void:
	if vistas.is_empty():
		return
	var amenaza: Unidad = vistas[0]
	for v in vistas:
		if v.pos.y > amenaza.pos.y:
			amenaza = v
	if amenaza.pos.y < 40.0:
		return
	for u in propias:
		if u.tipo == "infanteria" and u.orden == Unidad.Orden.QUIETA and u.pos.distance_to(amenaza.pos) < 16.0:
			juego.ordenar_mover([u.id], amenaza.pos)


## Si una sección queda suprimida, tira humo entre ella y el enemigo.
func _cubrirse(juego: Juego, propias: Array[Unidad], vistas: Array) -> void:
	for u in propias:
		if not u.suprimida() or u.humos <= 0:
			continue
		for v in vistas:
			var d: float = u.pos.distance_to(v.pos)
			if d < 8.0 and d > 3.0 and juego.hay_linea(u.pos, v.pos):
				juego.lanzar_humo([u.id], u.pos.move_toward(v.pos, d * 0.5))
				return


## Pide refuerzos y manda el camión a quien tiene poca munición.
func _logistica(juego: Juego, propias: Array[Unidad]) -> void:
	if juego.tiempo > 60.0:
		juego.pedir_refuerzo(bando)
	for c in propias:
		if c.tipo != "camion":
			continue
		var deposito: Vector2 = juego.depositos[bando].pos
		if c.carga < 10.0 or c.combustible < 30.0:
			juego.ordenar_mover([c.id], deposito, false)
			continue
		var peor: Unidad = null
		var peor_fraccion := 0.5
		for u in propias:
			var tope: int = u.ficha()["municion"]
			if tope > 0 and float(u.municion) / tope < peor_fraccion:
				peor = u
				peor_fraccion = float(u.municion) / tope
		if peor != null and c.pos.distance_to(peor.pos) > 2.0:
			juego.ordenar_mover([c.id], peor.pos, false)


func _apoyo_aereo(juego: Juego, vistas: Array) -> void:
	if juego.aereo_listo[bando] > 0.0 or vistas.is_empty():
		return
	var mejor: Unidad = null
	var mejor_n := 0
	for v in vistas:
		var cerca := vistas.filter(func(o): return o.pos.distance_to(v.pos) < 2.5).size()
		# No bombardear encima de las tropas propias.
		var propias_cerca := juego.de_bando(bando).any(func(u): return u.pos.distance_to(v.pos) < 3.5)
		if not propias_cerca and cerca > mejor_n:
			mejor = v
			mejor_n = cerca
	if mejor != null:
		juego.pedir_aereo(bando, mejor.pos)
