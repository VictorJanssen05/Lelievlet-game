class_name ManoeuvreDetector
extends RefCounted
## WP-1.2 — Live herkenning van zeilkoersen en zeilmanoeuvres.
##
## Pure logica: leest alleen de toestand van de boot (BoatPhysics) en de wind (EnvState)
## en verandert zelf niets aan de natuurkunde. Geen UI, geen nodes.
##
## Gebruik in de game (elke physics-stap):
##     detector.update_from_physics(phys, env, dt, input_state)
##     for e in detector.pop_events():
##         print(e["type"], " ", e["tekst"])
## of luister naar het signaal `manoeuvre(event)`.
##
## Wat wordt herkend:
##   - Koers (in de wind / aan de wind / halve wind / ruime wind / voor de wind) + wind van bakboord/stuurboord
##   - "overstag"      boeg gaat door de wind, boot komt op de andere boeg vrij
##   - "overstag_mislukt" boeg door de wind maar terugvallen op de oude boeg (of blijven hangen)
##   - "gijp"          giek gaat gecontroleerd over bij ruime/voor de wind
##   - "klapgijp"      giek slaat hard om (grote klap op de grootschoot)
##   - "oploeven"      minstens 20° hoger aan de wind gaan op dezelfde boeg
##   - "afvallen"      minstens 20° lager (ruimer) gaan op dezelfde boeg
##   - "opstoppen"     in de wind schieten tot (bijna) stilstand
##   - "bijliggen"     fok bak, boot ligt rustig dwars stil (en "bijliggen_einde")
##
## Elk event is een Dictionary met minstens: type, tekst, t (sim-tijd), koers.
## Hoeken: compass-conventie (0 = Noord, 90° = Oost), zoals BoatPhysics.get_compass_heading()
## en EnvState.wind_from.

signal manoeuvre(event: Dictionary)
signal koers_gewijzigd(nieuwe_koers: int, oude_koers: int)

enum Koers { IN_DE_WIND, AAN_DE_WIND, HALVE_WIND, RUIME_WIND, VOOR_DE_WIND }

const KOERS_NAMEN: Array[String] = ["in de wind", "aan de wind", "halve wind", "ruime wind", "voor de wind"]
## Bovengrens van |ware windhoek| (graden) per koers; voor de wind is alles daarboven.
const KOERS_GRENZEN: Array[float] = [35.0, 70.0, 110.0, 150.0]
const KOERS_HYSTERESE_DEG := 4.0

# --- Overstag ---
const OVERSTAG_KLAAR_DEG := 35.0        # |TWA| op de nieuwe boeg waarmee de wending af is
const OVERSTAG_MAX_DUUR_S := 25.0       # langer in de wind hangen = mislukt

# --- Gijp / klapgijp ---
const GIEK_ZIJDE_DEG := 12.0            # giek moet minstens zoveel uit het midden staan om een kant te hebben
const GIJP_MIN_TWA_DEG := 95.0          # giek-wissel bij een ruimere koers dan dit = gijp (anders: overstag)
const GIJP_VENSTER_S := 1.2             # na de giek-wissel zo lang de zwaai en klap meten
const GIEK_GESCHIEDENIS_S := 2.5        # zo ver terugkijken naar waar de giek vandaan kwam
## Klapgijp = de giek zwaait over een grote hoek (grootschoot ver uit) óf slaat razendsnel om.
## (De grootschoot-klap zelf, gybe_roll_Nm, zit bij elke giek-wissel al snel tegen zijn maximum
##  en zegt daarom weinig over hoe hard het was; we geven hem wel mee in het event.)
const KLAPGIJP_ZWAAI_DEG := 65.0        # totale giekzwaai (oude kant + nieuwe kant)
const KLAPGIJP_GIEKSNELHEID := 3.0      # rad/s
const GIEK_INSCHIK_S := 2.0             # na een reset eerst de giek laten uitwaaien voordat een kant telt

# --- Oploeven / afvallen ---
const DRAAI_MIN_DEG := 20.0             # minimale koersverandering
const DRAAI_START_RATE := 3.0           # graden/s waarmee een draai begint te tellen
const DRAAI_STIL_S := 1.5               # zo lang stil op koers = draai afgerond

# --- Opstoppen ---
const OPSTOP_START_MS := 1.0            # moet eerst echt varen
const OPSTOP_STIL_MS := 0.3             # en dan (bijna) stilliggen
const OPSTOP_MAX_TWA_DEG := 30.0        # met de neus (bijna) in de wind
const OPSTOP_STABIEL_S := 2.0           # zo lang stil blijven (anders was het een trage overstag)

# --- Bijliggen ---
const BIJLIG_MAX_MS := 0.6              # m/s door het water
const BIJLIG_MIN_TWA_DEG := 35.0
const BIJLIG_MAX_TWA_DEG := 125.0
const BIJLIG_STABIEL_S := 3.0

var t: float = 0.0
var koers: int = Koers.HALVE_WIND
var twa_deg: float = 0.0                ## ware windhoek, + = wind van stuurboord, - = wind van bakboord (−180..180)
var wind_van_stuurboord: bool = true    ## true = wind van stuurboord (zeil over bakboord)
var snelheid_ms: float = 0.0
var giek_zijde: int = 0                 ## +1 = giek aan stuurboord, -1 = aan bakboord, 0 = nog onbekend
var bijliggen: bool = false
var bezig_met_overstag: bool = false

var _init_done := false
var _events: Array[Dictionary] = []

# Overstag-toestand
var _ov_van_kant: int = 0
var _ov_start_t: float = 0.0
var _ov_min_v: float = 0.0
var _vorige_kant: int = 0

# Gijp-toestand
var _gijp_open := false
var _gijp_t0: float = 0.0
var _gijp_piek_klap: float = 0.0
var _gijp_piek_giek: float = 0.0
var _gijp_twa: float = 0.0
var _gijp_van_hoek: float = 0.0
var _gijp_naar_hoek: float = 0.0
var _giek_hist: Array[Vector2] = []     # (t, giekhoek) van de laatste seconden
var _vorige_giek: float = 0.0

# Oploeven/afvallen-toestand
var _draai_actief := false
var _draai_start_abs: float = 0.0
var _draai_start_koers: int = 0
var _draai_richting: int = 0            # -1 = hoger (|TWA| omlaag), +1 = lager
var _draai_stil_t: float = 0.0
var _draai_extreem: float = 0.0
var _vorige_abs: float = 0.0
var _abs_rate: float = 0.0

# Opstoppen
var _opstop_gewapend := false
var _opstop_t: float = 0.0

# Bijliggen
var _bijlig_t: float = 0.0
var _bijlig_start_t: float = 0.0


func reset() -> void:
	t = 0.0
	_init_done = false
	_events.clear()
	bijliggen = false
	bezig_met_overstag = false
	_gijp_open = false
	_draai_actief = false
	_opstop_gewapend = false
	_opstop_t = 0.0
	_bijlig_t = 0.0
	giek_zijde = 0
	_giek_hist.clear()


## Leest de toestand uit BoatPhysics + EnvState en werkt de herkenning bij.
## input_state (optioneel) is dezelfde Dictionary die naar phys.step() gaat (voor "jib_mode").
func update_from_physics(phys: BoatPhysics, env: EnvState, dt: float, input_state: Dictionary = {}) -> void:
	var wind_from := env.wind_from + env.wind_dir_offset(phys.pos.x, phys.pos.z, env.sim_time)
	var fok_bak := phys.fok_staat_bak(str(input_state.get("jib_mode", "normal")))
	update_sample({
		"heading": phys.get_compass_heading(),
		"wind_from": wind_from,
		"speed": sqrt(phys.u * phys.u + phys.v * phys.v),
		"boom": phys.boom,
		"gybe_jolt": absf(phys.main_cloth.gybe_roll_Nm),
		"fok_bak": fok_bak,
	}, dt)


## Kern van de herkenning, los van BoatPhysics (handig voor tests en voor BoatPhysics4 / ghosts).
## sample: heading (rad, kompas), wind_from (rad, kompas), speed (m/s), boom (rad, + = stuurboord),
##         gybe_jolt (Nm, ≥ 0), fok_bak (bool)
func update_sample(s: Dictionary, dt: float) -> void:
	t += dt
	var heading: float = float(s["heading"])
	var wind_from: float = float(s["wind_from"])
	snelheid_ms = float(s.get("speed", 0.0))
	var boom: float = float(s.get("boom", 0.0))
	var klap: float = absf(float(s.get("gybe_jolt", 0.0)))
	var fok_bak: bool = bool(s.get("fok_bak", false))

	twa_deg = rad_to_deg(wrapf(wind_from - heading, -PI, PI))
	var abs_twa := absf(twa_deg)
	var kant := 1 if twa_deg >= 0.0 else -1

	if not _init_done:
		_init_done = true
		koers = _koers_zonder_hysterese(abs_twa)
		wind_van_stuurboord = kant > 0
		_vorige_kant = kant
		_vorige_abs = abs_twa
		_vorige_giek = boom
		return

	wind_van_stuurboord = kant > 0
	_update_koers(abs_twa)
	_update_overstag(kant, abs_twa, dt)
	_update_gijp(boom, klap, abs_twa, dt)
	_update_draai(abs_twa, kant, dt)
	_update_opstoppen(abs_twa, fok_bak, dt)
	_update_bijliggen(abs_twa, fok_bak, dt)

	_vorige_kant = kant
	_vorige_abs = abs_twa
	_vorige_giek = boom


func pop_events() -> Array[Dictionary]:
	var out := _events.duplicate()
	_events.clear()
	return out


static func koers_naam(k: int) -> String:
	return KOERS_NAMEN[clampi(k, 0, KOERS_NAMEN.size() - 1)]


func boeg_naam() -> String:
	return "wind van stuurboord" if wind_van_stuurboord else "wind van bakboord"


# ---------------------------------------------------------------------------
# Koers

static func _koers_zonder_hysterese(abs_twa: float) -> int:
	for i in KOERS_GRENZEN.size():
		if abs_twa < KOERS_GRENZEN[i]:
			return i
	return Koers.VOOR_DE_WIND


func _update_koers(abs_twa: float) -> void:
	var nieuw := koers
	# Alleen wisselen als we duidelijk (met hysterese) buiten de huidige band zitten
	var onder := -INF if koers == 0 else KOERS_GRENZEN[koers - 1]
	var boven := INF if koers >= KOERS_GRENZEN.size() else KOERS_GRENZEN[koers]
	if abs_twa < onder - KOERS_HYSTERESE_DEG or abs_twa > boven + KOERS_HYSTERESE_DEG:
		nieuw = _koers_zonder_hysterese(abs_twa)
	if nieuw != koers:
		var oud := koers
		koers = nieuw
		koers_gewijzigd.emit(nieuw, oud)


# ---------------------------------------------------------------------------
# Overstag: de boeg gaat door de wind (TWA wisselt van teken bij kleine |TWA|)

func _update_overstag(kant: int, abs_twa: float, dt: float) -> void:
	if kant != _vorige_kant and abs_twa < 90.0 and _vorige_abs < 90.0:
		if not bezig_met_overstag:
			bezig_met_overstag = true
			_ov_van_kant = _vorige_kant
			_ov_start_t = t
			_ov_min_v = snelheid_ms
			_draai_actief = false
	if not bezig_met_overstag:
		return
	_ov_min_v = minf(_ov_min_v, snelheid_ms)
	if abs_twa >= OVERSTAG_KLAAR_DEG:
		bezig_met_overstag = false
		if kant != _ov_van_kant:
			_emit("overstag", "Overstag! Nu %s." % boeg_naam(), {
				"duur_s": t - _ov_start_t, "min_snelheid_ms": _ov_min_v,
			})
		else:
			_emit("overstag_mislukt", "Niet door de wind gekomen: terug op de oude boeg. Bouw eerst meer vaart op!", {
				"duur_s": t - _ov_start_t, "min_snelheid_ms": _ov_min_v,
			})
		_draai_reset(abs_twa)
	elif t - _ov_start_t > OVERSTAG_MAX_DUUR_S:
		bezig_met_overstag = false
		_emit("overstag_mislukt", "Je hangt in de wind (in irons). Fok bak zetten om weer af te vallen!", {
			"duur_s": t - _ov_start_t, "min_snelheid_ms": _ov_min_v,
		})


# ---------------------------------------------------------------------------
# Gijp: giek wisselt van kant op een ruime koers; klapgijp = harde klap of razendsnelle giek

func _update_gijp(boom: float, klap: float, abs_twa: float, dt: float) -> void:
	var drempel := deg_to_rad(GIEK_ZIJDE_DEG)
	var giek_rate := absf(boom - _vorige_giek) / maxf(dt, 1e-4)
	if _gijp_open:
		_gijp_piek_klap = maxf(_gijp_piek_klap, klap)
		_gijp_piek_giek = maxf(_gijp_piek_giek, giek_rate)
		if signf(boom) == signf(_gijp_naar_hoek) or _gijp_naar_hoek == 0.0:
			if absf(boom) > absf(_gijp_naar_hoek):
				_gijp_naar_hoek = boom
		if t - _gijp_t0 >= GIJP_VENSTER_S:
			_gijp_open = false
			var zwaai := rad_to_deg(absf(_gijp_van_hoek) + absf(_gijp_naar_hoek))
			var hard := zwaai >= KLAPGIJP_ZWAAI_DEG or _gijp_piek_giek >= KLAPGIJP_GIEKSNELHEID
			var extra := {"zwaai_deg": zwaai, "klap_Nm": _gijp_piek_klap, "giek_rad_s": _gijp_piek_giek, "twa_deg": _gijp_twa}
			if hard:
				_emit("klapgijp", "Klapgijp! De giek sloeg hard om. Haal de grootschoot in vóór het gijpen.", extra)
			else:
				_emit("gijp", "Netjes gegijpt. Vier de grootschoot weer.", extra)
			_draai_reset(abs_twa)
		return

	_giek_hist.append(Vector2(t, boom))
	while _giek_hist.size() > 0 and _giek_hist[0].x < t - GIEK_GESCHIEDENIS_S:
		_giek_hist.pop_front()
	if t < GIEK_INSCHIK_S:
		return
	var nieuwe_zijde := giek_zijde
	if boom > drempel:
		nieuwe_zijde = 1
	elif boom < -drempel:
		nieuwe_zijde = -1
	if nieuwe_zijde == giek_zijde:
		return
	var was := giek_zijde
	giek_zijde = nieuwe_zijde
	if was == 0:
		return
	# Giek is overgegaan. Bij een ruime koers is dat een gijp; aan de wind hoort het bij overstag.
	if abs_twa >= GIJP_MIN_TWA_DEG and not bezig_met_overstag:
		_gijp_open = true
		_gijp_t0 = t
		_gijp_twa = twa_deg
		# Hoe ver stond de giek uit aan de oude kant (vlak voor de wissel)?
		_gijp_van_hoek = 0.0
		for h in _giek_hist:
			if signf(h.y) == float(was) and absf(h.y) > absf(_gijp_van_hoek):
				_gijp_van_hoek = h.y
		_gijp_naar_hoek = boom
		_gijp_piek_klap = klap
		_gijp_piek_giek = giek_rate
		_draai_actief = false


# ---------------------------------------------------------------------------
# Oploeven / afvallen op dezelfde boeg

func _draai_reset(abs_twa: float) -> void:
	_draai_actief = false
	_draai_stil_t = 0.0
	_vorige_abs = abs_twa
	_abs_rate = 0.0


func _update_draai(abs_twa: float, kant: int, dt: float) -> void:
	if bezig_met_overstag or _gijp_open or kant != _vorige_kant:
		_draai_actief = false
		return
	var rate := (abs_twa - _vorige_abs) / maxf(dt, 1e-4)
	_abs_rate += (rate - _abs_rate) * minf(1.0, dt / 0.4)   # gladgestreken °/s
	var richting := 0
	if _abs_rate > DRAAI_START_RATE:
		richting = 1
	elif _abs_rate < -DRAAI_START_RATE:
		richting = -1

	if not _draai_actief:
		if richting != 0:
			_draai_actief = true
			_draai_richting = richting
			_draai_start_abs = _vorige_abs
			_draai_start_koers = koers
			_draai_extreem = abs_twa
			_draai_stil_t = 0.0
		return

	if _draai_richting < 0:
		_draai_extreem = minf(_draai_extreem, abs_twa)
	else:
		_draai_extreem = maxf(_draai_extreem, abs_twa)

	if richting == _draai_richting:
		_draai_stil_t = 0.0
		return
	_draai_stil_t += dt
	if richting == -_draai_richting or _draai_stil_t >= DRAAI_STIL_S:
		var verschil := _draai_extreem - _draai_start_abs
		_draai_actief = false
		if absf(verschil) >= DRAAI_MIN_DEG:
			var extra := {"van_twa": _draai_start_abs, "naar_twa": _draai_extreem,
				"van_koers": koers_naam(_draai_start_koers), "naar_koers": koers_naam(koers)}
			var van_naar := "van %s naar %s" % [extra["van_koers"], extra["naar_koers"]]
			if extra["van_koers"] == extra["naar_koers"]:
				van_naar = "%d° hoger" % roundi(-verschil) if verschil < 0.0 else "%d° ruimer" % roundi(verschil)
			if verschil < 0.0:
				_emit("oploeven", "Opgeloefd (%s). Schoten aanhalen!" % van_naar, extra)
			else:
				_emit("afvallen", "Afgevallen (%s). Schoten vieren!" % van_naar, extra)
		if richting != 0:
			# Meteen een nieuwe draai de andere kant op beginnen
			_draai_actief = true
			_draai_richting = richting
			_draai_start_abs = _draai_extreem
			_draai_start_koers = koers
			_draai_extreem = abs_twa
			_draai_stil_t = 0.0


# ---------------------------------------------------------------------------
# Opstoppen: in de wind schieten tot stilstand

func _update_opstoppen(abs_twa: float, fok_bak: bool, dt: float) -> void:
	if snelheid_ms > OPSTOP_START_MS:
		_opstop_gewapend = true
	if bezig_met_overstag or fok_bak:
		_opstop_t = 0.0   # stilvallen tijdens een wending telt bij de overstag (min_snelheid_ms)
		return
	if _opstop_gewapend and snelheid_ms < OPSTOP_STIL_MS and abs_twa < OPSTOP_MAX_TWA_DEG:
		_opstop_t += dt
		if _opstop_t >= OPSTOP_STABIEL_S:
			_opstop_gewapend = false
			_opstop_t = 0.0
			_emit("opstoppen", "Opgestopt: de boot ligt stil met de neus in de wind.", {})
	else:
		_opstop_t = 0.0


# ---------------------------------------------------------------------------
# Bijliggen: fok bak, grootschoot los, boot ligt dwars rustig stil

func _update_bijliggen(abs_twa: float, fok_bak: bool, dt: float) -> void:
	var ok := fok_bak and snelheid_ms < BIJLIG_MAX_MS \
		and abs_twa >= BIJLIG_MIN_TWA_DEG and abs_twa <= BIJLIG_MAX_TWA_DEG
	if ok:
		_bijlig_t += dt
		if not bijliggen and _bijlig_t >= BIJLIG_STABIEL_S:
			bijliggen = true
			_bijlig_start_t = t - _bijlig_t
			_emit("bijliggen", "Je ligt bij: de boot ligt rustig stil.", {})
	else:
		_bijlig_t = 0.0
		if bijliggen:
			bijliggen = false
			_emit("bijliggen_einde", "Klaar met bijliggen.", {"duur_s": t - _bijlig_start_t})


func _emit(type: String, tekst: String, extra: Dictionary) -> void:
	var e := {"type": type, "tekst": tekst, "t": t, "koers": koers_naam(koers), "twa_deg": twa_deg}
	e.merge(extra)
	_events.append(e)
	manoeuvre.emit(e)
