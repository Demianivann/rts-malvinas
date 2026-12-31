## Pruebas sin pantalla:  godot --headless --path . -s res://tests/correr.gd
extends SceneTree

var fallas := 0


func _init() -> void:
	_mapa()
	_combate()
	_niebla()
	_aereo()
	_objetivos()
	_logistica()
	_humo()
	_partidas_completas()
	print("FALLAS: %d" % fallas)
	quit(1 if fallas else 0)


func _ok(cond: bool, que: String) -> void:
	print(("  ok    " if cond else "  FALLA ") + que)
	if not cond:
		fallas += 1


func _correr(j: Juego, segundos: float, ias: Array = []) -> void:
	for i in ceili(segundos / Juego.PASO):
		for ia in ias:
			ia.paso(j, Juego.PASO)
		j.paso(Juego.PASO)


func _mapa() -> void:
	var m := Mapa.new()
	var pradera: Vector2 = m.lugares["Pradera del Ganso"].centro
	_ok(m.transitable(Mapa.celda_de(pradera)) and m.transitable(Mapa.celda_de(m.lugares["Darwin"].centro)), "Darwin y Pradera del Ganso caen en tierra")
	_ok(not m.transitable(Vector2i(8, 36)) and not m.transitable(Vector2i(44, 66)), "hay agua a los dos lados del istmo")
	var c := m.camino(Vector2(30, 5), pradera)
	_ok(c.size() > 40 and c[-1].distance_to(pradera) < 1.5, "hay camino hasta Pradera del Ganso")
	var seco := true
	for p in c:
		seco = seco and m.transitable(Mapa.celda_de(p))
	_ok(seco, "el camino no cruza agua")
	_ok(m.transitable(m.cercana(Vector2i(2, 36))), "un toque en el mar va a la costa")


func _combate() -> void:
	var j := Juego.new(1, false)
	var a := j.crear("infanteria", Datos.Bando.ARGENTINA, Vector2(31, 20))
	var b := j.crear("infanteria", Datos.Bando.REINO_UNIDO, Vector2(31, 17))
	_correr(j, 5.0)
	_ok(a.vida < 160.0 and b.vida < 160.0, "dos secciones en alcance se disparan")
	j = Juego.new(1, false)
	a = j.crear("infanteria", Datos.Bando.ARGENTINA, Vector2(31, 26))
	b = j.crear("infanteria", Datos.Bando.REINO_UNIDO, Vector2(31, 8))
	j.ordenar_mover([b.id], Vector2(31, 14), false)
	_correr(j, 12.0)
	_ok(b.pos.distance_to(Vector2(31.5, 14.5)) < 0.5 and b.orden == Unidad.Orden.QUIETA, "una orden de mover llega a destino")


func _niebla() -> void:
	var j := Juego.new(1, false)
	j.crear("infanteria", Datos.Bando.ARGENTINA, Vector2(26, 61))
	var b := j.crear("infanteria", Datos.Bando.REINO_UNIDO, Vector2(31, 8))
	j.actualizar_vision()
	_ok(not j.se_ve(Datos.Bando.ARGENTINA, b), "el enemigo lejano no se ve")
	_ok(j.se_ve(Datos.Bando.REINO_UNIDO, b), "las tropas propias siempre se ven")


func _aereo() -> void:
	var j := Juego.new(1, false)
	var b := j.crear("infanteria", Datos.Bando.REINO_UNIDO, Vector2(31, 20))
	j.crear("infanteria", Datos.Bando.ARGENTINA, Vector2(26, 61))
	_ok(not j.pedir_aereo(Datos.Bando.ARGENTINA, b.pos), "el avión no está al empezar")
	j.aereo_listo[Datos.Bando.ARGENTINA] = 0.0
	_ok(j.pedir_aereo(Datos.Bando.ARGENTINA, b.pos), "se puede pedir cuando está listo")
	_correr(j, Juego.DEMORA_AEREA + 0.2)
	_ok(b.vida < 160.0, "las bombas hacen daño")
	_ok(not j.pedir_aereo(Datos.Bando.ARGENTINA, b.pos), "después hay que esperar")


func _objetivos() -> void:
	var j := Juego.new(1, false)
	j.crear("infanteria", Juego.DEFENSOR, Vector2(31, 4))
	j.crear("infanteria", Juego.ATACANTE, Vector2(26, 62))
	_correr(j, Juego.TOMA_NECESARIA + 1.0)
	_ok(j.ganador == Juego.ATACANTE, "tomar Pradera del Ganso gana la partida")
	j = Juego.new(1, false)
	j.crear("infanteria", Juego.DEFENSOR, Vector2(26, 62))
	j.crear("infanteria", Juego.ATACANTE, Vector2(31, 2))
	j.tiempo = Juego.DURACION - 0.1
	_correr(j, 1.0)
	_ok(j.ganador == Juego.DEFENSOR, "resistir hasta el final gana la defensa")


func _logistica() -> void:
	var arg := Datos.Bando.ARGENTINA
	var j := Juego.new(1, false)
	j.crear("infanteria", Datos.Bando.REINO_UNIDO, Vector2(31, 4))
	var u := j.crear("infanteria", arg, j.depositos[arg].pos)
	u.municion = 0
	var antes: float = j.depositos[arg].suministros
	_correr(j, 20.0)
	_ok(u.municion > 0 and j.depositos[arg].suministros < antes, "el depósito repone munición y descuenta suministros")
	u = j.crear("infanteria", arg, Vector2(31, 26))
	u.municion = 0
	var c := j.crear("camion", arg, Vector2(31, 27))
	_correr(j, 20.0)
	_ok(u.municion > 0 and c.carga < Juego.CARGA_CAMION, "el camión abastece en el frente")
	c.combustible = 0.0
	var donde := c.pos
	j.ordenar_mover([c.id], Vector2(31, 20), false)
	_correr(j, 5.0)
	_ok(c.pos == donde and c.viva(), "sin combustible no se mueve, pero no desaparece")
	_ok(j.ordenar_cavar([u.id]) == 1, "se puede ordenar cavar")
	_correr(j, Juego.TIEMPO_CAVAR + 1.0)
	_ok(j.posicion_en(u.pos), "la posición queda construida")
	var vida := u.vida
	j.explosion(u.pos, 1.0, 40.0, 0.0)
	_ok(is_equal_approx(vida - u.vida, 40.0 * (1.0 - Juego.COBERTURA_POSICION)), "la posición reduce el daño")
	var n := j.de_bando(arg).size()
	_ok(j.pedir_refuerzo(arg) != null and j.de_bando(arg).size() == n + 1, "se pueden pedir refuerzos")


func _humo() -> void:
	var j := Juego.new(1, false)
	var a := j.crear("infanteria", Datos.Bando.ARGENTINA, Vector2(31, 20))
	var b := j.crear("infanteria", Datos.Bando.REINO_UNIDO, Vector2(31, 16))
	_ok(j.lanzar_humo([a.id], Vector2(31.5, 18.5)) == a and a.humos == 1, "se lanza humo y se gasta una granada")
	_correr(j, 6.0)
	_ok(a.vida == 160.0 and b.vida == 160.0, "a través del humo no se disparan")
	_correr(j, Juego.DURACION_HUMO)
	_ok(j.humos.is_empty() and b.vida < 160.0, "cuando se disipa vuelven a dispararse")
	_ok(j.lanzar_humo([a.id], Vector2(31, 40)) == null, "no llega más allá de su alcance")


func _partidas_completas() -> void:
	var gana := {Juego.ATACANTE: 0, Juego.DEFENSOR: 0}
	var todas_terminan := true
	var duraciones := []
	for semilla in 10:
		var j := Juego.new(semilla)
		var ias := [IA.new(Juego.ATACANTE), IA.new(Juego.DEFENSOR)]
		_correr(j, Juego.DURACION + 1.0, ias)
		todas_terminan = todas_terminan and j.ganador >= 0 and j.tiempo > 60.0
		duraciones.append(int(j.tiempo))
		if j.ganador >= 0:
			gana[j.ganador] += 1
	_ok(todas_terminan, "10 partidas máquina contra máquina terminan")
	print("    victorias atacante %d, defensa %d; duración (s) %s" % [gana[Juego.ATACANTE], gana[Juego.DEFENSOR], duraciones])
