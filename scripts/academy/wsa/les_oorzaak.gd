class_name LesOorzaak
extends RefCounted
## Waarom ging het mis? Bij de grote manoeuvres (aanleggen, man over boord, overstag, gijpen) begint een fout vaak eerder dan
## waar je hem merkt. Deze klasse onthoudt de vaarroute van één opdracht en zoekt de oorzaak. Voor aanleggen en man over boord
## doet Caspers RootCauseAnalyzer het rekenwerk; hier kiezen we wat bij de fout past en zeggen we het in de taal van het niveau.
##
## Teksten: data/leerlijn/oorzaken.json, per oorzaak "makkelijk" (WSA 1 en 2) en "zeiler" (WSA 3 en 4), elk [wat, beter].
## Staat er voor een niveau niets, dan slaan we die oorzaak daar over (een fok die je niet zelf bedient, is niet jouw fout).

const SOORTEN := ["aanleg", "drenkeling", "overstag", "gijp"]
const DICHTBIJ := 40.0          # m: van daar af telt de aanloop naar de steiger; opkruisen ervoor hoort er niet bij
const LOS := ["HW-RC-SLIP-LOOSE", "HW-RC-SHORT-EARLY", "HW-RC-SHORT-WIND"]
const GROOT := 45.0             # m: verder van de drenkeling is het rondje zelf de oorzaak
const RUIM := ["HW-SPD-BROAD", "HW-SPD-LATE-TACK", "HW-RC-LATE-TACK", "HW-RC-SHOOT"]      # hoort zo bij een opschieter

static var _teksten: Dictionary = {}

var _spoor: Array = []
var _soort := ""
var _opdracht: LesOpdracht
var _t := 0.0
var _draai_af := NAN             # opschieter: zo ver van de steiger draaide je de wind in


static func teksten() -> Dictionary:
	if _teksten.is_empty():
		_teksten = JSON.parse_string(FileAccess.get_file_as_string("res://data/leerlijn/oorzaken.json"))
	return _teksten


func _init(o: LesOpdracht) -> void:
	_opdracht = o
	_soort = o.soort


## Na elke rekenstap.
func neem(s: LesStand, phys: BoatPhysics, env: EnvState, inp: Dictionary, dt: float) -> void:
	if not _soort in SOORTEN:
		return
	_t += dt
	var n := _spoor.size()
	var naar := _opdracht.doel() - s.p
	match _soort:
		"aanleg":
			var af := _opdracht._tot_steiger(s)
			RootCauseAnalyzer.record_sample(_spoor, _t, phys, env, inp, maxf(0.0, af), -naar.x if str(_opdracht.d["wal"]) == "lager" else 0.0)
			if s.hoek > 60.0:
				_draai_af = NAN
			elif is_nan(_draai_af) and s.hoek < 50.0:
				_draai_af = af
			if _spoor.size() > n:
				_spoor[-1]["ver"] = naar.length()
		"drenkeling":
			RootCauseAnalyzer.record_sample(_spoor, _t, phys, env, inp, -1.0, 0.0, naar.length(), rad_to_deg(absf(s.boeg.angle_to(naar))))
		_:
			RootCauseAnalyzer.record_sample(_spoor, _t, phys, env, inp)
	if _spoor.size() > n:
		_spoor[-1]["hoek"] = s.hoek


## De oorzaak bij deze fout (de sleutel uit LesOpdracht.fout, of "te_hard" / "gemist"): {id, wat, beter}, of {} als we het niet weten.
func zoek(fout: String, s: LesStand, wind: float, niveau: int, hulp: ZeilHulp) -> Dictionary:
	if _spoor.size() < 4:
		return {}
	var ids: Array[String] = []
	match _soort:
		"aanleg":
			ids = _aanleg(fout, s, wind)
		"drenkeling":
			ids = _drenkeling(fout, s, wind)
		"overstag":
			ids = _overstag(fout)
		"gijp":
			pass
	if fout == "klapgijp":
		ids = [_klapgijp(hulp)]
	elif _soort == "gijp":
		ids.assign({"verkeerd": ["GY-KANT"], "plat": ["GY-PLAT"]}.get(fout, []))
	for id in ids:
		var t: Array = (teksten().get(id, {}) as Dictionary).get("makkelijk" if niveau <= 2 else "zeiler", [])
		if not t.is_empty():
			return {"id": id, "wat": t[0], "beter": t[1]}
	return {}


func _aanleg(fout: String, s: LesStand, wind: float) -> Array[String]:
	# met vaart langs de steiger schieten is ook te hard
	var hard := fout in ["te_hard", "tik"] or (fout == "gemist" and s.v > 0.7)
	if not hard and not fout in ["marge", "zeil", "gemist"]:
		return []
	var opschieter := str(_opdracht.d.get("manier", "")) == "opschieter"
	if opschieter and not is_nan(_draai_af):
		return ["OPS-LAAT" if hard else "OPS-VROEG"]
	var eind := _laatste_stuk()
	var som := RootCauseAnalyzer.summarize_trace(eind, wind)
	var lager := str(_opdracht.d["wal"]) == "lager"
	# een tik of botsing: dan telt alleen waarom je zo hard ging, niet waar je uitkwam
	var klap := maxf(_opdracht._aankomst, 0.9) if hard else 0.0
	var m := {"wal": "lager" if lager else "hoger", "clearance_m": maxf(0.0, _opdracht._tot_steiger(s)), "speed_ms": klap if hard else minf(s.v, 0.5),
		"normal_speed_ms": klap, "impact_ms": klap, "angle_deg": absf(90.0 - s.hoek) if lager else 0.0, "along_err_m": absf(s.p.x + s.boeg.x * LesOpdracht.BOEG * 0.8 - _opdracht.doel().x),
		"tack_required": false, "tack_done": int(som.get("tack_count", 0)) > 0, "main_hoist": s.groot_op, "jib_hoist": s.fok_op, "end_twa_abs_deg": s.hoek, "wind_ms": wind}
	var ids := _ids(RootCauseAnalyzer.diagnose_dock(m, som))
	if fout == "zeil":
		return ["LW-RC-MAIN"]
	if float(som["avg_final_sheet"]) < 0.6:      # te vroeg losgelaten kan alleen als ze ook los waren
		ids.assign(ids.filter(func(id: String) -> bool: return not id in LOS))
	if opschieter:
		ids.assign(ids.filter(func(id: String) -> bool: return not id in RUIM))
	return ids


func _drenkeling(fout: String, s: LesStand, wind: float) -> Array[String]:
	if fout == "lij":
		return ["MOB-LEE"]
	if not fout in ["hard", "tijd", "gemist"]:
		return []
	var som := RootCauseAnalyzer.summarize_trace(_spoor, wind)
	if float(som["max_dist_mob_m"]) > GROOT:
		return ["MOB-WIDE"]
	return _ids(RootCauseAnalyzer.diagnose_mob({"dist_m": _opdracht.doel().distance_to(s.p), "speed_ms": maxf(s.v, 0.85) if fout == "hard" else minf(s.v, 0.5), "windward_ok": true}, som))


## Overstag: hoe begon je aan de draai, en bleef je sturen?
func _overstag(fout: String) -> Array[String]:
	if not fout in ["mislukt", "traag", "in_wind"]:
		return []
	# de laatste keer dat de boot vanaf aan de wind de wind in draaide
	var b := -1
	for i in range(1, _spoor.size()):
		if float(_spoor[i]["hoek"]) < 45.0 and float(_spoor[i - 1]["hoek"]) >= 45.0 and signf(float(_spoor[i]["twa"])) == signf(float(_spoor[i - 1]["twa"])):
			b = i
	if b < 0:
		return []
	var in_wind := _spoor.slice(b).filter(func(x: Dictionary) -> bool: return float(x["hoek"]) < 45.0)
	var begin: Dictionary = _spoor[maxi(0, b - 7)]      # een tel voor de draai
	var roer := 0.0
	var meest := 0.0
	for x: Dictionary in in_wind:
		roer += absf(float(x["rud"])) / in_wind.size()
		meest = maxf(meest, absf(float(x["rud"])))
	if float(_spoor[b]["sh"]) > 0.55:
		return ["OV-SCHOOT"]
	if float(begin["u"]) < 0.9:
		return ["OV-VAART"]
	if fout != "traag" and roer < 0.2:
		return ["OV-LOS"]
	if meest > 0.7:
		return ["OV-ROER"]
	return []


## Klapgijp: nooit aangetrokken, te vroeg weer los, of te snel gedraaid voor de hulp.
func _klapgijp(hulp: ZeilHulp) -> String:
	if hulp.wending and hulp.zeilen != "los":
		return "GY-SNEL"
	for x: Dictionary in _spoor.slice(-80):      # de laatste 12 s
		if float(x["sh"]) < 0.3:
			return "GY-VROEG"
	return "GY-SCHOOT"


func _laatste_stuk() -> Array:
	var i := _spoor.size() - 1
	while i > 0 and float(_spoor[i - 1]["ver"]) < DICHTBIJ:
		i -= 1
	return _spoor.slice(i)


static func _ids(diagnose: Dictionary) -> Array[String]:
	var uit: Array[String] = []
	for x: Dictionary in diagnose["items"]:
		uit.append(str(x["id"]))
	return uit
