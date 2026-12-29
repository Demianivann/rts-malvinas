class_name Minimapa
extends Control

signal tocado(punto: Vector2)

var juego: Juego
var bando := 0
var foco := Vector2.ZERO
var _fondo: ImageTexture


func preparar(que_juego: Juego, que_bando: int) -> void:
	juego = que_juego
	bando = que_bando
	var img := Image.create(Mapa.ANCHO, Mapa.ALTO, false, Image.FORMAT_RGB8)
	for y in Mapa.ALTO:
		for x in Mapa.ANCHO:
			img.set_pixel(x, y, Terreno3D.COLORES[juego.mapa.terreno(Vector2i(x, y))])
	_fondo = ImageTexture.create_from_image(img)
	custom_minimum_size = Vector2(Mapa.ANCHO, Mapa.ALTO) * 3.0


func _draw() -> void:
	if juego == null:
		return
	var e := size.x / Mapa.ANCHO
	draw_texture_rect(_fondo, Rect2(Vector2.ZERO, size), false)
	for nombre in juego.mapa.lugares:
		var z: Dictionary = juego.mapa.lugares[nombre]
		draw_arc(z.centro * e, z.radio * e, 0, TAU, 20, Color.WHITE, 1.0)
	var d: Dictionary = juego.depositos[bando]
	draw_rect(Rect2(d.pos * e - Vector2(3, 3), Vector2(6, 6)), Color.WHITE)
	for u in juego.unidades:
		if u.viva() and juego.se_ve(bando, u):
			draw_circle(u.pos * e, 2.5, Datos.BANDOS[u.bando].color)
	draw_arc(foco * e, 8.0, 0, TAU, 16, Color("f2e86d"), 1.5)


func _gui_input(ev: InputEvent) -> void:
	var toca: bool = (ev is InputEventMouseButton and ev.pressed) \
		or (ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if toca:
		tocado.emit(ev.position / size * Vector2(Mapa.ANCHO, Mapa.ALTO))
		accept_event()
