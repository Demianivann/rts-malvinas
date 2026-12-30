## Modelos low-poly generados por código: cada uno es una sola malla con color por vértice.
class_name Modelos
extends RefCounted

static var _cache := {}
static var _mat: StandardMaterial3D

const PIEL := Color("b98a6a")
const METAL := Color("26282a")
const MADERA := Color("5d4128")
const UNIFORME := {0: Color("4f5638"), 1: Color("62533a")}
const CASCO := {0: Color("474d32"), 1: Color("4f4a33")}


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
	return _mat


static func _pintar(st: SurfaceTool, malla: Mesh, t: Transform3D, color: Color) -> void:
	var a := malla.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var giro := t.basis.inverse().transposed()
	for i in a[Mesh.ARRAY_INDEX]:
		st.set_color(color)
		st.set_normal((giro * n[i]).normalized())
		st.add_vertex(t * v[i])


static func caja(st: SurfaceTool, tam: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = tam
	_pintar(st, m, Transform3D(Basis.from_euler(rot), pos), color)


static func cilindro(st: SurfaceTool, r: float, alto: float, pos: Vector3, color: Color, rot := Vector3.ZERO, punta := -1.0) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if punta < 0.0 else punta
	m.height = alto
	m.radial_segments = 8
	m.rings = 1
	_pintar(st, m, Transform3D(Basis.from_euler(rot), pos), color)


static func bola(st: SurfaceTool, r: float, alto: float, pos: Vector3, color: Color) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = alto
	m.radial_segments = 6
	m.rings = 2
	_pintar(st, m, Transform3D(Basis.IDENTITY, pos), color)


## Barra entre dos puntos.
static func barra(st: SurfaceTool, a: Vector3, b: Vector3, grosor: float, color: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var m := BoxMesh.new()
	m.size = Vector3(grosor, a.distance_to(b), grosor)
	_pintar(st, m, Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2.0), color)


static func _armar(clave: String, pintar: Callable) -> ArrayMesh:
	if not _cache.has(clave):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		pintar.call(st)
		_cache[clave] = st.commit()
	return _cache[clave]


## Poses: 0 de pie apuntando, 1 y 2 pasos, 3 rodilla en tierra. Mira hacia -Z.
static func soldado(bando: int, pose: int) -> ArrayMesh:
	return _armar("s%d%d" % [bando, pose], func(st):
		var ropa: Color = UNIFORME[bando]
		var oscuro := ropa.darkened(0.3)
		var h := -0.09 if pose == 3 else 0.0
		if pose == 3:
			barra(st, Vector3(-0.045, 0.14, 0), Vector3(-0.05, 0.12, -0.11), 0.05, oscuro)
			barra(st, Vector3(-0.05, 0.12, -0.11), Vector3(-0.05, 0.0, -0.11), 0.045, oscuro)
			barra(st, Vector3(0.045, 0.14, 0), Vector3(0.05, 0.02, 0.0), 0.05, oscuro)
			barra(st, Vector3(0.05, 0.02, 0.0), Vector3(0.05, 0.02, 0.13), 0.045, oscuro)
		else:
			var paso := 0.0 if pose == 0 else (0.085 if pose == 1 else -0.085)
			barra(st, Vector3(-0.045, 0.23, 0), Vector3(-0.055, 0.02, -paso), 0.055, oscuro)
			barra(st, Vector3(0.045, 0.23, 0), Vector3(0.055, 0.02, paso), 0.055, oscuro)
		caja(st, Vector3(0.15, 0.19, 0.09), Vector3(0, 0.32 + h, 0), ropa)
		caja(st, Vector3(0.12, 0.14, 0.07), Vector3(0, 0.32 + h, 0.08), ropa.darkened(0.18))
		bola(st, 0.045, 0.09, Vector3(0, 0.46 + h, -0.005), PIEL)
		bola(st, 0.062, 0.075, Vector3(0, 0.49 + h, 0), CASCO[bando])
		barra(st, Vector3(-0.09, 0.39 + h, 0), Vector3(-0.02, 0.31 + h, -0.15), 0.04, ropa)
		barra(st, Vector3(0.09, 0.39 + h, 0), Vector3(0.05, 0.3 + h, -0.07), 0.04, ropa)
		caja(st, Vector3(0.022, 0.035, 0.28), Vector3(0.03, 0.33 + h, -0.14), METAL)
		caja(st, Vector3(0.028, 0.05, 0.09), Vector3(0.035, 0.32 + h, -0.01), MADERA)
		)


static func _rueda(st: SurfaceTool, pos: Vector3, r: float) -> void:
	cilindro(st, r, 0.09, pos, Color("17181a"), Vector3(0, 0, PI / 2))
	cilindro(st, r * 0.45, 0.1, pos, Color("55584a"), Vector3(0, 0, PI / 2))


static func arma(tipo: String, bando: int) -> ArrayMesh:
	return _armar("a%s%d" % [tipo, bando], func(st):
		var verde: Color = UNIFORME[bando].darkened(0.12)
		match tipo:
			"ametralladora":
				for p in [Vector3(-0.09, 0, -0.2), Vector3(0.09, 0, -0.2), Vector3(0, 0, -0.02)]:
					barra(st, Vector3(0, 0.14, -0.12), p, 0.018, METAL)
				caja(st, Vector3(0.05, 0.07, 0.18), Vector3(0, 0.17, -0.1), METAL)
				cilindro(st, 0.016, 0.3, Vector3(0, 0.18, -0.33), METAL, Vector3(PI / 2, 0, 0))
				caja(st, Vector3(0.09, 0.07, 0.07), Vector3(0.12, 0.04, -0.06), verde)
			"mortero":
				cilindro(st, 0.12, 0.03, Vector3(0, 0.02, 0.1), METAL)
				barra(st, Vector3(0, 0.03, 0.1), Vector3(0, 0.42, -0.12), 0.075, verde)
				for x in [-0.14, 0.14]:
					barra(st, Vector3(0, 0.27, -0.035), Vector3(x, 0, -0.2), 0.022, METAL)
				caja(st, Vector3(0.18, 0.08, 0.12), Vector3(0.28, 0.04, 0.16), Color("5a5438"))
			"artilleria":
				for x in [-0.26, 0.26]:
					_rueda(st, Vector3(x, 0.16, 0), 0.16)
					barra(st, Vector3(x * 0.3, 0.16, 0.05), Vector3(x * 1.3, 0.03, 0.75), 0.06, verde)
				caja(st, Vector3(0.62, 0.26, 0.035), Vector3(0, 0.29, -0.09), verde, Vector3(-0.2, 0, 0))
				caja(st, Vector3(0.16, 0.13, 0.36), Vector3(0, 0.27, 0.06), verde.darkened(0.2))
				barra(st, Vector3(0, 0.29, -0.05), Vector3(0, 0.5, -0.82), 0.075, verde)
				barra(st, Vector3(0, 0.49, -0.78), Vector3(0, 0.53, -0.93), 0.105, METAL)
				for i in 3:
					cilindro(st, 0.035, 0.14, Vector3(-0.5 + i * 0.08, 0.07, 0.4), Color("8c7a3a"))
			"antiaerea":
				cilindro(st, 0.3, 0.07, Vector3(0, 0.05, 0), verde.darkened(0.25))
				caja(st, Vector3(0.3, 0.2, 0.3), Vector3(0, 0.2, 0.02), verde)
				for x in [-0.1, 0.1]:
					barra(st, Vector3(x, 0.27, -0.02), Vector3(x, 0.78, -0.6), 0.035, METAL)
					barra(st, Vector3(x * 1.2, 0.27, -0.02), Vector3(x * 1.2, 0.45, -0.22), 0.075, verde.darkened(0.2))
				caja(st, Vector3(0.1, 0.05, 0.1), Vector3(0.22, 0.2, 0.18), METAL)
			"camion":
				caja(st, Vector3(0.46, 0.07, 1.15), Vector3(0, 0.22, 0), METAL)
				caja(st, Vector3(0.52, 0.3, 0.34), Vector3(0, 0.42, -0.34), verde)
				caja(st, Vector3(0.46, 0.13, 0.02), Vector3(0, 0.49, -0.52), Color("3a4a55"))
				caja(st, Vector3(0.46, 0.2, 0.2), Vector3(0, 0.36, -0.6), verde.darkened(0.1))
				caja(st, Vector3(0.58, 0.14, 0.68), Vector3(0, 0.33, 0.22), verde)
				caja(st, Vector3(0.54, 0.26, 0.64), Vector3(0, 0.53, 0.22), Color("77704f"))
				for z in [-0.06, 0.22, 0.5]:
					caja(st, Vector3(0.57, 0.29, 0.03), Vector3(0, 0.53, z), Color("635d42"))
				for x in [-0.27, 0.27]:
					for z in [-0.46, 0.14, 0.44]:
						_rueda(st, Vector3(x, 0.14, z), 0.14)
		)


static func avion(bando: int) -> ArrayMesh:
	return _armar("v%d" % bando, func(st):
		if bando == 0:
			# Pucará: biturbohélice de ala recta y cola en T.
			var c := Color("6f7350")
			cilindro(st, 0.16, 1.7, Vector3.ZERO, c, Vector3(PI / 2, 0, 0))
			cilindro(st, 0.16, 0.4, Vector3(0, 0, -1.05), c.darkened(0.2), Vector3(-PI / 2, 0, 0), 0.03)
			bola(st, 0.14, 0.24, Vector3(0, 0.12, -0.45), Color("34454f"))
			caja(st, Vector3(2.3, 0.05, 0.4), Vector3(0, 0, 0), c)
			for x in [-0.55, 0.55]:
				cilindro(st, 0.1, 0.8, Vector3(x, 0, -0.1), c.darkened(0.15), Vector3(PI / 2, 0, 0))
				caja(st, Vector3(0.62, 0.02, 0.05), Vector3(x, 0, -0.54), METAL)
			caja(st, Vector3(0.05, 0.55, 0.28), Vector3(0, 0.3, 0.75), c)
			caja(st, Vector3(0.9, 0.04, 0.22), Vector3(0, 0.57, 0.8), c)
		else:
			# Harrier: reactor de ala en flecha y tomas de aire grandes.
			var c := Color("67707a")
			cilindro(st, 0.2, 1.5, Vector3.ZERO, c, Vector3(PI / 2, 0, 0))
			cilindro(st, 0.2, 0.55, Vector3(0, 0, -1.0), c.darkened(0.15), Vector3(-PI / 2, 0, 0), 0.03)
			bola(st, 0.13, 0.22, Vector3(0, 0.17, -0.55), Color("34454f"))
			for x in [-0.22, 0.22]:
				cilindro(st, 0.12, 0.45, Vector3(x, 0, -0.35), c.darkened(0.3), Vector3(PI / 2, 0, 0))
			for s in [-1.0, 1.0]:
				caja(st, Vector3(0.95, 0.04, 0.38), Vector3(s * 0.55, 0.08, 0.15), c, Vector3(0, -s * 0.42, -s * 0.08))
				caja(st, Vector3(0.5, 0.03, 0.22), Vector3(s * 0.28, 0.02, 0.8), c, Vector3(0, -s * 0.4, 0))
			caja(st, Vector3(0.04, 0.5, 0.35), Vector3(0, 0.32, 0.75), c, Vector3(0.4, 0, 0))
		)


## Casa de isla: paredes claras, techo de chapa a dos aguas y chimenea.
static func casa(techo: int) -> ArrayMesh:
	return _armar("c%d" % techo, func(st):
		var chapa: Color = [Color("8d3b30"), Color("47604f"), Color("535a63")][techo]
		var pared := Color("a9a597")
		caja(st, Vector3(1.1, 0.42, 0.68), Vector3(0, 0.21, 0), pared)
		for s in [-1.0, 1.0]:
			caja(st, Vector3(1.2, 0.035, 0.47), Vector3(0, 0.55, s * 0.2), chapa, Vector3(s * 0.62, 0, 0))
			for i in 7:
				caja(st, Vector3(0.025, 0.02, 0.47), Vector3(-0.54 + i * 0.18, 0.575, s * 0.2), chapa.darkened(0.2), Vector3(s * 0.62, 0, 0))
			for x in [-0.36, 0.02, 0.38]:
				caja(st, Vector3(0.15, 0.15, 0.015), Vector3(x, 0.24, s * 0.343), Color("e8e4da"))
				caja(st, Vector3(0.11, 0.11, 0.02), Vector3(x, 0.24, s * 0.345), Color("263540"))
		var m := PrismMesh.new()
		m.size = Vector3(0.68, 0.25, 1.08)
		_pintar(st, m, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.54, 0)), pared)
		caja(st, Vector3(0.1, 0.3, 0.1), Vector3(0.34, 0.68, 0), Color("7a4638"))
		caja(st, Vector3(0.13, 0.27, 0.02), Vector3(-0.17, 0.14, 0.345), Color("3f5a48"))
		)


static func mata_pasto() -> ArrayMesh:
	return _armar("pasto", func(st):
		var azar := RandomNumberGenerator.new()
		azar.seed = 3
		for i in 8:
			var base := Vector3(azar.randf_range(-0.07, 0.07), 0, azar.randf_range(-0.07, 0.07))
			var punta := base * 2.4 + Vector3(0, azar.randf_range(0.06, 0.12), 0)
			var ancho := Vector3(base.z, 0, -base.x).normalized() * 0.014
			var tono := Color("827a4e").lerp(Color("9d9262"), azar.randf())
			for par in [[base - ancho, tono.darkened(0.45)], [punta, tono], [base + ancho, tono.darkened(0.45)],
					[base + ancho, tono.darkened(0.45)], [punta, tono], [base - ancho, tono.darkened(0.45)]]:
				st.set_color(par[1])
				st.set_normal(Vector3.UP)
				st.add_vertex(par[0])
		)


static func roca() -> ArrayMesh:
	return _armar("roca", func(st):
		var azar := RandomNumberGenerator.new()
		azar.seed = 11
		for i in 4:
			var tam := Vector3(azar.randf_range(0.14, 0.32), azar.randf_range(0.08, 0.2), azar.randf_range(0.14, 0.3))
			caja(st, tam, Vector3(azar.randf_range(-0.15, 0.15), tam.y * 0.3, azar.randf_range(-0.15, 0.15)),
				Color("8a8b84").darkened(azar.randf() * 0.25),
				Vector3(azar.randf_range(-0.4, 0.4), azar.randf() * TAU, azar.randf_range(-0.4, 0.4)))
		)


## Aulaga: mata espinosa oscura con flores amarillas.
static func aulaga() -> ArrayMesh:
	return _armar("aulaga", func(st):
		var azar := RandomNumberGenerator.new()
		azar.seed = 5
		for i in 6:
			var p := Vector3(azar.randf_range(-0.2, 0.2), azar.randf_range(0.08, 0.2), azar.randf_range(-0.2, 0.2))
			bola(st, azar.randf_range(0.11, 0.18), azar.randf_range(0.16, 0.26), p, Color("566238").lerp(Color("7c8544"), azar.randf()))
		for i in 14:
			var a := azar.randf() * TAU
			var r := azar.randf_range(0.05, 0.3)
			caja(st, Vector3.ONE * 0.028, Vector3(cos(a) * r, azar.randf_range(0.2, 0.3), sin(a) * r), Color("d9b52f"))
		)


static func instancia(padre: Node3D, malla: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = malla
	m.material_override = material()
	padre.add_child(m)
	return m
