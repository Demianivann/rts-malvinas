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
	e.background_color = Color("8d99a3")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("aeb8c4")
	e.ambient_light_energy = 1.1
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("8d99a3")
	e.fog_depth_begin = 45.0
	e.fog_depth_end = 140.0
	entorno.environment = e
	mundo.add_child(entorno)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35, -40, 0)
	sol.light_color = Color("ffe9c9")
	sol.light_energy = 1.1
	sol.shadow_enabled = true
	sol.shadow_opacity = 0.7
	sol.directional_shadow_max_distance = 70.0
	mundo.add_child(sol)

	terreno = Terreno3D.new()
	mundo.add_child(terreno)
	terreno.construir(juego.mapa)
	camara = CamaraRTS.new()
	camara.terreno = terreno
	camara.foco = Vector2(24, 52) if bando == Datos.Bando.ARGENTINA else Vector2(24, 12)
	mundo.add_child(camara)
	camara.make_current()
	_marcas = Node3D.new()
	mundo.add_child(_marcas)
	for nombre in juego.mapa.rotulos:
		_rotulo(nombre, juego.mapa.rotulos[nombre], 22, Color("e8e4d4"))
	_dibujar_deposito(juego.depositos[jugador].pos)

	hud.cerrar_panel()
	hud.mostrar_juego(true)
	hud.minimapa.preparar(juego, jugador)
	for n in ["caja", "marcha", "aereo", "pausa"]:
		hud.boton(n).button_pressed = false
	hud.avisar("Defendé Pradera del Ganso hasta que se acabe el tiempo" if bando == Juego.DEFENSOR
		else "Tomá Pradera del Ganso y sostenela 30 segundos")
	_sincronizar()


func _limpiar() -> void:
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
		var paso := nueva - f.position
		if Vector2(paso.x, paso.z).length() > 0.005:
			f.cuerpo.rotation.y = atan2(-paso.x, -paso.z)
		f.position = nueva
		f.visible = juego.se_ve(jugador, u)
		f.actualizar(u, u.id in seleccion, u.bando == jugador)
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
		var saco := Formas.caja(n, Vector3(0.24, 0.14, 0.15), Vector3(cos(a) * 0.68, 0.09, sin(a) * 0.68 * frente), Color("6e6247"))
		saco.rotation.y = -a * frente + PI / 2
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
				if ve_desde and ve_hasta and s.area == 0.0:
					_trazo(s.desde, s.hasta)
				if ve_hasta and s.area > 0.0:
					_estallido(s.hasta, s.area)
			"bomba":
				_estallido(s.pos, 1.8)
			"aereo":
				if s.bando == jugador:
					_pasada(s.pos)
					hud.avisar("%s en camino" % Datos.BANDOS[s.bando].avion)
			"abortado":
				if s.bando == jugador:
					hud.avisar("La antiaérea hizo abortar la pasada")
			"darwin":
				hud.avisar("Las fuerzas británicas tomaron Darwin")
			"baja":
				if s.bando == jugador:
					hud.avisar("%s fuera de combate" % Datos.tipos()[s.tipo].nombre)


func _temporal(n: Node3D, segundos: float) -> void:
	_marcas.add_child(n)
	get_tree().create_timer(segundos).timeout.connect(func():
		if is_instance_valid(n):
			n.queue_free())


func _trazo(a: Vector2, b: Vector2) -> void:
	var desde := terreno.punto(a, 0.3)
	var hasta := terreno.punto(b, 0.25)
	if desde.distance_to(hasta) < 0.3:
		return
	var n := Node3D.new()
	var c := BoxMesh.new()
	c.size = Vector3(0.035, 0.035, desde.distance_to(hasta))
	Formas.malla(n, c, Vector3.ZERO, Color("ffe08a"), true)
	n.look_at_from_position((desde + hasta) / 2.0, hasta)
	_temporal(n, 0.08)


func _estallido(p: Vector2, radio: float) -> void:
	var n := Node3D.new()
	n.position = terreno.punto(p, 0.2)
	var esfera := SphereMesh.new()
	esfera.radius = radio * 0.45
	esfera.height = radio * 0.6
	esfera.radial_segments = 10
	esfera.rings = 5
	Formas.malla(n, esfera, Vector3.ZERO, Color(0.32, 0.27, 0.2, 0.75), true)
	n.scale = Vector3.ONE * 0.3
	_temporal(n, 0.7)
	n.create_tween().tween_property(n, "scale", Vector3.ONE * 1.3, 0.7)


func _pasada(p: Vector2) -> void:
	var n := Node3D.new()
	var gris := Color("6c747a")
	Formas.caja(n, Vector3(0.3, 0.25, 1.8), Vector3.ZERO, gris)
	Formas.caja(n, Vector3(2.0, 0.07, 0.5), Vector3(0, 0, 0.1), gris)
	Formas.caja(n, Vector3(0.8, 0.07, 0.25), Vector3(0, 0, 0.8), gris)
	var frente := -1.0 if jugador == Juego.DEFENSOR else 1.0
	var centro := terreno.punto(p, 4.0)
	var desde := centro - Vector3(0, 0, 30 * frente)
	n.position = desde
	n.rotation.y = 0.0 if frente < 0 else PI
	_temporal(n, Juego.DEMORA_AEREA * 2.0)
	n.create_tween().tween_property(n, "position", centro + Vector3(0, 0, 30 * frente), Juego.DEMORA_AEREA * 2.0)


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
