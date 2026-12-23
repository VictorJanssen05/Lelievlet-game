class_name GolfVeld
extends RefCounted
## Windgolven op de plas: groei uit wind, strijklengte en diepte, en een golfveld uit een JONSWAP-spectrum.
## Port van de MATLAB-bestanden golfgroei.m, beaufort.m, strijklengte.m en golfveld_init.m / golfveld_hoogte.m.
##
## - golfgroei(): Hs en Tp met de groeikrommen van Young & Verhagen (1996), ook gebruikt voor het IJsselmeer:
##   ondiep water remt de groei. De duur wordt een effectieve strijklengte (JONSWAP); de kleinste beperkt.
## - Strijklengte per punt: LakeData.update_golfgroei() loopt bovenwinds tot de wal. Onder de hogerwal ~0
##   (vlak water), voor de lagerwal het grootst. Luwte achter een eiland volgt vanzelf.
## - Golfveld: NF frequenties x ND golven per frequentie, elk met een eigen willekeurige richting rond de wind
##   (cos^2s-spreiding) en fase (vaste seed: elke computer rekent hetzelfde). Per punt bepalen de eigen Hs en Tp de
##   amplitudes (JONSWAP-vorm, geschaald zodat 4 sqrt(variantie) = Hs), dus onder de wal bouwen de golven geleidelijk op.
##   Waterdeeltjes draaien rondjes (Gerstner): scherpe toppen en vlakke dalen. Naar golfsimulatie.html van Victor.
##   Dezelfde som staat in shaders/plasgolven.gdshaderinc.

const G := 9.81
const NF := 16                 # frequenties
const ND := 3                  # golven per frequentie
const N := NF * ND             # componenten (48)
const GAMMA := 3.3             # JONSWAP-piekfactor
const SPREAD_S := 10.0         # richtingsspreiding cos^2s (hoger = smaller)
const DIEPTE_PLAS := 2.6       # m, voor de dispersie (bodem van de plas, LakeData.ground_h)
const L_MIN := 0.5             # m, kortste golf in het veld (kortere doet de rimpel in de shader)
const DUUR_UUR := INF          # de wind waait al lang
const SEED := 1
const SCHERP := 0.95           # samen zijn de uitwijkingen nooit groter dan dit deel van omslaan
const TP_N := 32               # rijen in de tabel met amplitudes
const RIJ := NF + 4            # per rij: amplitude per golf bij Hs = 1 m, dan steilte, opzet, spreiding van de steilte, 0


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
## Terug: {f: PackedFloat32Array(NF), df: ..., comp: Array van {dx, dz, k, w, ph, fi}} met fi de index van de frequentie,
## van lang naar kort.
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
	var comp: Array = []
	for i in range(NF):
		var w := TAU * fs[i]
		var k := golfgetal(w, DIEPTE_PLAS)
		for j in range(ND):
			var th := 0.0
			while true:      # trek een richting uit de spreiding
				th = (rng.randf() - 0.5) * PI
				if rng.randf() < pow(cos(th * 0.5), 2.0 * SPREAD_S):
					break
			comp.append({"dx": cos(th_m + th), "dz": sin(th_m + th), "k": k, "w": w, "ph": rng.randf() * TAU, "fi": i})
	return {"f": fs, "df": dfs, "comp": comp}


## Tabel met de golfvorm bij TP_N piekperiodes van tp_min tot tp_max, voor Hs = 1 m. Alles is evenredig met Hs (de opzet met
## Hs^2), dus wie de Hs en Tp van een plek weet, heeft zo zijn golven. Eén rij: zie RIJ.
static func tabel(tp_min: float, tp_max: float, fs: PackedFloat32Array, dfs: PackedFloat32Array, k: PackedFloat32Array) -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	var amp := PackedFloat32Array()
	amp.resize(NF)
	for r in TP_N:
		amplitudes(1.0, lerpf(tp_min, tp_max, r / (TP_N - 1.0)), fs, dfs, amp)
		var steil := 0.0
		var opzet := 0.0
		var spreid := 0.0
		for i in NF:
			var a := amp[i] / sqrt(ND)
			var ki := k[i * ND]
			var plat := 1.0 / tanh(ki * DIEPTE_PLAS)
			uit.append(a)
			steil += ND * a * ki * plat
			opzet += ND * 0.5 * ki * a * a * plat
			spreid += ND * 0.5 * pow(a * ki * plat, 2.0)
		uit.append_array([steil, opzet, sqrt(spreid), 0.0])
	return uit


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


## Hoeveel keer de gewone spreiding een top steiler moet zijn om wit te worden: dan is er zoveel schuim als op echt water bij
## deze wind (Monahan & O'Muircheartaigh, 1980). De steilte is een som van veel golven, dus normaal verdeeld.
static func schuimgrens(u10: float) -> float:
	var wit := minf(0.3, 3.84e-6 * pow(maxf(u10, 0.0), 3.41))
	if wit < 1e-4:
		return 10.0
	var q := sqrt(-2.0 * log(wit))
	return q - (2.30753 + 0.27061 * q) / (1.0 + 0.99229 * q + 0.04481 * q * q)


## Korte golfjes die alleen in het licht te zien zijn: richting x, z, golfgetal, fase.
static func rimpels(wind_from: float) -> Array[Vector4]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var th_m := atan2(cos(wind_from), -sin(wind_from))
	var uit: Array[Vector4] = []
	for i in 24:
		var th := th_m + (rng.randf() + rng.randf() + rng.randf() - 1.5) * 1.1
		uit.append(Vector4(cos(th), sin(th), TAU / (0.2 * pow(15.0, rng.randf())), rng.randf() * TAU))
	return uit
