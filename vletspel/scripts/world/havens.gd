class_name Havens
extends RefCounted
## De jachthavens ten zuiden van Maasgroep 18 (Aeolus/WSVR, de kade langs de vaargeul naar de sluis, RZV): steigers en
## ligplaatsen uit data/havens.json (tools/kaart/maak_havens.py: OpenStreetMap en de luchtfoto van PDOK).
## Hier staan de gegevens, de botsing en waar je kunt lopen; het beeld maakt HavensBuilder.
##
## Het zijn honderden obstakels. Daarom staan ze niet in MaasgroepSite.obstacles(), maar in vakken: bij(x, z) geeft
## alleen wat in de buurt van dat punt ligt. Wie met BoatPhysics.static_obstacles botst, telt bij() erbij op.

const BESTAND := "res://data/havens.json"
const ECHT := "steigers.json"      # in de map van de kaart: de andere steigers en bruggetjes (BGT, tools/omgeving)
const VAK := 24.0        # m
const BEREIK := 16.0     # m rond een punt dat zeker meetelt (halve Avontuur is 12,5 m)
const DEK_H := 0.69      # bovenkant steigerdek, gelijk aan MaasgroepSite.JETTY_H

static var _gelezen := {}
static var _boten_echt := {}
static var _echt := {}      # kaart -> inhoud van ECHT

var steigers: Array = []     # [{"a", "b", "r"}] wereld-xz
var palen: Array = []        # [Vector2]
var kades: Array = []        # [[Vector2, Vector2]]
## [{"soort", "p": Vector2, "yaw", "lengte", "breed", "romp": Color, "doek": Color, "wal": 0 water, 1 bokken aan land, 2 vlonder}]
var boten: Array = []
var groot: Array = []         # woonboten en schepen van een andere kaart, zelfde vorm als boten
var woonboot := {}           # {"p", "yaw", "lengte", "breed"}
var klok := 0.0              # s, speltijd: daar draaien de sluisdeuren op (Vaarroute)
var route: Vaarroute = null
var pontons: Pontons = null    # oefenpontons (Harderhaven); draaien met de wind mee
var _botsing := {}           # Vector2i -> Array van capsules
var _dek := {}               # Vector2i -> Array van steigers


func _init(kaart := Kaart.PLAS) -> void:
	if kaart != Kaart.PLAS:      # daar komt alles uit de BGT
		_lees_echt(kaart)
		_lees_boten(kaart)
		return
	if _gelezen.is_empty() and FileAccess.file_exists(BESTAND):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BESTAND))
		if d is Dictionary:
			_gelezen = d
	if _gelezen.is_empty():
		push_warning("Havens: %s niet te lezen" % BESTAND)
		return
	for s: Array in _gelezen["steigers"]:
		var c := {"a": Vector2(s[0], s[1]), "b": Vector2(s[2], s[3]), "r": float(s[4]) * 0.5}
		steigers.append(c)
		_in_vakken(_botsing, c, BEREIK)
		_in_vakken(_dek, c, 0.0)
	_lees_echt(kaart)
	for w: Array in Vaarroute.vast():
		if w.size() < 3 or w[2]:
			_in_vakken(_botsing, w[0], BEREIK)
		if w[1]:
			_in_vakken(_dek, w[0], 0.0)
	for p: Array in _gelezen["palen"]:
		palen.append(Vector2(p[0], p[1]))
	for k: Array in _gelezen["kades"]:
		kades.append([Vector2(k[0], k[1]), Vector2(k[2], k[3])])
	for b: Array in _gelezen["boten"]:
		var boot := {"soort": str(b[0]), "p": Vector2(b[1], b[2]), "yaw": float(b[3]), "lengte": float(b[4]),
			"breed": float(b[4]) * float(_gelezen["breed"][b[0]]), "romp": Color.html(b[5]), "doek": Color.html(b[6]), "wal": int(b[7])}
		boten.append(boot)
		if boot["wal"] == 0:
			_in_vakken(_botsing, capsule(boot), BEREIK)
	var w: Array = _gelezen["woonboot"]
	woonboot = {"p": Vector2(w[0], w[1]), "yaw": float(w[2]), "lengte": float(w[3]), "breed": float(w[4])}
	_in_vakken(_botsing, capsule(woonboot), BEREIK)


## De losse steigers rond de plas: je botst ertegen en kunt erop lopen. Over de bruggetjes kun je alleen lopen.
## Altijd uit het bestand, ook op de server: iedereen botst tegen dezelfde steigers.
func _lees_echt(kaart: String) -> void:
	var pad := Kaart.map(kaart) + ECHT
	if not _echt.has(kaart) and OmgevingData.aan() and FileAccess.file_exists(pad):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(pad))
		if d is Dictionary:
			_echt[kaart] = d
	for soort: String in ["steigers", "bruggen"]:
		for s: Array in _echt.get(kaart, {}).get(soort, []):
			var c := {"a": Vector2(s[0], s[1]), "b": Vector2(s[2], s[3]), "r": float(s[4]) * 0.5, "h": float(s[5])}
			_in_vakken(_dek, c, 0.0)
			if soort == "steigers":
				_in_vakken(_botsing, c, BEREIK)


## Afgemeerde boten van een andere kaart, uit de luchtfoto (tools/harderhaven/maak_boten.py). Woonboten en schepen tekent de
## bouwer van die kaart; botsen doen ze allemaal.
func _lees_boten(kaart: String) -> void:
	var pad := Kaart.map(kaart) + "boten.json"
	if not _boten_echt.has(kaart) and FileAccess.file_exists(pad):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(pad))
		if d is Dictionary:
			_boten_echt[kaart] = d["boten"]
	var lijst: Array = _boten_echt.get(kaart, [])
	for i in lijst.size():
		var b: Array = lijst[i]
		var l := float(b[4])
		var br := clampf(float(b[5]), l * 0.26, l * 0.42) if b[0] == "boot" else float(b[5])
		var kl := Color.html(b[6])
		var soort: String = b[0]
		if soort == "boot":
			soort = ("d" if kl.v < 0.6 else "o") if l < 6.2 else "m" if br / l > 0.33 or l > 11.0 else "s"
		var boot := {"soort": soort, "p": Vector2(b[1], b[2]), "yaw": float(b[3]), "lengte": l, "breed": br,
			"romp": kl.lerp(Color.WHITE, 0.45) if soort != "d" else kl, "doek": Color("#27405e") if i % 3 else Color("#7a2a25"), "wal": 0}
		(boten if b[0] == "boot" else groot).append(boot)
		_in_vakken(_botsing, capsule(boot), BEREIK)


## Vaste dingen erbij (bruggen, bakens, geleidewerken): zelfde vorm als BoatPhysics.obstacles.
func voeg(vast: Array) -> void:
	for c: Dictionary in vast:
		_in_vakken(_botsing, c, BEREIK)


## Botsvorm van een boot: zelfde formaat als BoatPhysics.obstacles.
static func capsule(boot: Dictionary) -> Dictionary:
	var r := float(boot["breed"]) * 0.5
	var f := Vector2(cos(float(boot["yaw"])), -sin(float(boot["yaw"]))) * (float(boot["lengte"]) * 0.5 - r)
	var p: Vector2 = boot["p"]
	return {"a": p - f, "b": p + f, "r": r, "boot": true, "mat": "boot"}


static func _vak(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / VAK), floori(z / VAK))


static func _in_vakken(vakken: Dictionary, c: Dictionary, extra: float) -> void:
	var a: Vector2 = c["a"]
	var b: Vector2 = c["b"]
	var m := Vector2.ONE * (float(c["r"]) + extra)
	var van := a.min(b) - m
	var tot := a.max(b) + m
	var v0 := _vak(van.x, van.y)
	var v1 := _vak(tot.x, tot.y)
	for j in range(v0.y, v1.y + 1):
		for i in range(v0.x, v1.x + 1):
			var k := Vector2i(i, j)
			if not vakken.has(k):
				vakken[k] = []
			vakken[k].append(c)


## Vóór elke rekenstap: de sluisdeuren volgen de klok, de pontons de wind.
func zet_klok(env: EnvState) -> void:
	klok = env.sim_time
	if pontons != null:
		pontons.zet_wind(env.wind_base_from)


## Steigers en afgemeerde boten binnen BEREIK van (x, z) (en soms iets verder). Niet aanpassen: dit is de lijst zelf.
func bij(x: float, z: float) -> Array:
	var uit: Array = _botsing.get(_vak(x, z), [])
	if route != null and x < Vaarroute.BRUG_OOST and Vaarroute.sluis_bij(x, z):
		return uit + route.deuren_bij(x, z, klok)
	if pontons != null:
		var p := pontons.bij(x, z)
		if not p.is_empty():
			return uit + p
	return uit


## Waar geen bomen en riet horen: [[van, tot, straal]] langs de kades en rond de boten op de kant.
func kaal() -> Array:
	var uit: Array = []
	for k: Array in kades:
		uit.append([k[0], k[1], 3.0])
	for b: Dictionary in boten:
		if b["wal"] == 1:
			var c := capsule(b)
			uit.append([c["a"], c["b"], float(c["r"]) + 2.5])
	if not woonboot.is_empty():
		var w := capsule(woonboot)
		uit.append([w["a"], w["b"], float(w["r"]) + 3.0])
	return uit


## Hoogte van het steigerdek op (x, z), of NAN als hier geen steiger ligt.
func deck_h(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var ponton := pontons.dek_h(x, z) if pontons != null else NAN
	if not is_nan(ponton):
		return ponton
	for s: Dictionary in _dek.get(_vak(x, z), []):
		if Geometry2D.get_closest_point_to_segment(p, s["a"], s["b"]).distance_to(p) <= float(s["r"]):
			return float(s.get("h", DEK_H))
	return NAN
