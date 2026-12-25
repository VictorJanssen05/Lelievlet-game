class_name LesCoach
extends RefCounted
## De stem van de instructeur: één korte zin over wat je nu het beste kunt doen. Hoeveel hij zegt hangt af van het niveau:
## 3 = alles (WSA 1), 2 = zonder de weg te wijzen, 1 = alleen als het misgaat, 0 = niets (WSA 4).
## Hij verandert niet elke tel van gedachte: een zin blijft minstens een paar seconden staan.

const SUPERSTRAK := 0.3   # minder dan dit deel van de goede stand: het zeil staat veel te ver binnen
const BLIJFT := 3.0        # s

var zin := ""
var _t := 0.0
var _kandidaat := ""
var _k_t := 0.0
var _draait := false       # bezig met de overstag


func reset() -> void:
	zin = ""
	_t = 0.0
	_kandidaat = ""
	_k_t = 0.0
	_draait = false


func stap(o: LesOpdracht, s: LesStand, h: ZeilHulp, af: float, niveau: int, dt: float) -> String:
	_t += dt
	var nieuw := "" if niveau <= 0 else _kies(o, s, h, af, niveau)
	if nieuw != _kandidaat:
		_kandidaat = nieuw
		_k_t = 0.0
	_k_t += dt
	# "trek aan" en "stuur naar links" gaan meteen weg als het goed is, anders gaat een kind te ver door
	var schoot := zin.contains("{schoot_") or zin.contains("{fok_") or zin.contains(": naar ")
	if nieuw != zin and ((_k_t > 0.7 and _t > BLIJFT) or zin == "" or (schoot and _k_t > 0.15)):
		zin = nieuw
		_t = 0.0
	return zin


func _kies(o: LesOpdracht, s: LesStand, h: ZeilHulp, af: float, niveau: int) -> String:
	if s.helling > 20.0:
		return "Te scheef! Laat de schoot los ({schoot_los})."
	match h.bezig:
		"loskomen": return "Je ligt stil in de wind. De computer helpt je los."
		"wending": return "Goed zo! De computer maakt de draai af."
		"gijp": return "Pas op voor de gijp, hoofd laag!" + (" De computer draait door." if h.gijp_af else "")
		"remmen":
			if o._tot_steiger(s) >= 4.5 or o.gemist(s):
				return "De computer laat de zeilen los om te remmen."
	var stil_goed := o.soort in ["stop", "deins", "strijk", "hijs", "aanleg", "drenkeling", "afvaart", "tempo", "anker"]
	if not stil_goed and s.hoek < 35.0 and s.v < 0.45:
		return "Je ligt in de wind. " + ("Druk op {fok_over} en stuur één kant op." if h.zeilen == "los" else "Stuur rustig één kant op.")
	if not stil_goed and o.soort != "overstag" and s.hoek < 38.0 and s.u > 0.4 and niveau >= 2:
		return "Je zeil klappert: stuur van de wind af."
	if h.zeilen == "los" and s.bak and s.hoek > 45.0 and s.u > 0.5 and o.soort != "afvaart":
		return "De fok staat verkeerd: fok over ({fok_over})."
	var eigen := _bij(o, s, h, af, niveau)
	if eigen.begins_with("Zo hoog") and h.zeilen != "auto":      # eerst het zeil goed, dan pas complimenten
		var zeil := _schoot(s, h, niveau)
		return zeil if zeil != "" else eigen
	if eigen != "":
		return eigen
	if not stil_goed and h.zeilen != "auto" and s.hoek > 40.0:
		return _schoot(s, h, niveau)
	return ""


## Staat het zeil goed voor deze koers?
func _schoot(s: LesStand, h: ZeilHulp, niveau: int) -> String:
	var ruim := 0.16 if niveau >= 3 else 0.22 if niveau == 2 else 0.32
	var goed := LesStand.goede_schoot(s.hoek)
	var wat := "Je zeilen staan" if h.zeilen == "samen" else "Je grootzeil staat"
	if s.schoot > goed + ruim:
		return wat + " te los: trek aan ({schoot_aan})."
	if s.schoot < goed - ruim or s.schoot < goed * SUPERSTRAK:
		return wat + " te strak: laat wat los ({schoot_los})."
	if h.zeilen == "los" and s.fok > goed + ruim:
		return "Je fok staat te los: trek aan ({fok_aan})."
	if h.zeilen == "los" and (s.fok < goed - ruim or s.fok < goed * SUPERSTRAK):
		return "Je fok staat te strak: laat wat los ({fok_los})."
	return ""


func _bij(o: LesOpdracht, s: LesStand, h: ZeilHulp, af: float, niveau: int) -> String:
	match o.soort:
		"vaar":
			return _weg(o, s, niveau)
		"koers":
			if s.hoek < float(o.d["van"]):
				return "Stuur van de wind af: naar %s." % _kant(s, false)
			if s.hoek > float(o.d["tot"]):
				return "Stuur naar de wind toe: naar %s." % _kant(s, true)
		"overstag":
			if s.hoek > 75.0:
				return "Stuur eerst wat dichter naar de wind: naar %s." % _kant(s, true)
			# eenmaal begonnen met draaien roept hij niet halverwege weer "maak eerst vaart"
			_draait = s.u > (0.45 if _draait else 1.0) and s.hoek <= 75.0
			if s.hoek > 40.0 and not _draait:
				return "Maak eerst vaart: even rechtdoor."
			if s.hoek > 40.0 and niveau >= 2:
				return "Vaart genoeg! Stuur naar %s, door de wind heen." % _kant(s, true)
			if s.hoek <= 40.0:
				return "Doorsturen naar %s!" % _kant(s, true)
		"gijp":
			if s.hoek < 150.0:
				return "Stuur van de wind af: naar %s." % _kant(s, false)
			if not h.wending and s.schoot > 0.1:
				return "Trek nu de schoot helemaal aan ({schoot_aan})."
			return "Stuur rustig door tot het zeil overkomt."
		"stop":
			if s.schoot < 0.7:
				return "Laat de zeilen los ({schoot_los})."
			if s.hoek > 75.0 and is_nan(h.stuur_vast):
				return "Stuur naar de wind toe: naar %s." % _kant(s, true)
		"vaart":
			var goed := LesStand.goede_schoot(s.hoek)
			if s.schoot > goed + 0.15:
				return "Trek de zeilen aan ({schoot_aan})."
			if s.schoot < goed - 0.12 or s.schoot < goed * SUPERSTRAK:
				return "Te strak! Laat een klein beetje los ({schoot_los})."
			return "Zo staan ze goed. Voel hoe hij versnelt!"
		"tempo":
			if s.u > float(o.d["tot"]):
				return "Te hard: beetje los ({schoot_los})."
			if s.u < float(o.d["van"]):
				return "Te langzaam: beetje aan ({schoot_aan})."
		"deins":
			if s.u > 0.15:
				return "Punt in de wind en wachten tot je stilligt." if s.hoek < 25.0 else "Stuur de punt in de wind: naar %s." % _kant(s, true)
			if s.hoek > 14.0:      # achteruit werkt het roer andersom
				return "Punt terug in de wind. Achteruit stuur je andersom: naar %s." % _kant(s, false)
		"aanleg":
			return _aanleg(o, s, h, af, niveau)
		"afvaart":
			if s.hoek < 45.0 and h.zeilen != "auto":
				return "Fok bak ({fok_over}) duwt de punt weg." if h.fok_zelf or h.zeilen == "los" else "Stuur één kant op en houd vol."
			if s.schoot > LesStand.goede_schoot(s.hoek) + 0.2:
				return "Schoot aan ({schoot_aan}) en wegvaren."
		"drenkeling":
			return _redden(o, s, niveau)
		"anker":
			if s.anker:
				return "Goed zo. Laat de boot achteruit drijven tot de lijn strak staat."
			if s.hoek > 25.0:
				return "Stuur de punt in de wind: naar %s." % _kant(s, s.u > -0.05)
			return "Laat nu het anker zakken ({anker})." if s.v < 0.4 else "Punt in de wind en wachten tot je stilligt."
		"strijk":
			if s.anker:
				return ""
			if s.hoek > 70.0:
				return "Stuur eerst naar de wind toe: naar %s." % _kant(s, true)
	return ""


func _weg(o: LesOpdracht, s: LesStand, niveau: int) -> String:
	if niveau < 2:
		return ""
	var b := s.peiling(o.doel())
	var naast := wrapf(b - s.rel, -180.0, 180.0)      # + = doel ligt rechts van de punt
	if absf(b) < 50.0:      # doel ligt in de wind
		if s.hoek > 72.0:
			return "De boei ligt in de wind. Stuur naar de wind toe: naar %s." % _kant(s, true)
		if -b * signf(s.rel) > 40.0 or absf(naast) > 88.0:
			return "Nu overstag: stuur naar %s, door de wind heen." % _kant(s, true)
		return "Zo hoog mogelijk blijven varen. Straks overstag." if niveau >= 3 else ""
	if niveau < 3:
		return ""
	if absf(naast) > 12.0:
		return "De boei ligt %s." % ("rechts" if naast > 0.0 else "links")
	return ""


func _aanleg(o: LesOpdracht, s: LesStand, h: ZeilHulp, af: float, niveau: int) -> String:
	if str(o.d["wal"]) == "lager":
		if af < 26.0 and s.groot_op > 0.5:
			return "Strijk nu je grootzeil ({groot_strijk})."
		if s.groot_op < 0.5 and s.fok_op > 0.5 and af < 16.0:
			return "Strijk ook de fok ({fok_strijk})."
		return ""
	if af > 22.0:
		return _weg(o, s, niveau).replace("boei", "steiger")
	if o.gemist(s):
		return "Je bent erlangs. Vaar terug, of begin opnieuw ({opnieuw} vasthouden)."
	var nog := (o.doel().x - s.p.x) * signf(s.boeg.x) - float(o.d.get("lengte", LesOpdracht.STEIGER)) * 0.5
	if af < 8.0 and nog > 1.0:
		if s.hoek < 72.0:
			return "Nog niet bij de steiger. Stuur iets van de wind af: naar %s." % _kant(s, false)
		return "Vaar eerst door tot de oranje streep."
	if af >= 8.0 and niveau >= 2 and s.v < 0.4 + af * 0.1:
		var weg := _weg(o, s, niveau)
		if weg != "" and not weg.begins_with("Zo hoog"):
			return weg.replace("boei", "steiger")
	if af < 4.5 and s.hoek > 30.0:
		return "Nu de punt in de wind: stuur naar %s." % _kant(s, true)
	if s.v > 0.4 + af * 0.1:
		return "Te hard! Laat de zeilen los ({schoot_los})."
	if af < 3.0:
		return "Bijna! Houd de punt in de wind."
	if s.v < 0.3 and af > 2.0 and s.hoek < 40.0:
		return "Te vroeg gestopt. Stuur van de wind af en vaar verder."
	var goed := LesStand.goede_schoot(s.hoek)
	if af > 4.0 and s.hoek > 40.0 and s.schoot < goed * SUPERSTRAK and h.zeilen != "auto":
		return "Te strak! Laat een klein beetje los ({schoot_los})."
	if s.v < 0.45 and af > 4.0 and s.hoek > 40.0 and s.schoot > goed + 0.04:      # staan ze al goed, dan maakt aantrekken hem juist trager
		return "Een klein beetje schoot aan ({schoot_aan})."
	return "Mooi tempo. Kijk naar de oranje streep." if niveau >= 3 else ""


func _redden(o: LesOpdracht, s: LesStand, niveau: int) -> String:
	if niveau < 1:
		return ""
	var ver := o.doel().distance_to(s.p)
	if s.p.y > o.doel().y - 8.0 and ver > 3.5 and s.hoek > 40.0 and s.hoek < 150.0 and ver < 14.0 and o.t < 25.0:
		return "Stuur van de wind af, tot ver onder hem."
	if ver < 14.0 and s.v > 0.3 + ver * 0.07 and s.hoek < 85.0:
		return "Rustig: zeilen los ({schoot_los})."
	return ""


## De kant waar je heen stuurt om naar de wind toe (true) of van de wind af (false) te draaien.
static func _kant(s: LesStand, naar_wind: bool) -> String:
	return "rechts" if (s.rel < 0.0) == naar_wind else "links"
