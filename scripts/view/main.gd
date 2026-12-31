## Une la simulación con la presentación y traduce mouse, teclado y tacto a órdenes.
extends Node

const RADIO_TOQUE := 44.0
const UMBRAL_ARRASTRE := 14.0

var juego: Juego
var ia: IA
var jugador := Datos.Bando.ARGENTINA
var seleccion: Array = []
var pausado := false

var mundo := Node3D.new()
var terreno: Terreno3D
var camara: CamaraRTS
var efectos: Efectos
var trayectos: Trayectos
var sonido := Sonido.new()
var hud := Hud.new()
var recuadro := ReferenceRect.new()

var _fichas := {}
var _marcas := Node3D.new()
var _posiciones_dibujadas := 0
var _zonas_rotulos: Array[Label3D] = []
var _resto := 0.0
var _reloj_niebla := 0.0
var _terminado := false
var _dedos := {}
var _inicio := Vector2.ZERO
var _arrastrando := false
var _gesto_multiple := false
var _raton := false


func _ready() -> void:
	add_child(mundo)
	add_child(hud)
	add_child(sonido)
	hud.tarjeta.connect(_elegir_tarjeta)
	recuadro.editor_only = false
	recuadro.border_color = Color("f2e86d")
	recuadro.border_width = 2.0
	recuadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recuadro.visible = false
	hud.add_child(recuadro)
	hud.elegido.connect(empezar)
	hud.accion.connect(_accion)
	hud.ver.connect(func(p): camara.foco = p; camara.aplicar())
	hud.menu()


func empezar(bando: int, semilla: int = -1) -> void:
	_limpiar()
	jugador = bando
	juego = Juego.new(semilla if semilla >= 0 else int(Time.get_ticks_usec()))
	ia = IA.new(Datos.rival(bando))

	var entorno := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("8795a0")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("9fb0c6")
	e.ambient_light_energy = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.25
	e.tonemap_white = 4.0
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("95a2ab")
	e.fog_depth_begin = 40.0
	e.fog_depth_end = 150.0
	entorno.environment = e
	mundo.add_child(entorno)
	# Sol bajo de otoño: sombras largas.
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-30, -48, 0)
	sol.light_color = Color("ffebd0")
	sol.light_energy = 1.35
	sol.shadow_enabled = true
	sol.shadow_opacity = 0.75
	sol.directional_shadow_max_distance = 55.0
	mundo.add_child(sol)

	var altos := Opciones.activa("graficos")
	sol.shadow_enabled = altos
	get_viewport().scaling_3d_scale = 1.0 if altos else 0.75
	sonido.activo = Opciones.activa("sonido")
	sonido.ambiente(true)

	terreno = Terreno3D.new()
	terreno.liviano = not altos
	mundo.add_child(terreno)
	terreno.construir(juego.mapa)
	camara = CamaraRTS.new()
	camara.terreno = terreno
	camara.foco = Vector2(27, 57) if bando == Datos.Bando.ARGENTINA else Vector2(30, 10)
	camara.distancia = 19.0
	mundo.add_child(camara)
	camara.make_current()
	_marcas = Node3D.new()
	mundo.add_child(_marcas)
	efectos = Efectos.new()
	efectos.terreno = terreno
	mundo.add_child(efectos)
	trayectos = Trayectos.new()
	trayectos.terreno = terreno
	mundo.add_child(trayectos)
	for nombre in juego.mapa.rotulos:
		_rotulo(nombre, juego.mapa.rotulos[nombre], 18, Color("e8e4d4"))
	_dibujar_deposito(juego.depositos[jugador].pos)

	hud.cerrar_panel()
	hud.mostrar_juego(true)
	hud.minimapa.preparar(juego, jugador)
	for n in ["caja", "marcha", "aereo", "pausa", "humo"]:
		hud.boton(n).button_pressed = false
	hud.avisar("Defendé Pradera del Ganso hasta que se acabe el tiempo" if bando == Juego.DEFENSOR
		else "Tomá Pradera del Ganso y sostenela 30 segundos")
	_sincronizar()


func _limpiar() -> void:
	hud.limpiar_tarjetas()
	sonido.ambiente(false)
	for h in mundo.get_children():
		mundo.remove_child(h)
		h.queue_free()
	_fichas.clear()
	seleccion.clear()
	_zonas_rotulos.clear()
	_posiciones_dibujadas = 0
	_terminado = false
	pausado = false
	_resto = 0.0
	_dedos.clear()


func _rotulo(texto: String, donde: Vector2, tam: int, color: Color) -> void:
	var l := Label3D.new()
	l.text = texto
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0007
	l.font_size = tam
	l.outline_size = 8
	l.modulate = color
	l.position = terreno.punto(donde, 1.6)
	mundo.add_child(l)


func _dibujar_deposito(p: Vector2) -> void:
	var d := Node3D.new()
	d.position = terreno.punto(p)
	for c in [Vector3(-0.5, 0.2, 0), Vector3(0.1, 0.2, 0.2), Vector3(-0.2, 0.55, 0.1), Vector3(0.6, 0.2, -0.3)]:
		Formas.caja(d, Vector3(0.45, 0.35, 0.45), c, Color("9a7f52"))
	mundo.add_child(d)
	_rotulo("Depósito", p, 20, Datos.BANDOS[jugador].color.lightened(0.4))


func _process(delta: float) -> void:
	if juego == null:
		return
	_mover_camara(delta)
	if not pausado and not _terminado:
		_resto += minf(delta, 0.25)
		while _resto >= Juego.PASO:
			_resto -= Juego.PASO
			ia.paso(juego, Juego.PASO)
			juego.paso(Juego.PASO)
			_efectos()
	_reloj_niebla -= delta
	_sincronizar()
	if juego.ganador >= 0 and not _terminado:
		_terminado = true
		var gano := juego.ganador == jugador
		hud.final("Victoria" if gano else "Derrota",
			"Ganó %s.\nResultado de la partida, no de la historia: el 29 de mayo de 1982\nla guarnición argentina de Pradera del Ganso se rindió." % Datos.BANDOS[juego.ganador].nombre)


func _mover_camara(delta: float) -> void:
	var d := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	if d != Vector2.ZERO:
		camara.foco += d * delta * camara.distancia * 0.7
		camara.aplicar()
	hud.minimapa.foco = camara.foco


func _sincronizar() -> void:
	if _reloj_niebla <= 0.0:
		terreno.mostrar_niebla(juego, jugador)
		_reloj_niebla = 0.25
	seleccion = seleccion.filter(func(id): return juego.unidad(id) != null)
	for u in juego.unidades:
		var f: Ficha3D = _fichas.get(u.id)
		if not u.viva():
			if f != null:
				f.queue_free()
				_fichas.erase(u.id)
			continue
		if f == null:
			f = Ficha3D.new()
			f.armar(u)
			mundo.add_child(f)
			_fichas[u.id] = f
		var nueva := terreno.punto(u.pos)
		var paso := Vector2(nueva.x - f.position.x, nueva.z - f.position.z)
		var avanzo := paso.length() > 0.004 and f.position != Vector3.ZERO
		if avanzo and not u.camino.is_empty():
			f.mirar(paso)
		f.position = nueva
		var cubierto := juego.posicion_en(u.pos) or u.suprimida()
		f.animar(0.0 if pausado else get_process_delta_time(), avanzo, cubierto)
		f.visible = juego.se_ve(jugador, u)
		f.actualizar(u, u.id in seleccion, u.bando == jugador)
	trayectos.actualizar(juego, seleccion)
	hud.tarjetas(juego.de_bando(jugador), seleccion)
	hud.ficha(seleccion, juego)
	# Posiciones cavadas: las enemigas solo si están a la vista.
	if juego.posiciones.size() > _posiciones_dibujadas:
		for i in range(_posiciones_dibujadas, juego.posiciones.size()):
			_dibujar_posicion(juego.posiciones[i])
		_posiciones_dibujadas = juego.posiciones.size()
	for m in _marcas.get_children():
		if m.has_meta("bando"):
			m.visible = m.get_meta("bando") == jugador \
				or juego.celda_visible(jugador, Mapa.celda_de(Vector2(m.position.x, m.position.z)))
	_estado()


func _dibujar_posicion(o: Dictionary) -> void:
	var n := Node3D.new()
	n.position = terreno.punto(o.pos)
	n.set_meta("bando", o.bando)
	for i in 9:
		var a := lerpf(PI * 0.05, PI * 0.95, i / 8.0)
		# El parapeto mira hacia el enemigo.
		var frente := -1.0 if o.bando == Juego.DEFENSOR else 1.0
		var saco := CapsuleMesh.new()
		saco.radius = 0.075
		saco.height = 0.27
		saco.radial_segments = 6
		saco.rings = 2
		var m := Formas.malla(n, saco, Vector3(cos(a) * 0.7, 0.07, sin(a) * 0.7 * frente), Color("77694a"))
		m.rotation = Vector3(0, -a * frente, PI / 2)
	_marcas.add_child(n)


func _estado() -> void:
	var resta := maxi(0, int(Juego.DURACION - juego.tiempo))
	var d: Dictionary = juego.depositos[jugador]
	var avion: String = Datos.BANDOS[jugador].avion
	var listo: float = juego.aereo_listo[jugador]
	var texto := "%02d:%02d   ·   Suministros %d   Combustible %d   ·   %s %s" % [
		resta / 60, resta % 60, d.suministros, d.combustible,
		avion, "listo" if listo <= 0.0 else "en %d s" % ceili(listo)]
	if juego.toma > 0.0:
		texto += "   ·   TOMA %d/%d" % [juego.toma, Juego.TOMA_NECESARIA]
	if pausado:
		texto += "   ·   EN PAUSA"
	texto += "   ·   %d FPS" % Engine.get_frames_per_second()
	hud.estado(texto)
	hud.boton("aereo").disabled = listo > 0.0
	if listo > 0.0:
		hud.boton("aereo").button_pressed = false
	hud.boton("cavar").disabled = seleccion.is_empty()
	var con_humo := seleccion.any(func(id): return juego.unidad(id) != null and juego.unidad(id).humos > 0)
	hud.boton("humo").disabled = not con_humo
	if not con_humo:
		hud.boton("humo").button_pressed = false
	hud.boton("alto").disabled = seleccion.is_empty()
	var quedan: int = Juego.MAX_REFUERZOS - juego.refuerzos[jugador]
	hud.boton("refuerzo").text = "Refuerzo (%d)" % quedan
	hud.boton("refuerzo").disabled = quedan == 0 or d.suministros < Juego.COSTO_REFUERZO


# --- Efectos ---

func _efectos() -> void:
	for s in juego.sucesos:
		if s.has("dibujado"):
			continue
		s["dibujado"] = true
		match s.clase:
			"tiro":
				var ve_desde := juego.celda_visible(jugador, Mapa.celda_de(s.desde))
				var ve_hasta := juego.celda_visible(jugador, Mapa.celda_de(s.hasta))
				_orientar(s.desde, s.hasta)
				if ve_desde or ve_hasta:
					var arma := "canon" if s.area > 0.0 else _arma_en(s.desde)
					sonido.sonar(arma, _cercania(s.desde if ve_desde else s.hasta))
				if s.area > 0.0 and ve_hasta:
					sonido.sonar("explosion", _cercania(s.hasta))
				if s.area > 0.0:
					if ve_hasta:
						efectos.proyectil(s.desde if ve_desde else s.hasta + (s.desde - s.hasta).limit_length(5.0), s.hasta, s.area)
				elif ve_desde and ve_hasta:
					efectos.disparo(s.desde, s.hasta)
			"bomba":
				efectos.explosion(s.pos, 2.0)
				sonido.sonar("explosion", _cercania(s.pos))
			"aereo":
				if s.bando == jugador:
					efectos.avion(s.pos, s.bando, Juego.DEMORA_AEREA)
					hud.avisar("%s en camino" % Datos.BANDOS[s.bando].avion)
					sonido.sonar("avion", 0.8)
			"abortado":
				if s.bando == jugador:
					hud.avisar("La antiaérea hizo abortar la pasada")
			"humo":
				if s.bando == jugador or juego.celda_visible(jugador, Mapa.celda_de(s.pos)):
					efectos.cortina(s.pos, Juego.DURACION_HUMO)
					sonido.sonar("humo", _cercania(s.pos))
			"darwin":
				hud.avisar("Las fuerzas británicas tomaron Darwin")
			"baja":
				if s.bando == jugador:
					hud.avisar("%s fuera de combate" % Datos.tipos()[s.tipo].nombre)


func _cercania(p: Vector2) -> float:
	return 1.0 - p.distance_to(camara.foco) / (camara.distancia * 1.4)


func _arma_en(p: Vector2) -> String:
	for u in juego.unidades:
		if u.pos == p:
			return "ametralladora" if u.tipo == "ametralladora" or u.tipo == "antiaerea" else "fusil"
	return "fusil"


## Tocar una tarjeta elige la unidad; volver a tocarla centra la cámara.
func _elegir_tarjeta(id: int) -> void:
	var u := juego.unidad(id)
	if u == null:
		return
	if seleccion == [id]:
		camara.foco = u.pos
		camara.aplicar()
	seleccion = [id]


## La unidad que dispara mira hacia su blanco.
func _orientar(desde: Vector2, hasta: Vector2) -> void:
	for u in juego.unidades:
		if u.pos == desde and _fichas.has(u.id):
			_fichas[u.id].mirar(hasta - desde)


# --- Órdenes ---

func _accion(nombre: String) -> void:
	if nombre == "menu":
		_limpiar()
		juego = null
		hud.menu()
		return
	if juego == null:
		return
	match nombre:
		"todos":
			seleccion = juego.de_bando(jugador).filter(func(u): return u.tipo != "camion").map(func(u): return u.id)
		"alto":
			juego.ordenar_alto(seleccion)
		"cavar":
			if juego.ordenar_cavar(seleccion) == 0:
				hud.avisar("No se puede cavar: falta suministro, ya hay posición o esa unidad no cava")
		"refuerzo":
			if juego.pedir_refuerzo(jugador) != null:
				hud.avisar("Llegó una sección de refuerzo al depósito")
		"aereo":
			if hud.boton("aereo").button_pressed:
				hud.avisar("Tocá el blanco del ataque aéreo")
		"humo":
			if hud.boton("humo").button_pressed:
				hud.boton("aereo").button_pressed = false
				hud.avisar("Tocá dónde tirar el humo")
		"pausa":
			pausado = hud.boton("pausa").button_pressed


func _unidad_en(pantalla: Vector2) -> Unidad:
	var mejor: Unidad = null
	var mejor_d := RADIO_TOQUE
	for id in _fichas:
		var f: Ficha3D = _fichas[id]
		if not f.visible or camara.is_position_behind(f.position):
			continue
		var d := camara.unproject_position(f.position + Vector3(0, 0.25, 0)).distance_to(pantalla)
		if d < mejor_d:
			mejor_d = d
			mejor = juego.unidad(id)
	return mejor


## Toque o clic principal: apuntar, elegir, atacar o mover según lo que haya debajo.
func tocar(pantalla: Vector2, ordenar: bool = true) -> void:
	if hud.boton("aereo").button_pressed:
		juego.pedir_aereo(jugador, camara.en_mapa(pantalla))
		hud.boton("aereo").button_pressed = false
		return
	if hud.boton("humo").button_pressed:
		if juego.lanzar_humo(seleccion, camara.en_mapa(pantalla)) == null:
			hud.avisar("Fuera de alcance: el humo llega cerca de la sección")
		hud.boton("humo").button_pressed = false
		_efectos()
		return
	var u := _unidad_en(pantalla)
	if u != null and u.bando == jugador:
		seleccion = [u.id]
	elif ordenar:
		ordenar_en(pantalla)
	else:
		seleccion.clear()


func ordenar_en(pantalla: Vector2) -> void:
	if seleccion.is_empty():
		return
	var u := _unidad_en(pantalla)
	if u != null and u.bando != jugador:
		juego.ordenar_atacar(seleccion, u.id)
	else:
		juego.ordenar_mover(seleccion, camara.en_mapa(pantalla), not hud.boton("marcha").button_pressed)


func elegir_en(rect: Rect2) -> void:
	seleccion = juego.de_bando(jugador).filter(
		func(u): return rect.has_point(camara.unproject_position(terreno.punto(u.pos, 0.25)))
	).map(func(u): return u.id)


func _unhandled_input(ev: InputEvent) -> void:
	if juego == null or _terminado:
		return
	if ev is InputEventScreenTouch:
		_dedo(ev)
	elif ev is InputEventScreenDrag:
		_deslizar(ev)
	elif ev is InputEventMouse and ev.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse(ev)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_SPACE:
				hud.boton("pausa").button_pressed = not pausado
				_accion("pausa")
			KEY_H:
				_accion("alto")
			KEY_T:
				_accion("cavar")
			KEY_ESCAPE:
				seleccion.clear()


func _dedo(ev: InputEventScreenTouch) -> void:
	if ev.pressed:
		if hud.sobre_interfaz(ev.position):
			return
		if _dedos.is_empty():
			_inicio = ev.position
			_arrastrando = false
			_gesto_multiple = false
		else:
			_gesto_multiple = true
			recuadro.visible = false
		_dedos[ev.index] = ev.position
	elif _dedos.has(ev.index):
		_dedos.erase(ev.index)
		if not _dedos.is_empty() or _gesto_multiple:
			return
		if recuadro.visible:
			elegir_en(recuadro.get_rect())
			recuadro.visible = false
			hud.boton("caja").button_pressed = false
		elif not _arrastrando and not ev.canceled:
			tocar(ev.position)


func _deslizar(ev: InputEventScreenDrag) -> void:
	if not _dedos.has(ev.index):
		return
	var antes: Vector2 = _dedos[ev.index]
	_dedos[ev.index] = ev.position
	if _dedos.size() == 2:
		var ids := _dedos.keys()
		var otro: Vector2 = _dedos[ids[0] if ids[1] == ev.index else ids[1]]
		var nuevo := ev.position.distance_to(otro)
		if nuevo > 1.0:
			camara.zoom(antes.distance_to(otro) / nuevo)
	elif not _gesto_multiple:
		if not _arrastrando and ev.position.distance_to(_inicio) < UMBRAL_ARRASTRE:
			return
		_arrastrando = true
		if hud.boton("caja").button_pressed:
			_mostrar_recuadro(_inicio, ev.position)
		else:
			camara.arrastrar(antes, ev.position)


func _mostrar_recuadro(a: Vector2, b: Vector2) -> void:
	var r := Rect2(a, b - a).abs()
	recuadro.position = r.position
	recuadro.size = r.size
	recuadro.visible = true


func _mouse(ev: InputEventMouse) -> void:
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				camara.zoom(0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				camara.zoom(1.1)
			MOUSE_BUTTON_RIGHT:
				if ev.pressed:
					ordenar_en(ev.position)
			MOUSE_BUTTON_LEFT:
				if ev.pressed:
					_raton = true
					_inicio = ev.position
				elif _raton:
					_raton = false
					if recuadro.visible:
						elegir_en(recuadro.get_rect())
						recuadro.visible = false
					else:
						tocar(ev.position, false)
	elif ev is InputEventMouseMotion:
		if ev.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			camara.arrastrar(ev.position - ev.relative, ev.position)
		elif _raton and ev.position.distance_to(_inicio) >= UMBRAL_ARRASTRE:
			_mostrar_recuadro(_inicio, ev.position)
