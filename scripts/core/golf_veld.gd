class_name GolfVeld
extends RefCounted
## Windgolven op de plas: groei uit wind, strijklengte en diepte, en een golfveld uit een JONSWAP-spectrum.
## Port van de MATLAB-bestanden golfgroei.m, beaufort.m, strijklengte.m en golfveld_init.m / golfveld_hoogte.m.
##
## - golfgroei(): Hs en Tp met de groeikrommen van Young & Verhagen (1996), ook gebruikt voor het IJsselmeer:
##   ondiep water remt de groei. De duur wordt een effectieve strijklengte (JONSWAP); de kleinste beperkt.
## - Strijklengte per punt: LakeData.update_golfgroei() loopt bovenwinds tot de wal. Onder de hogerwal ~0
##   (vlak water), voor de lagerwal het grootst. Luwte achter een eiland volgt vanzelf.
## - Golfveld: NF frequenties x ND richtingen rond de wind (cos^2s-spreiding), elk met een vaste "willekeurige"
##   fase (vaste seed: elke computer rekent hetzelfde). Per punt bepalen de eigen Hs en Tp de amplitudes
##   (JONSWAP-vorm, geschaald zodat 4 sqrt(variantie) = Hs), dus onder de wal bouwen de golven geleidelijk op.
##   Lineair (Airy): hoogte = som a sin(k e.x - w t + fase). Dezelfde som in shaders/water.gdshader.

const G := 9.81
const NF := 16                 # frequenties
const ND := 4                  # richtingen per frequentie
const N := NF * ND             # componenten (64)
const GAMMA := 3.3             # JONSWAP-piekfactor
const SPREAD_S := 10.0         # richtingsspreiding cos^2s (hoger = smaller)
const DIEPTE_PLAS := 2.6       # m, voor de dispersie (bodem van de plas, LakeData.ground_h)
const L_MIN := 0.5             # m, kortste golf in het veld (kortere doet de rimpel in de shader)
const DUUR_UUR := INF          # de wind waait al lang
const SEED := 1


## [Hs, Tp] (m, s) voor wind U10 (m/s), strijklengte F (m), duur (uur, INF = onbeperkt), diepte (m, INF = diep).
static func golfgroei(u10: float, strijk: float, duur_uur: float = INF, diepte: float = INF) -> Vector2:
	if u10 <= 0.1 or strijk <= 0.0:
		return Vector2.ZERO
	var u := maxf(u10, 0.1)
	var f := strijk
	if duur_uur < INF:
		var t := duur_uur * 3600.0
		var f_duur := (u * u / G) * pow(G * t / (68.8 * u), 1.5)   # g t/U = 68.8 (g F/U^2)^(2/3)
		f = minf(f, f_duur)
	if f <= 0.0:
		return Vector2.ZERO
	var fd := G * f / (u * u)
	var a1 := 1.0
	var a2 := 1.0
	if diepte < INF:
		var dd := G * diepte / (u * u)
		a1 = tanh(0.493 * pow(dd, 0.75))
		a2 = tanh(0.331 * pow(dd, 1.01))
	var b1 := 3.13e-3 * pow(fd, 0.57)
	var b2 := 5.215e-4 * pow(fd, 0.73)
	var hd := 0.241 * pow(a1 * tanh(b1 / a1), 0.87)   # g Hs / U^2
	var td := 7.519 * pow(a2 * tanh(b2 / a2), 0.37)   # g Tp / U
	return Vector2(hd * u * u / G, td * u / G)


## Windsnelheid (m/s) bij windkracht (Bft): U = 0.836 B^1.5.
static func beaufort(bft: float) -> float:
	return 0.836 * pow(bft, 1.5)


## WMO-golfhoogte (m) op open zee per Bft, ter vergelijking.
static func beaufort_hs_wmo(bft: float) -> float:
	var tabel := [0.0, 0.1, 0.2, 0.6, 1.0, 2.0, 3.0, 4.0, 5.5, 7.0, 9.0, 11.5, 14.0]
	var b := clampf(bft, 0.0, 12.0)
	var i := mini(int(b), 11)
	return lerpf(tabel[i], tabel[i + 1], b - i)


## Golfgetal k bij hoekfrequentie w op diepte h (benadering van Eckart, binnen ~5 %).
static func golfgetal(w: float, h: float) -> float:
	return (w * w / G) / sqrt(tanh(w * w * h / G))


## De componenten voor een plas met piekperiodes tussen tp_min en tp_max, wind uit wind_from (rad, nautisch).
## Terug: {f: PackedFloat32Array(NF), df: ..., comp: Array van {dx, dz, k, w, ph, wd, fi}} met wd = sqrt van het
## richtingsgewicht (som per frequentie = 1) en fi de index van de frequentie.
static func componenten(tp_min: float, tp_max: float, wind_from: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var f_max := sqrt(G / (TAU * L_MIN))
	var f_min := 0.6 / maxf(tp_max, 0.2)
	var f_hoog := minf(3.0 / maxf(tp_min, 0.1), f_max)
	if f_hoog <= f_min * 1.5:
		f_hoog = f_min * 1.5
	var fs := PackedFloat32Array()
	var dfs := PackedFloat32Array()
	var lo := log(f_min)
	var hi := log(f_hoog)
	for i in range(NF):
		var r0 := exp(lerpf(lo, hi, float(i) / NF))
		var r1 := exp(lerpf(lo, hi, float(i + 1) / NF))
		fs.append(r0 + rng.randf() * (r1 - r0))
		dfs.append(r1 - r0)
	# golven lopen met de wind mee: richting waar de lucht heen gaat (EnvState.wind_vec)
	var th_m := atan2(cos(wind_from), -sin(wind_from))
	var dth := PI / ND
	var comp: Array = []
	for i in range(NF):
		var w := TAU * fs[i]
		var k := golfgetal(w, DIEPTE_PLAS)
		var ths: Array[float] = []
		var ds: Array[float] = []
		var som := 0.0
		for j in range(ND):
			var th := th_m - PI * 0.5 + (float(j) + rng.randf()) * dth
			var d := pow(cos((th - th_m) * 0.5), 2.0 * SPREAD_S)
			ths.append(th)
			ds.append(d)
			som += d
		for j in range(ND):
			comp.append({"dx": cos(ths[j]), "dz": sin(ths[j]), "k": k, "w": w, "ph": rng.randf() * TAU,
				"wd": sqrt(ds[j] / maxf(som, 1e-9)), "fi": i})
	return {"f": fs, "df": dfs, "comp": comp}


## Amplitude per frequentie (m) bij de lokale Hs en Tp: sqrt(2 E_i), E_i = JONSWAP-variantie in band i,
## geschaald zodat de totale variantie (Hs/4)^2 is.
static func amplitudes(hs: float, tp: float, fs: PackedFloat32Array, dfs: PackedFloat32Array, out: PackedFloat32Array) -> void:
	if hs <= 1e-3 or tp <= 0.0:
		out.fill(0.0)
		return
	var fp := 1.0 / tp
	var totaal := 0.0
	for i in range(NF):
		var f := fs[i]
		var sig := 0.07 if f <= fp else 0.09
		var r := exp(-(f - fp) * (f - fp) / (2.0 * sig * sig * fp * fp))
		var s := pow(f, -5.0) * exp(-1.25 * pow(fp / f, 4.0)) * pow(GAMMA, r) * dfs[i]
		out[i] = s
		totaal += s
	var schaal := (hs * 0.25) * (hs * 0.25) / maxf(totaal, 1e-12)
	for i in range(NF):
		out[i] = sqrt(2.0 * out[i] * schaal)
