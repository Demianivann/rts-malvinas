## Terreno 3D: relieve provisorio derivado del tipo de celda, niebla de guerra y ambientación.
class_name Terreno3D
extends Node3D

const COLORES := {
	Mapa.Terreno.AGUA: Color("4d6877"), Mapa.Terreno.PASTO: Color("76734a"),
	Mapa.Terreno.TURBA: Color("4e4333"), Mapa.Terreno.COLINA: Color("8b8064"),
	Mapa.Terreno.MATORRAL: Color("5f6338"), Mapa.Terreno.CASAS: Color("7d7565"),
	Mapa.Terreno.PISTA: Color("8f8468"), Mapa.Terreno.SENDERO: Color("93805c"),
}

const SHADER := """
shader_type spatial;
uniform sampler2D niebla : filter_linear;
uniform vec2 tamano;
uniform bool es_agua = false;
varying vec2 en_mapa;

void vertex() {
	en_mapa = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / tamano;
}

float grano(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

float suave(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(grano(p), grano(p + vec2(1, 0)), f.x), mix(grano(p + vec2(0, 1)), grano(p + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = en_mapa * tamano;
	float n = es_agua ? sin(p.x * 3.0 + TIME) * sin(p.y * 2.3 - TIME * 0.7) * 0.05
		: (grano(p * 9.0) - 0.5) * 0.05 + (suave(p * 1.3) - 0.5) * 0.12;
	float v = texture(niebla, en_mapa).r;
	ALBEDO = (COLOR.rgb + vec3(n)) * mix(0.55, 1.0, v);
	ROUGHNESS = es_agua ? 0.25 : 1.0;
}
"""

var mapa: Mapa
var _alturas := PackedFloat32Array()
var _imagen: Image
var _textura: ImageTexture


func construir(que_mapa: Mapa) -> void:
	mapa = que_mapa
	_calcular_alturas()
	_imagen = Image.create(Mapa.ANCHO, Mapa.ALTO, false, Image.FORMAT_L8)
	_imagen.fill(Color.WHITE)
	_textura = ImageTexture.create_from_image(_imagen)
	_crear_suelo()
	_crear_agua()
	_ambientar()


## Altura del suelo en coordenadas de mapa (celdas).
func altura(p: Vector2) -> float:
	var x := clampf(p.x, 0.0, Mapa.ANCHO - 0.001)
	var y := clampf(p.y, 0.0, Mapa.ALTO - 0.001)
	var i := int(x)
	var k := int(y)
	var a := lerpf(_h(i, k), _h(i + 1, k), x - i)
	var b := lerpf(_h(i, k + 1), _h(i + 1, k + 1), x - i)
	return lerpf(a, b, y - k)


func punto(p: Vector2, sobre: float = 0.0) -> Vector3:
	return Vector3(p.x, maxf(altura(p), 0.0) + sobre, p.y)


func mostrar_niebla(juego: Juego, bando: int) -> void:
	var datos := PackedByteArray()
	datos.resize(Mapa.ANCHO * Mapa.ALTO)
	var v: PackedByteArray = juego.vision[bando]
	for i in datos.size():
		datos[i] = 255 if v[i] else 0
	_imagen.set_data(Mapa.ANCHO, Mapa.ALTO, false, Image.FORMAT_L8, datos)
	_textura.update(_imagen)


func _h(i: int, k: int) -> float:
	return _alturas[k * (Mapa.ANCHO + 1) + i]


func _calcular_alturas() -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = 1982
	ruido.frequency = 0.09
	var an := Mapa.ANCHO + 1
	_alturas.resize(an * (Mapa.ALTO + 1))
	for k in Mapa.ALTO + 1:
		for i in an:
			var suma := 0.0
			var cuenta := 0
			# Promedio amplio para que las colinas tengan laderas suaves.
			for dy in range(-3, 3):
				for dx in range(-3, 3):
					var c := Vector2i(i + dx, k + dy)
					var t := mapa.terreno(c)
					suma += -0.5 if t == Mapa.Terreno.AGUA else (2.8 if t == Mapa.Terreno.COLINA else 0.45)
					cuenta += 1
			_alturas[k * an + i] = suma / cuenta + ruido.get_noise_2d(i, k) * 0.35


func _material(agua: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("niebla", _textura)
	m.set_shader_parameter("tamano", Vector2(Mapa.ANCHO, Mapa.ALTO))
	m.set_shader_parameter("es_agua", agua)
	return m


func _color_vertice(i: int, k: int) -> Color:
	var suma := Color(0, 0, 0)
	var n := 0
	for c in [Vector2i(i - 1, k - 1), Vector2i(i, k - 1), Vector2i(i - 1, k), Vector2i(i, k)]:
		var t := mapa.terreno(c)
		if t != Mapa.Terreno.AGUA:
			suma += COLORES[t]
			n += 1
	return suma / n if n else COLORES[Mapa.Terreno.AGUA]


func _crear_suelo() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in Mapa.ALTO + 1:
		for i in Mapa.ANCHO + 1:
			st.set_color(_color_vertice(i, k).srgb_to_linear())
			st.add_vertex(Vector3(i, _h(i, k), k))
	var an := Mapa.ANCHO + 1
	for k in Mapa.ALTO:
		for i in Mapa.ANCHO:
			var a := k * an + i
			for v in [a, a + 1, a + an, a + 1, a + an + 1, a + an]:
				st.add_index(v)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _material(false)
	add_child(m)


func _crear_agua() -> void:
	var plano := PlaneMesh.new()
	plano.size = Vector2(Mapa.ANCHO + 80, Mapa.ALTO + 80)
	var st := SurfaceTool.new()
	st.create_from(plano, 0)
	var arreglos := st.commit_to_arrays()
	var colores := PackedColorArray()
	colores.resize(arreglos[Mesh.ARRAY_VERTEX].size())
	colores.fill(COLORES[Mapa.Terreno.AGUA].srgb_to_linear())
	arreglos[Mesh.ARRAY_COLOR] = colores
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arreglos)
	var m := MeshInstance3D.new()
	m.mesh = malla
	m.material_override = _material(true)
	m.position = Vector3(Mapa.ANCHO / 2.0, 0.0, Mapa.ALTO / 2.0)
	add_child(m)


## Pastos, rocas, matorrales y casas. Son marcadores hasta tener modelos propios.
func _ambientar() -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = 7
	var pastos: Array[Transform3D] = []
	var rocas: Array[Transform3D] = []
	var matas: Array[Transform3D] = []
	for y in Mapa.ALTO:
		for x in Mapa.ANCHO:
			var t := mapa.terreno(Vector2i(x, y))
			if t == Mapa.Terreno.AGUA:
				continue
			var cuantos := 3 if t == Mapa.Terreno.PASTO or t == Mapa.Terreno.TURBA else 1
			for n in cuantos:
				pastos.append(_azar_en(azar, x, y, 0.5, 1.2))
			if azar.randf() < (0.35 if t == Mapa.Terreno.COLINA else 0.02):
				rocas.append(_azar_en(azar, x, y, 0.4, 1.5))
			if t == Mapa.Terreno.MATORRAL:
				for n in 3:
					matas.append(_azar_en(azar, x, y, 0.7, 1.3))
			if t == Mapa.Terreno.CASAS and (x * 3 + y * 5) % 4 == 0:
				_casa(azar, Vector2(x + 0.5, y + 0.5))
	var brizna := CylinderMesh.new()
	brizna.top_radius = 0.0
	brizna.bottom_radius = 0.05
	brizna.height = 0.13
	brizna.radial_segments = 4
	brizna.rings = 1
	_sembrar(brizna, Color("6b6b40"), pastos)
	var roca := SphereMesh.new()
	roca.radius = 0.2
	roca.height = 0.26
	roca.radial_segments = 6
	roca.rings = 3
	_sembrar(roca, Color("77776f"), rocas)
	var mata := SphereMesh.new()
	mata.radius = 0.25
	mata.height = 0.4
	mata.radial_segments = 7
	mata.rings = 4
	_sembrar(mata, Color("5b6130"), matas)


func _azar_en(azar: RandomNumberGenerator, x: int, y: int, desde: float, hasta: float) -> Transform3D:
	var p := Vector2(x + azar.randf(), y + azar.randf())
	var base := Basis(Vector3.UP, azar.randf() * TAU).scaled(Vector3.ONE * azar.randf_range(desde, hasta))
	return Transform3D(base, punto(p, 0.05))


func _sembrar(malla: Mesh, color: Color, donde: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = donde.size()
	for i in donde.size():
		mm.set_instance_transform(i, donde[i])
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = Formas.material(color)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _casa(azar: RandomNumberGenerator, p: Vector2) -> void:
	var casa := Node3D.new()
	casa.position = punto(p)
	casa.scale = Vector3.ONE * 0.6
	casa.rotation.y = azar.randf_range(-0.3, 0.3)
	Formas.caja(casa, Vector3(1.1, 0.5, 0.7), Vector3(0, 0.25, 0), Color("aaa596"))
	var techo := PrismMesh.new()
	techo.size = Vector3(1.2, 0.35, 0.8)
	Formas.malla(casa, techo, Vector3(0, 0.67, 0), Color("8a3f34" if azar.randf() < 0.5 else "4d5e52"))
	add_child(casa)
