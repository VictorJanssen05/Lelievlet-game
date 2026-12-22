class_name HavenKlank
extends AudioStreamPlayer
## Rust aan de steiger: kabbelend water tegen de romp, een beetje wind en af en toe een vogel. Eén keer uitgerekend op een
## andere kern (geen geluidsbestanden) en daarna een lus.

const HZ := 22050
const DUUR := 14.0

var _taak := -1
var _data := PackedByteArray()


func _ready() -> void:
	Voorkeuren.luister(_volume)
	_taak = WorkerThreadPool.add_task(func() -> void: _data = maak())


func _volume() -> void:
	volume_db = -7.0 + linear_to_db(maxf(float(Voorkeuren.wil("vol_natuur")), 0.001))


func _process(_dt: float) -> void:
	if _taak < 0 or not WorkerThreadPool.is_task_completed(_taak):
		return
	WorkerThreadPool.wait_for_task_completion(_taak)
	_taak = -1
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = HZ
	w.data = _data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = _data.size() / 2
	stream = w
	play()


func _exit_tree() -> void:
	if _taak >= 0:
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1


static func maak() -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = 18
	var n := int(HZ * DUUR)
	var s := PackedFloat32Array()
	s.resize(n)
	var bruin := 0.0
	var laag := 0.0
	var hoog := 0.0
	for i in n:
		var t := float(i) / HZ
		bruin = (bruin + 0.02 * rng.randf_range(-1.0, 1.0)) / 1.02
		laag += 0.06 * (bruin - laag)
		hoog += 0.25 * (bruin - hoog)
		var f := t / DUUR * TAU      # alles past een heel aantal keer in de lus
		var klots := pow(maxf(0.0, sin(f * 9.0) * 0.6 + sin(f * 14.0 + 1.3) * 0.4), 3.0)
		s[i] = laag * (0.5 + 0.2 * sin(f * 2.0)) + (hoog - laag) * (0.25 + 2.6 * klots)
	for v in 4:      # vogels: korte fluitjes die omhoog en omlaag buigen
		var t0 := 1.2 + v * 3.3
		for k in 3 + v % 3:
			var toon := rng.randf_range(2300.0, 3400.0)
			var lang := rng.randf_range(0.07, 0.16)
			var fase := 0.0
			for i in int(lang * HZ):
				var q := float(i) / (lang * HZ)
				fase += TAU * toon * (1.0 + 0.16 * sin(q * PI) - 0.1 * q) / HZ
				var j := int(t0 * HZ) + i
				if j < n:
					s[j] += sin(fase) * sin(q * PI) * 0.035
			t0 += lang + rng.randf_range(0.04, 0.13)
	var naad := int(0.4 * HZ)      # begin en eind in elkaar laten overlopen
	for i in naad:
		var q := float(i) / naad
		s[i] = s[i] * q + s[n - naad + i] * (1.0 - q)
	var b := PackedByteArray()
	b.resize((n - naad) * 2)
	for i in n - naad:
		b.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32000.0))
	return b
