## Datos geográficos reales: costa (OpenStreetMap) y coordenadas de lugares.
class_name Geo
extends RefCounted

static var _islas: Array[PackedVector2Array] = []
static var _lugares := {}


## Contornos como (longitud, latitud).
static func islas() -> Array[PackedVector2Array]:
	if _islas.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/costa.json"))
		for anillo in d["islas"]:
			var p := PackedVector2Array()
			for c in anillo:
				p.append(Vector2(c[0], c[1]))
			_islas.append(p)
	return _islas


## nombre -> [latitud, longitud, tipo]
static func lugares() -> Dictionary:
	if _lugares.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/lugares.json"))
		d.erase("_aviso")
		_lugares = d
	return _lugares
