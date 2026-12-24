class_name Schroefwater
extends Node
## Het woelige witte water achter een draaiende schroef. Elke 0,12 s laat elke schroef een pakketje water achter op zijn
## plek, met de snelheid die de schroef eraan gaf. Een klein beeld van bovenaf (shaders/schroefwater_kaart.gdshader) tekent
## daar per boot een vloeiend lint van; het water leest dat beeld (shaders/schroefwater.gdshaderinc).
##
## De straal volgt uit de stuwkracht (impulstheorie). Daarom spuit een stilliggende boot met vol gas het water ver naar
## achteren, slaat achteruit het schuim langs de romp naar voren, en blijft het bij varen als een spoor liggen.
## Alleen beeld: de boten voelen er niets van.

const BOTEN := 8                 # rijen in de shader
const N := 128                   # pakketjes per boot, ook in de shader
const ELKE := 0.12               # s
const DUUR := 15.0               # s, daarna is er niets meer van te zien
const DEEL := 3                  # stukjes lint tussen twee pakketjes
const SPRONG := 12.0             # m in één beeldje: de boot is verplaatst, niet gevaren
const LEEG := Color(0.0, 0.0, -1e6, 0.0)
const RHO := 1000.0

## Per soort: d = schroefmaat (m), half = halve breedte van het spoor bij de schroef (m), romp = halve
## breedte van de boot (m), vol = stuwkracht bij vol gas stil (N),
## wit = hoe wit het wordt (een grote, trage schroef diep onder water slaat minder lucht in dan een buitenboordmotor),
## bubbel = s tot het schuim grotendeels weg is, boven = s tot de bellen bovenkomen.
const SOORT := {
	"rib": {"d": 0.28, "half": 0.30, "romp": 0.7, "vol": 1350.0, "wit": 1.0, "bubbel": 5.0, "boven": 0.08},
	"baldur": {"d": 0.28, "half": 0.38, "romp": 0.75, "vol": 1350.0, "wit": 1.0, "bubbel": 5.0, "boven": 0.08},
	"whaly": {"d": 0.23, "half": 0.32, "romp": 0.8, "vol": 900.0, "wit": 1.0, "bubbel": 5.0, "boven": 0.08},
	"animal": {"d": 0.28, "half": 0.36, "romp": 0.72, "vol": 1350.0, "wit": 1.0, "bubbel": 5.0, "boven": 0.08},
	"thor": {"d": 0.507, "half": 0.42, "romp": 1.15, "vol": 4600.0, "wit": 0.85, "bubbel": 5.5, "boven": 0.35},
	"avontuur": {"d": 0.75, "half": 0.60, "romp": 2.0, "vol": 6400.0, "wit": 0.75, "bubbel": 6.0, "boven": 0.7},
	"vlet": {"d": 0.3, "half": 0.50, "romp": 0.0, "vol": 1.0, "wit": 0.0, "bubbel": 5.0, "boven": 0.1},      # geen schroef: alleen glad water
}

var bronnen: Array = []          # van dit beeldje; WaterSystem maakt hem na gebruik leeg
var aan := false                 # staat er iets op de kaart?
var hoek := Vector2.ZERO
var beeldpunten := 1024
var groot := 160.0               # m, zijde van de kaart

var _klok := 0.0
var _plek := {}                  # id -> rij
var _kop := PackedInt32Array()
var _sinds := PackedFloat32Array()
var _laatst := PackedFloat32Array()      # klok waarop deze rij voor het laatst iets deed
var _vorig := PackedVector2Array()
var _meters := PackedFloat32Array()
var _maat := PackedVector4Array()
var _romp := PackedFloat32Array()
var _sterk := PackedVector2Array()       # wit en glad, gedempt: een golf onder de schroef geeft geen gat in het spoor
var _img: Image
var _tex: ImageTexture
var _ring: Array[PackedColorArray] = []  # per rij: 2 x N, nieuwste op _kop
var _vp: SubViewport
var _mat: ShaderMaterial


func _init() -> void:
	name = "Schroefwater"
	_kop.resize(BOTEN)
	_sinds.resize(BOTEN)
	_laatst.resize(BOTEN)
	_vorig.resize(BOTEN)
	_meters.resize(BOTEN)
	_maat.resize(BOTEN)
	_sterk.resize(BOTEN)
	_romp.resize(BOTEN)
	_img = Image.create(N, BOTEN * 2, false, Image.FORMAT_RGBAF)
	for b in BOTEN:
		var leeg := PackedColorArray()
		leeg.resize(N * 2)
		_ring.append(leeg)
		_maak_leeg(b)
	_tex = ImageTexture.create_from_image(_img)


func setup(punten: int) -> void:
	if _vp != null:
		_vp.queue_free()
	beeldpunten = punten
	_vp = SubViewport.new()
	_vp.name = "SchroefwaterKaart"
	_vp.size = Vector2i(punten, punten)
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var wit := ColorRect.new()
	wit.size = Vector2(punten, punten)
	_vp.add_child(wit)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/schroefwater_kaart.gdshader")
	_mat.set_shader_parameter("u_spoor", _tex)
	_mat.set_shader_parameter("u_duur", DUUR)
	var lint := MeshInstance2D.new()
	lint.mesh = _lint()
	lint.material = _mat
	_vp.add_child(lint)


func texture() -> Texture2D:
	return _vp.get_texture() if _vp != null else null


## Zoals de watershader hem wil: hoek x, hoek z, grootte, m per beeldpunt.
func domein() -> Vector4:
	return Vector4(hoek.x, hoek.y, groot, groot / beeldpunten)


func wis() -> void:
	_plek.clear()
	for b in BOTEN:
		_maak_leeg(b)
	aan = false


## De bron voor één schroef. p = waar hij zit, kracht = N (+ = de boot vooruit), richting = waar de stuwkracht de boot heen duwt.
static func bron(id: String, soort: String, p: Vector3, kracht: float, richting: Vector3, vaart: float, lucht := 0.0) -> Dictionary:
	var s: Dictionary = SOORT[soort]
	var d: float = s["d"]
	var k := absf(kracht)
	var u := maxf(vaart, 0.0) if kracht >= 0.0 else 0.0      # achteruit slaan met vaart erin: de schroef werkt in zijn eigen water
	var v0 := sqrt(u * u + 2.0 * k / (RHO * PI * 0.25 * d * d)) - u
	var r := Vector2(richting.x, richting.z).normalized() * -signf(kracht)
	var deel := sqrt(clampf(k / float(s["vol"]), 0.0, 1.0))
	# bij vaart neemt de stuwkracht af maar draait de schroef even hard: het vermogen telt mee
	deel = maxf(deel, sqrt(clampf(k * absf(vaart) / (float(s["vol"]) * 6.0), 0.0, 1.0)))
	return {"id": id, "soort": soort, "p": Vector2(p.x, p.z), "straal": r * v0,
		"wit": clampf(deel * float(s["wit"]) * (1.0 + 0.3 * lucht), 0.0, 1.0), "glad": deel, "terug": kracht < 0.0}


## Eén keer per beeldje, nadat de boten op hun plek staan. kijk = horizontale kijkrichting van de camera (lengte 0 tot 1):
## de kaart schuift daarheen, want achter de camera ziet niemand hem.
func update(dt: float, midden: Vector2, kijk := Vector2.ZERO) -> void:
	midden += kijk * groot * 0.33
	_klok += dt
	var bezig := false
	for q: Dictionary in bronnen:
		var actief: bool = float(q["wit"]) > 0.02 or float(q["glad"]) > 0.02
		var b := _rij(str(q["id"]), actief)
		if b < 0:
			continue
		_schrijf(b, q, dt, actief)
	for id: String in _plek.keys():
		var b: int = _plek[id]
		if _klok - _laatst[b] > DUUR:
			_plek.erase(id)
			_maak_leeg(b)
		else:
			bezig = true
	aan = bezig
	if _vp == null:
		return
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if bezig else SubViewport.UPDATE_DISABLED
	if not bezig:
		return
	for b: int in _plek.values():
		var kop := _kop[b]
		for i in N:
			var j := (kop + i) % N
			_img.set_pixel(i, b * 2, _ring[b][j])
			_img.set_pixel(i, b * 2 + 1, _ring[b][N + j])
	_tex.update(_img)
	var punt := groot / beeldpunten
	hoek = Vector2(snappedf(midden.x, punt), snappedf(midden.y, punt)) - Vector2(groot, groot) * 0.5
	_mat.set_shader_parameter("u_dom", Vector4(hoek.x, hoek.y, groot, beeldpunten))
	_mat.set_shader_parameter("u_nu", _klok)
	_mat.set_shader_parameter("u_boot", _maat)
	_mat.set_shader_parameter("u_romp", _romp)


## Het nieuwste pakketje is de schroef zelf en beweegt mee; elke ELKE s blijft er een liggen.
func _schrijf(b: int, q: Dictionary, dt: float, actief: bool) -> void:
	var p: Vector2 = q["p"]
	var stap := p.distance_to(_vorig[b])
	if stap > SPRONG:
		_maak_leeg(b)
		stap = 0.0
	_vorig[b] = p
	var straal: Vector2 = q["straal"]
	_meters[b] += stap + straal.length() * dt * 0.5
	_sinds[b] += dt
	if _sinds[b] >= ELKE:
		_sinds[b] = fmod(_sinds[b], ELKE)
		_kop[b] = posmod(_kop[b] - 1, N)
	if actief:
		_laatst[b] = _klok
	var s: Dictionary = SOORT[q["soort"]]
	_maat[b] = Vector4(s["d"], s["half"], s["bubbel"], s["boven"])
	_sterk[b] = _sterk[b].lerp(Vector2(q["wit"], q["glad"]), 1.0 - exp(-dt / 0.25))
	_romp[b] = s["romp"]
	_ring[b][_kop[b]] = Color(p.x, p.y, _klok, _sterk[b].x)
	_ring[b][N + _kop[b]] = Color(straal.x, straal.y, _meters[b], _sterk[b].y + (2.0 if q.get("terug", false) else 0.0))


func _rij(id: String, actief: bool) -> int:
	if _plek.has(id):
		return _plek[id]
	if not actief:
		return -1
	for b in BOTEN:
		if not _plek.values().has(b):
			_plek[id] = b
			_maak_leeg(b)
			_vorig[b] = Vector2(INF, INF)
			return b
	return -1


func _maak_leeg(b: int) -> void:
	_ring[b].fill(LEEG)
	_kop[b] = 0
	_sinds[b] = 0.0
	_meters[b] = 0.0
	_sterk[b] = Vector2.ZERO
	for i in N:
		_img.set_pixel(i, b * 2, LEEG)
		_img.set_pixel(i, b * 2 + 1, LEEG)


## Het vaste lint voor alle boten: UV.x = pakketje (met stukjes ertussen), UV.y = dwars, VERTEX.x = boot. De shader legt het neer.
func _lint() -> ArrayMesh:
	var punten := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var rijen := (N - 1) * DEEL + 1
	for b in BOTEN:
		var eerste := punten.size()
		for r in rijen:
			for k: float in [-1.0, 0.0, 1.0]:
				punten.append(Vector2(b, 0.0))
				uv.append(Vector2(float(r) / DEEL, k))
		for r in rijen - 1:
			for k in 2:
				var a := eerste + r * 3 + k
				idx.append_array([a, a + 1, a + 3, a + 1, a + 4, a + 3])
	var d := []
	d.resize(Mesh.ARRAY_MAX)
	d[Mesh.ARRAY_VERTEX] = punten
	d[Mesh.ARRAY_TEX_UV] = uv
	d[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	m.custom_aabb = AABB(Vector3(-1e5, -1e5, -1.0), Vector3(2e5, 2e5, 2.0))      # de shader verplaatst alles
	return m
