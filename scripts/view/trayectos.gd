## Líneas punteadas que muestran hacia dónde van las unidades elegidas.
class_name Trayectos
extends Node3D

const PASO := 0.42

var terreno: Terreno3D
var _trazos := {}


func _init() -> void:
	for clave in ["mover", "atacar"]:
		var color := Color("fff27a") if clave == "mover" else Color("ff6a4d")
		var raya := BoxMesh.new()
		raya.size = Vector3(0.08, 0.02, 0.22)
		var punta := PrismMesh.new()
		punta.size = Vector3(0.34, 0.42, 0.02)
		for par in [[clave, raya], [clave + "_punta", punta]]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = par[1]
			var m := MultiMeshInstance3D.new()
			m.multimesh = mm
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = color
			mat.no_depth_test = true
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
			_trazos[par[0]] = mm


func actualizar(juego: Juego, seleccion: Array) -> void:
	var rayas := {"mover": [], "atacar": []}
	var puntas := {"mover": [], "atacar": []}
	for id in seleccion:
		var u := juego.unidad(id)
		if u == null:
			continue
		var clave := "mover"
		var ruta := PackedVector2Array([u.pos])
		var blanco := juego.unidad(u.objetivo)
		if u.orden == Unidad.Orden.ATACAR and blanco != null and juego.se_ve(u.bando, blanco):
			clave = "atacar"
			ruta.append_array(u.camino)
			ruta.append(blanco.pos)
		elif not u.camino.is_empty():
			ruta.append_array(u.camino)
		else:
			continue
		_puntear(rayas[clave], ruta)
		var fin := ruta[-1]
		var dir := (fin - ruta[-2]).normalized()
		if dir != Vector2.ZERO:
			# Punta de flecha acostada sobre el suelo.
			var base := Basis(Vector3.UP, atan2(-dir.x, -dir.y)) * Basis(Vector3.RIGHT, -PI / 2)
			puntas[clave].append(Transform3D(base, terreno.punto(fin, 0.12)))
	for clave in rayas:
		_cargar(_trazos[clave], rayas[clave])
		_cargar(_trazos[clave + "_punta"], puntas[clave])


func _puntear(lista: Array, ruta: PackedVector2Array) -> void:
	var resto := 0.3
	for i in ruta.size() - 1:
		var a := ruta[i]
		var largo := a.distance_to(ruta[i + 1])
		if largo < 0.001:
			continue
		var dir := (ruta[i + 1] - a) / largo
		while resto < largo:
			var p := a + dir * resto
			lista.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), terreno.punto(p, 0.1)))
			resto += PASO
		resto -= largo


func _cargar(mm: MultiMesh, lista: Array) -> void:
	mm.instance_count = lista.size()
	for i in lista.size():
		mm.set_instance_transform(i, lista[i])
