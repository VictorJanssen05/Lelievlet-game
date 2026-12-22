class_name KlusGeluid
extends Node
## Geluid bij het klussen, zelf gemaakt uit ruis: schuren (grover papier klinkt lager en harder), spons en kwast, en een
## tinkje als er iets af is.

const HZ := 22050

var _werk := AudioStreamPlayer.new()
var _ting := AudioStreamPlayer.new()
var _klank := {}
var _nu := ""


func _ready() -> void:
	add_child(_werk)
	add_child(_ting)
	_ting.stream = _wav(_tinkje(), false)
	_ting.volume_db = -9.0
	# [laagdoorlaat, hoogdoorlaat, slagen per s]
	for r: Array in [["p80", 0.55, 0.10, 6.0], ["p120", 0.65, 0.20, 6.0], ["p150", 0.75, 0.30, 6.0], ["p240", 0.85, 0.45, 6.0],
			["sop", 0.16, 0.03, 3.0], ["water", 0.20, 0.04, 3.0], ["verf", 0.10, 0.03, 2.0], ["brander", 0.32, 0.22, 11.0]]:
		_klank[r[0]] = _wav(_schraap(r[1], r[2], r[3]), true)
	_klank["hamer"] = _wav(_tik(), true)


static func _wav(m: PackedFloat32Array, herhaal: bool) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(m.size() * 2)
	for i in m.size():
		b.encode_s16(i * 2, int(clampf(m[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = HZ
	w.data = b
	if herhaal:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = m.size()
	return w


## Hamer op staal: per klap een korte, doffe klank (KlusHanden slaat 15 rad/s).
static func _tik() -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	uit.resize(int(HZ * TAU / 15.0))
	for i in uit.size():
		var t := float(i) / HZ
		uit[i] = 0.5 * exp(-t * 26.0) * (sin(TAU * 390.0 * t) + 0.6 * sin(TAU * 1130.0 * t) * exp(-t * 20.0) + 0.35 * sin(TAU * 2290.0 * t) * exp(-t * 45.0))
	return uit


static func _schraap(laag: float, hoog: float, slagen: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(laag * 1000.0)
	var n := HZ      # 1 s, hele slagen, dus zonder tik te herhalen
	var uit := PackedFloat32Array()
	uit.resize(n)
	var a := 0.0
	var c := 0.0
	var top := 0.001
	for i in n:
		a += laag * (rng.randf_range(-1.0, 1.0) - a)
		c += hoog * (a - c)
		var s := absf(sin(PI * slagen * i / n))
		uit[i] = (a - c) * s * sqrt(s)
		top = maxf(top, absf(uit[i]))
	for i in n:
		uit[i] *= 0.7 / top
	return uit


static func _tinkje() -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	uit.resize(int(HZ * 0.7))
	for i in uit.size():
		var t := float(i) / HZ
		uit[i] = 0.40 * sin(TAU * 1318.5 * t) * exp(-t * 7.0)
		if t > 0.10:
			uit[i] += 0.45 * sin(TAU * 1975.5 * t) * exp(-(t - 0.10) * 6.0) * minf(1.0, (t - 0.10) * 200.0)
	return uit


func werk(id: String, bezig: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var s := id if _klank.has(id) else KlusSpullen.soort(id)
	if id == "ammonia":
		s = "sop"
	if bezig and _klank.has(s):
		if _nu != s:
			_nu = s
			_werk.stream = _klank[s]
		if not _werk.playing:
			_werk.play(randf() * 0.5)
		_werk.volume_db = lerpf(_werk.volume_db, {"sop": -15.0, "water": -15.0, "verf": -19.0}.get(s, -13.0), 0.3)
	elif _werk.playing:
		_werk.volume_db -= 4.0
		if _werk.volume_db < -45.0:
			_werk.stop()


func ting(hoger := false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ting.pitch_scale = 1.26 if hoger else 1.0
	_ting.play()
