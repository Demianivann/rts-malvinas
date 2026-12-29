## Cámara RTS en perspectiva elevada: paneo y zoom, sin rotación por ahora.
class_name CamaraRTS
extends Camera3D

const INCLINACION := deg_to_rad(52.0)
const DIST_MIN := 9.0
const DIST_MAX := 55.0

var foco := Vector2(24, 36)
var distancia := 24.0
var terreno: Terreno3D


func _ready() -> void:
	fov = 40.0
	far = 250.0
	aplicar()


func aplicar() -> void:
	foco = foco.clamp(Vector2(2, 2), Vector2(Mapa.ANCHO - 2, Mapa.ALTO - 2))
	distancia = clampf(distancia, DIST_MIN, DIST_MAX)
	var centro := Vector3(foco.x, 0.5, foco.y)
	position = centro + Vector3(0, sin(INCLINACION), cos(INCLINACION)) * distancia
	rotation = Vector3(-INCLINACION, 0, 0)


func zoom(factor: float) -> void:
	distancia *= factor
	aplicar()


## Punto del mapa bajo un punto de la pantalla.
func en_mapa(pantalla: Vector2) -> Vector2:
	var origen := project_ray_origin(pantalla)
	var dir := project_ray_normal(pantalla)
	var alto := 0.5
	var p := origen
	for i in 3:
		p = origen + dir * ((alto - origen.y) / dir.y)
		alto = maxf(0.0, terreno.altura(Vector2(p.x, p.z)))
	return Vector2(p.x, p.z)


## Arrastra el mapa para que el punto bajo el dedo lo siga.
func arrastrar(desde: Vector2, hasta: Vector2) -> void:
	foco += en_mapa(desde) - en_mapa(hasta)
	aplicar()
