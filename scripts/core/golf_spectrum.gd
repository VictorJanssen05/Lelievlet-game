class_name GolfSpectrum
extends RefCounted
## Woeste golven (Esc > Instellingen > Beeld > Water > "Soort golven"): grote, lange, rollende deining met
## kortere golfjes erop, voor wie het spectaculair wil. Geen echte natuurkunde van de plas, wel dezelfde golven
## voor beeld en boot. "Echt" (woest = 0) laat EnvState.WAVE_SHAPE en shaders/water.gdshader ongemoeid.
## Alleen als je alleen vaart (main.gd zet woest terug op 0 bij samen zeilen en bij het afsluiten).
## Vaste getallen, geen klok of toeval: elke computer rekent hetzelfde.

const G: float = 9.81
const DIEPTE_M: float = 16.0          # wat dieper dan de plas, voor de lange deining
const MAX_STEILHEID: float = 0.65     # som van Q*k*a: toppen klappen nooit over zichzelf heen

## Bij 11,2 m/s en storm: [golflengte m, amplitude m, hoek t.o.v. de wind (graden), fase rad, Q]
## De twee langste golven zijn bijna even lang: samen geven ze groepen van grote en kleine golven.
const BASIS: Array = [
	[33.0, 0.38, 4.0, 0.40, 0.90],
	[26.5, 0.36, -7.0, 2.35, 0.90],
	[21.5, 0.27, 13.0, 4.10, 0.88],
	[17.0, 0.20, -17.0, 1.15, 0.86],
	[12.5, 0.125, 25.0, 5.20, 0.82],
	[8.9, 0.085, -34.0, 3.05, 0.78],
	[6.1, 0.052, 43.0, 0.85, 0.72],
	[4.0, 0.030, -49.0, 4.75, 0.65],
]

## 0 = echt (EnvState.WAVE_SHAPE), 1 = woest, 2 = woest: storm.
static var woest: int = 0


## 8 Gerstner-golven als Array van Dictionaries (dx, dz, k, a, w, q, ph), zoals EnvState.waves.
static func build_waves(wind_speed: float, wind_from: float) -> Array:
	var sterkte: float = 1.0 if woest >= 2 else 0.5
	var u_fac: float = clampf(wind_speed / 11.2, 0.2, 1.15)
	var l_schaal: float = lerpf(0.46, 1.0, sterkte) * lerpf(0.58, 1.0, pow(u_fac, 0.7))
	var a_schaal: float = lerpf(0.18, 1.0, sterkte) * lerpf(0.28, 1.0, pow(u_fac, 1.15))

	# richting waar de lucht heen gaat, zelfde als EnvState.wind_vec()
	var base_dx: float = -sin(wind_from)
	var base_dz: float = cos(wind_from)

	var uit: Array = []
	var som_qka: float = 0.0
	for b: Array in BASIS:
		var L: float = maxf(float(b[0]) * l_schaal, 1.8)
		var a: float = float(b[1]) * a_schaal
		var k: float = TAU / L
		var ang: float = deg_to_rad(float(b[2]))
		var q: float = float(b[4])
		som_qka += q * k * a
		uit.append({
			"dx": base_dx * cos(ang) - base_dz * sin(ang),
			"dz": base_dx * sin(ang) + base_dz * cos(ang),
			"k": k, "a": a, "w": sqrt(G * k * tanh(k * DIEPTE_M)), "q": q, "ph": float(b[3]),
		})
	if som_qka > MAX_STEILHEID:
		for w: Dictionary in uit:
			w["q"] = float(w["q"]) * MAX_STEILHEID / som_qka
	return uit
