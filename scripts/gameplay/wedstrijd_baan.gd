class_name WedstrijdBaan
extends RefCounted
## Legt de drie wedstrijdbanen uit het hoofdmenu op het water, passend bij de wind en de vorm van de plas. Het
## resultaat is een ruwe baan zoals CourseLoader.parse() hem leest: dezelfde boeien, poorten en regels als een parkoers.

const RAKKEN: Array[int] = [160, 120, 80]      # m van de lijn tot de loefboei; de langste die past
const LIJN := 50.0                                  # m breed
const VRIJ := 25.0                                  # m water rond boeien en lijn
const STRALEN: Array[float] = [300.0, 220.0, 160.0]   # m, hoe ver het rondje hooguit reikt; de grootste die past
const KRUISRUIMTE := 40.0                           # m aan weerskanten van een rak in de wind, om te kunnen kruisen
const HOEKEN := 6                                   # boeien van het rondje over de plas


static func maak(id: String, lake: LakeData, wind_van: float) -> Dictionary:
	return _rondje(lake, wind_van) if id == "R-PLAS" else _kruisbaan(id, lake, wind_van)


## Up-and-down en driehoek: de lijn dwars op de wind, de loefboei recht bovenwinds.
static func _kruisbaan(id: String, lake: LakeData, wind_van: float) -> Dictionary:
	var op := CourseLoader.compass_to_dir(wind_van)
	var dwars := Vector2(-op.y, op.x)                  # rechts als je de wind in kijkt
	var thuis := Vector2(float(lake.start_point.get("x", 0.0)), float(lake.start_point.get("z", 0.0)))
	var havens := Havens.new()
	for rak: int in RAKKEN:
		for r in range(0, 1300, 60):
			for k in maxi(1, r / 30):
				var s := thuis + Vector2.from_angle(TAU * k / maxi(1, r / 30)) * r
				if _vrij(lake, havens, _punten(id, s, op, dwars, rak)):
					return _baan(id, wind_van, s, op, _poorten(id, s, op, dwars, rak, rad_to_deg(wind_van)))
	return {}


static func _gijpboei(s: Vector2, op: Vector2, dwars: Vector2, rak: float) -> Vector2:
	return s + op * rak * 0.5 - dwars * rak * 0.5


static func _poorten(id: String, s: Vector2, op: Vector2, dwars: Vector2, rak: float, op_deg: float) -> Array:
	var loef := s + op * rak
	var uit := [_lijn("start", s, op_deg, "Startlijn")]
	if id == "R-DRIEHOEK":
		uit += [_boei(loef, "Loefboei"), _boei(_gijpboei(s, op, dwars, rak), "Gijpboei"), _boei(s + op * 25.0, "Lijboei"),
			_lijn("finish", loef + dwars * 20.0, op_deg, "Finish", 40.0)]
		return uit
	var ontwijk := NetRace.ontwijkboei(loef, op, rak)
	uit += [_boei(loef, "Loefboei, ronde 1"), _boei(ontwijk, "Ontwijkboei, ronde 1"), _lijn("gate", s, op_deg + 180.0, "Lijpoort"),
		_boei(loef, "Loefboei, ronde 2"), _boei(ontwijk, "Ontwijkboei, ronde 2"), _lijn("finish", s, op_deg + 180.0, "Finish")]
	return uit


static func _punten(id: String, s: Vector2, op: Vector2, dwars: Vector2, rak: float) -> Array[Vector2]:
	var onder := s - op * (NetRace.ACHTER_LIJN + 30.0)
	var uit: Array[Vector2] = [s + dwars * LIJN * 0.5, s - dwars * LIJN * 0.5, onder, onder + dwars * 20.0, onder - dwars * 20.0]
	for i in 11:
		uit.append(s + op * rak * i / 10.0)
	if id == "R-DRIEHOEK":
		var g := _gijpboei(s, op, dwars, rak)
		uit += [g, (g + s) * 0.5, (g + s + op * rak) * 0.5, s + op * rak + dwars * 40.0] as Array[Vector2]
	else:
		uit.append(NetRace.ontwijkboei(s + op * rak, op, rak))
	return uit


static func _vrij(lake: LakeData, havens: Havens, punten: Array[Vector2]) -> bool:
	for p in punten:
		if lake.land_sdf(p.x, p.y) > -VRIJ or not havens.bij(p.x, p.y).is_empty():
			return false
	return true


## Rondje over de plas: vanuit het midden zes kanten op, zo ver als het water reikt. Alle boeien links van je.
static func _rondje(lake: LakeData, wind_van: float) -> Dictionary:
	var havens := Havens.new()
	var beste: Array[Vector2] = []
	var lengte := 0.0
	var op_wind := CourseLoader.compass_to_dir(wind_van)
	for ver: float in STRALEN:
		for mx in range(-300, 301, 100):
			for mz in range(-300, 301, 100):
				var hoeken := _hoeken(lake, havens, Vector2(mx, mz), op_wind, ver)
				var l := 0.0
				for i in hoeken.size():
					l += hoeken[i].distance_to(hoeken[(i + 1) % hoeken.size()])
				if l > lengte:
					lengte = l
					beste = hoeken
		if not beste.is_empty():
			break
	if beste.is_empty():
		return {}
	# start op het rak waar de wind het meest van opzij komt
	var rak := 0
	var dwarst := INF
	for i in beste.size():
		var d := (beste[(i + 1) % beste.size()] - beste[i])
		var s := absf(d.normalized().dot(CourseLoader.compass_to_dir(wind_van)))
		if s < dwarst and d.length() > 110.0:
			dwarst = s
			rak = i
	var a := beste[rak]
	var b := beste[(rak + 1) % beste.size()]
	var op := (b - a).normalized()
	var midden := a.lerp(b, 0.5)
	var graden := rad_to_deg(CourseLoader.dir_to_compass(op))
	var poorten := [_lijn("start", midden, graden, "Startlijn", 36.0)]
	for i in beste.size():
		poorten.append(_boei(beste[(rak + 1 + i) % beste.size()], "Boei %d" % (i + 1), 35.0, 40.0))
	poorten.append(_lijn("finish", midden, graden, "Finish", 36.0))
	return _baan("R-PLAS", wind_van, midden, op, poorten)


## Zes hoeken rond m, tegen de klok in (noorden boven), met overal vrij water ertussen. Leeg als het hier te krap is.
static func _hoeken(lake: LakeData, havens: Havens, m: Vector2, op_wind: Vector2, ver: float) -> Array[Vector2]:
	var uit: Array[Vector2] = []
	for i in HOEKEN:
		var d := Vector2.from_angle(-TAU * i / HOEKEN)
		var r := 0.0
		while r < ver and _vrij(lake, havens, [m + d * (r + 20.0)] as Array[Vector2]):
			r += 20.0
		if r < 80.0:
			return []
		uit.append(m + d * (r - 10.0))
	for i in uit.size():
		var p := uit[i]
		var q := uit[(i + 1) % uit.size()]
		var langs := (q - p).normalized()
		var kruisen := langs.dot(op_wind) > cos(deg_to_rad(50.0))
		var opzij := Vector2(-langs.y, langs.x) * KRUISRUIMTE
		for k in range(1, 20):
			var c := p.lerp(q, k / 20.0)
			var nodig: Array[Vector2] = [c]
			if kruisen:
				nodig += [c + opzij, c - opzij] as Array[Vector2]
			if not _vrij(lake, havens, nodig):
				return []
	return uit


static func _boei(p: Vector2, naam: String, straal := 20.0, draai := 70.0) -> Dictionary:
	return {"type": "mark", "x": p.x, "z": p.y, "rounding": "port", "radius": straal, "sweep_deg": draai, "label": naam}


static func _lijn(soort: String, p: Vector2, graden: float, naam: String, breed := LIJN) -> Dictionary:
	return {"type": soort, "x": p.x, "z": p.y, "width": breed, "heading_deg": graden, "label": naam}


static func _baan(id: String, wind_van: float, s: Vector2, op: Vector2, poorten: Array) -> Dictionary:
	return {"id": id, "name": id, "anchor": "world", "wind": {"from_deg": rad_to_deg(wind_van)},
		"start": {"x": s.x - op.x * NetRace.ACHTER_LIJN, "z": s.y - op.y * NetRace.ACHTER_LIJN, "heading_deg": rad_to_deg(wind_van) + 90.0},
		"gates": poorten, "penalties": {"buoy_hit_s": 5}, "stars": {"3": 1, "2": 2, "1": 3600}, "time_limit_s": 3600}
