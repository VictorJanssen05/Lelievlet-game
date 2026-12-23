extends SubViewport
## Proef: het kielzog uit matlab/eigengolf.m, voor de RIB vooraf uitgerekend met maak_kielzog.m (kielzog_rib.bin).
## eigengolf.m geldt voor een rechte koers en vaste vaart. Hier ligt het patroon langs het echte spoor van de boot: elk stuk
## spoor onthoudt richting en vaart van toen, dus het kielzog buigt mee en loopt door als de boot stopt.
## De uitkomst is een hoogtekaart (m) rond de boot, in dezelfde vorm als BoatWaves voor de watershader.

const VAKJES := 512
const MAAT := 64.0            # m
const PUNTEN := 110
const STAP := 0.6             # m tussen twee punten van het spoor; grover hapert zichtbaar in een bocht
const STIL := 0.8             # m/s
const OUD := 60.0             # m, zo ver achter de boot houdt het patroon op

var _mat := ShaderMaterial.new()
var _spoor: Array[Dictionary] = []      # nieuwste eerst: p, r, v, t, k (sterkte), begin (los van het vorige stuk)
var _v := 0.0
var _k := 0.0
var _r := Vector2.ZERO      # vaarrichting zonder het gewiebel van de golven
var _vaart := false


func _init() -> void:
	name = "KielzogViewport"
	size = Vector2i(VAKJES, VAKJES)
	disable_3d = true
	transparent_bg = true
	use_hdr_2d = true
	render_target_update_mode = UPDATE_ALWAYS
	var ruw := FileAccess.get_file_as_bytes("res://tools/golfproef/kielzog_rib.bin")
	var kop := ruw.slice(0, 32).to_float32_array()
	var beeld := Image.create_from_data(int(kop[0]), int(kop[1] * kop[2]), false, Image.FORMAT_RH, ruw.slice(32))
	_mat.shader = load("res://tools/golfproef/kielzog.gdshader")
	_mat.set_shader_parameter("u_tabel", ImageTexture.create_from_image(beeld))
	_mat.set_shader_parameter("u_n", Vector3(kop[0], kop[1], kop[2]))
	_mat.set_shader_parameter("u_schaal", Vector4(kop[3], kop[4], kop[5], log(kop[6])))
	var vlak := ColorRect.new()
	vlak.size = Vector2(size)
	vlak.material = _mat
	add_child(vlak)


func wis() -> void:
	_spoor.clear()
	_vaart = false
	_v = 0.0


## p, vel: plek en snelheid over het water. los: de boot is van het water. Terug: u_bw_dom voor de watershader.
func werk_bij(t: float, dt: float, p: Vector2, vel: Vector2, los: bool) -> Vector4:
	var snel := vel.length()
	_v = lerpf(_v, snel, 1.0 - exp(-dt / 0.5))
	_k = lerpf(_k, 0.0 if los else 1.0, 1.0 - exp(-dt / 0.15))
	var varend := snel > STIL and _v > STIL
	if varend:
		_r = (vel / snel if not _vaart else _r.lerp(vel / snel, 1.0 - exp(-dt / 0.2))).normalized()
		var r := _r
		if not _spoor.is_empty() and _spoor[0]["p"].distance_to(p) > 8.0:
			wis()
		if not _vaart or _spoor.is_empty() or _spoor[0]["p"].distance_to(p) >= STAP:
			_spoor.push_front({"p": p, "r": r, "v": _v, "t": t, "k": _k, "begin": not _vaart})
	_vaart = varend
	while not _spoor.is_empty() and (_spoor.size() > PUNTEN - 1 or (t - _spoor[-1]["t"]) * _spoor[-1]["v"] > OUD + 8.0):
		_spoor.pop_back()
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	if varend:
		a.append(Vector4(p.x, p.y, _r.x, _r.y))
		b.append(Vector4(_v, 0.0, _k, 0.0))
	for s in _spoor:
		a.append(Vector4(s["p"].x, s["p"].y, s["r"].x, s["r"].y))
		b.append(Vector4(s["v"], t - s["t"], s["k"], 1.0 if s["begin"] else 0.0))
	var n := a.size()
	a.resize(PUNTEN)
	b.resize(PUNTEN)
	var vak := MAAT / VAKJES
	var hoek := Vector2(snappedf(p.x, vak), snappedf(p.y, vak)) - Vector2.ONE * MAAT * 0.5
	var dom := Vector4(hoek.x, hoek.y, MAAT, vak)
	_mat.set_shader_parameter("u_dom", dom)
	_mat.set_shader_parameter("u_a", a)
	_mat.set_shader_parameter("u_b", b)
	_mat.set_shader_parameter("u_aantal", n)
	_mat.set_shader_parameter("u_varend", varend)
	return dom
