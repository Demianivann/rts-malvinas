## Ayudas para armar modelos provisorios con primitivas.
class_name Formas
extends RefCounted

static var _materiales := {}


static func material(color: Color, sin_luz: bool = false) -> StandardMaterial3D:
	var clave := "%s%s" % [color.to_html(), sin_luz]
	if not _materiales.has(clave):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		if sin_luz:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materiales[clave] = m
	return _materiales[clave]


static func malla(padre: Node3D, que: Mesh, pos: Vector3, color: Color, sin_luz: bool = false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = que
	m.position = pos
	m.material_override = material(color, sin_luz)
	padre.add_child(m)
	return m


static func caja(padre: Node3D, tam: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var c := BoxMesh.new()
	c.size = tam
	return malla(padre, c, pos, color)


static func cilindro(padre: Node3D, radio: float, alto: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radio
	c.bottom_radius = radio
	c.height = alto
	c.radial_segments = 8
	c.rings = 1
	return malla(padre, c, pos, color)
