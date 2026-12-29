## Representación provisoria de una unidad: figuras simples, aro de bando y rótulo.
class_name Ficha3D
extends Node3D

const UNIFORMES := {
	Datos.Bando.ARGENTINA: Color("5a6140"), Datos.Bando.REINO_UNIDO: Color("6b5a3e"),
}

var cuerpo := Node3D.new()
var aro: MeshInstance3D
var rotulo := Label3D.new()


func armar(u: Unidad) -> void:
	add_child(cuerpo)
	var ropa: Color = UNIFORMES[u.bando]
	var metal := Color("2f3028")
	match u.tipo:
		"infanteria":
			for p in [Vector2(-0.3, -0.2), Vector2(0.0, -0.3), Vector2(0.3, -0.15), Vector2(-0.15, 0.15), Vector2(0.18, 0.22)]:
				_soldado(p, ropa)
		"ametralladora":
			for p in [Vector2(-0.25, 0.1), Vector2(0.25, 0.1)]:
				_soldado(p, ropa)
			Formas.caja(cuerpo, Vector3(0.07, 0.07, 0.5), Vector3(0, 0.18, -0.15), metal)
		"mortero":
			for p in [Vector2(-0.3, 0.1), Vector2(0.3, 0.1)]:
				_soldado(p, ropa)
			var tubo := Formas.cilindro(cuerpo, 0.07, 0.5, Vector3(0, 0.25, -0.05), metal)
			tubo.rotation.x = -0.6
		"artilleria", "antiaerea":
			for x in [-0.28, 0.28]:
				var rueda := Formas.cilindro(cuerpo, 0.18, 0.08, Vector3(x, 0.18, 0), metal)
				rueda.rotation.z = PI / 2
			var cano := Formas.cilindro(cuerpo, 0.06, 0.9, Vector3(0, 0.36, -0.3), ropa)
			cano.rotation.x = -PI / 2 + (0.2 if u.tipo == "artilleria" else 0.8)
			_soldado(Vector2(-0.45, 0.3), ropa)
			_soldado(Vector2(0.45, 0.3), ropa)
		"camion":
			Formas.caja(cuerpo, Vector3(0.5, 0.3, 0.42), Vector3(0, 0.36, -0.36), ropa)
			Formas.caja(cuerpo, Vector3(0.56, 0.38, 0.66), Vector3(0, 0.4, 0.22), Color("8a8266"))
			for x in [-0.3, 0.3]:
				for z in [-0.36, 0.36]:
					var rueda := Formas.cilindro(cuerpo, 0.13, 0.08, Vector3(x, 0.13, z), metal)
					rueda.rotation.z = PI / 2
	var toro := TorusMesh.new()
	toro.inner_radius = 0.55
	toro.outer_radius = 0.64
	toro.rings = 24
	toro.ring_segments = 3
	aro = Formas.malla(self, toro, Vector3(0, 0.08, 0), Datos.BANDOS[u.bando].color, true)
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.fixed_size = true
	rotulo.pixel_size = 0.0007
	rotulo.font_size = 24
	rotulo.outline_size = 8
	rotulo.no_depth_test = true
	rotulo.position.y = 1.0
	rotulo.modulate = Datos.BANDOS[u.bando].color.lightened(0.35)
	add_child(rotulo)


func _soldado(p: Vector2, ropa: Color) -> void:
	var torso := CapsuleMesh.new()
	torso.radius = 0.07
	torso.height = 0.32
	torso.radial_segments = 6
	torso.rings = 2
	Formas.malla(cuerpo, torso, Vector3(p.x, 0.17, p.y), ropa)
	var casco := SphereMesh.new()
	casco.radius = 0.062
	casco.height = 0.09
	casco.radial_segments = 6
	casco.rings = 3
	Formas.malla(cuerpo, casco, Vector3(p.x, 0.36, p.y), ropa.darkened(0.35))


func actualizar(u: Unidad, elegida: bool, propia: bool) -> void:
	aro.material_override = Formas.material(Color("f2e86d") if elegida else Datos.BANDOS[u.bando].color, true)
	aro.scale = Vector3.ONE * (1.15 if elegida else 1.0)
	var texto: String = u.ficha()["sigla"] + " " + "▮".repeat(ceili(4.0 * u.vida / u.ficha()["vida"]))
	if propia:
		if u.ficha()["municion"] > 0 and u.municion < u.ficha()["municion"] * 0.25:
			texto += "\nsin munición" if u.municion == 0 else "\npoca munición"
		if u.ficha()["combustible"] > 0 and u.combustible <= 0.0:
			texto += "\nsin combustible"
		if u.cavando >= 0.0:
			texto += "\ncavando"
	if u.suprimida():
		texto += "\nsuprimida"
	rotulo.text = texto
