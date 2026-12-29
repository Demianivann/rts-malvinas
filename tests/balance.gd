## Diagnóstico de balance:  godot --headless --path . -s res://tests/balance.gd
extends SceneTree


func _init() -> void:
	var gana := {Juego.ATACANTE: 0, Juego.DEFENSOR: 0}
	for semilla in 12:
		var j := Juego.new(semilla)
		var ias := [IA.new(Juego.ATACANTE), IA.new(Juego.DEFENSOR)]
		while j.ganador < 0:
			for ia in ias:
				ia.paso(j, Juego.PASO)
			j.paso(Juego.PASO)
		gana[j.ganador] += 1
		print("semilla %d gana %s a los %d s" % [semilla, Datos.BANDOS[j.ganador].nombre, j.tiempo])
	print("atacante %d / defensa %d" % [gana[Juego.ATACANTE], gana[Juego.DEFENSOR]])
	quit()

