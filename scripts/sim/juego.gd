## Simulación completa del escenario, sin nada visual.
class_name Juego
extends RefCounted

## Paso fijo de la simulación, en segundos.
const PASO := 0.1
const DURACION := 900.0
const TOMA_NECESARIA := 30.0
const RECARGA_AEREA := 75.0
const DEMORA_AEREA := 4.0
const ASENTARSE := 1.5
const TIEMPO_CAVAR := 12.0
const COSTO_POSICION := 15.0
const COBERTURA_POSICION := 0.63
const COSTO_REFUERZO := 80.0
const MAX_REFUERZOS := 3
const RADIO_DEPOSITO := 4.0
const RADIO_CAMION := 2.5
const CARGA_CAMION := 120.0
## Suministros que cuesta llenar la munición de una unidad desde cero.
const COSTO_MUNICION := 20.0
const CONSUMO_COMBUSTIBLE := 1.6
const ALCANCE_HUMO := 7.0
const RADIO_HUMO := 1.8
const DURACION_HUMO := 22.0

var mapa := Mapa.new()
var unidades: Array[Unidad] = []
var tiempo := 0.0
var toma := 0.0
## -1 mientras la partida sigue.
var ganador := -1
var darwin_tomado := false
var aereo_listo := {Datos.Bando.ARGENTINA: 40.0, Datos.Bando.REINO_UNIDO: 20.0}
var ataques: Array[Dictionary] = []
var depositos := {
	Datos.Bando.ARGENTINA: {"pos": Vector2(24.5, 66.5), "suministros": 320.0, "combustible": 200.0},
	Datos.Bando.REINO_UNIDO: {"pos": Vector2(31.5, 2.5), "suministros": 420.0, "combustible": 260.0},
}
## Posiciones defensivas cavadas: {"pos", "bando"}.
var posiciones: Array[Dictionary] = []
## Cortinas de humo activas: {"pos", "resta"}.
var humos: Array[Dictionary] = []
var refuerzos := {Datos.Bando.ARGENTINA: 0, Datos.Bando.REINO_UNIDO: 0}
## Sucesos del último paso, para dibujar y avisar.
var sucesos: Array[Dictionary] = []
var azar := RandomNumberGenerator.new()
## Por bando: 1 si la celda está a la vista.
var vision := {}
var _por_id := {}
var _siguiente_id := 1
var _reloj_vision := 0.0

const ATACANTE := Datos.Bando.REINO_UNIDO
const DEFENSOR := Datos.Bando.ARGENTINA


func _init(semilla: int = 1982, desplegar: bool = true) -> void:
	azar.seed = semilla
	for b in [Datos.Bando.ARGENTINA, Datos.Bando.REINO_UNIDO]:
		var v := PackedByteArray()
		v.resize(Mapa.ANCHO * Mapa.ALTO)
		vision[b] = v
	if desplegar:
		_desplegar()
	actualizar_vision()


func _desplegar() -> void:
	var arg := Datos.Bando.ARGENTINA
	var gb := Datos.Bando.REINO_UNIDO
	var darwin := Mapa.en_grilla("Darwin")
	var pradera := Mapa.en_grilla("Pradera del Ganso")
	for p in [Vector2(24, 39), Vector2(34, 40), Vector2(19, 39), darwin + Vector2(-1, 0),
			pradera + Vector2(-1, -2)]:
		crear("infanteria", arg, p)
	for p in [Vector2(29, 39), Vector2(18, 41), pradera + Vector2(-3, -5)]:
		crear("ametralladora", arg, p)
	crear("mortero", arg, Vector2(30, 44))
	crear("artilleria", arg, pradera + Vector2(0, 3))
	crear("antiaerea", arg, Vector2(20, 57))
	crear("camion", arg, pradera + Vector2(-1, 2))
	for u in de_bando(arg):
		if u.ficha()["cava"]:
			posiciones.append({"pos": u.pos, "bando": arg})
	for i in 12:
		crear("infanteria", gb, Vector2(23 + (i % 6) * 3, 4 + (i / 6) * 3))
	for p in [Vector2(27, 9), Vector2(31, 9), Vector2(37, 6)]:
		crear("ametralladora", gb, p)
	crear("mortero", gb, Vector2(29, 3))
	crear("mortero", gb, Vector2(34, 3))
	crear("artilleria", gb, Vector2(31, 1))
	crear("camion", gb, Vector2(36, 3))


func crear(tipo: String, bando: int, donde: Vector2) -> Unidad:
	var u := Unidad.new()
	u.id = _siguiente_id
	_siguiente_id += 1
	u.tipo = tipo
	u.bando = bando
	u.pos = Vector2(mapa.cercana(Mapa.celda_de(donde))) + Vector2(0.5, 0.5)
	u.destino = u.pos
	u.vida = u.ficha()["vida"]
	u.municion = u.ficha()["municion"]
	u.humos = u.ficha().get("humos", 0)
	u.combustible = u.ficha()["combustible"]
	u.carga = CARGA_CAMION if tipo == "camion" else 0.0
	u.detenida = ASENTARSE
	unidades.append(u)
	_por_id[u.id] = u
	return u


func unidad(id: int) -> Unidad:
	var u: Unidad = _por_id.get(id)
	return u if u != null and u.viva() else null


func de_bando(bando: int) -> Array[Unidad]:
	var res: Array[Unidad] = []
	for u in unidades:
		if u.bando == bando and u.viva():
			res.append(u)
	return res


# --- Órdenes ---

## Mueve el grupo en formación. Con `avanzar` las unidades se detienen a combatir.
func ordenar_mover(ids: Array, destino: Vector2, avanzar: bool = true) -> void:
	var lado := ceili(sqrt(ids.size()))
	var i := 0
	for id in ids:
		var u := unidad(id)
		if u == null:
			continue
		var hueco := Vector2(i % lado, i / lado) - Vector2.ONE * (lado - 1) * 0.5
		i += 1
		u.orden = Unidad.Orden.AVANZAR if avanzar else Unidad.Orden.MOVER
		u.objetivo = 0
		u.cavando = -1.0
		u.camino = mapa.camino(u.pos, destino + hueco * 1.8)
		u.destino = u.camino[-1] if not u.camino.is_empty() else u.pos


func ordenar_atacar(ids: Array, objetivo: int) -> void:
	for id in ids:
		var u := unidad(id)
		if u != null and unidad(objetivo) != null:
			u.orden = Unidad.Orden.ATACAR
			u.objetivo = objetivo
			u.cavando = -1.0
			u.camino = PackedVector2Array()


func ordenar_alto(ids: Array) -> void:
	for id in ids:
		var u := unidad(id)
		if u != null:
			u.orden = Unidad.Orden.QUIETA
			u.objetivo = 0
			u.cavando = -1.0
			u.camino = PackedVector2Array()


func posicion_en(p: Vector2) -> bool:
	return posiciones.any(func(o): return o.pos.distance_to(p) <= 0.8)


## Las unidades que pueden cavar levantan una posición donde están.
func ordenar_cavar(ids: Array) -> int:
	var n := 0
	for id in ids:
		var u := unidad(id)
		if u == null or not u.ficha()["cava"] or u.cavando >= 0.0 or posicion_en(u.pos):
			continue
		if depositos[u.bando].suministros < COSTO_POSICION:
			break
		depositos[u.bando].suministros -= COSTO_POSICION
		ordenar_alto([id])
		u.cavando = 0.0
		n += 1
	return n


## La unidad elegida más cercana con granadas lanza humo sobre el punto.
func lanzar_humo(ids: Array, donde: Vector2) -> Unidad:
	var mejor: Unidad = null
	for id in ids:
		var u := unidad(id)
		if u == null or u.humos <= 0 or u.pos.distance_to(donde) > ALCANCE_HUMO:
			continue
		if mejor == null or u.pos.distance_to(donde) < mejor.pos.distance_to(donde):
			mejor = u
	if mejor != null:
		mejor.humos -= 1
		humos.append({"pos": donde, "resta": DURACION_HUMO})
		sucesos.append({"clase": "humo", "bando": mejor.bando, "desde": mejor.pos, "pos": donde})
	return mejor


## El humo corta la línea de tiro directo, para los dos bandos.
func hay_linea(desde: Vector2, hasta: Vector2) -> bool:
	return not humos.any(func(h):
		var cerca := Geometry2D.get_closest_point_to_segment(h.pos, desde, hasta)
		return cerca.distance_to(h.pos) < RADIO_HUMO and desde.distance_to(hasta) > 1.5)


## Trae una sección de infantería al depósito propio.
func pedir_refuerzo(bando: int) -> Unidad:
	var d: Dictionary = depositos[bando]
	if ganador >= 0 or refuerzos[bando] >= MAX_REFUERZOS or d.suministros < COSTO_REFUERZO:
		return null
	d.suministros -= COSTO_REFUERZO
	refuerzos[bando] += 1
	return crear("infanteria", bando, d.pos + Vector2(refuerzos[bando] - 2, 0))


func pedir_aereo(bando: int, donde: Vector2) -> bool:
	if ganador >= 0 or aereo_listo[bando] > 0.0:
		return false
	aereo_listo[bando] = RECARGA_AEREA
	ataques.append({"bando": bando, "pos": donde, "falta": DEMORA_AEREA})
	sucesos.append({"clase": "aereo", "bando": bando, "pos": donde})
	return true


# --- Paso de simulación ---

func paso(dt: float) -> void:
	sucesos = sucesos.filter(func(s): return s.clase == "aereo" and s.get("nuevo", true))
	for s in sucesos:
		s["nuevo"] = false
	if ganador >= 0:
		return
	tiempo += dt
	_reloj_vision -= dt
	if _reloj_vision <= 0.0:
		actualizar_vision()
		_reloj_vision = 0.25
	for b in aereo_listo:
		aereo_listo[b] = maxf(0.0, aereo_listo[b] - dt)
	for u in unidades:
		if u.viva():
			_actuar(u, dt)
	_separar(dt)
	for h in humos:
		h.resta -= dt
	humos = humos.filter(func(h): return h.resta > 0.0)
	_logistica(dt)
	_resolver_aereos(dt)
	_objetivos(dt)


func _actuar(u: Unidad, dt: float) -> void:
	u.recarga = maxf(0.0, u.recarga - dt)
	u.supresion = maxf(0.0, u.supresion - 9.0 * dt)
	var f := u.ficha()
	if u.cavando >= 0.0:
		u.cavando += dt
		if u.cavando >= TIEMPO_CAVAR:
			u.cavando = -1.0
			posiciones.append({"pos": u.pos, "bando": u.bando})
	var blanco := unidad(u.objetivo)
	if u.orden == Unidad.Orden.ATACAR:
		if blanco == null:
			u.orden = Unidad.Orden.QUIETA
			u.objetivo = 0
		elif en_alcance(u, blanco) and se_ve(u.bando, blanco) and (f["indirecto"] or hay_linea(u.pos, blanco.pos)):
			u.camino = PackedVector2Array()
		elif u.camino.is_empty() or u.destino.distance_to(blanco.pos) > 2.0:
			u.camino = mapa.camino(u.pos, blanco.pos)
			u.destino = blanco.pos
	# Al moverse sin avanzar no se dispara.
	if u.orden != Unidad.Orden.MOVER and u.cavando < 0.0 and u.municion > 0:
		if blanco == null or u.orden != Unidad.Orden.ATACAR:
			blanco = _buscar_blanco(u)
		if blanco != null and en_alcance(u, blanco) and se_ve(u.bando, blanco) \
				and (f["indirecto"] or hay_linea(u.pos, blanco.pos)):
			_disparar(u, blanco)
			if u.orden == Unidad.Orden.AVANZAR:
				u.detenida += dt
				return
	_moverse(u, f, dt)


func _moverse(u: Unidad, f: Dictionary, dt: float) -> void:
	if u.camino.is_empty():
		u.detenida += dt
		if u.orden == Unidad.Orden.MOVER or u.orden == Unidad.Orden.AVANZAR:
			u.orden = Unidad.Orden.QUIETA
		return
	if f["combustible"] > 0 and u.combustible <= 0.0:
		return
	u.detenida = 0.0
	var t := mapa.terreno(Mapa.celda_de(u.pos))
	var vel: float = f["vel"] / Mapa.COSTO.get(t, 1.0)
	if u.suprimida():
		vel *= 0.35
	var resto := vel * dt
	if f["combustible"] > 0:
		u.combustible = maxf(0.0, u.combustible - resto * CONSUMO_COMBUSTIBLE)
	while resto > 0.0 and not u.camino.is_empty():
		var d := u.pos.distance_to(u.camino[0])
		if d <= resto:
			u.pos = u.camino[0]
			u.camino.remove_at(0)
			resto -= d
		else:
			u.pos = u.pos.move_toward(u.camino[0], resto)
			resto = 0.0


func en_alcance(u: Unidad, v: Unidad) -> bool:
	var f := u.ficha()
	var d := u.pos.distance_to(v.pos)
	var extra := 1.0 if mapa.terreno(Mapa.celda_de(u.pos)) == Mapa.Terreno.COLINA else 0.0
	return d <= f["alcance"] + extra and d >= f["minimo"]


func _buscar_blanco(u: Unidad) -> Unidad:
	var mejor: Unidad = null
	var mejor_d := INF
	for v in unidades:
		if v.bando == u.bando or not v.viva() or not en_alcance(u, v) or not se_ve(u.bando, v):
			continue
		if not u.ficha()["indirecto"] and not hay_linea(u.pos, v.pos):
			continue
		# Las armas de área no eligen solas un blanco pegado a tropas propias.
		var area: float = u.ficha()["area"]
		if area > 0.0 and unidades.any(func(p): return p.bando == u.bando and p.viva() and p.pos.distance_to(v.pos) <= area + 0.7):
			continue
		var d := u.pos.distance_squared_to(v.pos)
		if d < mejor_d:
			mejor_d = d
			mejor = v
	return mejor


func _disparar(u: Unidad, v: Unidad) -> void:
	var f := u.ficha()
	if u.recarga > 0.0 or (f["indirecto"] and u.detenida < ASENTARSE):
		return
	u.recarga = f["cadencia"] * (1.8 if u.suprimida() else 1.0)
	u.municion -= 1
	if f["area"] > 0.0:
		var caida := v.pos + Vector2(azar.randf_range(-0.7, 0.7), azar.randf_range(-0.7, 0.7))
		sucesos.append({"clase": "tiro", "bando": u.bando, "desde": u.pos, "hasta": caida, "area": f["area"]})
		explosion(caida, f["area"], f["dano"], f["supresion"])
	else:
		sucesos.append({"clase": "tiro", "bando": u.bando, "desde": u.pos, "hasta": v.pos, "area": 0.0})
		_danar(v, f["dano"] * azar.randf_range(0.6, 1.4), f["supresion"])


## Daño en área. Afecta a cualquiera, también a las tropas propias.
func explosion(donde: Vector2, radio: float, dano: float, supresion: float) -> void:
	for v in unidades:
		var d := v.pos.distance_to(donde)
		if v.viva() and d <= radio:
			var fuerza := 1.0 - 0.5 * d / radio
			_danar(v, dano * fuerza, supresion * fuerza)


func _danar(v: Unidad, dano: float, supresion: float) -> void:
	var cubre: float = Mapa.COBERTURA.get(mapa.terreno(Mapa.celda_de(v.pos)), 0.0)
	if posicion_en(v.pos):
		cubre = maxf(cubre, COBERTURA_POSICION)
	v.vida -= dano * (1.0 - cubre)
	v.supresion = minf(100.0, v.supresion + supresion * (1.0 - cubre))
	if not v.viva():
		sucesos.append({"clase": "baja", "bando": v.bando, "pos": v.pos, "tipo": v.tipo})


func _resolver_aereos(dt: float) -> void:
	for a in ataques:
		a["falta"] -= dt
		if a["falta"] > 0.0:
			continue
		# Cada antiaéreo enemigo que cubre la zona puede hacer abortar la pasada.
		var abortado := false
		for u in de_bando(Datos.rival(a.bando)):
			if u.tipo == "antiaerea" and u.pos.distance_to(a.pos) <= 12.0 and azar.randf() < 0.45:
				abortado = true
		if abortado:
			sucesos.append({"clase": "abortado", "bando": a.bando, "pos": a.pos})
		else:
			for i in 3:
				var p: Vector2 = a.pos + Vector2(0, (i - 1) * 1.6)
				sucesos.append({"clase": "bomba", "bando": a.bando, "pos": p})
				explosion(p, 1.5, 26.0, 55.0)
	ataques = ataques.filter(func(a): return a.falta > 0.0)


func _sin_combate(bando: int) -> bool:
	return not de_bando(bando).any(func(u): return u.tipo != "camion")


func _hay_en(lugar: String, bando: int) -> bool:
	var z: Dictionary = mapa.lugares[lugar]
	return de_bando(bando).any(func(u): return u.tipo != "camion" and u.pos.distance_to(z.centro) <= z.radio)


func _objetivos(dt: float) -> void:
	if not darwin_tomado and _hay_en("Darwin", ATACANTE) and not _hay_en("Darwin", DEFENSOR):
		darwin_tomado = true
		aereo_listo[ATACANTE] = 0.0
		sucesos.append({"clase": "darwin"})
	var tiene := _hay_en("Pradera del Ganso", ATACANTE)
	if tiene and not _hay_en("Pradera del Ganso", DEFENSOR):
		toma += dt
	elif not tiene:
		toma = maxf(0.0, toma - dt)
	if toma >= TOMA_NECESARIA or _sin_combate(DEFENSOR):
		ganador = ATACANTE
	elif tiempo >= DURACION or _sin_combate(ATACANTE):
		ganador = DEFENSOR


## Evita que las unidades detenidas queden apiladas en el mismo lugar.
func _separar(dt: float) -> void:
	for i in unidades.size():
		var a := unidades[i]
		if not a.viva() or not a.camino.is_empty() or a.cavando >= 0.0:
			continue
		for k in unidades.size():
			var b := unidades[k]
			if k == i or not b.viva():
				continue
			var d := a.pos.distance_to(b.pos)
			if d >= 1.0:
				continue
			var dir := (a.pos - b.pos) / d if d > 0.01 else Vector2.from_angle(a.id * 2.4)
			var nueva := a.pos + dir * dt * 0.6
			if mapa.transitable(Mapa.celda_de(nueva)):
				a.pos = nueva


# --- Logística ---

## Depósitos y camiones reponen munición; el depósito además carga a los camiones.
func _logistica(dt: float) -> void:
	for u in unidades:
		if not u.viva():
			continue
		var d: Dictionary = depositos[u.bando]
		var en_deposito := u.pos.distance_to(d.pos) <= RADIO_DEPOSITO
		if u.tipo == "camion":
			if en_deposito:
				var sube := minf(minf(30.0 * dt, CARGA_CAMION - u.carga), d.suministros)
				u.carga += sube
				d.suministros -= sube
				var nafta := minf(minf(25.0 * dt, u.ficha()["combustible"] - u.combustible), d.combustible)
				u.combustible += nafta
				d.combustible -= nafta
			continue
		var tope: int = u.ficha()["municion"]
		if u.municion >= tope:
			continue
		# Una unidad por vez recibe un décimo de su dotación por segundo.
		if en_deposito:
			d.suministros = _abastecer(u, d.suministros, dt)
			continue
		for c in unidades:
			if c.tipo == "camion" and c.bando == u.bando and c.viva() and c.carga > 0.0 \
					and c.pos.distance_to(u.pos) <= RADIO_CAMION:
				c.carga = _abastecer(u, c.carga, dt)
				break


## Devuelve lo que queda del origen después de cargar.
func _abastecer(u: Unidad, disponible: float, dt: float) -> float:
	var tope: int = u.ficha()["municion"]
	var lote := maxi(1, ceili(tope * 0.1))
	var precio := COSTO_MUNICION * lote / tope
	if disponible < precio or azar.randf() > dt:
		return disponible
	u.municion = mini(tope, u.municion + lote)
	return disponible - precio


# --- Niebla de guerra ---

func actualizar_vision() -> void:
	for b in vision:
		var v: PackedByteArray = vision[b]
		v.fill(0)
		for u in unidades:
			if u.bando != b or not u.viva():
				continue
			var r: float = u.ficha()["vista"]
			if mapa.terreno(Mapa.celda_de(u.pos)) == Mapa.Terreno.COLINA:
				r += 2.0
			for y in range(maxi(0, int(u.pos.y - r)), mini(Mapa.ALTO, int(u.pos.y + r) + 1)):
				var dy := y + 0.5 - u.pos.y
				var medio := sqrt(maxf(0.0, r * r - dy * dy))
				for x in range(maxi(0, int(u.pos.x - medio)), mini(Mapa.ANCHO, int(u.pos.x + medio) + 1)):
					v[y * Mapa.ANCHO + x] = 1
		vision[b] = v


func celda_visible(bando: int, c: Vector2i) -> bool:
	return mapa.dentro(c) and vision[bando][c.y * Mapa.ANCHO + c.x] == 1


## El matorral y las casas ocultan a quien está adentro salvo de cerca.
func se_ve(bando: int, v: Unidad) -> bool:
	if v.bando == bando:
		return true
	var c := Mapa.celda_de(v.pos)
	if not celda_visible(bando, c):
		return false
	var t := mapa.terreno(c)
	if t != Mapa.Terreno.MATORRAL and t != Mapa.Terreno.CASAS:
		return true
	return unidades.any(func(u): return u.bando == bando and u.viva() and u.pos.distance_to(v.pos) <= 4.5)
