class_name SchadeSysteem
extends RefCounted
## Van botsing naar blijvende schade. Zuivere spelregels zonder beeld: de speler gebruikt ze als hij alleen vaart, de server
## als je samen vaart. Staat = {"plekken": [...], "deuken": [...]} van één vlet (SpelerProfiel of NetVloot).
##
## Een plek (kras, schuurspoor of kapotte lak):
##   {id, zone, p, n, r, zaad, stap, gaaf, soort, ernst 0..1, hoek, tijd}. ernst: tot 0,35 alleen in de lak, tot 0,7 tot op de
##   grondverf, daarboven blank staal.
## Een deuk: {id, p, n, r, diep, zaad, tijd}. Alles boot-lokaal, dus het blijft op dezelfde plek zitten.
##
## Onderbouwd: energie komt uit de contactkracht van de fysica; deukdiepte volgt uit plastisch membraan, w = sqrt(E / (pi s t))
## met s = 235 MPa (gewoon scheepsstaal) en t = 3 mm. Geschat (proefondervindelijk): de hardheid per materiaal, de drempels, en
## ZICHT, waarmee een deuk iets dieper is dan de formule zodat je hem van de steiger kunt zien.

const VLOEI := 235.0e6             # Pa
const PLAAT := 0.003               # m
const ZICHT := 1.5
const DIEP_MAX := 0.05             # m
const E_KRAS := 28.0               # J na aftrek van materiaal en stootwil
const E_LAK := 70.0
const E_DEUK := 230.0
const F_SCHUUR := 320.0            # N, na aftrek: lichter glijden laat niets na
const MAX_PLEKKEN := 40
const MAX_DEUKEN := 14
const DICHTBIJ := 0.22             # m: hierbinnen wordt een oude plek erger in plaats van dat er één bij komt
const STOOTWIL := 0.22             # deel van de klap dat een stootwil doorlaat
const STOOT_X := [-1.0, 0.75]      # m, hier hangen ze (aan beide kanten)
const STOOT_R := 0.75

## Hoe hard het andere oppervlak is: deel van de energie dat in jouw boot gaat zitten.
const HARD := {"hout": 0.35, "staal": 1.0, "beton": 0.95, "vlet": 0.8, "boot": 0.6, "rubber": 0.05, "grond": 0.12, "trailer": 0.9}

static var _huid := {}


static func huid() -> Dictionary:
	if _huid.is_empty():
		_huid = JSON.parse_string(FileAccess.get_file_as_string("res://data/vlet_huid.json"))
	return _huid


## Punt en normaal op de romp: x langs de boot, kant +1 = stuurboord, hoog 0..1 (alleen de rode romp). [] = daar zit niets.
static func op_huid(zone: String, x: float, kant: float, hoog := 0.5) -> Array:
	var h := huid()
	var rijen: Array = h[zone]
	var i := clampi(roundi((x - float(h["van"])) / float(h["stap"])), 0, rijen.size() - 1)
	while (rijen[i] as Array).is_empty() and i != rijen.size() / 2:
		i += signi(rijen.size() / 2 - i)
	var rij: Array = rijen[i]
	if rij.is_empty():
		return []
	var q: Array = rij[clampi(roundi(hoog * (rij.size() - 1)), 0, rij.size() - 1)]
	var xx := float(h["van"]) + i * float(h["stap"])
	if absf(xx - x) < float(h["stap"]):
		xx = x
	return [Vector3(xx, q[0], q[1] * kant), Vector3(q[2], q[3], q[4] * kant).normalized()]


## Hoeveel laat een stootwil hier door? (1 = er hangt er geen)
static func stootwil(k: Dictionary) -> float:
	if not k.get("stoot", false) or absf(float(k["z"])) < 0.35:
		return 1.0
	var uit := 1.0
	for sx: float in STOOT_X:
		uit = minf(uit, lerpf(STOOTWIL, 1.0, smoothstep(STOOT_R * 0.6, STOOT_R, absf(float(k["x"]) - sx))))
	return uit


## Verwerk één gebeurtenis van SchadeMeter. Past staat aan en geeft wat er veranderde: [["plek"|"deuk", dict], ...].
static func verwerk(staat: Dictionary, k: Dictionary, tijd := 0) -> Array:
	var hard := float(HARD.get(k["mat"], 0.6)) * stootwil(k)
	var zaad := absi(hash([snappedf(k["x"], 0.01), snappedf(k["z"], 0.01), staat["plekken"].size(), staat["deuken"].size(), tijd])) % 100000
	var kant := 1.0 if float(k["z"]) >= 0.0 else -1.0
	var x := float(k["x"])
	var uit := []
	if k["soort"] == "schuur":
		var f := float(k["druk"]) * (0.4 + 0.6 * hard) * stootwil(k)
		if hard < 0.1 or f < F_SCHUUR:
			return []
		var ernst := clampf(0.10 + 0.5 * (f - F_SCHUUR) / 2600.0, 0.10, 0.62)
		_plek(staat, uit, {"zone": "geel" if zaad % 5 < 3 else "beige", "x": x, "kant": kant, "hoog": 0.8, "r": clampf(float(k["weg"]) * 0.55, 0.13, 0.22),
			"soort": "schuur" if zaad % 3 > 0 else "kras", "ernst": ernst, "hoek": 0.0}, zaad, tijd)
		return uit
	var e := float(k["e"]) * hard
	if e < E_KRAS:
		return []
	var schamp := clampf(absf(float(k.get("vt", 0.0))) / maxf(0.2, float(k["v"])), 0.0, 3.0)
	var ernst := clampf(0.12 + 0.30 * log(e / E_KRAS), 0.12, 1.0)
	var hoog := 0.75
	var zone := "geel"
	if k.get("wal", false):      # langs de grond: onderin
		zone = "rood"
		hoog = 0.0
	elif e < E_LAK:
		zone = "geel" if zaad % 4 < 3 else "beige"
	_plek(staat, uit, {"zone": zone, "x": x, "kant": kant, "hoog": hoog, "r": lerpf(0.13, 0.23, clampf(ernst, 0.0, 1.0)),
		"soort": "kras" if schamp > 1.0 or e < E_LAK else "schram", "ernst": ernst, "hoek": 0.25 * sin(zaad)}, zaad, tijd)
	if e >= E_LAK and zone == "geel":      # stevig: de plaat erboven of eronder mee
		_plek(staat, uit, {"zone": "rood", "x": x + 0.05 * sin(zaad * 1.7), "kant": kant, "hoog": 0.85 if zaad % 2 == 0 else 0.45, "r": lerpf(0.14, 0.24, ernst),
			"soort": "kras" if schamp > 1.0 else "schram", "ernst": maxf(0.15, ernst - 0.12), "hoek": 0.35 * sin(zaad * 2.3)}, zaad + 1, tijd)
	if e >= E_DEUK:
		_deuk(staat, uit, k, e - E_DEUK * 0.6, x, kant, hoog, zaad, tijd)
	return uit


static func _plek(staat: Dictionary, uit: Array, w: Dictionary, zaad: int, tijd: int) -> void:
	var q := op_huid(w["zone"], clampf(w["x"], -2.35, 2.4), w["kant"], w["hoog"])
	if q.is_empty():
		return
	var lijst: Array = staat["plekken"]
	var buur := {}
	var vol := lijst.size() >= MAX_PLEKKEN
	var bd := INF if vol else DICHTBIJ
	for p: Dictionary in lijst:
		if p["zone"] != w["zone"]:
			continue
		var af: float = RompVorm.vec(p["p"]).distance_to(q[0])
		if af < bd:
			bd = af
			buur = p
	if not buur.is_empty():      # nog een keer op dezelfde plek: die wordt erger
		var was := float(buur.get("ernst", 0.5))
		var nu := maxf(was, float(w["ernst"]))
		if w["soort"] != "schuur" and absf(was - w["ernst"]) < 0.25:
			nu = minf(1.0, nu + 0.06)
		if nu - was < 0.02 and int(buur.get("stap", 0)) == 0:
			return
		buur["ernst"] = snappedf(nu, 0.01)
		buur["stap"] = 0      # half gerepareerd en weer geraakt: opnieuw schuren
		buur["gaaf"] = false
		if w["soort"] == "schram":
			buur["soort"] = "schram"
		uit.append(["plek", buur])
		return
	if vol:
		return
	var p: Vector3 = q[0]
	var n: Vector3 = q[1]
	var nieuw := {"id": _id(staat), "zone": w["zone"], "p": [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)], "n": [snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(n.z, 0.001)],
		"r": snappedf(w["r"], 0.001), "zaad": zaad, "stap": 0, "gaaf": false, "soort": w["soort"], "ernst": snappedf(w["ernst"], 0.01), "hoek": snappedf(w["hoek"], 0.01), "tijd": tijd}
	lijst.append(nieuw)
	uit.append(["plek", nieuw])


## De gasbrander op een deuk: de lak erboven verbrandt tot op het staal. true = er veranderde iets.
static func verbrand(staat: Dictionary, deuk: Dictionary, tijd := 0) -> bool:
	var q := RompVorm.vec(deuk["p"])
	var beste := 0.5
	for i in 5:      # op_huid zoekt op hoogte 0..1: neem de hoogte die bij de deuk past
		var h := op_huid("rood", q.x, 1.0 if q.z >= 0.0 else -1.0, i / 4.0)
		var nu := op_huid("rood", q.x, 1.0 if q.z >= 0.0 else -1.0, beste)
		if not h.is_empty() and (nu.is_empty() or q.distance_to(h[0]) < q.distance_to(nu[0])):
			beste = i / 4.0
	var uit := []
	_plek(staat, uit, {"zone": "rood", "x": q.x, "kant": 1.0 if q.z >= 0.0 else -1.0, "hoog": beste, "r": clampf(float(deuk["r"]) * 0.95, 0.15, 0.24),
		"soort": "schram", "ernst": 0.95, "hoek": 0.0}, int(deuk["zaad"]) + 7, tijd)
	return not uit.is_empty()


static func diepte(e: float) -> float:
	return minf(DIEP_MAX, ZICHT * sqrt(maxf(0.0, e) / (PI * VLOEI * PLAAT)))


static func _deuk(staat: Dictionary, uit: Array, k: Dictionary, e: float, x: float, kant: float, hoog: float, zaad: int, tijd: int) -> void:
	var q := op_huid("rood", clampf(x, -2.35, 2.4), kant, hoog if hoog < 0.1 else (0.62 if zaad % 2 == 0 else 0.8))
	if q.is_empty():
		return
	var diep := diepte(e)
	var lijst: Array = staat["deuken"]
	var buur := {}
	var bd := 0.20 if lijst.size() < MAX_DEUKEN else INF
	for d: Dictionary in lijst:
		var af: float = RompVorm.vec(d["p"]).distance_to(q[0])
		if af < bd:
			bd = af
			buur = d
	if not buur.is_empty():      # dezelfde deuk, dieper (arbeid telt op, dus de diepten in het kwadraat)
		var was := float(buur["diep"])
		buur["diep"] = snappedf(minf(DIEP_MAX, sqrt(was * was + diep * diep)), 0.0005)
		buur["r"] = snappedf(maxf(buur["r"], _straal(buur["diep"])), 0.001)
		if float(buur["diep"]) > was:
			uit.append(["deuk", buur])
		return
	# de plaat buigt vooral loodrecht op zichzelf, een beetje mee met de richting van de klap
	var n: Vector3 = ((q[1] as Vector3) + Vector3(k["nx"], 0.0, k["nz"]) * 0.45).normalized()
	if n.dot(q[1]) < 0.5:
		n = q[1]
	var p: Vector3 = q[0]
	var nieuw := {"id": _id(staat), "p": [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)], "n": [snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(n.z, 0.001)],
		"r": snappedf(_straal(diep), 0.001), "diep": snappedf(diep, 0.0005), "zaad": zaad, "tijd": tijd}
	lijst.append(nieuw)
	uit.append(["deuk", nieuw])


static func _straal(diep: float) -> float:
	return clampf(0.15 + 3.6 * diep, 0.15, 0.33)


## Volgnummer binnen deze vlet; samen met het vaste nummer van de vlet is dat overal uniek.
static func _id(staat: Dictionary) -> int:
	var hoogst := int(staat.get("teller", 0))
	for lijst: String in ["plekken", "deuken"]:
		for p: Dictionary in staat[lijst]:
			hoogst = maxi(hoogst, int(p.get("id", 0)))
	staat["teller"] = hoogst + 1
	return hoogst + 1


## Niveau 0..5 van wat er veranderde, voor de melding aan de speler.
static func niveau(wijziging: Array) -> int:
	var uit := 0
	for w: Array in wijziging:
		if w[0] == "deuk":
			uit = maxi(uit, 3 if float(w[1]["diep"]) < 0.018 else (4 if float(w[1]["diep"]) < 0.035 else 5))
		else:
			uit = maxi(uit, 1 if float(w[1]["ernst"]) < 0.3 else 2)
	return uit


# ------------------------------------------------------------------ controle van gegevens van buiten (bestand of netwerk)
## Alleen nette, begrensde plekken en deuken blijven over. Alles wordt opnieuw opgebouwd: onbekende velden vallen weg.
static func keur(ruw: Variant) -> Dictionary:
	var uit := {"plekken": [], "deuken": []}
	if not ruw is Dictionary:
		return uit
	var pl: Variant = ruw.get("plekken")
	for p: Variant in (pl as Array).slice(0, MAX_PLEKKEN) if pl is Array else []:
		if not p is Dictionary or not _punt(p.get("p")) or not _richting(p.get("n")) or not str(p.get("zone")) in ["rood", "geel", "beige"]:
			continue
		uit["plekken"].append({"id": _heel(p.get("id"), 0, 1 << 30), "zone": str(p["zone"]), "p": _drie(p["p"]), "n": _drie(p["n"]), "r": _tal(p.get("r"), 0.08, 0.26, 0.2), "zaad": _heel(p.get("zaad"), 0, 1000000),
			"stap": _heel(p.get("stap"), 0, 7), "gaaf": p.get("gaaf") == true, "soort": str(p.get("soort")) if str(p.get("soort")) in ["schram", "kras", "schuur"] else "schram",
			"ernst": _tal(p.get("ernst"), 0.0, 1.0, 0.5), "hoek": _tal(p.get("hoek"), -1.6, 1.6, 0.0), "tijd": _heel(p.get("tijd"), 0, 1 << 40)})
	var dl: Variant = ruw.get("deuken")
	for p: Variant in (dl as Array).slice(0, MAX_DEUKEN) if dl is Array else []:
		if not p is Dictionary or not _punt(p.get("p")) or not _richting(p.get("n")):
			continue
		uit["deuken"].append({"id": _heel(p.get("id"), 0, 1 << 30), "p": _drie(p["p"]), "n": _drie(p["n"]), "r": _tal(p.get("r"), 0.1, 0.33, 0.2), "diep": _tal(p.get("diep"), 0.0, DIEP_MAX, 0.01),
			"zaad": _heel(p.get("zaad"), 0, 1000000), "tijd": _heel(p.get("tijd"), 0, 1 << 40)})
	return uit


static func _is_tal(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


static func _tal(v: Variant, a: float, b: float, anders: float) -> float:
	return clampf(float(v), a, b) if _is_tal(v) else anders


static func _heel(v: Variant, a: int, b: int) -> int:
	return clampi(int(clampf(float(v), -1e15, 1e15)), a, b) if _is_tal(v) else a


static func _punt(v: Variant) -> bool:
	return v is Array and v.size() == 3 and v.all(_is_tal) and absf(v[0]) < 3.2 and absf(v[1]) < 1.2 and absf(v[2]) < 1.2


static func _richting(v: Variant) -> bool:
	return v is Array and v.size() == 3 and v.all(_is_tal) and Vector3(v[0], v[1], v[2]).length() > 0.5 and Vector3(v[0], v[1], v[2]).length() < 1.5


static func _drie(v: Array) -> Array:
	return [float(v[0]), float(v[1]), float(v[2])]
