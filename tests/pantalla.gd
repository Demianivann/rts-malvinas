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
	main.empezar(Datos.Bando.ARGENTINA, 3)
	main.pausado = true
	main.camara.foco = Vector2(23, 58)
	main.camara.distancia = 18.0
	main.camara.aplicar()
	await _capturar("2_despliegue")

	var u: Unidad = main.juego.de_bando(Datos.Bando.ARGENTINA).filter(func(x): return x.tipo == "infanteria")[-1]
	await _tocar(_en_pantalla(u))
	_ok(main.seleccion == [u.id], "tocar una unidad la selecciona")
	var destino := _en_pantalla(u) + Vector2(150, -40)
	await _tocar(destino)
	_ok(u.orden == Unidad.Orden.AVANZAR and not u.camino.is_empty(), "tocar el terreno ordena avanzar")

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
	for i in 1700:
		rival.paso(main.juego, Juego.PASO)
		main.ia.paso(main.juego, Juego.PASO)
		main.juego.paso(Juego.PASO)
	var frente := Vector2.ZERO
	var britanicos: Array = main.juego.de_bando(Datos.Bando.REINO_UNIDO)
	for x in britanicos:
		if x.pos.y > frente.y:
			frente = x.pos
	main.camara.foco = frente
	main.camara.distancia = 17.0
	main.camara.aplicar()
	await _capturar("4_combate")
	main.camara.distancia = 55.0
	main.camara.foco = Vector2(24, 40)
	main.camara.aplicar()
	await _capturar("5_vista_general")
	print("FALLAS: %d" % fallas)
	quit(1 if fallas else 0)
