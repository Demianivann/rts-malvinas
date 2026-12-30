## Interfaz: menú inicial, barra de estado, botones táctiles, minimapa y cierre.
class_name Hud
extends CanvasLayer

signal elegido(bando: int)
signal accion(nombre: String)
signal ver(punto: Vector2)

var minimapa := Minimapa.new()
var _raiz := Control.new()
var _barra := Label.new()
var _aviso := Label.new()
var _botones := {}
var _fila := HFlowContainer.new()
var _panel: Control
var _aviso_resta := 0.0
var _zonas: Array[Control] = []


func _ready() -> void:
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tema := Theme.new()
	tema.default_font_size = 20
	_raiz.theme = tema
	add_child(_raiz)

	var arriba := PanelContainer.new()
	arriba.set_anchors_preset(Control.PRESET_TOP_WIDE)
	arriba.add_child(_barra)
	_barra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_barra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_raiz.add_child(arriba)

	_aviso.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_aviso.offset_top = 80
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_theme_constant_override("outline_size", 8)
	_aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_aviso)

	_fila.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_fila.offset_left = 180
	_fila.offset_top = -148
	_fila.offset_bottom = -8
	_fila.offset_right = -8
	_fila.alignment = FlowContainer.ALIGNMENT_END
	_fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_fila)
	for par in [["todos", "Todos"], ["caja", "Recuadro"], ["marcha", "Marchar"], ["alto", "Alto"],
			["cavar", "Atrincherar"], ["refuerzo", "Refuerzo"], ["aereo", "Apoyo aéreo"], ["pausa", "Pausa"]]:
		var b := Button.new()
		b.text = par[1]
		b.custom_minimum_size = Vector2(126, 64)
		b.add_theme_font_size_override("font_size", 18)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = par[0] in ["caja", "marcha", "aereo", "pausa"]
		var nombre: String = par[0]
		b.pressed.connect(func(): accion.emit(nombre))
		_fila.add_child(b)
		_botones[nombre] = b

	minimapa.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimapa.offset_left = 8
	minimapa.offset_right = 8 + Mapa.ANCHO * 3
	minimapa.offset_top = -8 - Mapa.ALTO * 3
	minimapa.offset_bottom = -8
	minimapa.tocado.connect(func(p): ver.emit(p))
	_raiz.add_child(minimapa)
	_zonas = [arriba, minimapa]


func boton(nombre: String) -> Button:
	return _botones[nombre]


## Para que los toques sobre la interfaz no lleguen al campo de batalla.
func sobre_interfaz(p: Vector2) -> bool:
	if _panel != null:
		return true
	for c in _zonas + _fila.get_children():
		if c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return true
	return false


func mostrar_juego(si: bool) -> void:
	for c in _zonas:
		c.visible = si
	_fila.visible = si
	_aviso.visible = si


func estado(texto: String) -> void:
	_barra.text = texto


func avisar(texto: String) -> void:
	_aviso.text = texto
	_aviso_resta = 4.0


func _process(delta: float) -> void:
	_aviso_resta -= delta
	if _aviso_resta <= 0.0:
		_aviso.text = ""
	minimapa.queue_redraw()


func cerrar_panel() -> void:
	if _panel != null:
		_panel.queue_free()
		_panel = null


func menu() -> void:
	mostrar_juego(false)
	cerrar_panel()
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mapa := Archipielago.new()
	mapa.name = "Mapa"
	mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(mapa)
	var titulo := Label.new()
	titulo.text = "RTS MALVINAS\nEscenario: Darwin y Pradera del Ganso · 28 y 29 de mayo de 1982"
	titulo.position = Vector2(16, 10)
	titulo.add_theme_constant_override("outline_size", 8)
	titulo.add_theme_color_override("font_outline_color", Color.BLACK)
	titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(titulo)
	var fila := HBoxContainer.new()
	fila.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fila.offset_top = -100
	fila.offset_bottom = -34
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 20)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for o in [["Argentina — defender", Datos.Bando.ARGENTINA], ["Reino Unido — atacar", Datos.Bando.REINO_UNIDO]]:
		var b := Button.new()
		b.text = o[0]
		b.custom_minimum_size = Vector2(380, 66)
		var bando: int = o[1]
		b.pressed.connect(func(): elegido.emit(bando))
		fila.add_child(b)
	_panel.add_child(fila)
	_raiz.add_child(_panel)


func final(titulo: String, texto: String) -> void:
	_abrir(titulo, texto, [["Volver al menú", func(): accion.emit("menu")]])


func _abrir(titulo: String, texto: String, opciones: Array) -> void:
	cerrar_panel()
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 28)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	for par in [[titulo, 40], [texto, 20]]:
		var l := Label.new()
		l.text = par[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", par[1])
		col.add_child(l)
	for o in opciones:
		var b := Button.new()
		b.text = o[0]
		b.custom_minimum_size = Vector2(420, 68)
		b.pressed.connect(o[1])
		col.add_child(b)
	margen.add_child(col)
	_panel.add_child(margen)
	_raiz.add_child(_panel)
