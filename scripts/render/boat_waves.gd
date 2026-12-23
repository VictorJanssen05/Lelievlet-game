class_name BoatWaves
extends Node
## De golven achter de boten, zoals ze GETEKEND worden: een hoogtekaart (m) rond de camera, op de videokaart uitgerekend
## (shaders/kielzog.gdshader). Achter elke boot ligt het patroon dat bij zijn vaart hoort, langs de baan die hij echt voer.
## Slot 0 is de boot van de speler, de rest zijn de dichtstbijzijnde andere boten. Wat boten van elkaars golven voelen rekent
## GolfSporen uit, met dezelfde som (Kielzog) op de vaste klok, dus beeldinstellingen veranderen niets aan de natuurkunde.

const SLOTS := 4
const PUNTEN := 100             # per boot, ook in de shader
const STAP := 0.6               # m tussen twee punten van de baan; grover hapert zichtbaar in een bocht
const SPRONG := 8.0             # m in één beeld: de boot is verplaatst
const TEXEL := 0.145            # m

var on := false
var n_grid := 384
var size_m := 56.0
var origin := Vector2.ZERO
var draw_others := true
var tempo := 0.0                 # s tussen twee keer tekenen van het golfveld (0 = elke frame)
var _t_veld := -1.0
var _t := -1.0

var _vp: SubViewport
var _mat: ShaderMaterial
var _slots: Array = [null, null, null, null]      # Slot of null


class Slot extends RefCounted:
	var id := ""
	var soort := "vlet"
	var stap := STAP
	var p := Vector2.ZERO
	var r := Vector2.RIGHT      # vaarrichting en vaart zonder het gewiebel van de golven
	var v := 0.0
	var k := 1.0
	var punten: Array[Vector4] = []      # nieuwste eerst: plek, richting
	var rest: Array[Vector3] = []        # vaart, tijd, sterkte

	## Alsof hij al een tijd zo voer, anders moet het kielzog eerst nog groeien.
	func begin(plek: Vector2, vaart: Vector2, sterkte: float, t: float) -> void:
		p = plek
		v = vaart.length()
		k = sterkte
		if v > 0.05:
			r = vaart / v
		punten.clear()
		rest.clear()
		for i in PUNTEN - 1 if v > 0.3 else 1:
			punten.append(Vector4(p.x - r.x * stap * i, p.y - r.y * stap * i, r.x, r.y))
			rest.append(Vector3(v, t - stap * i / maxf(v, 0.3), k))

	func volg(plek: Vector2, vaart: Vector2, sterkte: float, t: float, dt: float) -> void:
		p = plek
		var snel := vaart.length()
		v = lerpf(v, snel, 1.0 - exp(-dt / 0.5))
		k = lerpf(k, sterkte, 1.0 - exp(-dt / 0.15))
		if snel > 0.3:
			r = r.lerp(vaart / snel, 1.0 - exp(-dt / 0.2)).normalized() if r.dot(vaart) > 0.0 else vaart / snel
		if Vector2(punten[0].x, punten[0].y).distance_to(p) >= stap:
			punten.push_front(Vector4(p.x, p.y, r.x, r.y))
			rest.push_front(Vector3(v, t, k))
			if punten.size() > PUNTEN - 1:
				punten.pop_back()
				rest.pop_back()

	func baan(t: float) -> Kielzog.Baan:
		var b := Kielzog.Baan.new()
		b.soort = soort
		b.punt(p, r, v, 0.0, k)
		for i in punten.size():
			b.punt(Vector2(punten[i].x, punten[i].y), Vector2(punten[i].z, punten[i].w), rest[i].x, t - rest[i].y, rest[i].z)
		return b


## n: fijnheid uit de beeldinstellingen (0 = niet tekenen); hoe hoger, hoe groter het stuk water met echte golven.
func setup(n: int, others: bool = true) -> void:
	draw_others = others
	n_grid = maxi(n, 0) * 2
	size_m = TEXEL * maxf(n_grid, 1)
	if n_grid > 0:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/kielzog.gdshader")
		_mat.set_shader_parameter("u_tabel", Kielzog.textuur())
		_mat.set_shader_parameter("u_rooster", Kielzog.rooster())
		_vp = SubViewport.new()
		_vp.name = "BootgolvenViewport"
		_vp.size = Vector2i(n_grid, n_grid)
		_vp.disable_3d = true
		_vp.transparent_bg = true
		_vp.use_hdr_2d = true
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_vp)
		var rect := ColorRect.new()
		rect.size = Vector2(_vp.size)
		rect.material = _mat
		_vp.add_child(rect)
	else:
		Kielzog.laad()
	on = true


func texture() -> Texture2D:
	return _vp.get_texture() if on and _vp != null else null


## Domain as the water shaders want it: origin x, origin z, size, texel.
func domain() -> Vector4:
	return Vector4(origin.x, origin.y, size_m, size_m / float(maxi(n_grid, 1)))


## Vergeet alle banen (na een reset of een sprong).
func clear() -> void:
	_slots.fill(null)
	_t = -1.0
	_t_veld = -1.0


func has_track(id: String) -> bool:
	return draw_others and _slots.any(func(s: Slot) -> bool: return s != null and s.id == id)


## boats: [{id, p: Vector2, vel: Vector2, soort (zie Kielzog, standaard "vlet"), sterk (0 = los van het water)}], de speler
## eerst (id "self"). Wat niet in de slots past valt af, dus geef de dichtstbijzijnde. Eén keer per beeld, na het verplaatsen.
func update(t: float, center: Vector2, boats: Array) -> void:
	if not on:
		return
	var terug := _t < 0.0 or t < _t
	var dt := 0.0 if terug else t - _t
	_t = t
	for i in SLOTS:
		if _slots[i] != null and not boats.any(func(b: Dictionary) -> bool: return str(b["id"]) == _slots[i].id):
			_slots[i] = null
	for b: Dictionary in boats:
		var id := str(b["id"])
		var i := _slots.find_custom(func(s: Slot) -> bool: return s != null and s.id == id)
		var s: Slot = _slots[i] if i >= 0 else null
		var nieuw := terug or s == null
		if s == null:
			i = 0 if id == "self" else _slots.find(null, 1)
			if i < 0:
				continue
			s = Slot.new()
			s.id = id
			_slots[i] = s
		var soort := str(b.get("soort", "vlet"))
		if nieuw or soort != s.soort or s.p.distance_to(b["p"]) > SPRONG:
			s.soort = soort
			s.begin(b["p"], b["vel"], float(b.get("sterk", 1.0)), t)
		else:
			s.volg(b["p"], b["vel"], float(b.get("sterk", 1.0)), t, dt)

	# 30 keer per seconde is genoeg voor golven van een paar m/s. Ertussen ligt het veld stil in de wereld.
	var teken := tempo <= 0.0 or _t_veld < 0.0 or t < _t_veld or t - _t_veld >= tempo - 0.002
	if tempo > 0.0 and _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if teken else SubViewport.UPDATE_DISABLED
	if not teken:
		return
	_t_veld = t
	var texel := size_m / float(maxi(n_grid, 1))
	origin = Vector2(snappedf(center.x, texel), snappedf(center.y, texel)) - Vector2(size_m, size_m) * 0.5
	if _mat != null:
		_naar_shader(t)


func _naar_shader(t: float) -> void:
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var boot := PackedVector4Array()
	var rond := PackedVector4Array()
	a.resize(SLOTS * PUNTEN); b.resize(SLOTS * PUNTEN)
	boot.resize(SLOTS); rond.resize(SLOTS)
	for i in SLOTS:
		var s: Slot = _slots[i]
		if s == null or (i > 0 and not draw_others):
			continue
		var baan := s.baan(t)
		var vak := Rect2(baan.p[0], Vector2.ZERO)
		for j in baan.p.size():
			a[i * PUNTEN + j] = Vector4(baan.p[j].x, baan.p[j].y, baan.r[j].x, baan.r[j].y)
			b[i * PUNTEN + j] = Vector4(baan.v[j], baan.oud[j], baan.k[j], 0.0)
			vak = vak.expand(baan.p[j])
		var m := Kielzog.maat(s.soort)
		boot[i] = Vector4(baan.p.size(), m.x, m.y, m.z)
		var c := vak.get_center()
		rond[i] = Vector4(c.x, c.y, vak.size.length() * 0.5 + Kielzog.RAND_Y.y, 0.0)
	_mat.set_shader_parameter("u_dom", Vector4(origin.x, origin.y, size_m, 0.0))
	_mat.set_shader_parameter("u_a", a)
	_mat.set_shader_parameter("u_b", b)
	_mat.set_shader_parameter("u_boot", boot)
	_mat.set_shader_parameter("u_rond", rond)


## Dezelfde som op de processor, voor één punt (tests).
func height_at(p: Vector2, t: float) -> float:
	var h := 0.0
	for s: Slot in _slots:
		if s != null:
			var b := s.baan(t)
			h += Kielzog.hoogte(b, Kielzog.stukken(b, p, 0.0), p)
	return h
