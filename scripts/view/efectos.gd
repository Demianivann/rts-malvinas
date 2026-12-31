## Fogonazos, trazantes, explosiones, humo, cráteres y pasadas de avión.
class_name Efectos
extends Node3D

var terreno: Terreno3D
static var _punto: Texture2D


static func _suave() -> Texture2D:
	if _punto == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				img.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) * 1.8, 0.0, 1.0)))
		_punto = ImageTexture.create_from_image(img)
	return _punto


func _temporal(n: Node3D, segundos: float) -> void:
	add_child(n)
	var t := n.create_tween()
	t.tween_interval(segundos)
	t.tween_callback(n.queue_free)


func _nube(pos: Vector3, cantidad: int, vida: float, color: Color, tam: float, vel: float,
		gravedad: float, brillo: bool = false, explosiva: float = 0.95, temporal: bool = true) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = explosiva
	p.amount = cantidad
	p.lifetime = vida
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * tam
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _suave()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	if brillo:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = m
	p.mesh = quad
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = vel * 0.35
	p.initial_velocity_max = vel
	p.gravity = Vector3(0.25 if gravedad >= 0.0 else 0.0, gravedad, 0.0)
	p.damping_min = vel * 0.5
	p.damping_max = vel
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var rampa := Gradient.new()
	rampa.set_color(0, color)
	rampa.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = rampa
	if temporal:
		_temporal(p, vida + 0.3)
	else:
		add_child(p)
	p.emitting = true
	return p


func explosion(p: Vector2, radio: float) -> void:
	var base := terreno.punto(p, 0.15)
	var luz := OmniLight3D.new()
	luz.position = base + Vector3(0, 0.6, 0)
	luz.light_color = Color("ffb05a")
	luz.light_energy = 4.0
	luz.omni_range = radio * 3.5
	_temporal(luz, 0.25)
	luz.create_tween().tween_property(luz, "light_energy", 0.0, 0.25)
	_nube(base, 14, 0.35, Color(1.0, 0.62, 0.22), radio * 0.55, radio * 3.0, 0.0, true)
	_nube(base, 30, 0.9, Color(0.16, 0.12, 0.07, 1.0), radio * 0.3, radio * 4.6, -6.0)
	_nube(base, 16, 2.4, Color(0.27, 0.25, 0.23, 0.7), radio * 0.75, radio * 0.9, 0.35)
	_crater(p, radio)


func _crater(p: Vector2, radio: float) -> void:
	if terreno.altura(p) < 0.1:
		_nube(Vector3(p.x, 0.1, p.y), 18, 0.9, Color(0.8, 0.87, 0.9, 0.85), 0.25, 3.0, -5.0)
		return
	var disco := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radio * 0.9
	disco.mesh = q
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _suave()
	m.albedo_color = Color(0.07, 0.055, 0.04, 0.9)
	m.render_priority = -1
	disco.material_override = m
	disco.position = terreno.punto(p, 0.04)
	_temporal(disco, 60.0)


## Cortina de humo que se mantiene mientras dure en la simulación.
func cortina(p: Vector2, segundos: float) -> void:
	var base := terreno.punto(p, 0.3)
	var humo := _nube(base, 34, 5.0, Color(0.78, 0.79, 0.77, 0.85), 1.5, 0.7, 0.12, false, 0.0, false)
	humo.one_shot = false
	humo.spread = 85.0
	humo.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	humo.emission_sphere_radius = 1.1
	humo.preprocess = 1.0
	var t := humo.create_tween()
	t.tween_interval(maxf(0.1, segundos - 4.0))
	t.tween_callback(func(): humo.emitting = false)
	t.tween_interval(5.0)
	t.tween_callback(humo.queue_free)


## Trazante que viaja del arma al blanco, con fogonazo y polvo.
func disparo(a: Vector2, b: Vector2) -> void:
	var desde := terreno.punto(a, 0.33)
	var hasta := terreno.punto(b, 0.22)
	if desde.distance_to(hasta) < 0.4:
		return
	var dir := (hasta - desde).normalized()
	_nube(desde + dir * 0.35, 4, 0.12, Color(1.0, 0.8, 0.4), 0.17, 0.5, 0.0, true)
	var bala := Node3D.new()
	var c := BoxMesh.new()
	c.size = Vector3(0.022, 0.022, 0.42)
	Formas.malla(bala, c, Vector3.ZERO, Color("ffd873"), true)
	bala.look_at_from_position(desde, hasta)
	_temporal(bala, 0.18)
	bala.create_tween().tween_property(bala, "position", hasta, 0.18)
	_nube(hasta, 3, 0.5, Color(0.45, 0.37, 0.24, 0.8), 0.14, 0.9, -1.0)


## Proyectil de tiro curvo que deja estela y explota al llegar.
func proyectil(a: Vector2, b: Vector2, radio: float) -> void:
	var desde := terreno.punto(a, 0.45)
	var hasta := terreno.punto(b, 0.1)
	_nube(desde, 8, 1.2, Color(0.75, 0.73, 0.68, 0.7), 0.35, 0.8, 0.3)
	var bala := Node3D.new()
	var estela := CPUParticles3D.new()
	estela.amount = 40
	estela.lifetime = 0.9
	estela.local_coords = false
	estela.gravity = Vector3(0.2, 0.15, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _suave()
	m.albedo_color = Color(0.82, 0.82, 0.8, 0.45)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = m
	estela.mesh = quad
	bala.add_child(estela)
	bala.position = desde
	_temporal(bala, 1.6)
	var alto := desde.distance_to(hasta) * 0.22
	var t := bala.create_tween()
	t.tween_method(func(f: float):
		bala.position = desde.lerp(hasta, f) + Vector3(0, sin(f * PI) * alto, 0), 0.0, 1.0, 0.55)
	t.tween_callback(func():
		estela.emitting = false
		explosion(b, radio))


func avion(p: Vector2, bando: int, segundos: float) -> void:
	var n := Modelos.instancia(self, Modelos.avion(bando))
	var frente := -1.0 if bando == Juego.DEFENSOR else 1.0
	var centro := terreno.punto(p, 4.5)
	n.position = centro - Vector3(0, 0, 32 * frente)
	n.rotation.y = 0.0 if frente < 0 else PI
	var t := n.create_tween()
	t.tween_property(n, "position", centro + Vector3(0, 0, 32 * frente), segundos * 2.0)
	t.tween_callback(n.queue_free)
