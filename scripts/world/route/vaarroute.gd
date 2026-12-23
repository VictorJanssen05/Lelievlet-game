class_name Vaarroute
extends RefCounted
## De vaarroute van de Kralingse Plas naar de Coolhaven: sluis Kralingseverlaat, Boezem, Noorderkanaal, Bergsluis, Schie.
## Uit open gegevens (BGT, AHN; tools/route). Hier staat alles waar het varen van afhangt: de oever, de golven, de bruggen
## en de sluizen. Het beeld (grond, huizen, bomen) laadt RouteLader per vak als je in de buurt komt.
##
## Al het water ligt in het spel even hoog. In het echt schut je bij de twee sluizen; hier gaan alleen de deuren open en dicht.

const MAP := "res://data/route/"
const RAND_X := -1200.0       # ten westen hiervan geldt de kaart van de route, daarbinnen die van de plas
const VAK_BRUG := 24.0        # m, zoekvakken voor de bruggen
const MAST_VRIJ := 5.6        # m, onder een lagere brug past een staande mast niet
const MAST_K := 9000.0        # N/m en Ns/m: de mast tegen de rand van een brug
const MAST_C := 2600.0
const MAST_R := 0.35

## Eén keer gelezen, daarna alleen nog gelezen: veilig voor de rekendraden.
static var sdf := PackedFloat32Array()
static var kop := {}
static var cellen := PackedFloat32Array()     # [i, j, x, z] per golfcel met water
static var kaart := PackedByteArray()         # png voor de minimap, cel van 5 m
static var route := {}
static var sluizen: Array = []                # [{"naam", "a", "b": Vector2, "half": float, "r", "q": Vector2}]
static var bruggen: Array = []                # [{"vlak": PackedVector2Array, "onder", "boven", "midden": Vector2}], alleen te laag voor de mast
static var _brug_rand := {}                   # Vector2i -> [[a, b], ...]
static var _brug_vlak := {}                   # Vector2i -> [index in bruggen, ...]
static var hoogtes := {}                      # Vector2i -> hoogtekaart van een geladen vak (RouteLader)

static var _x0 := 0.0
static var _z0 := 0.0
static var _cel := 1.0
static var _nx := 0
static var _nz := 0
static var _slot := Mutex.new()


static func klaar() -> bool:
	return not sdf.is_empty()


static func laad(poi: Dictionary) -> void:
	_slot.lock()
	if sdf.is_empty() and FileAccess.file_exists(MAP + "water.bin") and not OmgevingData.oud and not "--oude-plas" in OS.get_cmdline_user_args():
		_lees(poi)
	_slot.unlock()


static func _lees(poi: Dictionary) -> void:
	var d := OmgevingData.lees(MAP + "water.bin")
	var r: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP + "route.json"))
	if d.is_empty() or not r is Dictionary:
		return
	route = r
	kop = d["kop"]
	_x0 = float(kop["x0"])
	_z0 = float(kop["z0"])
	_cel = float(kop["cel"])
	_nx = int(kop["nx"])
	_nz = int(kop["nz"])
	cellen = d["delen"][0]["cellen"]
	kaart = d["delen"][0]["kaart"]
	sluizen.clear()
	bruggen.clear()
	var sl: Dictionary = poi.get("sluis", {})
	if not sl.is_empty():
		var di: Array = sl["deur_binnen"]
		var a := _v(sl["as"][0])
		var b := _v(sl["as"][1])
		var q := (b - a).normalized().orthogonal()
		_sluis(str(sl["naam"]), a, b, absf((_v(di[0]) - _v(di[-1])).dot(q)) * 0.5)
		var br: Array = sl.get("brug", [])
		if br.size() >= 2:      # de Langepadbrug, vlak naast de sluis
			var p := _v(br[0])
			var s := _v(br[-1])
			var l := (s - p).normalized()
			var n := l.orthogonal() * 2.5
			p -= l * 3.0
			s += l * 3.0
			_brug(PackedVector2Array([p - n, s - n, s + n, p + n]), Sluis.BRUG_H, Sluis.BRUG_H + 0.45, [[p - n, s - n], [p + n, s + n]])
	for s: Dictionary in route["sluizen"]:
		_sluis(str(s["naam"]), _v(s["as"][0]), _v(s["as"][1]), float(s["half"]))
	for b: Dictionary in route["bruggen"]:
		if float(b["onder"]) < MAST_VRIJ:
			var vlak := PackedVector2Array()
			for p: Array in b["vlak"]:
				vlak.append(_v(p))
			var rand := []
			for l: Array in b["rand"]:
				rand.append([Vector2(l[0], l[1]), Vector2(l[2], l[3])])
			_brug(vlak, float(b["onder"]), float(b["boven"]), rand)
	sdf = d["delen"][0]["sdf"]      # als laatste: vanaf nu is klaar() waar


static func _v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func _sluis(naam: String, a: Vector2, b: Vector2, half: float) -> void:
	var r := (b - a).normalized()
	sluizen.append({"naam": naam, "a": a, "b": b, "half": half, "r": r, "q": r.orthogonal(), "nr": sluizen.size()})


static func _brug(vlak: PackedVector2Array, onder: float, boven: float, rand: Array) -> void:
	var lo := vlak[0]
	var hi := vlak[0]
	for p in vlak:
		lo = lo.min(p)
		hi = hi.max(p)
	for l: Array in rand:
		_zet(_brug_rand, (l[0] as Vector2).min(l[1]) - Vector2.ONE * 2.0, (l[0] as Vector2).max(l[1]) + Vector2.ONE * 2.0, l)
	_zet(_brug_vlak, lo, hi, bruggen.size())
	bruggen.append({"vlak": vlak, "onder": onder, "boven": boven, "midden": (lo + hi) * 0.5, "rand": rand})


static func _zet(vakken: Dictionary, lo: Vector2, hi: Vector2, wat: Variant) -> void:
	for j in range(floori(lo.y / VAK_BRUG), floori(hi.y / VAK_BRUG) + 1):
		for i in range(floori(lo.x / VAK_BRUG), floori(hi.x / VAK_BRUG) + 1):
			var k := Vector2i(i, j)
			if not vakken.has(k):
				vakken[k] = []
			vakken[k].append(wat)


# ------------------------------------------------------------------ oever
## Afstand tot de oever (m), negatief op het water; buiten de route land.
static func land_sdf(x: float, z: float) -> float:
	var fx := (x - _x0) / _cel - 0.5
	var fz := (z - _z0) / _cel - 0.5
	if fx < 0.0 or fz < 0.0 or fx >= _nx - 1 or fz >= _nz - 1 or sdf.is_empty():
		return 600.0
	var i := int(fx)
	var j := int(fz)
	var k := j * _nx + i
	return lerpf(lerpf(sdf[k], sdf[k + 1], fx - i), lerpf(sdf[k + _nx], sdf[k + _nx + 1], fx - i), fz - j)


static var _sdf_tex: ImageTexture = null

static func sdf_beeld() -> ImageTexture:
	if _sdf_tex == null:
		_sdf_tex = ImageTexture.create_from_image(Image.create_from_data(_nx, _nz, false, Image.FORMAT_RF, sdf.to_byte_array()))
	return _sdf_tex


## In de kaart van de plas ligt een dam voor de buitendeur en is de kolk te smal om in te varen. De muren en deuren
## houden de boot nu zelf tegen, dus daar wordt het gewoon water.
static func open_sluis(grid: PackedFloat32Array, n: int, van: float, cel: float) -> void:
	if not klaar():
		return
	var s: Dictionary = sluizen[0]
	var a: Vector2 = s["a"] - s["r"] * 7.0
	var b: Vector2 = s["b"] + s["r"] * 5.0
	var m := Vector2.ONE * 8.0
	var lo := ((a.min(b) - m - Vector2.ONE * van) / cel).floor()
	var hi := ((a.max(b) + m - Vector2.ONE * van) / cel).ceil()
	for j in range(maxi(int(lo.y), 0), mini(int(hi.y), n - 1) + 1):
		for i in range(maxi(int(lo.x), 0), mini(int(hi.x), n - 1) + 1):
			var p := Vector2(van + i * cel, van + j * cel)
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < float(s["half"]) + 1.6:
				grid[j * n + i] = minf(grid[j * n + i], -4.0)


## Een nieuwe lijst in plaats van de oude aanpassen: een rekendraad kan er net in lezen.
static func zet_hoogte(k: Vector2i, h: PackedFloat32Array) -> void:
	var nieuw := hoogtes.duplicate()
	nieuw.erase(k)
	if not h.is_empty():
		nieuw[k] = h
	hoogtes = nieuw


static func wis_hoogtes() -> void:
	hoogtes = {}


## Hoogte van het land in een geladen vak, anders NAN.
static func hoogte(x: float, z: float) -> float:
	var maat := float(route.get("vak", 250.0))
	var ox := float(route.get("vak_x", 50.0))
	var k := Vector2i(floori((x - ox) / maat), floori(z / maat))
	var h: PackedFloat32Array = hoogtes.get(k, PackedFloat32Array())
	if h.is_empty():
		return NAN
	var n := roundi(sqrt(h.size()))
	return OmgevingData._lees(h, n, (x - ox - k.x * maat) * (n - 1) / maat, (z - k.y * maat) * (n - 1) / maat)


# ------------------------------------------------------------------ bruggen
## De lage brug waar dit punt onder ligt, of leeg.
static func brug_boven(p: Vector2) -> Dictionary:
	for i: int in _brug_vlak.get(Vector2i((p / VAK_BRUG).floor()), []):
		if Geometry2D.is_point_in_polygon(p, bruggen[i]["vlak"]):
			return bruggen[i]
	return {}


## Dichtstbijzijnde lage brug binnen ver meter: {"brug", "afstand"}, of leeg.
static func brug_bij(p: Vector2, ver: float) -> Dictionary:
	var uit := {}
	var beste := ver
	for b: Dictionary in bruggen:
		if (b["midden"] as Vector2).distance_to(p) > ver + 150.0:
			continue
		var d := 0.0
		if not Geometry2D.is_point_in_polygon(p, b["vlak"]):
			d = INF
			for l: Array in b["rand"]:
				d = minf(d, Geometry2D.get_closest_point_to_segment(p, l[0], l[1]).distance_to(p))
		if d < beste:
			beste = d
			uit = {"brug": b, "afstand": d}
	return uit


## Kracht (N, wereld-xz) op een staande mast op plek p met snelheid v: hij loopt vast tegen de rand van een lage brug.
static func mast_kracht(p: Vector2, v: Vector2) -> Vector2:
	var f := Vector2.ZERO
	for l: Array in _brug_rand.get(Vector2i((p / VAK_BRUG).floor()), []):
		var d := p - Geometry2D.get_closest_point_to_segment(p, l[0], l[1])
		var af := d.length()
		if af < MAST_R and af > 1e-4:
			var n := d / af
			f += n * maxf(0.0, MAST_K * (MAST_R - af) - MAST_C * v.dot(n))
	return f


# ------------------------------------------------------------------ sluizen
## De sluizen draaien op de klok van het spel, voor iedereen gelijk (ook samen zeilen): eerst is de ene kant open, dan de andere.
const SCHUT := 90.0           # s, hele ronde
const DRAAI := 7.0            # s, open- of dichtdraaien
const OPEN := 36.0            # s, van opengaan tot weer helemaal dicht
const DEUR_R := 0.14
const DEUR_VRIJ := 2.4        # m: wie zo ver in de opening ligt, krijgt de deur niet dwars door de boot

## Hoe ver de deuren aan kant 0 (a) of 1 (b) open staan, 0..1.
static func deur_open(s: Dictionary, kant: int, t: float) -> float:
	var f := fposmod(t + float(s["nr"]) * 20.0 + kant * SCHUT * 0.5, SCHUT)
	return clampf(minf(f, OPEN - f) / DRAAI, 0.0, 1.0)


## Seconden tot de deuren aan deze kant opengaan; 0 als ze open staan.
static func wachttijd(s: Dictionary, kant: int, t: float) -> float:
	var f := fposmod(t + float(s["nr"]) * 20.0 + kant * SCHUT * 0.5, SCHUT)
	return 0.0 if f < OPEN - DRAAI else SCHUT - f


## De twee deurbladen als [[scharnier, uiteinde], ...]. Dicht staan ze in een V met de punt naar het hoge water, open liggen ze
## die kant op langs de muur. Bij het Kralingseverlaat is de Boezem (a) hoger, bij de Bergsluis de Schie (b).
static func deurbladen(s: Dictionary, kant: int, open: float) -> Array:
	var p: Vector2 = s["a"] if kant == 0 else s["b"]
	var q: Vector2 = s["q"]
	var hoog: Vector2 = -s["r"] if int(s["nr"]) == 0 else s["r"]
	var half: float = s["half"]
	var uit := []
	for zij: float in [-1.0, 1.0]:
		var h := p + q * zij * half
		var dicht := -q * zij * cos(0.32) + hoog * sin(0.32)
		uit.append([h, h + dicht.rotated(dicht.angle_to(hoog) * open) * (half / cos(0.32))])
	return uit


## Botsvormen van de deuren in de buurt van (x, z).
static func deuren_bij(x: float, z: float, t: float) -> Array:
	var p := Vector2(x, z)
	var uit: Array = []
	for s: Dictionary in sluizen:
		for kant in 2:
			var d: Vector2 = s["a"] if kant == 0 else s["b"]
			if d.distance_squared_to(p) > 400.0:
				continue
			var open := deur_open(s, kant, t)
			if open > 0.97 or absf((p - d).dot(s["r"])) < DEUR_VRIJ and absf((p - d).dot(s["q"])) < float(s["half"]):
				continue
			for blad: Array in deurbladen(s, kant, open):
				uit.append({"a": blad[0], "b": blad[1], "r": DEUR_R, "mat": "hout"})
	return uit


static func sluis_bij(x: float, z: float) -> bool:
	for s: Dictionary in sluizen:
		if maxf(absf(x - s["a"].x), absf(z - s["a"].y)) < 24.0 or maxf(absf(x - s["b"].x), absf(z - s["b"].y)) < 24.0:
			return true
	return false


## Vaste botsvormen voor Havens: pijlers, steigers, drijflijnen en de muren van de sluizen. [capsule, begaanbaar]
static func vast() -> Array:
	var uit: Array = []
	if not klaar():
		return uit
	for c: Array in route["pijlers"]:
		uit.append([{"a": Vector2(c[0], c[1]), "b": Vector2(c[2], c[3]), "r": float(c[4]) * 0.5, "mat": "steen"}, false])
	for c: Array in route["steigers"]:
		uit.append([{"a": Vector2(c[0], c[1]), "b": Vector2(c[2], c[3]), "r": float(c[4]) * 0.5, "h": float(c[5])}, true])
	for l: Array in route["balken"]:
		uit.append([{"a": _v(l[0]), "b": _v(l[1]), "r": 0.2, "mat": "hout"}, false])
	for s: Dictionary in sluizen:
		for zij: float in [-1.0, 1.0]:
			var m: Vector2 = s["q"] * zij * (float(s["half"]) + 0.3)
			uit.append([{"a": s["a"] - s["r"] * 4.0 + m, "b": s["b"] + s["r"] * 4.0 + m, "r": 0.3, "mat": "steen"}, false])
	return uit


# ------------------------------------------------------------------ golven en luwte per LakeData (elke wereld heeft zijn eigen wind)
var amp_tex: ImageTexture = null
var _amp := PackedFloat32Array()      # 4 per cel: deining, luwte, Hs, Tp (als LakeData.amp_tex)
var _gn := Vector2i.ZERO
var _gcel := 20.0
var _strijk := PackedFloat32Array()


func _init() -> void:
	_gcel = float(kop["golf"])
	_gn = Vector2i(int(_nx * _cel / _gcel), int(_nz * _cel / _gcel))
	_amp.resize(_gn.x * _gn.y * 4)
	_strijk.resize(cellen.size() / 4)


## Textuurvak voor de watershaders: x0, z0, breedte, hoogte.
func amp_xf() -> Vector4:
	return Vector4(_x0, _z0, _gn.x * _gcel, _gn.y * _gcel)


static func sdf_xf() -> Vector4:
	return Vector4(_x0, _z0, _nx * _cel, _nz * _cel)


func lees_amp(x: float, z: float, kanaal: int) -> float:
	var fx := clampf((x - _x0) / _gcel - 0.5, 0.0, _gn.x - 1.001)
	var fz := clampf((z - _z0) / _gcel - 0.5, 0.0, _gn.y - 1.001)
	var i := int(fx)
	var j := int(fz)
	var k := (j * _gn.x + i) * 4 + kanaal
	var o := _gn.x * 4
	return lerpf(lerpf(_amp[k], _amp[k + 4], fx - i), lerpf(_amp[k + o], _amp[k + o + 4], fx - i), fz - j)


## Strijklengte tot de wal: op het smalle water waait het vooral langs de vaart, dwars erop liggen de huizen in de weg.
func reken_luwte(lake: LakeData, wind_from: float) -> void:
	var fx := sin(wind_from)
	var fz := -cos(wind_from)
	for c in cellen.size() / 4:
		var x := cellen[c * 4 + 2]
		var z := cellen[c * 4 + 3]
		var f := 0.0
		while f < 480.0 and lake.land_sdf(x + fx * f, z + fz * f) < 0.0:
			f += 8.0
		_strijk[c] = f
		var k := (int(cellen[c * 4 + 1]) * _gn.x + int(cellen[c * 4])) * 4
		_amp[k] = 0.22 + 0.78 * EnvState.smooth_step(0.0, 380.0, f)
		_amp[k + 1] = 0.42 + 0.58 * EnvState.smooth_step(10.0, 170.0, f)
	_naar_beeld()


func reken_golven(lake: LakeData, u10: float, bereik: Vector2, wind_from: float) -> void:
	var fx := sin(wind_from)
	var fz := -cos(wind_from)
	for c in cellen.size() / 4:
		var x := cellen[c * 4 + 2]
		var z := cellen[c * 4 + 3]
		var f := 0.0
		var d := lake.land_sdf(x, z)
		while d < 0.0 and f < 1500.0:
			f += maxf(-d, 1.0)
			d = lake.land_sdf(x + fx * f, z + fz * f)
		var g := GolfVeld.golfgroei(u10, f, GolfVeld.DUUR_UUR, maxf(-lake.ground_h(x, z, minf(lake.land_sdf(x, z), -0.01)), 0.3))
		var k := (int(cellen[c * 4 + 1]) * _gn.x + int(cellen[c * 4])) * 4
		_amp[k + 2] = g.x
		_amp[k + 3] = clampf(g.y, bereik.x, bereik.y)      # de frequenties horen bij de plas
	_naar_beeld()


## De cellen op het land nemen het gemiddelde van het water ernaast over, zodat de golven niet verdwijnen langs de kant.
func _naar_beeld() -> void:
	var nat := {}
	for c in cellen.size() / 4:
		nat[int(cellen[c * 4 + 1]) * _gn.x + int(cellen[c * 4])] = true
	var som := {}
	for k: int in nat:
		for o: int in [-1, 1, -_gn.x, _gn.x, -_gn.x - 1, -_gn.x + 1, _gn.x - 1, _gn.x + 1]:
			var b := k + o
			if b < 0 or b >= _gn.x * _gn.y or nat.has(b):
				continue
			var s: Array = som.get(b, [0.0, 0.0, 0.0, 0.0, 0])
			for q in 4:
				s[q] += _amp[k * 4 + q]
			s[4] += 1
			som[b] = s
	for b: int in som:
		for q in 4:
			_amp[b * 4 + q] = som[b][q] / som[b][4]
	var img := Image.create_from_data(_gn.x, _gn.y, false, Image.FORMAT_RGBAF, _amp.to_byte_array())
	if amp_tex == null:
		amp_tex = ImageTexture.create_from_image(img)
	else:
		amp_tex.update(img)
