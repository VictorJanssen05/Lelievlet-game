class_name LesLoop
extends RefCounted
## Eén les of examen van begin tot eind: de rij opdrachten, de hulp, de fouten en de uitslag. Kent geen beeld en geen scène.
## WsaMode gebruikt hem in het spel, tests/test_leerlijn.gd zonder beeld.

const KLAP := 0.45               # schoot verder uit dan dit terwijl de giek overkomt = klapgijp

signal gebeurd(soort: String, tekst: String)      # "klaar" (opdracht), "opnieuw", "einde"

var les: Dictionary
var veld: Oefenveld
var hulp := ZeilHulp.new()
var stand := LesStand.new()
var melder := ManoeuvreDetector.new()
var opdrachten: Array[LesOpdracht] = []
var nu := 0
var af := false
var _stoten: Array = []
var _giek := 0.0                 # kant waar de giek stond (teken)
var _strak := 0.0                # s sinds de schoot voor het laatst binnen was
var _terug := {}                 # waar je opnieuw begint als het misgaat


func _init(l: Dictionary, v: Oefenveld) -> void:
	les = l
	veld = v
	for d: Dictionary in l["opdrachten"]:
		opdrachten.append(LesOpdracht.new(d))


func opdracht() -> LesOpdracht:
	return opdrachten[mini(nu, opdrachten.size() - 1)]


## Zet de boot op het begin van de les.
func begin(phys: BoatPhysics, env: EnvState, inp: Dictionary) -> void:
	var b: Dictionary = les["start"]
	leg_neer(phys, env, inp, {"p": Vector2(float(b["op"][0]), float(b["op"][1])), "rel": float(b["koers"]), "u": float(b.get("vaart", 1.2)),
		"groot": float(b.get("groot", 1.0)), "fok": float(b.get("fok", 1.0))})
	_begin_opdracht()


func leg_neer(phys: BoatPhysics, env: EnvState, inp: Dictionary, waar: Dictionary) -> void:
	var w := veld.naar_wereld(waar["p"])
	phys.reset_state(w.x, w.y, veld.kompas(waar["rel"]))
	phys.u = float(waar["u"])
	phys.main_hoist = float(waar["groot"])
	phys.jib_hoist = float(waar["fok"])
	var s := LesStand.goede_schoot(absf(float(waar["rel"])))
	inp["sheet"] = s if float(waar["u"]) > 0.3 else 1.0
	inp["jib_sheet"] = inp["sheet"]
	inp["rif"] = 0.0      # elke les begint met de gewone zeilen
	inp["stormfok"] = false
	phys.zet_rif(0.0)
	phys.zet_stormfok(false)
	inp["main_hoist"] = waar["groot"]
	inp["jib_hoist"] = waar["fok"]
	inp["jib_mode"] = "normal"
	inp["player"] = 0.0
	inp["rudder"] = 0.0
	inp["board"] = 1.0
	inp["crew_trim_x"] = 0.0
	inp["auto_hike"] = true
	inp["bailing"] = false
	inp["touch_rudder"] = false
	melder.reset()
	_stoten.clear()
	stand.lees(phys, env, veld, inp)
	hulp.begin(inp)
	_giek = 0.0
	stand.t = 0.0
	_terug = waar


func _begin_opdracht() -> void:
	if opdracht().soort == "drenkeling" and not opdracht().d.has("bij"):      # hij valt overboord waar de boot nu is
		var o := opdracht()
		var plek := stand.p - stand.boeg * 4.0
		o.d = o.d.merged({"bij": [plek.x, plek.y]})
	var h: Dictionary = (les.get("hulp", {}) as Dictionary).duplicate()
	h.merge(opdracht().d.get("hulp", {}), true)
	hulp.stel_in(h)
	hulp._koers = NAN


## De steigers van deze les als botsbare vorm voor BoatPhysics.obstacles.
func obstakels() -> Array:
	var uit := []
	for s: Dictionary in steigers():
		uit.append({"a": s["a"], "b": s["b"], "r": CourseLoader.JETTY_WIDTH * 0.5})
	return uit


func steigers() -> Array:
	var uit := []
	var gehad := []
	for d: Dictionary in les["opdrachten"] + les.get("steigers", []):
		if not d.has("wal"):
			continue
		var m := Vector2(float(d["bij"][0]), float(d["bij"][1]))
		if m in gehad:
			continue
		gehad.append(m)
		var kant := 1.0 if d["wal"] == "hoger" else -1.0
		var half := float(d.get("lengte", LesOpdracht.STEIGER)) * 0.5
		var hart := m + Vector2(0.0, kant * CourseLoader.JETTY_WIDTH * 0.5)
		uit.append({"a": veld.naar_wereld(hart - Vector2(half, 0.0)), "b": veld.naar_wereld(hart + Vector2(half, 0.0)),
			"midden": veld.naar_wereld(m), "uit": -veld.op * kant, "langs": veld.rechts, "lengte": half * 2.0, "wal": d["wal"]})
	return uit


## Afstand tot de steiger voor de hulp, of INF.
func tot_steiger() -> float:
	var o := opdracht()
	return o._tot_steiger(stand) if o.soort == "aanleg" and not o.gemist(stand) else INF


func stil_mag() -> bool:
	if opdracht().soort == "aanleg":      # te vroeg stil: dan mag de computer de boot weer op gang helpen
		return tot_steiger() < 2.0
	return opdracht().soort in ["stop", "deins", "drenkeling", "strijk", "hijs", "tempo"]


func stoot(v: float) -> void:
	_stoten.append({"type": "stoot", "v": v})


## Na elke rekenstap van de boot.
func stap(phys: BoatPhysics, env: EnvState, inp: Dictionary, dt: float) -> void:
	if af:
		return
	hulp.gijp_af = opdracht().soort == "gijp"
	stand.lees(phys, env, veld, inp)
	stand.t += dt
	melder.update_from_physics(phys, env, dt, inp)
	var g: Array = melder.pop_events().filter(func(e: Dictionary) -> bool: return not e["type"] in ["gijp", "klapgijp"])
	g.append_array(_gijpen(dt))
	g.append_array(_stoten)
	_stoten.clear()
	var o := opdracht()
	o.stap(stand, dt, g)
	if o.mislukt:
		gebeurd.emit("opnieuw", o.tip)
	elif o.klaar:
		_terug = {"p": stand.p, "rel": stand.rel, "u": maxf(0.0, stand.u), "groot": roundf(stand.groot_op), "fok": roundf(stand.fok_op)}
		var tip := o.tip
		nu += 1
		if nu >= opdrachten.size():
			af = true
			gebeurd.emit("einde", tip)
		else:
			_begin_opdracht()
			gebeurd.emit("klaar", tip)


## Is de giek overgekomen met de wind van achteren? Netjes of niet hangt af van hoe ver de schoot nog uit stond. De melder van
## het manoeuvrelab kijkt naar hoe ver de giek zwaaide, en mist daardoor juist de rustige gijp met een strakke schoot.
## Met een strakke schoot staat de giek bijna in het midden, dus telt of de schoot kort daarvoor binnen was.
func _gijpen(dt: float) -> Array:
	_strak = 0.0 if stand.schoot <= KLAP else _strak + dt
	if absf(stand.giek) < 4.0 or stand.groot_op < 0.5 or stand.t < 2.0:
		return []
	var was := _giek
	_giek = signf(stand.giek)
	if was == 0.0 or was == _giek or stand.hoek < 95.0:
		return []
	return [{"type": "klapgijp" if _strak > 4.0 else "gijp"}]


## Deze opdracht opnieuw, vanaf de plek waar hij begon. Te hard aangelegd kost een punt.
func opnieuw(phys: BoatPhysics, env: EnvState, inp: Dictionary) -> void:
	var oud := opdracht()
	var vers := LesOpdracht.new(oud.d)
	if oud.mislukt:
		vers.fout("te_hard", "De eerste keer ging je te hard naar de steiger.")
	elif not oud.fouten.is_empty() or oud.t > 5.0:
		vers.fout("opnieuw", "Je begon deze opdracht opnieuw.")
	opdrachten[nu] = vers
	leg_neer(phys, env, inp, _terug)
	_begin_opdracht()


## 0..3: gemiddelde van alle opdrachten.
func gemiddeld() -> float:
	var som := 0.0
	for o in opdrachten:
		som += o.punten
	return som / opdrachten.size()


func sterren() -> int:
	return clampi(roundi(gemiddeld()), 1, 3) if af else 0


## Examen: alles gedaan en gemiddeld netjes genoeg.
func geslaagd() -> bool:
	return af and gemiddeld() >= float(les.get("eis", 0.0)) - 0.001


## Hooguit n verschillende verbeterpunten.
func tips(n := 2) -> Array[String]:
	var uit: Array[String] = []
	for o in opdrachten:
		if o.tip != "" and o.punten < 3 and not o.tip in uit and uit.size() < n:
			uit.append(o.tip)
	return uit
