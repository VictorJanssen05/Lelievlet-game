class_name LesOpdracht
extends RefCounted
## Eén opdracht in een WSA-les of examen ("vaar naar de boei", "ga overstag", "leg aan"). Kijkt elke rekenstap of hij klaar is
## en hoe netjes het ging: 3 punten = netjes, 2 = goed, 1 = gelukt. Puur rekenwerk op LesStand, dus zonder scène te testen.
##
## Soorten (veld "soort" in data/leerlijn/*.json):
##   vaar       naar [x, y], straal            koers     van/tot graden van de wind, sec
##   overstag   keer, min_vaart                gijp      keer, plat (true = van voor de wind naar voor de wind)
##   vaart      ms, sec                        tempo     van/tot m/s, sec
##   stop       sec                            deins     lengtes
##   vlaag      sec, max_helling               aanleg    bij [x, y], wal hoger/lager, breed, manier
##   afvaart    weg (m van de steiger)         drenkeling bij [x, y]
##   strijk     zeil groot/fok/beide           hijs      zeil
##   anker      sec (vast aan een strakke lijn)

const LENGTE := 5.7               # m, over alles
const BOEG := 2.85                # m van het midden tot de punt
const HALF_BREED := 1.0
const STIL := 0.35                # m/s
const HARD := 0.8                 # m/s, zo hard mag je de steiger niet raken
const STEIGER := 14.0             # m lang, als de les niets anders zegt

var d: Dictionary
var soort := ""
var klaar := false
var mislukt := false              # te hard aangelegd: opnieuw
var deel := 0.0                   # 0..1, voor de voortgangsbalk
var punten := 0
var fouten: Array[String] = []    # wat er misging, in gewone taal
var tip := ""                     # wat er beter kan
var oorzaak := {}                 # waardoor het misging: {id, wat, beter}, van LesOorzaak
var t := 0.0                      # s bezig
var _houd := 0.0
var _keer := 0
var _begin := Vector2.ZERO
var _laagste := INF               # minste vaart tijdens een wending
var _wending_t := 0.0
var _v_was := 0.0
var _aankomst := -1.0             # m/s waarmee je bij de steiger of drenkeling kwam
var _ruim := false                # kwam ruimer dan halve wind aan (opschieter)
var _in_wind := 0.0
var _gemeld := {}
var _rel_was := 0.0
var _max_helling := 0.0


func _init(def: Dictionary) -> void:
	d = def
	soort = str(def["soort"])


func doel() -> Vector2:
	var a: Array = d.get("naar", d.get("bij", [0, 0]))
	return Vector2(float(a[0]), float(a[1]))


func heeft_doel() -> bool:
	return d.has("naar") or d.has("bij")


## Iets wat minder netjes ging. Dezelfde fout telt één keer per opdracht.
func fout(id: String, tekst: String) -> void:
	if klaar or _gemeld.has(id):
		return
	_gemeld[id] = true
	fouten.append(tekst)


func stap(s: LesStand, dt: float, gebeurd: Array) -> void:
	if klaar or mislukt:
		return
	if t == 0.0:
		_begin = s.p
		_rel_was = s.rel
	t += dt
	_let_op(s, dt, gebeurd)
	call("_" + soort, s, dt, gebeurd)
	_rel_was = s.rel
	_v_was = s.v


## Fouten die bij elke opdracht tellen.
func _let_op(s: LesStand, dt: float, gebeurd: Array) -> void:
	for e: Dictionary in gebeurd:
		if e["type"] == "klapgijp":
			fout("klapgijp", "Klapgijp: haal eerst de schoot in.")
	_max_helling = maxf(_max_helling, s.helling)
	if s.helling > 27.0:
		fout("scheef", "De boot ging te scheef: laat de schoot los in een vlaag.")
	if soort in ["stop", "deins", "aanleg", "drenkeling", "strijk", "hijs", "afvaart", "anker"]:
		return
	_in_wind = _in_wind + dt if s.hoek < 35.0 and s.v < 0.4 else 0.0
	if _in_wind > 6.0:
		fout("in_wind", "Je bleef stil in de wind liggen: maak eerst vaart.")


func _af(basis: int, wat := "") -> void:
	klaar = true
	deel = 1.0
	punten = clampi(basis - fouten.size(), 1, 3)
	tip = fouten[0] if not fouten.is_empty() else wat


func _vaar(s: LesStand, _dt: float, _g: Array) -> void:
	var ver := maxf(1.0, _begin.distance_to(doel()))
	var nog := s.p.distance_to(doel())
	deel = maxf(deel, clampf(1.0 - nog / ver, 0.0, 1.0))
	if d.has("geul") and absf(s.p.x - float(d.get("geul_x", 0.0))) > float(d["geul"]):
		fout("geul", "Je kwam buiten de vaargeul: ga eerder overstag.")
	if nog < float(d.get("straal", 8.0)):
		var traag := t > float(d.get("tijd", 9999.0))
		_af(2 if traag else 3, "Het kan sneller: houd de zeilen bol en vaar niet te dicht bij de wind." if traag else "")


func _koers(s: LesStand, dt: float, _g: Array) -> void:
	var goed := s.hoek >= float(d["van"]) and s.hoek <= float(d["tot"]) and s.u > 0.5
	if d.has("boeg"):      # "links" = wind van links (bakboord)
		goed = goed and (s.rel > 0.0) == (d["boeg"] == "links")
	if goed:
		_houd += dt
	elif _houd > 1.5:
		_houd = maxf(0.0, _houd - dt * 0.5)
		fout("koers", "Je week van je koers af: kijk naar een punt op de wal.")
	deel = _houd / float(d["sec"])
	if deel >= 1.0:
		_af(3)


func _overstag(s: LesStand, dt: float, g: Array) -> void:
	if s.hoek < 45.0 or _wending_t > 0.0:
		_laagste = minf(_laagste, s.v)
	for e: Dictionary in g:
		if e["type"] == "overstag":
			_keer += 1
			_wending_t = 0.001
		elif e["type"] == "overstag_mislukt":
			fout("mislukt", "Je kwam niet door de wind: maak meer vaart en draai door.")
	if _wending_t > 0.0:
		_wending_t += dt
	var nodig := int(d.get("keer", 1))
	deel = (_keer + (0.0 if s.hoek > 45.0 else 0.5)) / (nodig + 0.5)
	# klaar als de boot na de laatste wending weer vaart
	if _keer >= nodig and _wending_t > 1.0 and s.hoek > 40.0 and s.u > 0.7:
		var net := _laagste >= float(d.get("min_vaart", 0.0)) and _wending_t < float(d.get("vlot", 99.0))
		_af(3 if net else 2, "" if net else "Je verloor veel vaart: draai rustig en houd de zeilen strak.")


func _gijp(s: LesStand, dt: float, g: Array) -> void:
	for e: Dictionary in g:
		if e["type"] in ["gijp", "klapgijp"]:
			_keer += 1
			_wending_t = 0.001
		elif e["type"] == "overstag":
			fout("verkeerd", "Dat was overstag. Gijpen doe je met de wind van achteren.")
	var nodig := int(d.get("keer", 1))
	if _wending_t > 0.0:
		_wending_t += dt
		if _wending_t < 6.0 and bool(d.get("plat", false)) and s.hoek < 135.0:
			fout("plat", "Je draaide te ver door: houd de wind recht achter.")
	deel = _keer / (nodig + 0.3)
	if _keer >= nodig and _wending_t > 3.0:
		_af(3)


func _vaart(s: LesStand, dt: float, _g: Array) -> void:
	_houd = _houd + dt if s.u >= float(d["ms"]) else maxf(0.0, _houd - dt)
	deel = clampf(s.u / float(d["ms"]) * 0.6 + 0.4 * _houd / float(d.get("sec", 3.0)), 0.0, 1.0)
	if _houd >= float(d.get("sec", 3.0)):
		_af(3)


func _tempo(s: LesStand, dt: float, _g: Array) -> void:
	var goed := s.u >= float(d["van"]) and s.u <= float(d["tot"]) and s.hoek < 100.0
	if goed:
		_houd += dt
	elif _houd > 1.0:
		_houd = maxf(0.0, _houd - dt * 0.5)
		fout("tempo", "De vaart ging op en neer: doe kleine beetjes schoot.")
	deel = _houd / float(d["sec"])
	if deel >= 1.0:
		_af(3)


func _stop(s: LesStand, dt: float, _g: Array) -> void:
	_houd = _houd + dt if s.v < STIL else maxf(0.0, _houd - dt)
	deel = clampf(_houd / float(d["sec"]), 0.0, 1.0)
	if deel >= 1.0:
		var ver := s.p.distance_to(doel()) if heeft_doel() else 0.0
		_af(3 if ver < float(d.get("straal", 15.0)) else 2, "" if ver < float(d.get("straal", 15.0)) else "Je lag wat ver van de boei.")


func _deins(s: LesStand, dt: float, _g: Array) -> void:
	if s.u < -0.05:
		_houd += -s.u * dt
	var nodig := float(d["lengtes"]) * LENGTE
	if _houd > 1.0 and s.u > 0.5:
		fout("deins", "Je ging weer vooruit: houd de punt recht in de wind.")
		_houd = 0.0
	deel = clampf(_houd / nodig, 0.0, 1.0)
	if deel >= 1.0:
		_af(3)


func _vlaag(s: LesStand, dt: float, _g: Array) -> void:
	if s.helling > float(d["max_helling"]):
		fout("vlaag", "In een vlaag ging je te scheef: laat meteen wat schoot los.")
	if s.v > 0.8:
		_houd += dt
	deel = _houd / float(d["sec"])
	if deel >= 1.0:
		_af(3)


## Afstand van de romp tot de rand van de steiger. De steiger ligt dwars op de wind; bij hogerwal lig je eronder.
## Aanleggen: voorbij het eind van de steiger gevaren?
func gemist(s: LesStand) -> bool:
	var x := s.p.x - doel().x
	return absf(x) > float(d.get("lengte", STEIGER)) * 0.5 + 3.0 and signf(x) * s.boeg.x > -0.35 and _tot_steiger(s) < 9.0


func _tot_steiger(s: LesStand) -> float:
	var kant := 1.0 if str(d.get("wal", "hoger")) == "hoger" else -1.0
	var steekt := BOEG * absf(s.boeg.y) + HALF_BREED * absf(s.boeg.x)
	return (doel().y - s.p.y) * kant - steekt


func _aanleg(s: LesStand, dt: float, g: Array) -> void:
	var af := _tot_steiger(s)
	var opzij := absf((s.p.x + s.boeg.x * BOEG * 0.8) - doel().x)
	var langs := opzij < float(d.get("lengte", STEIGER)) * 0.5
	deel = maxf(deel, clampf(1.0 - s.p.distance_to(doel()) / maxf(1.0, _begin.distance_to(doel())), 0.0, 0.95))
	if af > 3.0 and af < 25.0 and s.hoek > 75.0:
		_ruim = true
	for e: Dictionary in g:
		if e["type"] == "stoot" and langs:
			_aankomst = maxf(_aankomst, float(e["v"]))
			if float(e["v"]) >= HARD:
				mislukt = true
				tip = "Te hard! Laat de zeilen eerder los."
				return
	if not langs or af > 1.3 or af < -2.5:
		_houd = 0.0
		return
	if _aankomst < 0.0:
		_aankomst = 0.0
	if s.v < STIL:
		_houd += dt
	if _houd < 1.0:
		return
	if d["wal"] == "lager" and s.groot_op > 0.5:
		fout("zeil", "Aan lagerwal strijk je het grootzeil voordat je aanlegt.")
	if str(d.get("manier", "")) == "opschieter" and not _ruim:
		fout("manier", "Bij een opschieter kom je met halve wind en draai je op het laatst de wind in.")
	if _aankomst > float(d.get("zacht", 0.5)):
		fout("tik", "Je tikte de steiger flink aan: iets eerder remmen.")
	if opzij > float(d.get("marge", 99.0)):
		fout("marge", "Je lag naast de plek: mik eerder op de oranje streep.")
	_af(3)


func _afvaart(s: LesStand, _dt: float, g: Array) -> void:
	for e: Dictionary in g:
		if e["type"] == "stoot" and t > 4.0 and float(e["v"]) > 0.25:
			fout("steiger", "Je raakte de steiger: wacht tot de punt goed weg wijst.")
	var ver := s.p.distance_to(_begin)
	deel = clampf(ver / float(d["weg"]), 0.0, 1.0)
	if ver >= float(d["weg"]) and s.u > 0.5:
		_af(3)


func _drenkeling(s: LesStand, _dt: float, _g: Array) -> void:
	var r := doel() - s.p
	var langs := clampf(r.dot(s.boeg), -BOEG, BOEG)
	var af := (r - s.boeg * langs).length() - HALF_BREED
	deel = clampf(1.0 - r.length() / 40.0, 0.0, 0.95) if t > 15.0 else 0.0
	if af > 2.2:
		_gemeld.erase("nu")
		return
	if s.v > 0.75:
		if not _gemeld.has("nu") and s.v > 1.0 and t > 12.0:
			_gemeld["nu"] = true
			fout("hard", "Je kwam te hard langs: laat de zeilen eerder los.")
		return
	if t < 8.0:
		return      # net overboord
	var dwars := Vector2(s.boeg.y, -s.boeg.x)      # rechts van de boot
	var aan_loef := r.dot(dwars) * (-signf(s.rel)) > -0.4
	if not aan_loef:
		fout("lij", "Pak iemand op aan de kant waar de wind vandaan komt.")
	if t > float(d.get("tijd", 9999.0)):
		fout("tijd", "Het duurde lang: draai meteen en houd je rondje klein.")
	_af(3)


func _strijk(s: LesStand, _dt: float, _g: Array) -> void:
	var z := str(d["zeil"])
	var nog := maxf(s.groot_op if z != "fok" else 0.0, s.fok_op if z != "groot" else 0.0)
	deel = 1.0 - nog
	if nog < 0.05:
		_af(3)


func _hijs(s: LesStand, _dt: float, _g: Array) -> void:
	var z := str(d["zeil"])
	deel = minf(s.groot_op if z != "fok" else 1.0, s.fok_op if z != "groot" else 1.0)
	if deel > 0.95:
		_af(3)


## Ankeren: punt in de wind, stilliggen, anker laten zakken, achteruit drijven tot de lijn strak staat.
func _anker(s: LesStand, dt: float, _g: Array) -> void:
	if not s.anker:
		if _keer > 0:
			fout("los", "Het anker ging te vroeg op: wacht tot de lijn strak staat.")
		_keer = 0
		_houd = 0.0
		deel = (0.2 if s.hoek < 30.0 else 0.0) + (0.2 if s.v < STIL else 0.0)
		return
	if _keer == 0:
		_keer = 1
		if s.u > 0.5:
			fout("vaart", "Je voer nog. Laat het anker pas zakken als je stilligt.")
		if s.hoek > 40.0:
			fout("hoek", "Leg eerst de punt in de wind, en laat dan het anker zakken.")
	if s.lijn_strak and s.v < 0.7:
		_houd += dt
	deel = 0.5 + 0.5 * minf(1.0, _houd / float(d["sec"]))
	if _houd >= float(d["sec"]):
		_af(3)
