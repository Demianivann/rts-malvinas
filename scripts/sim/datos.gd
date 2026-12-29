## Carga las fichas de unidades desde datos/unidades.json.
class_name Datos
extends RefCounted

enum Bando { ARGENTINA, REINO_UNIDO }

const BANDOS := {
	Bando.ARGENTINA: {"nombre": "Argentina", "avion": "Pucará", "color": Color("6db3e8")},
	Bando.REINO_UNIDO: {"nombre": "Reino Unido", "avion": "Harrier GR.3", "color": Color("e07b53")},
}

static var _tipos := {}


static func tipos() -> Dictionary:
	if _tipos.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/unidades.json"))
		d.erase("_aviso")
		_tipos = d
	return _tipos


static func rival(bando: int) -> int:
	return Bando.REINO_UNIDO if bando == Bando.ARGENTINA else Bando.ARGENTINA
