class_name SchootLoop
extends RefCounted
## Hoe snel de grootschoot uitloopt als de speler hem viert. Normaal rustig, om fijn te kunnen trimmen. Net na een
## gijp laat je de schoot door je handen lopen: het zeil gaat dan vlot van het midden naar buiten.

const TEMPO := 0.3              # deel van de schoot per seconde (toets)
const NA_GIJP := 3.0            # zo veel sneller vlak na een gijp
const NA_GIJP_S := 6.0          # s dat dit geldt, vanaf het moment dat de giek door het midden gaat
const RUIM_DEG := 90.0          # giek door het midden bij een ruimere koers = gijp, anders overstag

var _kant := 0.0
var _over := 0.0


## Elke stap aanroepen; geeft hoeveel sneller de grootschoot nu uitloopt (1 = gewoon).
func factor(giek: float, twa_rad: float, dt: float) -> float:
	_over = maxf(0.0, _over - dt)
	var kant := signf(giek)
	if kant != 0.0 and kant != _kant:
		if _kant != 0.0 and absf(rad_to_deg(wrapf(twa_rad, -PI, PI))) > RUIM_DEG:
			_over = NA_GIJP_S
		_kant = kant
	return NA_GIJP if _over > 0.0 else 1.0
