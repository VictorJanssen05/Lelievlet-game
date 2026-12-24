class_name SchootLoop
extends RefCounted
## Hoe snel de grootschoot uitloopt als de speler hem viert. Normaal rustig, om fijn te kunnen trimmen. Net na een
## gijp laat je de schoot door je handen lopen: het zeil gaat dan vlot van het midden naar buiten.

const TEMPO := 0.3              # deel van de schoot per seconde (toets)
const NA_GIJP := 3.0            # zo veel sneller vlak na een gijp
const NA_GIJP_S := 6.0          # s dat dit geldt, vanaf het moment dat de giek door het midden gaat
const KANT_GR := 2.5            # binnen deze hoek hangt de giek in het midden en heeft hij geen kant
const FIJN := 0.5               # het laatste, strakste stukje gaat langzamer: daar doet elk beetje schoot veel
const RUIM_DEG := 90.0          # giek door het midden bij een ruimere koers = gijp, anders overstag

var _kant := 0.0
var _over := 0.0


## Elke stap aanroepen; geeft hoeveel sneller de grootschoot nu uitloopt (1 = gewoon).
func factor(giek: float, twa_rad: float, dt: float) -> float:
	_over = maxf(0.0, _over - dt)
	var kant := signf(giek) if absf(giek) > deg_to_rad(KANT_GR) else 0.0
	if kant != 0.0 and kant != _kant:
		if _kant != 0.0 and absf(rad_to_deg(wrapf(twa_rad, -PI, PI))) > RUIM_DEG:
			_over = NA_GIJP_S
		_kant = kant
	return NA_GIJP if _over > 0.0 else 1.0


## Schoot s vieren (deel > 0) of aanhalen (deel < 0), van 0 = helemaal strak tot 1 = los.
static func trek(s: float, deel: float) -> float:
	var fijn := s < SailCloth.STRAK or (deel < 0.0 and is_equal_approx(s, SailCloth.STRAK))
	if not fijn and s + deel < SailCloth.STRAK:
		deel += (SailCloth.STRAK - s - deel) * (1.0 - FIJN)
	elif fijn:
		deel *= FIJN
	return clampf(s + deel, 0.0, 1.0)
