## Terreno 3D del escenario: costa real, relieve aproximado, agua, niebla de guerra y vegetación.
class_name Terreno3D
extends Node3D

const COLORES := {
	Mapa.Terreno.AGUA: Color("4a6a75"), Mapa.Terreno.PASTO: Color("8a8157"),
	Mapa.Terreno.TURBA: Color("6e6247"), Mapa.Terreno.COLINA: Color("87826a"),
	Mapa.Terreno.MATORRAL: Color("6b6b43"), Mapa.Terreno.CASAS: Color("827a60"),
	Mapa.Terreno.PISTA: Color("a08f68"), Mapa.Terreno.SENDERO: Color("8a6f4c"),
}
const F := Mapa.FINO

const SUELO := """
shader_type spatial;
uniform sampler2D niebla : filter_linear;
uniform sampler2D detalle : filter_linear_mipmap, repeat_enable;
uniform vec2 tamano;
varying vec3 pos;
varying vec3 normal_mundo;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = NORMAL;
}

void fragment() {
	float manchas = texture(detalle, pos.xz * 0.045).r;
	float medio = texture(detalle, pos.xz * 0.21 + 0.37).r;
	float fino = texture(detalle, pos.xz * vec2(1.3, 0.55)).r;
	vec3 c = COLOR.rgb;
	// Pajonal: vetas claras y oscuras como el pasto de las islas.
	c *= mix(0.82, 1.18, medio) * mix(0.88, 1.12, fino);
	c = mix(c, c * vec3(1.18, 1.1, 0.82), smoothstep(0.52, 0.72, manchas));
	c = mix(c, c * vec3(0.75, 0.82, 0.72), smoothstep(0.48, 0.3, manchas));
	float roca = smoothstep(0.06, 0.2, 1.0 - normalize(normal_mundo).y);
	c = mix(c, vec3(0.17, 0.17, 0.155) * mix(0.6, 1.5, fino), roca * 0.8);
	// Orilla: pedregullo claro y borde mojado.
	float orilla = smoothstep(0.17, 0.07, pos.y);
	c = mix(c, vec3(0.27, 0.23, 0.17) * mix(0.7, 1.3, fino), orilla);
	c *= mix(1.0, 0.45, smoothstep(0.05, 0.0, pos.y));
	vec2 uv = pos.xz / tamano;
	float v = uv == clamp(uv, vec2(0.0), vec2(1.0)) ? texture(niebla, uv).r : 0.6;
	float gris = dot(c, vec3(0.3, 0.55, 0.15));
	ALBEDO = mix(mix(c, vec3(gris), 0.55) * 0.5, c, v);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"""

const AGUA := """
shader_type spatial;
uniform sampler2D niebla : filter_linear;
uniform sampler2D costa : filter_linear;
uniform sampler2D olas : filter_linear_mipmap, repeat_enable;
uniform vec2 tamano;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = pos.xz / tamano;
	float dentro = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	float cerca = texture(costa, uv).r * dentro;
	vec3 n1 = texture(olas, pos.xz * 0.13 + TIME * vec2(0.016, 0.01)).rgb;
	vec3 n2 = texture(olas, pos.xz * 0.31 - TIME * vec2(0.011, 0.021)).rgb;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = 0.55;
	vec3 c = mix(vec3(0.075, 0.15, 0.2), vec3(0.12, 0.24, 0.23), smoothstep(0.0, 0.45, cerca));
	float ola = sin(cerca * 34.0 - TIME * 1.7 + n1.r * 9.0) * 0.5 + 0.5;
	float espuma = smoothstep(0.2, 0.5, cerca) * smoothstep(0.55, 1.0, ola + n2.r - 0.5);
	c = mix(c, vec3(0.55, 0.6, 0.6), espuma * 0.7);
	ALBEDO = c * mix(0.6, 1.0, mix(1.0, texture(niebla, uv).r, dentro));
	ROUGHNESS = 0.3;
	SPECULAR = 0.55;
}
"""

const PLANTA := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D niebla : filter_linear;
uniform vec2 tamano;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float v = texture(niebla, pos.xz / tamano).r;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))) * 0.5, c, v);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"""

var mapa: Mapa
## Sin matas de pasto ni sombras, para equipos modestos.
var liviano := false
var _alturas := PackedFloat32Array()
var _an := Mapa.ANCHO * F + 1
var _al := Mapa.ALTO * F + 1
var _imagen: Image
var _textura: ImageTexture


func construir(que_mapa: Mapa) -> void:
	mapa = que_mapa
	_calcular_alturas()
	_imagen = Image.create(Mapa.ANCHO, Mapa.ALTO, false, Image.FORMAT_L8)
	_imagen.fill(Color.WHITE)
	_textura = ImageTexture.create_from_image(_imagen)
	_crear_suelo()
	_crear_alrededores()
	_crear_agua()
	_ambientar()


## Altura del suelo en coordenadas de mapa (celdas).
func altura(p: Vector2) -> float:
	var x := clampf(p.x * F, 0.0, _an - 1.001)
	var y := clampf(p.y * F, 0.0, _al - 1.001)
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
	return _alturas[k * _an + i]


func _seca(x: int, y: int) -> int:
	return mapa.tierra_fina[clampi(y, 0, _al - 2) * (_an - 1) + clampi(x, 0, _an - 2)]


func _calcular_alturas() -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = 1982
	ruido.frequency = 0.11
	# Lomas: promedio amplio de las celdas de colina.
	var lomas := PackedFloat32Array()
	lomas.resize((Mapa.ANCHO + 1) * (Mapa.ALTO + 1))
	for k in Mapa.ALTO + 1:
		for i in Mapa.ANCHO + 1:
			var n := 0
			for dy in range(-3, 3):
				for dx in range(-3, 3):
					n += int(mapa.terreno(Vector2i(i + dx, k + dy)) == Mapa.Terreno.COLINA)
			lomas[k * (Mapa.ANCHO + 1) + i] = n / 36.0
	_alturas.resize(_an * _al)
	for k in _al:
		for i in _an:
			var secas := 0
			for dy in range(-2, 2):
				for dx in range(-2, 2):
					secas += _seca(i + dx, k + dy)
			var tierra := secas / 16.0
			var cx := mini(i / F, Mapa.ANCHO - 1)
			var cy := mini(k / F, Mapa.ALTO - 1)
			var tx := float(i) / F - cx
			var ty := float(k) / F - cy
			var f := cy * (Mapa.ANCHO + 1) + cx
			var loma := lerpf(lerpf(lomas[f], lomas[f + 1], tx), lerpf(lomas[f + Mapa.ANCHO + 1], lomas[f + Mapa.ANCHO + 2], tx), ty)
			var h := lerpf(-0.45, 0.42, smoothstep(0.1, 0.95, tierra))
			if h > 0.1:
				h += loma * 2.0 * smoothstep(0.55, 1.0, tierra) + ruido.get_noise_2d(float(i) / F, float(k) / F) * 0.32 * tierra
				h = maxf(h, 0.06)
			_alturas[k * _an + i] = h


static func _ruido(frecuencia: float, octavas: int, normal: bool = false) -> ImageTexture:
	var r := FastNoiseLite.new()
	r.seed = 7
	r.frequency = frecuencia
	r.fractal_octaves = octavas
	var img := r.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_RGBA8)
	if normal:
		img.bump_map_to_normal_map(4.0)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _material(codigo: String, parametros: Dictionary) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = codigo
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("niebla", _textura)
	m.set_shader_parameter("tamano", Vector2(Mapa.ANCHO, Mapa.ALTO))
	for p in parametros:
		m.set_shader_parameter(p, parametros[p])
	return m


func _color_en(p: Vector2) -> Color:
	var suma := Color(0, 0, 0)
	var peso := 0.0
	var base := Vector2i(floori(p.x - 0.5), floori(p.y - 0.5))
	for dy in 2:
		for dx in 2:
			var c := base + Vector2i(dx, dy)
			var t := mapa.terreno(c)
			if t == Mapa.Terreno.AGUA:
				continue
			# Los senderos se dibujan aparte, como huellas.
			if t == Mapa.Terreno.SENDERO:
				t = Mapa.Terreno.PASTO
			var d := p - (Vector2(c) + Vector2(0.5, 0.5))
			var w := maxf(0.001, (1.0 - absf(d.x)) * (1.0 - absf(d.y)))
			suma += COLORES[t] * w
			peso += w
	return suma / peso if peso > 0.0 else COLORES[Mapa.Terreno.PASTO]


func _crear_suelo() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in _al:
		for i in _an:
			st.set_color(_color_en(Vector2(i, k) / F).srgb_to_linear())
			st.add_vertex(Vector3(float(i) / F, _h(i, k), float(k) / F))
	for k in _al - 1:
		for i in _an - 1:
			var a := k * _an + i
			# Las caras que quedan del todo bajo el agua no se dibujan.
			if maxf(maxf(_h(i, k), _h(i + 1, k)), maxf(_h(i, k + 1), _h(i + 1, k + 1))) < -0.2:
				continue
			for v in [a, a + 1, a + _an, a + 1, a + _an + 1, a + _an]:
				st.add_index(v)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _material(SUELO, {"detalle": _ruido(0.035, 5)})
	# El relieve es suave: proyectar su sombra cuesta más de lo que aporta.
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


## La isla sigue fuera del campo de batalla: se dibuja sin detalle y apagada.
func _crear_alrededores() -> void:
	var zona := Rect2i(-48, -36, Mapa.ANCHO + 96, Mapa.ALTO + 72)
	const SUB := 2
	var tierra := Mapa.mascara(zona, SUB)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color := COLORES[Mapa.Terreno.PASTO].darkened(0.25).srgb_to_linear()
	for y in zona.size.y * SUB:
		for x in zona.size.x * SUB:
			var origen := Vector2(zona.position) + Vector2(x, y) / SUB
			if mapa.dentro(Vector2i(origen.floor())) or not tierra[y * zona.size.x * SUB + x]:
				continue
			var esquinas: Array[Vector3] = []
			for d in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var v: Vector2 = origen + d / SUB
				# En el borde del campo se empalma con la altura del terreno detallado.
				var en_borde := v.x >= 0 and v.x <= Mapa.ANCHO and v.y >= 0 and v.y <= Mapa.ALTO
				esquinas.append(Vector3(v.x, altura(v) if en_borde else 0.32, v.y))
			for i in [0, 1, 3, 1, 2, 3]:
				st.set_color(color)
				st.set_normal(Vector3.UP)
				st.add_vertex(esquinas[i])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _material(SUELO, {"detalle": _ruido(0.035, 5)})
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _crear_agua() -> void:
	var costa := Image.create_from_data(Mapa.ANCHO * F, Mapa.ALTO * F, false, Image.FORMAT_L8,
		PackedByteArray(Array(mapa.tierra_fina).map(func(v): return v * 255)))
	# Reducir y volver a ampliar difumina el borde y da la distancia a la orilla.
	costa.resize(Mapa.ANCHO, Mapa.ALTO, Image.INTERPOLATE_BILINEAR)
	costa.resize(Mapa.ANCHO * F, Mapa.ALTO * F, Image.INTERPOLATE_CUBIC)
	var plano := PlaneMesh.new()
	plano.size = Vector2(Mapa.ANCHO + 120, Mapa.ALTO + 120)
	var m := MeshInstance3D.new()
	m.mesh = plano
	m.material_override = _material(AGUA, {"costa": ImageTexture.create_from_image(costa), "olas": _ruido(0.03, 4, true)})
	m.position = Vector3(Mapa.ANCHO / 2.0, 0.0, Mapa.ALTO / 2.0)
	add_child(m)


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
			var cuantos: int = {Mapa.Terreno.PASTO: 2, Mapa.Terreno.TURBA: 2, Mapa.Terreno.COLINA: 1}.get(t, 0)
			for n in cuantos:
				_sumar(pastos, azar, x, y, 0.7, 1.4)
			if azar.randf() < (0.4 if t == Mapa.Terreno.COLINA else 0.025):
				_sumar(rocas, azar, x, y, 0.5, 1.6)
			if t == Mapa.Terreno.MATORRAL:
				for n in 3:
					_sumar(matas, azar, x, y, 0.7, 1.25)
			if t == Mapa.Terreno.CASAS and (x * 3 + y * 5) % 4 == 0:
				_casa(azar, Vector2(x + 0.5, y + 0.5))
	if not liviano:
		_sembrar(Modelos.mata_pasto(), pastos, false)
	_sembrar(Modelos.roca(), rocas, true)
	_sembrar(Modelos.aulaga(), matas, true)
	_huellas()


func _sumar(lista: Array[Transform3D], azar: RandomNumberGenerator, x: int, y: int, desde: float, hasta: float) -> void:
	var p := Vector2(x + azar.randf(), y + azar.randf())
	var base := Basis(Vector3.UP, azar.randf() * TAU).scaled(Vector3.ONE * azar.randf_range(desde, hasta))
	if altura(p) > 0.12:
		lista.append(Transform3D(base, punto(p)))


## Dos surcos paralelos a lo largo del sendero.
func _huellas() -> void:
	var lista: Array[Transform3D] = []
	for i in mapa.sendero.size() - 1:
		var a := mapa.sendero[i]
		var largo := a.distance_to(mapa.sendero[i + 1])
		var dir := (mapa.sendero[i + 1] - a) / largo
		for n in int(largo / 0.3):
			var medio := a + dir * (n * 0.3 + 0.15)
			if not mapa.transitable(Mapa.celda_de(medio)):
				continue
			for s in [-0.13, 0.13]:
				lista.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), punto(medio + dir.orthogonal() * s, 0.008)))
	var tramo := BoxMesh.new()
	tramo.size = Vector3(0.065, 0.012, 0.33)
	var mm := _sembrar(tramo, lista, false)
	mm.material_override = Formas.material(Color("2e241a"))


func _sembrar(malla: Mesh, donde: Array[Transform3D], sombra: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = donde.size()
	for i in donde.size():
		mm.set_instance_transform(i, donde[i])
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = _material(PLANTA, {})
	if not sombra:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _casa(azar: RandomNumberGenerator, p: Vector2) -> void:
	if altura(p) < 0.15:
		return
	var casa := Modelos.instancia(self, Modelos.casa(azar.randi() % 3))
	casa.position = punto(p + Vector2(0.35, -0.35))
	casa.rotation.y = azar.randf_range(-0.35, 0.35) + (PI / 2 if azar.randf() < 0.3 else 0.0)
	casa.scale = Vector3.ONE * azar.randf_range(0.55, 0.65)
