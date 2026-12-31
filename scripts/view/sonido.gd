## Efectos de sonido sintetizados al arrancar: no usan archivos ni material de terceros.
class_name Sonido
extends Node

const FRECUENCIA := 22050
const VOCES := 14
## Segundos mínimos entre dos sonidos iguales, para no saturar.
const PAUSA := {"fusil": 0.09, "ametralladora": 0.3, "explosion": 0.12, "canon": 0.2, "avion": 2.0, "humo": 0.3}

static var _muestras := {}
var activo := true
var _voces: Array[AudioStreamPlayer] = []
var _siguiente := 0
var _ultimo := {}
var _viento: AudioStreamPlayer
var _azar := RandomNumberGenerator.new()


func _ready() -> void:
	if _muestras.is_empty():
		_sintetizar()
	for i in VOCES:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voces.append(v)
	_viento = AudioStreamPlayer.new()
	_viento.stream = _muestras["viento"]
	_viento.volume_db = -20.0
	add_child(_viento)


func ambiente(si: bool) -> void:
	if si and activo:
		_viento.play()
	else:
		_viento.stop()


## `cercania` va de 0 (lejos) a 1 (en el centro de la vista).
func sonar(nombre: String, cercania: float) -> void:
	if not activo or cercania <= 0.02:
		return
	var ahora := Time.get_ticks_msec() / 1000.0
	if ahora - _ultimo.get(nombre, -10.0) < PAUSA[nombre]:
		return
	_ultimo[nombre] = ahora
	var v := _voces[_siguiente]
	_siguiente = (_siguiente + 1) % VOCES
	v.stream = _muestras[nombre]
	v.volume_db = linear_to_db(clampf(cercania, 0.05, 1.0))
	v.pitch_scale = _azar.randf_range(0.92, 1.08)
	v.play()


static func _wav(datos: PackedFloat32Array, bucle: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(datos.size() * 2)
	for i in datos.size():
		bytes.encode_s16(i * 2, int(clampf(datos[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = FRECUENCIA
	s.data = bytes
	if bucle:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = datos.size()
	return s


## Ruido filtrado con un golpe inicial y caída exponencial.
static func _golpe(azar: RandomNumberGenerator, segundos: float, suavizado: float, caida: float,
		tono: float = 0.0, volumen: float = 1.0) -> PackedFloat32Array:
	var n := int(segundos * FRECUENCIA)
	var d := PackedFloat32Array()
	d.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / FRECUENCIA
		y = lerpf(azar.randf_range(-1.0, 1.0), y, suavizado)
		var v := y * (1.0 + suavizado * 2.5)
		if tono > 0.0:
			v += sin(TAU * tono * t * (1.0 - t * 0.6)) * 0.6
		d[i] = v * exp(-t * caida) * volumen
	return d


static func _sintetizar() -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = 1982
	_muestras["fusil"] = _wav(_golpe(azar, 0.22, 0.25, 26.0, 130.0, 0.7))
	var rafaga := PackedFloat32Array()
	for i in 5:
		var tiro := _golpe(azar, 0.075, 0.2, 45.0, 120.0, 0.65)
		rafaga.append_array(tiro)
	_muestras["ametralladora"] = _wav(rafaga)
	_muestras["canon"] = _wav(_golpe(azar, 0.7, 0.86, 7.0, 75.0, 0.9))
	_muestras["explosion"] = _wav(_golpe(azar, 1.4, 0.93, 3.4, 48.0, 0.95))
	var soplido := _golpe(azar, 0.9, 0.6, 3.0, 0.0, 0.35)
	_muestras["humo"] = _wav(soplido)
	# Avión: ruido grave que crece y se aleja.
	var avion := _golpe(azar, 6.0, 0.9, 0.0, 0.0, 0.6)
	for i in avion.size():
		var f := float(i) / avion.size()
		avion[i] *= pow(sin(f * PI), 2.0) * (1.0 + 0.3 * sin(float(i) / FRECUENCIA * TAU * 90.0))
	_muestras["avion"] = _wav(avion)
	var viento := _golpe(azar, 6.0, 0.97, 0.0, 0.0, 0.5)
	for i in viento.size():
		var f := float(i) / viento.size()
		viento[i] *= 0.65 + 0.35 * sin(f * TAU * 2.0)
	# Se funden los extremos para que el bucle no haga clic.
	for i in 2000:
		viento[i] *= i / 2000.0
		viento[viento.size() - 1 - i] *= i / 2000.0
	_muestras["viento"] = _wav(viento, true)
