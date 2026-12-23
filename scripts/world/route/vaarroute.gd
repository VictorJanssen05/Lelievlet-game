class_name Vaarroute
extends RefCounted
## De vaarroute van de Kralingse Plas naar de Coolhaven: sluis Kralingseverlaat, Boezem, Noorderkanaal, Bergsluis, Schie.
## Uit open gegevens (BGT, AHN; tools/route). Hier staat alles waar het varen van afhangt: de oever, de golven, de bruggen
## en de sluizen. Het beeld (grond, huizen, bomen) laadt RouteLader per vak als je in de buurt komt.
##
## y = 0 is het water van de plas. De Boezem staat 1,35 m hoger en de Schie nog eens 0,6 m: bij de twee sluizen moet je schutten.
## Boten rekenen intern met vlak water op 0; step() haalt er vooraf de waterstand af en telt hem daarna weer op (peil).

const MAP := "res://data/route/"
const RAND_X := -1200.0       # ten westen hiervan geldt de kaart van de route, daarbinnen die van de plas
const VAK_BRUG := 24.0        # m, zoekvakken voor de bruggen
const PEIL := [0.0, 1.35, 1.95]      # m boven de plas: plas (NAP -2,35), Boezem (NAP -1,00), Schie (NAP -0,40, geschat). Ook in tools/omgeving/sluis_peil.py
const BRUG_OOST := -780.0     # ten oosten hiervan is er geen sluis, brug of ander peil
const LANGEPADBRUG := 2.5     # m doorvaart boven de plas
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
			var n := l.orthogonal() * 6.2
			p -= l * 3.0
			s += l * 3.0
			_brug(PackedVector2Array([p - n, s - n, s + n, p + n]), LANGEPADBRUG, LANGEPADBRUG + 0.45, [[p - n, s - n], [p + n, s + n]])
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
			_brug(vlak, float(b["onder"]), float(b["boven"]), rand)      # hoogtes boven het water eronder
	sdf = d["delen"][0]["sdf"]      # als laatste: vanaf nu is klaar() waar


static func _v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func _sluis(naam: String, a: Vector2, b: Vector2, half: float) -> void:
	var r := (b - a).normalized()
	sluizen.append({"naam": naam, "a": a, "b": b, "half": half, "r": r, "q": r.orthogonal(), "nr": sluizen.size(), "lang": a.distance_to(b)})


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


## In de kaart van de plas ligt een dam voor de buitendeur, is de kolk te smal om in te varen en is de vaargeul ervoor een
## slootje. De echte vaargeul komt uit de BGT (route.json "geul"); de muren en deuren houden de boot zelf tegen.
static func open_sluis(grid: PackedFloat32Array, n: int, van: float, cel: float) -> void:
	if not klaar():
		return
	var s: Dictionary = sluizen[0]
	var a: Vector2 = s["a"] - s["r"] * 7.0
	var b: Vector2 = s["b"] + s["r"] * 5.0
	var kolk := func(p: Vector2) -> float:
		return -4.0 if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < float(s["half"]) + 1.6 else 99.0
	_graaf(grid, n, van, cel, a.min(b) - Vector2.ONE * 8.0, a.max(b) + Vector2.ONE * 8.0, kolk)
	for g: Array in route.get("geul", []):
		var vlak := PackedVector2Array()
		for q: Array in g:
			vlak.append(_v(q))
		var lo := vlak[0]
		var hi := vlak[0]
		for q in vlak:
			lo = lo.min(q)
			hi = hi.max(q)
		var water := func(p: Vector2) -> float:
			if not Geometry2D.is_point_in_polygon(p, vlak):
				return 99.0
			var d := INF
			for i in vlak.size():
				d = minf(d, Geometry2D.get_closest_point_to_segment(p, vlak[i], vlak[(i + 1) % vlak.size()]).distance_squared_to(p))
			return -sqrt(d)
		_graaf(grid, n, van, cel, lo, hi, water)


## Waar geen riet, struiken en bomen horen, zoals Havens.kaal(): de sluis en de vaargeul ervoor en erachter.
static func vaargeul() -> Array:
	return [[Vector2(-868, 112), Vector2(-838, 122), 9.0], [Vector2(-838, 122), Vector2(-797, 140), 8.5], [Vector2(-797, 141), Vector2(-772, 146), 13.0],
		[Vector2(-772, 146), Vector2(-735, 152), 17.0], [Vector2(-735, 152), Vector2(-700, 160), 14.0]]


static func _graaf(grid: PackedFloat32Array, n: int, van: float, cel: float, van_p: Vector2, tot_p: Vector2, diep: Callable) -> void:
	var lo := ((van_p - Vector2.ONE * van) / cel).floor()
	var hi := ((tot_p - Vector2.ONE * van) / cel).ceil()
	for j in range(maxi(int(lo.y), 0), mini(int(hi.y), n - 1) + 1):
		for i in range(maxi(int(lo.x), 0), mini(int(hi.x), n - 1) + 1):
			grid[j * n + i] = minf(grid[j * n + i], diep.call(Vector2(van + i * cel, van + j * cel)))


# ------------------------------------------------------------------ waterstand
enum { PLAS, BOEZEM, SCHIE, KOLK }      # KOLK + nummer van de sluis
const PUNT := 0.331           # tan van de hoek van de dichte deuren

## Bij welk water hoort (x, z)? Een kolk loopt van deur tot deur, met de V van de dichte deuren mee. Zelfde grens als route_gebied()
## in shaders/route/route_water.gdshaderinc.
static func gebied(x: float, z: float) -> int:
	if x > BRUG_OOST or sluizen.size() < 2:
		return PLAS
	for s: Dictionary in sluizen:
		var p: Vector2 = Vector2(x, z) - s["a"]
		var dwars := absf(p.dot(s["q"]))
		var half: float = s["half"]
		var langs := p.dot(s["r"]) - _hoog_zijde(s) * maxf(half - dwars, 0.0) * PUNT
		if int(s["nr"]) == 0:
			if langs >= 0.0:
				return KOLK if langs <= float(s["lang"]) and dwars < half + 0.6 else PLAS
		elif langs > float(s["lang"]):
			return SCHIE
		elif langs >= 0.0 and dwars < half + 0.6:
			return KOLK + 1
	return BOEZEM


## -1: het hoge water ligt aan de kant van deur a, 1: aan die van b.
static func _hoog_zijde(s: Dictionary) -> float:
	return -1.0 if int(s["nr"]) == 0 else 1.0


## Het water aan kant 0 (a) of 1 (b) van sluis nr.
static func water_aan(nr: int, kant: int) -> int:
	return [[BOEZEM, PLAS], [BOEZEM, SCHIE]][nr][kant]


## Waterstand zonder te letten op het schutten (een kolk telt als het lage water). Voor bodem en gebouwen.
static func peil_vast(x: float, z: float) -> float:
	var g := gebied(x, z)
	return PEIL[g] if g < KOLK else minf(PEIL[water_aan(g - KOLK, 0)], PEIL[water_aan(g - KOLK, 1)])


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
## Een sluis werkt met een knop (schut). Wat er dan gebeurt volgt helemaal uit de tijd, dus iedereen ziet hetzelfde, ook bij samen
## zeilen: eerst de deuren dicht, dan stijgt of zakt de kolk, dan gaan de deuren aan de andere kant open.
const DICHT := 8.0            # s, deuren dichtdraaien
const VUL := 26.0             # s, kolk vullen of legen (in het echt een paar minuten)
const OPEN := 8.0             # s, deuren opendraaien
const SCHUT := DICHT + VUL + OPEN
const DEUR_R := 0.14
const DEUR_VRIJ := 2.4        # m: wie zo ver in de opening ligt, krijgt de deur niet dwars door de boot
const KNOP := 30.0            # m van de kolk: zo ver kun je hem nog bedienen

## Per sluis [kant die open is of opengaat, tijd waarop er op de knop is gedrukt]
var schutten: Array = [[1, -1000.0], [0, -1000.0]]


## Hoe ver de deuren aan kant 0 (a) of 1 (b) open staan, 0..1.
func deur_open(nr: int, kant: int, t: float) -> float:
	var f: float = t - float(schutten[nr][1])
	return clampf((f - DICHT - VUL) / OPEN, 0.0, 1.0) if kant == int(schutten[nr][0]) else 1.0 - clampf(f / DICHT, 0.0, 1.0)


## Waterstand in de kolk (m boven de plas).
func kolk_peil(nr: int, t: float) -> float:
	var naar: int = schutten[nr][0]
	var k := clampf((t - float(schutten[nr][1]) - DICHT) / VUL, 0.0, 1.0)
	return lerpf(PEIL[water_aan(nr, 1 - naar)], PEIL[water_aan(nr, naar)], smoothstep(0.0, 1.0, k))


## Waterstand op (x, z): daar ligt een boot op.
func peil(x: float, z: float, t: float) -> float:
	var g := gebied(x, z)
	return PEIL[g] if g < KOLK else kolk_peil(g - KOLK, t)


## s tot de deuren open zijn; 0 = er wordt niet geschut.
func bezig(nr: int, t: float) -> float:
	return maxf(0.0, float(schutten[nr][1]) + SCHUT - t)


## De sluis waar je vanaf p de knop van kunt bedienen, of -1.
static func knop_bij(p: Vector2) -> int:
	if p.x < BRUG_OOST + KNOP:
		for s: Dictionary in sluizen:
			if Geometry2D.get_closest_point_to_segment(p, s["a"], s["b"]).distance_to(p) < KNOP:
				return s["nr"]
	return -1


## Iemand op p drukt op de knop; boten = de plekken van alle boten. Geeft "" als het schutten begint (vanaf tijd t), anders waarom niet.
func schut(p: Vector2, t: float, boten: Array) -> String:
	var nr := knop_bij(p)
	if nr < 0:
		return "Vaar of loop eerst naar de sluis."
	if bezig(nr, t) > 0.0:
		return "De sluis is al bezig."
	var s: Dictionary = sluizen[nr]
	var kant: int = schutten[nr][0]
	var d: Vector2 = s["a"] if kant == 0 else s["b"]
	for b: Vector2 in boten:
		if absf((b - d).dot(s["r"])) < 3.2 and absf((b - d).dot(s["q"])) < float(s["half"]) + 0.5:
			return "Er ligt een boot tussen de deuren. Vaar eerst door."
	schutten[nr] = [1 - kant, t]
	return ""


func zet_schutten(s: Variant) -> void:
	if s is Array and s.size() == 2:
		for nr in 2:
			if s[nr] is Array and s[nr].size() == 2 and s[nr][0] in [0, 1] and s[nr][1] is float and is_finite(s[nr][1]):
				schutten[nr] = [int(s[nr][0]), float(s[nr][1])]


## De twee deurbladen als [[scharnier, uiteinde], ...]. Dicht staan ze in een V met de punt naar het hoge water, open liggen ze
## die kant op langs de muur. Bij het Kralingseverlaat is de Boezem (a) hoger, bij de Bergsluis de Schie (b).
static func deurbladen(s: Dictionary, kant: int, open: float) -> Array:
	var p: Vector2 = s["a"] if kant == 0 else s["b"]
	var q: Vector2 = s["q"]
	var hoog: Vector2 = s["r"] * _hoog_zijde(s)
	var half: float = s["half"]
	var uit := []
	for zij: float in [-1.0, 1.0]:
		var h := p + q * zij * half
		var dicht := -q * zij * cos(0.32) + hoog * sin(0.32)
		uit.append([h, h + dicht.rotated(dicht.angle_to(hoog) * open) * (half / cos(0.32))])
	return uit


## Botsvormen van de deuren in de buurt van (x, z).
func deuren_bij(x: float, z: float, t: float) -> Array:
	var p := Vector2(x, z)
	var uit: Array = []
	for s: Dictionary in sluizen:
		for kant in 2:
			var d: Vector2 = s["a"] if kant == 0 else s["b"]
			if d.distance_squared_to(p) > 400.0:
				continue
			var open := deur_open(s["nr"], kant, t)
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


## Vaste vormen voor Havens: pijlers, steigers, drijflijnen, muren en kades van de sluizen. [capsule, begaanbaar, bots je ertegen (ja)]
static func vast() -> Array:
	var uit: Array = []
	if not klaar():
		return uit
	for c: Array in route["pijlers"]:
		uit.append([{"a": Vector2(c[0], c[1]), "b": Vector2(c[2], c[3]), "r": float(c[4]) * 0.5, "mat": "steen"}, false])
	for c: Array in route["steigers"]:
		uit.append([{"a": Vector2(c[0], c[1]), "b": Vector2(c[2], c[3]), "r": float(c[4]) * 0.5, "h": float(c[5]) + peil_vast(c[0], c[1])}, true])
	for l: Array in route["balken"]:
		uit.append([{"a": _v(l[0]), "b": _v(l[1]), "r": 0.2, "mat": "hout"}, false])
	for s: Dictionary in sluizen:
		for zij: float in [-1.0, 1.0]:
			var m: Vector2 = s["q"] * zij * (float(s["half"]) + 0.3)
			var eind := 4.0 if int(s["nr"]) > 0 else SluisBouw.TOT      # bij de plas lopen de muren door onder de Langepadbrug
			uit.append([{"a": s["a"] - s["r"] * 4.0 + m, "b": s["b"] + s["r"] * eind + m, "r": 0.3, "mat": "steen"}, false])
	uit.append_array(SluisBouw.vast())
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
		var g := GolfVeld.golfgroei(u10, f, GolfVeld.DUUR_UUR, maxf(-LakeData.bodem(minf(lake.land_sdf(x, z), -0.01)), 0.3))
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
