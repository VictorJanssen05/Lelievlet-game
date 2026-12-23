class_name LakeData
extends RefCounted
## SDF of the sailing area (Kralingse Plas or another Kaart), land-use map, POIs, fetch/shelter textures, and shore/terrain helpers.

const SDF_SIZE := 2400.0
const AMP_N := 128

var kaart := Kaart.PLAS
## Waterdiepte per vak (dm), leeg op de plas: daar volgt de bodem uit de afstand tot de oever.
var diepte := PackedByteArray()
var _diepte_n := 0
## Het water buiten de kaart, grof (stappen van _ver_stap m): waar het gebied doorloopt in het echte meer.
var _ver := PackedByteArray()
var _ver_n := 0
var _ver_half := 0.0
var _ver_stap := 1.0
## Rand van het vaargebied; leeg op de plas, die is helemaal door land omringd.
var grens := PackedVector2Array()
## Stukken land die lager liggen dan het water vlak ernaast (de tunnelbak van het aquaduct): [midden, richting langs, richting dwars, halve maten]
var droog: Array = []
var _hoogte: Array = []
var sdf_n: int = 384
var sdf_cell: float = 2400.0 / 384.0
var sdf_min: float = -1200.0 + (2400.0 / 384.0) * 0.5
var sdf_grid: PackedFloat32Array = PackedFloat32Array()
var lu_grid: PackedByteArray = PackedByteArray()
var has_lu: bool = false
var poi: Dictionary = {}
var lake_shore: Array[Vector2] = []

var amp_cell: float = SDF_SIZE / float(AMP_N)
var amp_min: float = -1200.0 + (SDF_SIZE / float(AMP_N)) * 0.5
var amp_grid: PackedFloat32Array = PackedFloat32Array()   # 2 floats per cell: [amp, shelter]
var fetch_grid: PackedFloat32Array = PackedFloat32Array() # fetch distance in metres (0..480) for JONSWAP
## Windgolven per cel (GolfVeld): echte strijklengte bovenwinds tot de wal (m), Hs (m) en Tp (s).
var strijk_grid: PackedFloat32Array = PackedFloat32Array()
var hs_grid: PackedFloat32Array = PackedFloat32Array()
var tp_grid: PackedFloat32Array = PackedFloat32Array()
var golf_tp_bereik := Vector2(0.5, 1.5)    # kleinste en grootste Tp op open water (voor de frequenties)
var _golf_wind := Vector2(-1.0, -1.0)      # (U10, wind_from) van de laatste berekening

var sdf_tex: ImageTexture = null
var amp_tex: ImageTexture = null
## Het water naar de Coolhaven, ten westen van deze kaart (Vaarroute), met zijn eigen golven; null als dat er niet is.
var route: Vaarroute = null
var sdf_xf: Vector4 = Vector4.ZERO

var start_point: Dictionary = {}
## Oefenplek op open water voor het Manoeuvre-Lab (poi "oefenwater"), anders het vertrekpunt.
var oefen_punt := Vector2.ZERO


func load_from_file(path: String = "res://data/plas.json") -> bool:
	var ok := false
	kaart = Kaart.van_bestand(path)
	_hoogte = OmgevingData.laad_hoogte(kaart)
	if FileAccess.file_exists(path):
		var text := FileAccess.get_file_as_string(path)
		var d: Variant = JSON.parse_string(text)
		if d is Dictionary and d.has("sdf") and d.has("n"):
			sdf_n = int(d["n"])
			sdf_cell = SDF_SIZE / float(sdf_n)
			sdf_min = -1200.0 + sdf_cell * 0.5
			var raw_sdf := Marshalls.base64_to_raw(d["sdf"])
			if str(d.get("fmt", "")) == "f32":
				# tools/kaart/maak_plas.py (OpenStreetMap): float32 in meter, direct bruikbaar
				sdf_grid = raw_sdf.to_float32_array()
			else:
				sdf_grid.resize(sdf_n * sdf_n)
				for i in range(sdf_n * sdf_n):
					sdf_grid[i] = float(raw_sdf.decode_s16(i * 2)) / 10.0
			lu_grid = Marshalls.base64_to_raw(d["lu"])
			has_lu = lu_grid.size() >= sdf_n * sdf_n
			poi = d.get("poi", {})
			_lees_extra(d)
			ok = true

	if not ok:
		sdf_n = 384
		sdf_cell = SDF_SIZE / float(sdf_n)
		sdf_min = -1200.0 + sdf_cell * 0.5
		sdf_grid.resize(sdf_n * sdf_n)
		for j in range(sdf_n):
			for i in range(sdf_n):
				var x := sdf_min + float(i) * sdf_cell
				var z := sdf_min + float(j) * sdf_cell
				sdf_grid[j * sdf_n + i] = Vector2(x / 560.0, z / 620.0).length() * 600.0 - 600.0
		poi = {
			"scout": [-450.0, -100.0],
			"marina": [-450.0, 0.0],
			"pannenkoek": [500.0, -300.0],
			"mills": [[300.0, 650.0], [380.0, 670.0]],
		}

	if ok and kaart == Kaart.PLAS:
		Vaarroute.laad(poi)
		if Vaarroute.klaar():
			Vaarroute.open_sluis(sdf_grid, sdf_n, sdf_min, sdf_cell)
			route = Vaarroute.new()

	# Collect shoreline cells
	lake_shore.clear()
	for j in range(1, sdf_n - 1):
		for i in range(1, sdf_n - 1):
			var v := sdf_grid[j * sdf_n + i]
			if v < 0.0 and v > -sdf_cell:
				lake_shore.append(Vector2(sdf_min + float(i) * sdf_cell, sdf_min + float(j) * sdf_cell))

	sdf_xf = Vector4(sdf_min - sdf_cell * 0.5, sdf_min - sdf_cell * 0.5, float(sdf_n) * sdf_cell, 0.0)
	amp_grid.resize(AMP_N * AMP_N * 2)
	fetch_grid.resize(AMP_N * AMP_N)
	strijk_grid.resize(AMP_N * AMP_N)
	hs_grid.resize(AMP_N * AMP_N)
	tp_grid.resize(AMP_N * AMP_N)

	# Build SDF GPU texture (RF float32)
	var sdf_img := Image.create_from_data(sdf_n, sdf_n, false, Image.FORMAT_RF, sdf_grid.to_byte_array())
	sdf_tex = ImageTexture.create_from_image(sdf_img)

	# Compute START point (Maasgroep 18 marina on west shore)
	var sx: float
	var sz: float
	if poi.has("kade"):
		# de kaderand voor het gebouw van Maasgroep 18 (Langepad 43), uit OpenStreetMap
		sx = float(poi["kade"][0])
		sz = float(poi["kade"][1])
	else:
		var scout: Array = poi.get("scout", [-450.0, -100.0])
		sx = float(scout[0])
		sz = float(scout[1]) + 60.0
		for _i in range(400):
			if land_sdf(sx, sz) <= 0.0:
				break
			sx += 2.0
	var g := land_grad(sx, sz)
	# vertrekpunt op open water (poi "vertrek", zie tools/kaart/zoek_vertrekpunt.py), anders 46 m uit de kade
	var vx := sx - g.x * 46.0
	var vz := sz - g.y * 46.0
	if poi.has("vertrek"):
		vx = float(poi["vertrek"][0])
		vz = float(poi["vertrek"][1])
	start_point = {
		"x": vx,
		"z": vz,
		"sx": sx,
		"sz": sz,
		"gx": g.x,
		"gz": g.y,
	}
	oefen_punt = Vector2(vx, vz)
	if poi.has("oefenwater"):
		oefen_punt = Vector2(float(poi["oefenwater"][0]), float(poi["oefenwater"][1]))

	return ok


func lu_at(x: float, z: float) -> int:
	if not has_lu:
		return 1
	var i := clampi(roundi((x - sdf_min) / sdf_cell), 0, sdf_n - 1)
	var j := clampi(roundi((z - sdf_min) / sdf_cell), 0, sdf_n - 1)
	return int(lu_grid[j * sdf_n + i])


func land_sdf(x: float, z: float) -> float:
	var fx := (x - sdf_min) / sdf_cell
	var fz := (z - sdf_min) / sdf_cell
	if fx < 0.0 and route != null:
		return Vaarroute.land_sdf(x, z)
	if fx < 0.0 or fz < 0.0 or fx >= float(sdf_n - 1) or fz >= float(sdf_n - 1):
		return _ver_sdf(x, z) if _ver_n > 0 else 600.0
	var i := int(floorf(fx))
	var j := int(floorf(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var k := j * sdf_n + i
	var a := lerpf(sdf_grid[k], sdf_grid[k + 1], u)
	var b := lerpf(sdf_grid[k + sdf_n], sdf_grid[k + sdf_n + 1], u)
	return lerpf(a, b, v)


func land_grad(x: float, z: float) -> Vector2:
	const E := 2.0
	var gx := land_sdf(x + E, z) - land_sdf(x - E, z)
	var gz := land_sdf(x, z + E) - land_sdf(x, z - E)
	var l := sqrt(gx * gx + gz * gz)
	if l < 1e-6:
		return Vector2(1.0, 0.0)
	return Vector2(gx / l, gz / l)


func rebuild_fetch(wind_base_from: float) -> void:
	var fx := sin(wind_base_from)
	var fz := -cos(wind_base_from)
	var img := Image.create_empty(AMP_N, AMP_N, false, Image.FORMAT_RGBAF)
	for j in range(AMP_N):
		for i in range(AMP_N):
			var x := amp_min + float(i) * amp_cell
			var z := amp_min + float(j) * amp_cell
			var f := 0.0
			if land_sdf(x, z) < 5.0:
				while f < 480.0 and land_sdf(x + fx * f, z + fz * f) < 0.0:
					f += 12.0
			var k := (j * AMP_N + i) * 2
			var a := 0.22 + 0.78 * EnvState.smooth_step(0.0, 380.0, f)
			var sh := 0.42 + 0.58 * EnvState.smooth_step(10.0, 170.0, f)
			amp_grid[k] = a
			amp_grid[k + 1] = sh
			fetch_grid[j * AMP_N + i] = maxf(f, 12.0)
			img.set_pixel(i, j, Color(a, sh, hs_grid[j * AMP_N + i], tp_grid[j * AMP_N + i]))
	if amp_tex == null:
		amp_tex = ImageTexture.create_from_image(img)
	else:
		amp_tex.update(img)
	if route != null:
		route.reken_luwte(self, wind_base_from)


## Windgolven op de plas (GolfVeld, naar golfgroei.m en strijklengte.m): per cel de strijklengte (bovenwinds
## lopen tot de wal: onder de hogerwal ~0, voor de lagerwal het grootst, luwte achter eilanden vanzelf), de
## diepte (bodem uit ground_h) en daaruit Hs en Tp met de groeikrommen van Young & Verhagen. Opnieuw als wind
## of windrichting verandert. Zet ook Hs en Tp in amp_tex (kanaal b en a) voor de watershader.
func update_golfgroei(u10: float, wind_from: float) -> Vector2:
	if sdf_grid.is_empty() or (absf(u10 - _golf_wind.x) < 1e-3 and absf(wind_from - _golf_wind.y) < 1e-4):
		return golf_tp_bereik
	_golf_wind = Vector2(u10, wind_from)
	var up := Vector2(sin(wind_from), -cos(wind_from))     # bovenwinds (x oost, z zuid)
	var tp_lo := INF
	var tp_hi := 0.0
	for j in range(AMP_N):
		for i in range(AMP_N):
			var x := amp_min + float(i) * amp_cell
			var z := amp_min + float(j) * amp_cell
			var c := j * AMP_N + i
			var s0 := land_sdf(x, z)
			var f := 0.0
			if s0 < 0.0:
				# bovenwinds lopen tot de wal; stap zo groot als de afstand tot de dichtstbijzijnde wal
				var d := s0
				while d < 0.0 and f < SDF_SIZE * 1.5:
					f += maxf(-d, 1.0)
					d = land_sdf(x + up.x * f, z + up.y * f)
			strijk_grid[c] = f
			var diep := maxf(-bodem_op(x, z, s0) if s0 < 0.0 else 0.0, 0.3)
			var g := GolfVeld.golfgroei(u10, f, GolfVeld.DUUR_UUR, diep) if s0 < 0.0 else Vector2.ZERO
			hs_grid[c] = g.x
			tp_grid[c] = g.y
			if g.x > 0.01:
				tp_lo = minf(tp_lo, g.y)
				tp_hi = maxf(tp_hi, g.y)
	golf_tp_bereik = Vector2(tp_lo, tp_hi) if tp_hi > 0.0 else Vector2(0.5, 1.5)
	if amp_tex != null:
		# Niet amp_tex.get_image(): dat vraagt het plaatje terug aan de videokaart en wacht op de hoofddraad. Bij samen
		# zeilen verandert de wind op de rekendraad, waar de hoofddraad juist op wacht: dan staat het spel voorgoed stil.
		var img := Image.create_empty(AMP_N, AMP_N, false, Image.FORMAT_RGBAF)
		for j in range(AMP_N):
			for i in range(AMP_N):
				var k := (j * AMP_N + i) * 2
				img.set_pixel(i, j, Color(amp_grid[k], amp_grid[k + 1], hs_grid[j * AMP_N + i], tp_grid[j * AMP_N + i]))
		amp_tex.update(img)
	if route != null:
		route.reken_golven(self, u10, golf_tp_bereik, wind_from)
	return golf_tp_bereik


## Hs (m) en Tp (s) op een punt, bilineair zoals de shader de textuur leest.
func golf_at(x: float, z: float) -> Vector2:
	if route != null and x < Vaarroute.RAND_X:
		return Vector2(route.lees_amp(x, z, 2), route.lees_amp(x, z, 3))
	var fx := clampf((x - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var fz := clampf((z - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var i := int(floorf(fx))
	var j := int(floorf(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var k := j * AMP_N + i
	var hs := lerpf(lerpf(hs_grid[k], hs_grid[k + 1], u), lerpf(hs_grid[k + AMP_N], hs_grid[k + AMP_N + 1], u), v)
	var tp := lerpf(lerpf(tp_grid[k], tp_grid[k + 1], u), lerpf(tp_grid[k + AMP_N], tp_grid[k + AMP_N + 1], u), v)
	return Vector2(hs, tp)


func amp_at(x: float, z: float, channel: int) -> float:
	if route != null and x < Vaarroute.RAND_X:
		return route.lees_amp(x, z, channel)
	var fx := clampf((x - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var fz := clampf((z - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var i := int(floorf(fx))
	var j := int(floorf(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var k := (j * AMP_N + i) * 2 + channel
	var a := lerpf(amp_grid[k], amp_grid[k + 2], u)
	var b := lerpf(amp_grid[k + AMP_N * 2], amp_grid[k + AMP_N * 2 + 2], u)
	return lerpf(a, b, v)


func fetch_at(x: float, z: float) -> float:
	if route != null and x < Vaarroute.RAND_X:
		return 60.0      # smal water
	var fx := clampf((x - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var fz := clampf((z - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var i := int(floorf(fx))
	var j := int(floorf(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var k := j * AMP_N + i
	var a := lerpf(fetch_grid[k], fetch_grid[k + 1], u)
	var b := lerpf(fetch_grid[k + AMP_N], fetch_grid[k + AMP_N + 1], u)
	return lerpf(a, b, v)


func amp_scale(x: float, z: float) -> float:
	return clampf(-land_sdf(x, z) / 14.0, 0.15, 1.0) * amp_at(x, z, 0)


func shelter_at(x: float, z: float) -> float:
	return amp_at(x, z, 1)


## Bodem onder het water, m ten opzichte van dat water.
static func bodem(s: float) -> float:
	return maxf(-2.6, 0.12 + s * 0.11)


## Hetzelfde op een plek: met de dieptekaart als dit gebied die heeft.
func bodem_op(x: float, z: float, s: float) -> float:
	if _diepte_n == 0:
		return bodem(s)
	var cel := SDF_SIZE / _diepte_n
	var fx := clampf((x + SDF_SIZE * 0.5) / cel - 0.5, 0.0, _diepte_n - 1.001)
	var fz := clampf((z + SDF_SIZE * 0.5) / cel - 0.5, 0.0, _diepte_n - 1.001)
	var i := int(fx)
	var k := int(fz) * _diepte_n + i
	var d := lerpf(lerpf(diepte[k], diepte[k + 1], fx - i), lerpf(diepte[k + _diepte_n], diepte[k + _diepte_n + 1], fx - i), fz - int(fz))
	return minf(maxf(0.12 + s * 0.11, -0.3), -0.1 * d)      # de kaart is te grof voor de laatste meters bij de oever


## Kent deze kaart de echte (of geschatte) waterdiepte? De Kralingse Plas niet: daar volgt de bodem uit de afstand tot de wal.
func heeft_diepte() -> bool:
	return _diepte_n > 0


func _lees_extra(d: Dictionary) -> void:
	if d.has("diepte"):
		_diepte_n = int(d["diepte"]["n"])
		diepte = Marshalls.base64_to_raw(d["diepte"]["dm"])
	if d.has("ver"):
		_ver_n = int(d["ver"]["n"])
		_ver_half = float(d["ver"]["half"])
		_ver_stap = float(d["ver"]["stap"])
		_ver = Marshalls.base64_to_raw(d["ver"]["sdf"])
	for p: Array in d.get("grens", []):
		grens.append(Vector2(p[0], p[1]))
	for q: Array in d.get("droog", []):
		droog.append([Vector2(q[0], q[1]), Vector2(q[2], q[3]), Vector2(q[4], q[5]), Vector2(q[6], q[7])])


func _ver_sdf(x: float, z: float) -> float:
	var cel := _ver_half * 2.0 / _ver_n
	var i := clampi(int((x + _ver_half) / cel), 0, _ver_n - 1)
	var j := clampi(int((z + _ver_half) / cel), 0, _ver_n - 1)
	return _ver.decode_s8(j * _ver_n + i) * _ver_stap


## Geeft droog door aan een materiaal met shaders/route/droog.gdshaderinc.
func droog_naar(m: ShaderMaterial) -> void:
	if droog.is_empty():
		return
	m.set_shader_parameter("u_droog", droog.map(func(d: Array) -> Vector4: return Vector4(d[0].x, d[0].y, d[1].x, d[1].y)))
	m.set_shader_parameter("u_droog_dwars", droog.map(func(d: Array) -> Vector2: return d[2]))
	m.set_shader_parameter("u_droog_half", droog.map(func(d: Array) -> Vector2: return d[3]))


## Voor de shaders: [afstand tot de oever (m) buiten de kaart, halve maat], of leeg als het gebied door land omringd is.
func ver_beeld() -> Array:
	if _ver_n == 0:
		return []
	var f := PackedFloat32Array()
	f.resize(_ver_n * _ver_n)
	for i in f.size():
		f[i] = _ver.decode_s8(i) * _ver_stap
	return [ImageTexture.create_from_image(Image.create_from_data(_ver_n, _ver_n, false, Image.FORMAT_RF, f.to_byte_array())), _ver_half]


## Waterstand (m boven de plas): 0, behalve in de sluizen en op het water daarachter (Vaarroute).
func peil(x: float, z: float, t: float) -> float:
	return route.peil(x, z, t) if route != null and x < Vaarroute.BRUG_OOST else 0.0


## Hoogte van het wateroppervlak in de wereld, met golven. (EnvState.water_height is alleen de golf.)
func water_y(env: EnvState, x: float, z: float, t: float) -> float:
	return env.water_height(x, z, t) + peil(x, z, t)


func ground_h(x: float, z: float, s: float) -> float:
	if s < 0.0:
		return bodem_op(x, z, s) + (Vaarroute.peil_vast(x, z) if route != null else 0.0)
	if not _hoogte.is_empty() and kaart != Kaart.PLAS:
		return OmgevingData.hoogte_in(_hoogte, x, z)
	if OmgevingData.klaar():
		return OmgevingData.hoogte(x, z)      # echte hoogte van het land (AHN)
	var extra := 0.0
	if s > 14.0:
		extra = (EnvState.fbm2(x / 90.0, z / 90.0) - 0.5) * 1.1 * EnvState.smooth_step(14.0, 60.0, s)
	return 0.12 + minf(s, 14.0) * 0.045 + extra


func is_beach(x: float, z: float, s: float) -> bool:
	return s < 60.0 and lu_at(x, z) == 5


func is_city(x: float, z: float, s: float) -> bool:
	return lu_at(x, z) == 3 and s > 15.0


func is_villa(x: float, z: float, s: float) -> bool:
	return is_city(x, z, s) and s < 220.0


func forest_dens(x: float, z: float) -> float:
	var l := lu_at(x, z)
	if l == 1:
		return 0.75 + 0.25 * EnvState.vnoise(x / 40.0, z / 40.0)
	if l == 2:
		return 0.05
	if l == 4:
		return 0.0
	return 0.04


func place_on_land(x: float, z: float, min_s: float) -> Vector2:
	var px := x
	var pz := z
	for _i in range(60):
		if land_sdf(px, pz) >= min_s:
			break
		var g := land_grad(px, pz)
		px += g.x * 3.0
		pz += g.y * 3.0
	return Vector2(px, pz)
