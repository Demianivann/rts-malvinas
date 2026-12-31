## Prueba de interfaz con toques y clics simulados, y capturas. Necesita pantalla:
##   xvfb-run -a godot --path . -s res://tests/pantalla.gd -- <carpeta de capturas>
extends SceneTree

var fallas := 0
var carpeta := "user://"
var main: Node


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		carpeta = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_correr()


func _ok(cond: bool, que: String) -> void:
	print(("  ok    " if cond else "  FALLA ") + que)
	if not cond:
		fallas += 1


func _cuadros(n: int = 3) -> void:
	for i in n:
		await process_frame


func _capturar(nombre: String) -> void:
	await _cuadros(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))


func _toque(p: Vector2, apretado: bool, dedo: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = apretado
	e.index = dedo
	Input.parse_input_event(e)
	await _cuadros()


func _tocar(p: Vector2) -> void:
	await _toque(p, true)
	await _toque(p, false)


func _deslizar(a: Vector2, b: Vector2, dedo: int = 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = dedo
	e.position = b
	e.relative = b - a
	Input.parse_input_event(e)
	await _cuadros()


func _en_pantalla(u: Unidad) -> Vector2:
	return main.camara.unproject_position(main.terreno.punto(u.pos, 0.25))


func _boton(nombre: String) -> void:
	var b: Button = main.hud.boton(nombre)
	await _tocar(b.get_global_rect().get_center())


func _correr() -> void:
	await _cuadros()
	await _capturar("1_menu")
	var mapa: Archipielago = main.hud.find_child("Mapa", true, false)
	mapa.zoom = 4.0
	mapa.centro = Vector2(-58.3, -51.68)
	mapa.queue_redraw()
	await _capturar("1b_mapa_cerca")
	main.empezar(Datos.Bando.ARGENTINA, 3)
	main.pausado = true
	main.camara.foco = Vector2(27, 60)
	main.camara.distancia = 16.0
	main.camara.aplicar()
	await _capturar("2_despliegue")

	var u: Unidad = main.juego.de_bando(Datos.Bando.ARGENTINA).filter(func(x): return x.tipo == "infanteria")[-1]
	main.camara.foco = u.pos + Vector2(1, 0)
	main.camara.aplicar()
	await _cuadros()
	await _tocar(_en_pantalla(u))
	_ok(main.seleccion == [u.id], "tocar una unidad la selecciona")
	var destino := _en_pantalla(u) + Vector2(-260, -170)
	await _tocar(destino)
	_ok(u.orden == Unidad.Orden.AVANZAR and not u.camino.is_empty(), "tocar el terreno ordena avanzar")
	await _cuadros()
	_ok(main.trayectos._trazos["mover"].instance_count > 0, "se ve la línea punteada de la orden")
	await _capturar("2b_linea")

	var foco: Vector2 = main.camara.foco
	await _toque(Vector2(640, 360), true)
	await _deslizar(Vector2(640, 360), Vector2(540, 360))
	await _toque(Vector2(540, 360), false)
	_ok(main.camara.foco.x > foco.x and main.seleccion == [u.id], "arrastrar mueve la cámara sin dar órdenes")

	var dist: float = main.camara.distancia
	await _toque(Vector2(500, 360), true, 0)
	await _toque(Vector2(700, 360), true, 1)
	await _deslizar(Vector2(700, 360), Vector2(900, 360), 1)
	await _toque(Vector2(900, 360), false, 1)
	await _toque(Vector2(500, 360), false, 0)
	_ok(main.camara.distancia < dist, "separar dos dedos acerca la cámara")
	main.camara.distancia = dist
	main.camara.foco = foco
	main.camara.aplicar()

	await _boton("caja")
	await _toque(Vector2(200, 90), true)
	await _deslizar(Vector2(200, 90), Vector2(1100, 540))
	await _toque(Vector2(1100, 540), false)
	_ok(main.seleccion.size() > 2, "el recuadro selecciona varias unidades (%d)" % main.seleccion.size())

	await _boton("todos")
	_ok(main.seleccion.size() > 8, "botón Todos")
	await _tocar(_en_pantalla(u))
	var antes: float = main.juego.depositos[Datos.Bando.ARGENTINA].suministros
	await _boton("refuerzo")
	_ok(main.juego.depositos[Datos.Bando.ARGENTINA].suministros == antes - Juego.COSTO_REFUERZO, "botón Refuerzo")

	await _tocar(main.hud._por_id[u.id].get_global_rect().get_center())
	_ok(main.seleccion == [u.id], "tocar una tarjeta elige la unidad")
	await _boton("humo")
	await _tocar(_en_pantalla(u) + Vector2(120, 0))
	_ok(main.juego.humos.size() == 1, "botón Humo y toque en el terreno")
	await create_timer(2.0).timeout
	await _capturar("2c_humo")

	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_RIGHT
	clic.position = destino
	clic.pressed = true
	u.orden = Unidad.Orden.QUIETA
	Input.parse_input_event(clic)
	await _cuadros()
	_ok(u.orden == Unidad.Orden.AVANZAR, "clic derecho ordena en PC")
	await _capturar("3_seleccion")

	# Partida avanzada con la máquina en los dos bandos.
	var rival := IA.new(Datos.Bando.ARGENTINA)
	for i in 1250:
		rival.paso(main.juego, Juego.PASO)
		main.ia.paso(main.juego, Juego.PASO)
		main.juego.paso(Juego.PASO)
	var frente := Vector2.ZERO
	var britanicos: Array = main.juego.de_bando(Datos.Bando.REINO_UNIDO)
	for x in britanicos:
		if x.pos.y > frente.y:
			frente = x.pos
	main.camara.foco = frente
	main.camara.distancia = 13.0
	main.camara.aplicar()
	await _capturar("4_combate")
	# Algunos cuadros en marcha para ver disparos y explosiones.
	main.pausado = false
	main.seleccion = main.juego.de_bando(Datos.Bando.ARGENTINA).map(func(x): return x.id)
	main.efectos.explosion(frente + Vector2(2, 1), 1.8)
	main.efectos.proyectil(frente + Vector2(-6, 6), frente + Vector2(-2, -1), 1.4)
	await create_timer(0.65).timeout
	print("    dibujo: %d llamadas, %d primitivas" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	await _capturar("4b_explosiones")
	main.pausado = true
	main.camara.distancia = 55.0
	main.camara.foco = Vector2(24, 40)
	main.camara.aplicar()
	await _capturar("5_vista_general")
	# Modo liviano: se elige en el menú y se aplica a la partida siguiente.
	var habia_altos := Opciones.activa("graficos")
	if habia_altos:
		Opciones.cambiar("graficos")
	main.empezar(Datos.Bando.REINO_UNIDO, 3)
	await _cuadros(10)
	_ok(main.terreno.liviano and root.scaling_3d_scale < 1.0, "gráficos bajos")
	await _capturar("6_bajos")
	print("    dibujo en bajos: %d llamadas, %d primitivas" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if habia_altos:
		Opciones.cambiar("graficos")
	print("FALLAS: %d" % fallas)
	quit(1 if fallas else 0)
