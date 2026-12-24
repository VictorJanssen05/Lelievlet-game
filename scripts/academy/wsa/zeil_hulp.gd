class_name ZeilHulp
extends RefCounted
## De computer helpt met varen, zodat een kind zich op één ding kan richten. De natuurkunde verandert NIET: de hulp trekt alleen
## aan dezelfde schoten en dezelfde helmstok als de speler. Hoe hoger het WSA-niveau, hoe minder hulp (data/leerlijn/*.json).
##
## zeilen: "auto"  de computer zet beide zeilen        "samen" één schoot (W/S) voor grootzeil én fok
##         "fok"   jij het grootzeil, de computer de fok   "los"   je doet alles zelf
## koers     laat je het roer los, dan houdt de computer de koers vast
## stuur_vast de computer stuurt een vaste koers ten opzichte van de wind (graden), jij doet alleen de zeilen
## wending   de computer maakt een ingezette overstag af en helpt de schoot bij het gijpen
## loskomen  lig je stil in de wind, dan draait de computer de boot er weer uit
## remmen    vlak bij de steiger laat de computer de zeilen los als je te hard gaat
## roer      hoeveel roer je hooguit geeft (te veel roer remt)

const TREK := 0.45                # per s: zo snel haalt de computer een schoot aan of laat hij hem vieren

var zeilen := "los"
var koers := false
var stuur_vast := NAN
var wending := false
var loskomen := false
var remmen := false
var roer := 1.0

var bezig := ""                   # wat de computer nu doet, voor in beeld ("" = niets)
var gijp_af := false              # deze opdracht is gijpen: laat je los, dan draait de computer door
var fok_zelf := false             # de speler zet zelf de fok bak en weer goed (F)
var _schoot := 0.5                # de schoot van de speler zelf; de hulp mag er tijdelijk overheen
var _fok := 0.5
var _uit := Vector2(0.5, 0.5)     # wat er echt naar de boot gaat (groot, fok)
var _koers := NAN                 # kompas (rad) die wordt vastgehouden
var _kant := 0.0                  # overstag: kant waar we heen draaien (+1 = rel > 0)
var _kant_t := 0.0
var _stil_t := 0.0
var _los := 0.0                   # loskomen: kant waar de punt heen moet
var _gijpt := false


func stel_in(h: Dictionary) -> void:
	zeilen = str(h.get("zeilen", "los"))
	koers = bool(h.get("koers", false))
	stuur_vast = float(h["stuur_vast"]) if h.has("stuur_vast") else NAN
	wending = bool(h.get("wending", false))
	loskomen = bool(h.get("loskomen", false))
	remmen = bool(h.get("remmen", false))
	fok_zelf = bool(h.get("fok_zelf", false))
	roer = float(h.get("roer", 1.0))


func begin(inp: Dictionary) -> void:
	_schoot = float(inp["sheet"])
	_fok = float(inp["jib_sheet"])
	_uit = Vector2(_schoot, _fok)
	_koers = NAN
	_kant = 0.0
	_stil_t = 0.0
	_los = 0.0
	_gijpt = false
	bezig = ""


## Voordat de toetsen gelezen worden: de schoten van de speler terugzetten.
func voor(inp: Dictionary) -> void:
	inp["sheet"] = _schoot
	inp["jib_sheet"] = _fok


## Na de toetsen. kr = wat de speler zelf stuurt (-1..1, 0 = handen los). af = meters tot de steiger (INF = geen).
## stil_mag = deze opdracht vraagt juist om stilliggen, dus niet loskomen.
func na(inp: Dictionary, kr: float, s: LesStand, phys: BoatPhysics, dt: float, af := INF, stil_mag := false) -> void:
	_schoot = float(inp["sheet"])
	bezig = ""
	if zeilen == "samen" or zeilen == "auto":
		_fok = _schoot
	else:
		_fok = float(inp["jib_sheet"])
	var wil := Vector2(_schoot, _fok)
	var goed := LesStand.goede_schoot(s.hoek)
	if zeilen == "auto":
		wil = Vector2(goed, goed)
		bezig = "zeilen"
	elif zeilen == "fok":
		# laat je het grootzeil helemaal los om te stoppen, dan gaat de fok mee los; anders trekt die de boot door
		wil.y = 1.0 if _schoot > maxf(0.85, goed + 0.25) else goed
	var fok_vanzelf := zeilen != "los" and not fok_zelf
	if fok_vanzelf and str(inp.get("jib_mode", "normal")) != "normal":
		inp["jib_mode"] = "normal"

	var stuur := kr * roer
	if not is_nan(stuur_vast):
		stuur = _naar(stuur_vast, s, phys)
		bezig = "sturen"
	elif is_zero_approx(kr):
		if koers and s.v > 0.25:
			if is_nan(_koers):
				_koers = phys.get_compass_heading() - phys.r * 0.8      # waar hij op uitkomt als je loslaat
			stuur = clampf((wrapf(_koers - phys.get_compass_heading(), -PI, PI) * 2.2 + phys.r * 1.4) * signf(s.u + 0.01), -0.47, 0.47)
	else:
		_koers = NAN

	if wending and af > 9.0:      # vlak bij de steiger wil je juist in de wind blijven liggen
		stuur = _wend(inp, kr, stuur, s, phys, dt)
	if loskomen and not stil_mag:
		stuur = _kom_los(inp, kr, stuur, s, phys, dt)
	if _kant != 0.0 or _los != 0.0:
		wil.y = minf(wil.y, 0.3)
		if _los != 0.0:
			wil.x = 1.0
	if wending and zeilen != "los":
		# gijpen: schoot binnen zolang de wind recht van achteren komt, daarna weer uit
		if s.hoek > 158.0 and absf(phys.r) > 0.05:
			_gijpt = true
		elif s.hoek < 150.0 or absf(phys.r) < 0.02:      # gewoon rechtdoor voor de wind
			_gijpt = false
		if _gijpt:
			wil.x = minf(wil.x, 0.05)      # bijna in het midden, dan komt hij al vlak na recht voor de wind over
			bezig = "gijp"
			if gijp_af and is_zero_approx(kr) and absf(phys.r) > 0.03:      # losgelaten: de computer draait rustig door
				stuur = -signf(phys.r) * 0.3
				_koers = NAN
	if remmen and af < 18.0:
		var mag := clampf(0.35 + 0.1 * maxf(0.0, af), 0.35, 1.6)
		if s.v > mag:
			wil = Vector2(1.0, 1.0)
			bezig = "remmen"

	if zeilen == "los":
		_uit = Vector2(_schoot, _fok) if bezig != "remmen" and _los == 0.0 else wil
	else:
		var tempo := TREK * dt * (1.6 if _gijpt or bezig == "remmen" else 1.0)
		_uit.x = move_toward(_uit.x, wil.x, tempo) if zeilen == "auto" or _gijpt or bezig == "remmen" or _los != 0.0 or absf(_uit.x - wil.x) > 0.05 else wil.x
		_uit.y = move_toward(_uit.y, wil.y, tempo)
	inp["sheet"] = _uit.x
	inp["jib_sheet"] = _uit.y
	if stuur != kr:
		inp["player"] = lerpf(float(inp["player"]), stuur, minf(1.0, dt * 8.0))
		inp["rudder"] = inp["player"]
		inp["free_helm"] = false


## Overstag: draait de speler de punt de wind in, dan maakt de computer de draai af.
func _wend(inp: Dictionary, kr: float, stuur: float, s: LesStand, phys: BoatPhysics, dt: float) -> float:
	if _kant == 0.0:
		if s.hoek < 40.0 and s.u > 0.4 and kr != 0.0 and signf(kr) == -signf(s.rel) and phys.r * kr < 0.0:
			_kant = signf(kr)
			_kant_t = 0.0
		else:
			return stuur
	_kant_t += dt
	bezig = "wending"
	var voorbij := s.rel * _kant
	if voorbij > 48.0 or _kant_t > 20.0 or (kr != 0.0 and signf(kr) == -_kant and voorbij < 0.0):
		_kant = 0.0
		_koers = NAN
		return stuur
	if voorbij > 0.0 and voorbij < 40.0:
		inp["jib_mode"] = "bak"
	return clampf(_naar(_kant * 58.0, s, phys) if voorbij > 25.0 else _kant * 0.47 * (1.0 if s.u > -0.02 else -1.0), -0.47, 0.47)


## Stil in de wind: fok bak en grootzeil los, tot de zeilen weer vol staan.
func _kom_los(inp: Dictionary, _kr: float, stuur: float, s: LesStand, _phys: BoatPhysics, dt: float) -> float:
	if _los == 0.0:
		_stil_t = _stil_t + dt if s.hoek < 40.0 and s.u < 0.35 and _kant == 0.0 else 0.0
		if _stil_t < 2.5:
			return stuur
		_los = signf(s.rel) if s.rel != 0.0 else 1.0
	bezig = "loskomen"
	if s.rel * _los > 62.0 or s.rel * _los < -20.0:
		_los = 0.0
		_stil_t = 0.0
		_koers = NAN
		return stuur
	if s.hoek < 50.0:
		inp["jib_mode"] = "bak"
	return _los * 0.47 * (1.0 if s.u >= 0.0 else -1.0)


## Roerstand om op een koers ten opzichte van de wind te komen (graden).
static func _naar(rel: float, s: LesStand, phys: BoatPhysics) -> float:
	var fout := deg_to_rad(wrapf(rel - s.rel, -180.0, 180.0))
	return clampf((fout * 2.2) * (1.0 if s.u > -0.05 else -1.0) + phys.r * 1.4, -1.0, 1.0) * 0.47
