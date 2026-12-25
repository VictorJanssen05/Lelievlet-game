class_name LesRobot
extends RefCounted
## Vaart een WSA-opdracht voor, met dezelfde knoppen als de speler: roer, twee schoten, fok over en zeilen strijken. Voor de
## knop "Kijk mee" en voor de test die controleert dat elke les en elk examen te halen is (tests/test_leerlijn.gd).

const KRUIS := 54.0               # graden van de wind bij opkruisen
const WENDT := 0.95               # m/s die je minstens nodig hebt voor een overstag

var _kant := 0.0                  # boeg waarover we kruisen (teken van rel)
var _wend := 0.0                  # bezig met overstag naar deze kant
var _wend_t := 0.0
var _rak := 0.0
var _i := 0.0
var _fase := 0
var _t := 0.0
var _mik := Vector2.ZERO
var _over := KRUIS - 5.0          # peiling van het doel waarbij we overstag gaan
var _opd: LesOpdracht


## Geeft terug hoeveel roer (-1..1); zet de schoten in inp.
func stuur(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	if o != _opd:
		_opd = o
		_fase = 0
		_t = 0.0
		_wend = 0.0
		_i = 0.0
		_over = 66.0 if o.soort in ["aanleg", "drenkeling"] else KRUIS - 5.0      # wie langzaam aankomt, verlijert meer
		_kant = signf(s.rel) if s.rel != 0.0 else 1.0
	_t += dt
	_rak += dt
	inp["jib_mode"] = "normal"
	inp["touch_rudder"] = false
	for z in ["main_hoist", "jib_hoist"]:
		if o.soort not in ["strijk", "aanleg", "anker"]:
			inp[z] = 1.0
	return call("_" + o.soort, inp, o, s, phys, dt)


func _schoten(inp: Dictionary, groot: float, fok: float, dt: float) -> void:
	inp["sheet"] = move_toward(float(inp["sheet"]), clampf(groot, 0.0, 1.0), dt * 0.5)
	inp["jib_sheet"] = move_toward(float(inp["jib_sheet"]), clampf(fok, 0.0, 1.0), dt * 0.5)


func _trim(inp: Dictionary, s: LesStand, dt: float) -> void:
	var g := LesStand.goede_schoot(s.hoek)
	_schoten(inp, g, g, dt)


## Roer om op koers rel (graden van de wind) te komen, zonder door de wind te draaien.
func _houd(rel: float, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	var f := deg_to_rad(wrapf(rel - s.rel, -180.0, 180.0))
	_i = clampf(_i + f * dt, -0.4, 0.4)
	return clampf((f * 2.2 + _i * 0.7) * (1.0 if s.u > -0.05 else -1.0) + phys.r * 1.4, -1.0, 1.0) * 0.47


## Ga door de wind naar de andere boeg. Geeft het roer terug, of NAN als hij klaar is.
func _wending(inp: Dictionary, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	_wend_t += dt
	var voorbij := s.rel * _wend
	if voorbij > 46.0:
		_kant = _wend
		_wend = 0.0
		_rak = 0.0
		_i = 0.0
		return NAN
	if _wend_t > 22.0:
		_kant = signf(s.rel)
		_wend = 0.0
		_rak = 0.0
		return NAN
	_schoten(inp, 0.16, 0.2, dt)
	if voorbij > 0.0 and voorbij < 38.0:
		inp["jib_mode"] = "bak"
	if voorbij > 30.0:
		return _houd(_wend * 58.0, s, phys, dt)
	return _wend * 0.47 * (1.0 if s.u > -0.02 else -1.0)


## Vaar naar een punt; kruist op als het in de wind ligt.
func _ga(naar: Vector2, inp: Dictionary, s: LesStand, phys: BoatPhysics, dt: float, half := INF, hx := 0.0) -> float:
	if _wend != 0.0:
		var w := _wending(inp, s, phys, dt)
		if not is_nan(w):
			return w
	var b := s.peiling(naar)
	_trim(inp, s, dt)
	if s.hoek < 40.0 and s.u < 0.4:      # stil in de wind: fok bak
		inp["jib_mode"] = "bak"
		inp["sheet"] = 1.0
		return signf(s.rel) * 0.47 * (1.0 if s.u >= 0.0 else -1.0)
	if absf(b) < KRUIS:
		var over := -b * _kant > _over      # op de andere boeg haal je hem
		var rand := (s.p.x - hx) * _kant > half - 7.0
		if (over or rand or (_over < 60.0 and _rak > 40.0 and -b * _kant > 25.0)) and s.u > WENDT and _rak > 4.0:
			_wend = -_kant
			_wend_t = 0.0
		return _houd(_kant * KRUIS, s, phys, dt)
	if b * s.rel < 0.0 and absf(b) + s.hoek < 180.0:      # aan de andere kant van de wind
		if s.u > (1.12 if _opd.soort == "drenkeling" else WENDT) and s.hoek < 75.0:
			_wend = signf(b)
			_wend_t = 0.0
		return _houd(signf(s.rel) * 58.0, s, phys, dt)
	_kant = signf(b)
	return _houd(b, s, phys, dt)


func _vaar(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	return _gijpend(inp, s, _ga(o.doel(), inp, s, phys, dt, float(o.d.get("geul", INF)), float(o.d.get("geul_x", 0.0))), dt)


## Komt de wind bijna recht van achteren, dan de schoot eerst binnen.
func _gijpend(inp: Dictionary, s: LesStand, r: float, dt: float) -> float:
	if s.hoek > 163.0 and _wend == 0.0:
		inp["sheet"] = move_toward(float(inp["sheet"]), 0.12, dt * 0.9)
		if float(inp["sheet"]) > 0.35:
			return r * 0.25
	return r


func _koers(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	var k := _kant
	if o.d.has("boeg"):
		k = 1.0 if o.d["boeg"] == "links" else -1.0
	var wil := k * clampf((float(o.d["van"]) + float(o.d["tot"])) * 0.5, KRUIS, 165.0)
	_trim(inp, s, dt)
	return _houd(wil, s, phys, dt)


func _overstag(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	if _wend != 0.0:
		var w := _wending(inp, s, phys, dt)
		if not is_nan(w):
			return w
	_trim(inp, s, dt)
	if s.u > 1.25 and s.hoek < 65.0 and _rak > 7.0 and o._keer < int(o.d.get("keer", 1)):
		_wend = -signf(s.rel)
		_wend_t = 0.0
	return _houd(signf(s.rel) * (KRUIS + 2.0), s, phys, dt)


func _gijp(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	if _fase == 0:      # afvallen tot bijna voor de wind, schoot erbij
		_mik = Vector2(signf(s.rel), 0.0)
		_trim(inp, s, dt)
		if s.hoek > 160.0:
			_fase = 1
		return _houd(_mik.x * 166.0, s, phys, dt)
	if _fase == 1:
		inp["sheet"] = move_toward(float(inp["sheet"]), 0.1, dt * 0.45)
		if float(inp["sheet"]) < 0.13:
			_fase = 2
			_t = 0.0
		return _houd(_mik.x * 168.0, s, phys, dt)
	# schoot binnen houden tot de giek over is, dan pas vieren
	var over := s.giek * _mik.x < -2.0
	if over:
		inp["sheet"] = move_toward(float(inp["sheet"]), LesStand.goede_schoot(s.hoek), dt * 0.4)
	inp["jib_sheet"] = LesStand.goede_schoot(s.hoek)
	if _t > 25.0:      # niet gelukt: nog eens
		_fase = 0
	return _houd(-_mik.x * ((160.0 if bool(o.d.get("plat", false)) else 145.0) if over else 146.0), s, phys, dt)


func _vaart(inp: Dictionary, _o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	_trim(inp, s, dt)
	return _houd(signf(s.rel) * clampf(s.hoek, 60.0, 130.0), s, phys, dt)


## Vaart regelen met de schoot: te hard = los, te langzaam = aan.
func _regel(inp: Dictionary, s: LesStand, wil: float, dt: float) -> void:
	var g := LesStand.goede_schoot(s.hoek)
	var doe := g if s.u < wil else 1.0
	_schoten(inp, doe, doe, dt * 1.4)


func _tempo(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	_regel(inp, s, (float(o.d["van"]) + float(o.d["tot"])) * 0.5, dt)
	return _houd(signf(s.rel) * 62.0, s, phys, dt)


func _stop(inp: Dictionary, _o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	_schoten(inp, 1.0, 1.0, dt * 2.0)
	return _houd(signf(s.rel) * (35.0 if s.u > 0.5 else 55.0), s, phys, dt)


## Deinzen: punt in de wind tot je stil ligt, dan achteruit, punt recht in de wind houden (roer werkt andersom).
func _deins(inp: Dictionary, _o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	_schoten(inp, 0.06, 1.0, dt * 2.0)     # grootzeil strak werkt als een windvaan, een strakke fok duwt de punt weg
	var f := deg_to_rad(-s.rel)
	return clampf((f * 2.5) * (1.0 if s.u > 0.0 else -1.0) + phys.r * 1.6, -1.0, 1.0) * 0.6


func _vlaag(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	_trim(inp, s, dt)
	if s.helling > float(o.d["max_helling"]) * 0.6:
		inp["sheet"] = move_toward(float(inp["sheet"]), 0.8, dt * 0.9)
	return _houd(signf(s.rel) * 60.0, s, phys, dt)


func _aanleg(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	if str(o.d["wal"]) == "lager":
		return _lagerwal(inp, o, s, phys, dt)
	var af := o._tot_steiger(s)
	var mik := o.doel() - Vector2(0.0, LesOpdracht.BOEG + 0.2)
	if str(o.d.get("manier", "")) == "opschieter":
		return _opschieter(inp, o, s, phys, dt)
	var naar := _aanloop(mik, inp, s, phys, dt)
	if not is_nan(naar):
		return naar
	var ver := s.p.distance_to(mik)
	_regel(inp, s, clampf(0.28 + 0.075 * ver, 0.3, 1.3), dt)
	if af < 2.2:      # klein boogje de wind in
		_schoten(inp, 1.0, 1.0, dt * 2.0)
		return _houd(signf(s.rel) * 20.0, s, phys, dt)
	return _op_lijn(mik, s, phys, dt)


## Zorgt dat we schuin onder het doel komen, zo dat het aan de wind te halen is met ruimte om langzaam te varen. NAN = we
## liggen op die lijn (_fase 2).
func _aanloop(mik: Vector2, inp: Dictionary, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	var b := s.peiling(mik)
	var ver := s.p.distance_to(mik)
	if _fase == 2:
		if (absf(b) < 46.0 and ver > 5.0) or s.p.y > mik.y + 1.8 or absf(b) > 105.0:
			_fase = 1
		else:
			return NAN
	if _wend == 0.0 and b * s.rel > 0.0 and absf(b) > 55.0 and absf(b) < 86.0 and s.hoek < 88.0 and ver < 36.0:
		_fase = 2
		return NAN
	if _wend == 0.0 and absf(b) >= 86.0:      # te hoog: eerst eronder komen
		return _ga(mik + Vector2((signf(s.p.x - mik.x) if s.p.x != mik.x else 1.0) * 22.0, -11.0), inp, s, phys, dt)
	return _ga(mik, inp, s, phys, dt)


## Wie langzaam vaart, verlijert: iets hoger sturen dan het doel.
func _op_lijn(mik: Vector2, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	var b := s.peiling(mik)
	return _houd(signf(s.rel) * clampf(absf(b) - 9.0, 49.0, 75.0), s, phys, dt)


## Opschieter: met halve wind langs, op het laatst hard de wind in draaien en uitglijden.
func _opschieter(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	var uitglij := float(o.d.get("uitglij", 5.0))
	var naast := o.doel().x - s.p.x
	var k := _kant if _fase != 0 else signf(naast) if absf(naast) > 10.0 else signf(s.rel)
	var draai := o.doel() - Vector2(k * 4.0, LesOpdracht.BOEG + uitglij)
	if _fase == 0 and s.rel * k < 0.0:      # we varen er nog vandaan
		return _ga(draai, inp, s, phys, dt)
	if _fase == 0:
		if absf(s.p.x - draai.x) < 1.5 or (s.p.x - draai.x) * k > 0.0:
			_fase = 1
			_kant = k
		else:
			if s.u < 1.6:
				_trim(inp, s, dt)
			if s.u > 1.35:
				_schoten(inp, 1.0, 1.0, dt)
			return _houd(clampf(s.peiling(draai), -115.0, 115.0), s, phys, dt)
	_schoten(inp, 1.0, 1.0, dt * 2.0)
	return _houd(clampf(s.peiling(o.doel()), -25.0, 25.0), s, phys, dt)


## Lagerwal: bovenwinds zeilen strijken, daarna op de wind naar de wal drijven.
func _lagerwal(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	var hoog := o.doel() + Vector2(0.0, 22.0)
	if _fase == 0:
		if absf(s.p.x - hoog.x) < 4.0 and s.p.y > o.doel().y + 14.0:
			_fase = 1
		else:
			return _ga(hoog, inp, s, phys, dt)
	inp["main_hoist"] = 0.0
	if s.groot_op > 0.05:
		_schoten(inp, 1.0, 1.0, dt * 2.0)
		return _houd(signf(s.rel) * 40.0, s, phys, dt)
	inp["jib_hoist"] = 0.0
	var af := o._tot_steiger(s)
	if af < 4.0:      # opdraaien, dwars op de wind naar de wal drijven
		return _houd(signf(s.rel) * 90.0, s, phys, dt)
	var voor := signf(s.rel) * 6.0 if float(o.d.get("lengte", LesOpdracht.STEIGER)) < 10.0 else 0.0      # na het opdraaien schuif je nog door
	return _houd(clampf(s.peiling(o.doel() + Vector2(-voor, 3.0)), -180.0, 180.0), s, phys, dt)


func _afvaart(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	if _fase == 0:
		if s.hoek > 62.0:
			_fase = 1
		inp["jib_mode"] = "bak" if s.hoek < 50.0 else "normal"
		_schoten(inp, 1.0, 0.2, dt * 2.0)
		return signf(s.rel) * 0.47 * (1.0 if s.u >= 0.0 else -1.0)
	_trim(inp, s, dt)
	return _houd(signf(s.rel) * float(o.d.get("koers", 95.0)), s, phys, dt)


## Man over boord: afvallen tot voor de wind, oploeven, en aan de wind met losse zeilen naar de drenkeling.
func _drenkeling(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	var hier := o.doel()
	var naast := hier - Vector2(0.0, 1.8)      # iets onder hem: dan ligt hij aan loef
	if _fase == 0:
		_kant = signf(s.rel)
		_schoten(inp, 0.9, 0.9, dt * 2.0)
		if s.p.y < hier.y - 13.0:
			_fase = 1
			_kant = signf(s.rel)
		return _houd(_kant * 160.0, s, phys, dt)
	if _fase == 1 and _wend == 0.0 and _t > 30.0 and s.p.distance_to(naast) < 9.0 and s.u > 0.8:      # te hard langs hem: nog een rondje
		_fase = 0
		_t = 0.0
	if s.hoek > 100.0 and _fase == 1 and _wend == 0.0:      # oploeven over dezelfde boeg, niet gijpen
		_trim(inp, s, dt)
		return _houd(_kant * 60.0, s, phys, dt)
	var naar := _aanloop(naast, inp, s, phys, dt)
	if not is_nan(naar):
		return naar
	_regel(inp, s, clampf(0.12 + 0.065 * s.p.distance_to(naast), 0.35, 1.3), dt)
	return _op_lijn(naast, s, phys, dt)


func _strijk(inp: Dictionary, o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	var z := str(o.d["zeil"])
	if z != "fok":
		inp["main_hoist"] = 0.0
	if z != "groot":
		inp["jib_hoist"] = 0.0
	_schoten(inp, 1.0, 1.0, dt * 2.0)
	return _houd(signf(s.rel) * 45.0, s, phys, dt)


func _hijs(inp: Dictionary, _o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	_schoten(inp, 1.0, 1.0, dt * 2.0)
	return _houd(signf(s.rel) * 50.0, s, phys, dt)


## De punt in de wind houden met losse zeilen. Het anker laten zakken doet wie de robot gebruikt.
func _anker(inp: Dictionary, _o: LesOpdracht, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	_schoten(inp, 1.0, 1.0, dt * 2.0)
	return _houd(0.0, s, phys, dt)
