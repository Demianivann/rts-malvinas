## Preferencias guardadas en el dispositivo. Todas vienen activadas.
class_name Opciones
extends RefCounted

const ARCHIVO := "user://opciones.cfg"


static func activa(clave: String) -> bool:
	var c := ConfigFile.new()
	c.load(ARCHIVO)
	return c.get_value("juego", clave, true)


static func cambiar(clave: String) -> void:
	var c := ConfigFile.new()
	c.load(ARCHIVO)
	c.set_value("juego", clave, not c.get_value("juego", clave, true))
	c.save(ARCHIVO)
