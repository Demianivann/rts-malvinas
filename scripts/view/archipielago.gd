## Mapa estratégico: las islas completas con su costa real y los lugares en sus coordenadas.
class_name Archipielago
extends Control

const OESTE := -61.45
const ESTE := -57.6
const NORTE := -50.95
const SUR := -52.5
## Primero los que no deben quedar tapados.
const PRIORIDAD := ["Pradera del Ganso", "Puerto Argentino", "San Carlos", "Puerto Howard", "Bahía Fox",
	"Isla Borbón", "Darwin", "Monte Usborne", "Fitzroy", "Monte Kent", "Puerto San Carlos", "Douglas",
	"Teal Inlet", "Bahía Ajax", "Aeropuerto", "Monte Longdon", "Dos Hermanas", "Tumbledown",
	"Monte Harriet", "Wireless Ridge", "Sapper Hill"]
const NOMBRES_REGION := [["ISLA GRAN MALVINA", -51.72, -60.1], ["ISLA SOLEDAD", -51.60, -58.55],
	["Estrecho de San Carlos", -51.75, -59.35]]

var zoom := 1.0
var centro := Vector2(-59.45, -51.72)
var _dedos := {}
var _triangulos: Array = []


func _ready() -> void:
	clip_contents = true
	for isla in Geo.islas():
		# Se trabaja con coordenadas corridas para no perder precisión al triangular.
		var p := PackedVector2Array()
		for c in isla:
			p.append(Vector2((c.x + 59.5) * 1000.0 * 0.62, (-51.75 - c.y) * 1000.0))
		_triangulos.append([p, Geometry2D.triangulate_polygon(p)])


## Píxeles por cada milésima de grado de latitud.
func _escala() -> float:
	return minf(size.x / ((ESTE - OESTE) * 620.0), size.y / ((NORTE - SUR) * 1000.0)) * zoom


func a_pantalla(lat: float, lon: float) -> Vector2:
	var p := Vector2((lon - centro.x) * 620.0, (centro.y - lat) * 1000.0)
	return size / 2.0 + p * _escala()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("2c4a5c"))
	var e := _escala()
	var origen := a_pantalla(-51.75, -59.5)
	draw_set_transform(origen, 0.0, Vector2(e, e))
	for t in _triangulos:
		var p: PackedVector2Array = t[0]
		var indices: PackedInt32Array = t[1]
		for i in range(0, indices.size(), 3):
			draw_primitive(PackedVector2Array([p[indices[i]], p[indices[i + 1]], p[indices[i + 2]]]),
				PackedColorArray([Color("8b8456")]), PackedVector2Array())
		var borde := p.duplicate()
		borde.append(p[0])
		draw_polyline(borde, Color("c9c29a"), 1.3 / e)
	draw_set_transform(Vector2.ZERO)
	var letra := get_theme_default_font()
	for r in NOMBRES_REGION:
		var ancho := letra.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string_outline(letra, a_pantalla(r[1], r[2]) - Vector2(ancho / 2, 0), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color("1d2a30"))
		draw_string(letra, a_pantalla(r[1], r[2]) - Vector2(ancho / 2, 0), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("e9e4c8"))
	var ocupado: Array[Rect2] = []
	for nombre in PRIORIDAD:
		var c: Array = Geo.lugares()[nombre]
		var p := a_pantalla(c[0], c[1])
		var escenario: bool = nombre == "Pradera del Ganso"
		if c[2] == "monte":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 4), p + Vector2(0, -6), p + Vector2(5, 4)]), Color("d8d2b8"))
		else:
			draw_circle(p, 9.0 if escenario else 4.0, Color("f6e85a") if escenario else Color.WHITE)
		if escenario:
			draw_arc(p, 16.0, 0, TAU, 24, Color("f6e85a"), 2.0)
		var texto: String = "Darwin y Pradera del Ganso" if escenario else nombre
		if nombre == "Darwin":
			continue
		var tam := 18 if escenario else 14
		var medida := letra.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam)
		# Se prueba a la derecha y a la izquierda; si no entra, se ve al acercar.
		for donde in [p + Vector2(14 if escenario else 8, 5), p + Vector2(-medida.x - (20 if escenario else 8), 5)]:
			var caja := Rect2(donde - Vector2(0, tam), medida)
			if ocupado.any(func(o): return o.intersects(caja)):
				continue
			ocupado.append(caja)
			draw_string_outline(letra, donde, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 5, Color("15202a"))
			draw_string(letra, donde, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("f6e85a") if escenario else Color.WHITE)
			break
	draw_string(letra, Vector2(12, size.y - 10), "Costa © colaboradores de OpenStreetMap (ODbL)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c8d4da"))


func _acercar(factor: float, en: Vector2) -> void:
	var antes := (en - size / 2.0) / _escala()
	zoom = clampf(zoom * factor, 0.8, 14.0)
	var despues := (en - size / 2.0) / _escala()
	_mover(antes - despues)


func _mover(milesimas: Vector2) -> void:
	centro.x = clampf(centro.x + milesimas.x / 620.0, OESTE, ESTE)
	centro.y = clampf(centro.y - milesimas.y / 1000.0, SUR, NORTE)
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_dedos[ev.index] = ev.position
		else:
			_dedos.erase(ev.index)
	elif ev is InputEventScreenDrag and _dedos.has(ev.index):
		var antes: Vector2 = _dedos[ev.index]
		_dedos[ev.index] = ev.position
		if _dedos.size() == 2:
			var claves := _dedos.keys()
			var otro: Vector2 = _dedos[claves[0] if claves[1] == ev.index else claves[1]]
			if antes.distance_to(otro) > 1.0:
				_acercar(ev.position.distance_to(otro) / antes.distance_to(otro), (ev.position + otro) / 2.0)
		else:
			_mover((antes - ev.position) / _escala())
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_acercar(1.2, ev.position)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_acercar(1.0 / 1.2, ev.position)
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_mover(-ev.relative / _escala())
	accept_event()
