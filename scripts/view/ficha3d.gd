## Representación de una unidad: soldados, arma, aro de bando y rótulo.
class_name Ficha3D
extends Node3D

const FORMACION := {
	"infanteria": [Vector2(-0.34, -0.14), Vector2(0.02, -0.34), Vector2(0.36, -0.1), Vector2(-0.16, 0.2), Vector2(0.22, 0.26)],
	"ametralladora": [Vector2(-0.2, 0.08), Vector2(0.22, 0.12)],
	"mortero": [Vector2(-0.3, 0.1), Vector2(0.3, 0.02)],
	"artilleria": [Vector2(-0.44, 0.22), Vector2(0.44, 0.18), Vector2(0.14, 0.55)],
	"antiaerea": [Vector2(-0.42, 0.2), Vector2(0.42, 0.2)],
	"camion": [],
}

var cuerpo := Node3D.new()
var aro: MeshInstance3D
var rotulo := Label3D.new()
var _soldados: Array[MeshInstance3D] = []
var _fase := 0.0
var _bando := 0
var _andando := 0.0


func armar(u: Unidad) -> void:
	_bando = u.bando
	add_child(cuerpo)
	for p in FORMACION[u.tipo]:
		var s := Modelos.instancia(cuerpo, Modelos.soldado(u.bando, 0))
		s.position = Vector3(p.x, 0, p.y)
		s.scale = Vector3.ONE * 0.9
		_soldados.append(s)
	if u.tipo != "infanteria":
		Modelos.instancia(cuerpo, Modelos.arma(u.tipo, u.bando))
	var toro := TorusMesh.new()
	toro.inner_radius = 0.6
	toro.outer_radius = 0.645
	toro.rings = 28
	toro.ring_segments = 3
	aro = Formas.malla(self, toro, Vector3(0, 0.05, 0), Datos.BANDOS[u.bando].color, true)
	aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.fixed_size = true
	rotulo.pixel_size = 0.0007
	rotulo.font_size = 19
	rotulo.outline_size = 7
	rotulo.no_depth_test = true
	rotulo.position.y = 1.05
	rotulo.modulate = Datos.BANDOS[u.bando].color.lightened(0.45)
	add_child(rotulo)
	cuerpo.rotation.y = PI if u.bando == Juego.ATACANTE else 0.0


func mirar(dir: Vector2) -> void:
	if dir.length() > 0.001:
		cuerpo.rotation.y = atan2(-dir.x, -dir.y)


## Anima la marcha y elige la postura.
func animar(delta: float, avanzo: bool, a_cubierto: bool) -> void:
	_andando = 0.2 if avanzo else _andando - delta
	_fase += delta * 7.0
	for i in _soldados.size():
		var pose := 3 if a_cubierto else 0
		if _andando > 0.0:
			pose = 1 + (int(_fase + i * 0.6) % 2)
		_soldados[i].mesh = Modelos.soldado(_bando, pose)


func actualizar(u: Unidad, elegida: bool, propia: bool) -> void:
	aro.material_override = Formas.material(Color("f6e85a") if elegida else Color(Datos.BANDOS[u.bando].color, 0.65), true)
	aro.visible = elegida or u.vida > 0.0
	var fraccion: float = u.vida / u.ficha()["vida"]
	var quedan := ceili(_soldados.size() * fraccion)
	for i in _soldados.size():
		_soldados[i].visible = i < quedan
	var barras := ceili(5.0 * fraccion)
	var texto: String = u.ficha()["sigla"] + " " + "▪".repeat(barras)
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
