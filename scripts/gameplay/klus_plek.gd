class_name KlusPlek
extends RefCounted
## Eén beschadigde plek op de vlet en wat je eraan kunt klussen. Zuivere spelregels op een raster van N x N vakjes,
## zonder beeld of invoer (KlusMode stuurt, BootSchade tekent).
##
## Volgorde, zoals je een boot in het echt bijwerkt: schuren van grof naar fijn, ontvetten met ammonia in water,
## naspoelen met schoon water, laten drogen, zo nodig gronden (blank staal), verven. Elke stap maakt zichzelf af als vrijwel alles gedaan is, zodat je
## nooit op het laatste stipje hoeft te jagen.

enum Stap { SCHUREN, WASSEN, SPOELEN, DROGEN, VERVEN, KLAAR, GRONDEN }      # GRONDEN achteraan: de nummers staan in oude bestanden

const NAMEN := ["Schuren", "Wassen", "Spoelen", "Drogen", "Verven", "Klaar", "Gronden"]
const N := 64
const KWAST_R := 0.062            # m, straal van wat je hand in één keer raakt
const GENOEG := 0.93              # deel van de vakjes dat goed moet zijn om de stap af te ronden
const DROOG_T := 12.0             # s
const KAAL := 0.7                 # vanaf deze ernst zit je op blank staal: dan moet er eerst grondverf op

## korrel -> [haalt oude verf en krassen weg (per s), hoe glad het hiermee kan worden (0..1)]
const KORREL := {80: [2.4, 0.25], 120: [1.0, 0.5], 150: [0.45, 0.75], 240: [0.06, 1.0]}
## Hoe snel het gladder wordt als je 1, 2, 3 of 4 korrels tegelijk opschuift: twee tegelijk kan, meer schiet niet op.
const OVERSLAAN := [1.7, 1.1, 0.14, 0.06]

var zone := "rood"                # "rood" (romp), "geel" (berghout) of "beige" (dolboord)
var p := Vector3.ZERO             # boot-lokaal
var n := Vector3.BACK
var t := Vector3.RIGHT            # langs de boot
var r := 0.2                      # m, halve zijde van het raster
var zaad := 0
var gaaf := false                 # geen schram: hier ben je zelf gaan schuren op goede verf
var stap := Stap.SCHUREN
var soort := "schram"             # "schram" (kapotte lak), "kras" of "schuur" (schuurspoor)
var ernst := 0.5                  # tot 0,35 in de lak, tot 0,7 tot op de grondverf, daarboven blank staal
var hoek := 0.0                   # rad, richting van een kras
var id := 0                       # volgnummer binnen deze vlet (SchadeSysteem)
var tijd := 0
var droog_t := 0.0                # s die het nog nat is
var klaar_t := 0.0                # s sinds de verf erop zit

var vorm := PackedFloat32Array()  # 0..1, hoe erg beschadigd dit vakje was (0 = gaaf)
var schade := PackedFloat32Array()
var fijn := PackedFloat32Array()
var vuil := PackedFloat32Array()  # schuurstof en vet
var sop := PackedFloat32Array()
var nat := PackedFloat32Array()
var verf := PackedFloat32Array()
var veranderd := true             # beeld bijwerken
var _doet_mee := PackedInt32Array()


## raster = false: alleen de plaats en richting, zonder de vakjes om aan te klussen.
static func maak(z: String, op: Vector3, normaal: Vector3, straal: float, zd: int, raster := true) -> KlusPlek:
	var k := KlusPlek.new()
	k.zone = z
	k.p = op
	k.n = normaal.normalized()
	if z != "rood":      # ronde randen: recht van opzij werken, anders kijk je tegen de achterkant van een plek op de onderrand
		k.n = Vector3(k.n.x, 0.0, k.n.z).normalized() if Vector2(k.n.x, k.n.z).length() > 0.2 else Vector3(0.0, 0.0, -1.0 if op.z < 0.0 else 1.0)
	var as_ := Vector3.RIGHT if absf(k.n.x) < 0.8 else Vector3.BACK      # op de spiegel loopt "langs" dwarsscheeps
	k.t = (as_ - k.n * k.n.dot(as_)).normalized()
	k.r = straal
	k.zaad = zd
	if not raster:
		return k
	for a: String in ["vorm", "schade", "fijn", "vuil", "sop", "nat", "verf"]:
		var leeg := PackedFloat32Array()
		leeg.resize(N * N)
		k.set(a, leeg)
	return k


## Dwars op t, in het vlak van de plek.
func b() -> Vector3:
	return n.cross(t)


## Plaats in het raster (0..1) van een boot-lokaal punt.
func uv(q: Vector3) -> Vector2:
	var d := q - p
	return Vector2(d.dot(t), d.dot(b())) / (2.0 * r) + Vector2(0.5, 0.5)


## Hoe erg elk vakje beschadigd is (0..1). Hangt alleen af van soort, hoek en zaad: elke computer tekent dezelfde kras.
static func vorm_van(soort_: String, hoek_: float, zd: int) -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	uit.resize(N * N)
	var ruis := FastNoiseLite.new()
	ruis.seed = zd
	ruis.frequency = 0.05
	var lijnen := []      # [hoogte, van, tot, dikte, bocht]
	var rng := RandomNumberGenerator.new()
	rng.seed = zd
	if soort_ != "schram":
		for k in (rng.randi_range(2, 4) if soort_ == "kras" else rng.randi_range(5, 8)):
			var m := rng.randf_range(-0.34, 0.34) * (0.7 if soort_ == "kras" else 1.0)
			var l := rng.randf_range(0.35, 0.84) if k > 0 else 0.84
			var x0 := rng.randf_range(-0.84, 0.84 - l * 2.0 + 0.001) if l < 0.8 else -0.84
			lijnen.append([m, x0, x0 + l * 2.0, rng.randf_range(0.045, 0.08) if soort_ == "kras" else rng.randf_range(0.07, 0.15), rng.randf_range(-0.10, 0.10)])
	var co := cos(hoek_)
	var si := sin(hoek_)
	for y in N:
		for x in N:
			var q := Vector2(x + 0.5, y + 0.5) / N * 2.0 - Vector2.ONE
			q = Vector2(q.x * co + q.y * si, q.y * co - q.x * si)
			var v := 0.0
			if soort_ == "schram":      # langer dan hoog, met rafelige randen
				var d := Vector2(q.x / 0.86, q.y / 0.50).length() + 0.42 * ruis.get_noise_2d(x * 0.55, y * 1.5)
				v = clampf((1.0 - d) / 0.35, 0.0, 1.0)
			else:
				for w: Array in lijnen:
					var af := absf(q.y - w[0] - w[4] * q.x * q.x - 0.03 * ruis.get_noise_2d(x * 0.9, zd % 100))
					var eind := smoothstep(w[1], w[1] + 0.22, q.x) * smoothstep(w[2], w[2] - 0.22, q.x)
					v = maxf(v, clampf(1.35 * (1.0 - af / w[3]), 0.0, 1.0) * eind)
				if soort_ == "schuur":
					v *= clampf(0.75 + 1.1 * ruis.get_noise_2d(x * 0.7, y * 4.0), 0.0, 1.0)
			uit[y * N + x] = v
	return uit


## Bepaal de vorm van de schade. romp = per vakje 1 als daar echt romp zit (leeg = overal).
func vul(romp := PackedByteArray()) -> void:
	_doet_mee.clear()
	var vv := vorm_van(soort, hoek, zaad)
	for y in N:
		for x in N:
			var i := y * N + x
			var v := vv[i]
			if not romp.is_empty() and romp[i] == 0:
				v = 0.0
			vorm[i] = v
			schade[i] = v
			if v > 0.05:
				_doet_mee.append(i)
	_naar_stap(stap)


## Hoeveel vakjes horen bij de plek?
func grootte() -> int:
	return _doet_mee.size()


func _zet(a: PackedFloat32Array, w: float) -> void:
	for i in _doet_mee:
		a[i] = w


## Zet alle vakjes zoals ze horen aan het begin van een stap (ook na het laden van een opgeslagen plek).
func _naar_stap(s: int) -> void:
	stap = s as Stap
	veranderd = true
	if s == Stap.SCHUREN:
		return
	_zet(schade, 0.0)
	_zet(fijn, 1.0)
	_zet(vuil, 1.0 if s == Stap.WASSEN else 0.0)
	_zet(sop, 1.0 if s == Stap.SPOELEN else 0.0)
	_zet(nat, 1.0 if s == Stap.DROGEN else 0.0)
	_zet(verf, 1.0 if s == Stap.KLAAR else 0.0)
	if s == Stap.DROGEN:
		droog_t = DROOG_T


# ------------------------------------------------------------------ gereedschap
## Welk gereedschap heb je nu nodig? (id's uit KlusSpullen)
func nodig() -> Array[String]:
	match stap:
		Stap.SCHUREN:
			var g := gemiddeld(fijn)
			if gemiddeld(schade) > 0.1 or g < 0.2:
				return ["p80"]
			if g < 0.45:
				return ["p120", "p150"]
			if g < 0.7:
				return ["p150", "p240"]
			return ["p240"]
		Stap.WASSEN: return ["ammonia"]
		Stap.SPOELEN: return ["water"]
		Stap.VERVEN: return [zone]
		Stap.GRONDEN: return ["grond"]
	return []


## Hoe erg de plek is bij (u, v), 0 = hoort er niet bij.
func vorm_op(op: Vector2) -> float:
	var c := Vector2i((op * N).floor()).clampi(0, N - 1)
	return vorm[c.y * N + c.x]


## Hoeveel er van vakje i te zien is: op goede verf alleen waar je al geschuurd hebt.
func zichtbaar(i: int) -> float:
	return vorm[i] - schade[i] if gaaf and stap == Stap.SCHUREN else vorm[i]


## Zelf begonnen, maar nog nauwelijks geschuurd?
func onaangeraakt() -> bool:
	return gaaf and stap == Stap.SCHUREN and gemiddeld(schade) > 0.9 * gemiddeld(vorm)


func opdracht() -> String:
	match stap:
		Stap.SCHUREN:
			return {"p80": "Schuur de oude verf op met korrel 80" if gaaf else "Schuur de losse verf weg met korrel 80", "p120": "Nu fijner: korrel 120 of 150",
				"p150": "Nog fijner: korrel 150 of 240", "p240": "Maak het glad met korrel 240"}[nodig()[0]]
		Stap.WASSEN: return "Was stof en vet eraf met de spons en ammonia"
		Stap.SPOELEN: return "Spoel na met schoon water"
		Stap.DROGEN: return "Even wachten: nog %d s nat" % ceili(droog_t)
		Stap.GRONDEN: return "Blank staal! Zet er eerst grondverf op"
		Stap.VERVEN: return "Verf eroverheen met %s" % {"rood": "rood", "geel": "geel", "beige": "beige"}[zone]
	return "Zo goed als nieuw!"


## Waarom dit gereedschap hier nu niets doet ("" = het werkt).
func bezwaar(id_: String) -> String:
	if stap == Stap.KLAAR:
		return "Deze plek is klaar."
	var spul := KlusSpullen.soort(id_)
	if stap == Stap.DROGEN:
		return "Nog nat! Verf hecht niet op een natte romp." if spul == "verf" else "Laat het eerst drogen."
	match spul:
		"schuur":
			return "" if stap == Stap.SCHUREN else "Het schuren is al klaar."
		"sop":
			return "" if stap == Stap.WASSEN else ("Eerst schuren, dan pas wassen." if stap == Stap.SCHUREN else "Dit is al ontvet.")
		"water":
			if stap == Stap.SPOELEN:
				return ""
			return "Eerst schuren, dan pas wassen." if stap == Stap.SCHUREN else ("Alleen water haalt het vet niet weg: neem eerst de ammonia." if stap == Stap.WASSEN else "Dit is al schoon.")
		"verf":
			if stap == Stap.SCHUREN:
				return "Eerst schuren: op losse verf blijft niets zitten."
			if stap == Stap.GRONDEN:
				return "" if id_ == "grond" else "Hier zit blank staal: eerst grondverf, anders gaat het roesten."
			if id_ == "grond":
				return "De grondverf zit er al op." if stap == Stap.VERVEN else "Eerst schoonmaken: op stof en vet hecht de grondverf niet."
			if stap < Stap.VERVEN:
				return "Eerst schoonmaken: op stof en vet hecht de verf niet."
			return "" if id_ == zone else "Verkeerde kleur: dit stuk is %s." % zone
	return "Daar kun je niet mee klussen."


## Werk dt seconden met gereedschap id rond (u, v). Geeft terug: "" (bezig), "korrel" (deze korrel is klaar),
## "stap" (stap klaar), "traag" (te grote sprong in korrel) of "niets" (dit gereedschap doet hier niets).
func werk(id_: String, op: Vector2, dt: float) -> String:
	if bezwaar(id_) != "":
		return "niets"
	var c := op * N
	var straal := KWAST_R / (2.0 * r) * N
	var schuur := KlusSpullen.soort(id_) == "schuur"
	var korrel: Array = KORREL[KlusSpullen.korrel(id_)] if schuur else []
	var traag := 0
	var geraakt := 0
	for y in range(maxi(0, floori(c.y - straal)), mini(N, ceili(c.y + straal))):
		for x in range(maxi(0, floori(c.x - straal)), mini(N, ceili(c.x + straal))):
			var i := y * N + x
			var d := Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() / straal
			if vorm[i] <= 0.05 or d > 1.0:
				continue
			geraakt += 1
			var k := dt * (1.0 - 0.45 * d)
			if schuur:
				if _schuur(i, korrel, k):
					traag += 1
			elif stap == Stap.WASSEN:
				vuil[i] = maxf(0.0, vuil[i] - 2.4 * k)
				sop[i] = minf(1.0, sop[i] + 3.0 * k)
			elif stap == Stap.SPOELEN:
				sop[i] = maxf(0.0, sop[i] - 2.8 * k)
				nat[i] = minf(1.0, nat[i] + 4.0 * k)
			elif stap == Stap.VERVEN or stap == Stap.GRONDEN:
				verf[i] = minf(1.0, verf[i] + 2.2 * k)
	if geraakt == 0:
		return ""
	veranderd = true
	var uit := _rond_af(korrel)
	return uit if uit != "" else ("traag" if traag * 2 > geraakt else "")


func _schuur(i: int, korrel: Array, k: float) -> bool:
	schade[i] = maxf(0.0, schade[i] - float(korrel[0]) * k)
	vuil[i] = minf(1.0, vuil[i] + 1.5 * k)
	if schade[i] > 0.35:
		return float(korrel[0]) < 0.9
	var kan := float(korrel[1])
	var sprong := kan - fijn[i]
	if sprong <= 0.0:      # te grof papier maakt weer krassen
		fijn[i] = maxf(kan, fijn[i] - 1.2 * k)
		return false
	var s := clampi(ceili(sprong / 0.25 - 0.01), 1, 4) - 1
	fijn[i] = minf(kan, fijn[i] + float(OVERSLAAN[s]) * k * 0.5)
	return s >= 2


func _rond_af(korrel: Array) -> String:
	if stap == Stap.SCHUREN:
		var kan := float(korrel[1])
		if float(korrel[0]) < 0.4 and gemiddeld(schade) > 0.1:
			return ""
		if _deel(func(i: int) -> bool: return schade[i] < 0.12 and absf(fijn[i] - kan) < 0.03) < GENOEG:
			return ""
		if kan >= 1.0:
			_naar_stap(Stap.WASSEN)
			return "stap"
		if absf(gemiddeld(fijn) - kan) < 0.0005 and gemiddeld(schade) < 0.0005:
			return ""      # al gemeld
		_zet(schade, 0.0)
		_zet(fijn, kan)
		return "korrel"
	var klaar := 0.0
	match stap:
		Stap.WASSEN: klaar = _deel(func(i: int) -> bool: return vuil[i] < 0.1)
		Stap.SPOELEN: klaar = _deel(func(i: int) -> bool: return sop[i] < 0.1)
		Stap.VERVEN, Stap.GRONDEN: klaar = _deel(func(i: int) -> bool: return verf[i] > 0.9)
	if klaar < GENOEG:
		return ""
	_naar_stap(Stap.VERVEN if stap == Stap.GRONDEN else stap + 1)
	return "stap"


## Tijd die vanzelf verstrijkt: drogen. true = het is net droog geworden.
func wacht(dt: float) -> bool:
	if stap == Stap.KLAAR:
		klaar_t += dt
	if stap != Stap.DROGEN:
		return false
	droog_t -= dt
	if droog_t > 0.0:
		return false
	_naar_stap(Stap.GRONDEN if ernst >= KAAL and not gaaf else Stap.VERVEN)
	return true


# ------------------------------------------------------------------ tellen
func _deel(goed: Callable) -> float:
	var m := 0
	for i in _doet_mee:
		if goed.call(i):
			m += 1
	return float(m) / maxi(1, _doet_mee.size())


func gemiddeld(a: PackedFloat32Array) -> float:
	var s := 0.0
	for i in _doet_mee:
		s += a[i]
	return s / maxi(1, _doet_mee.size())


## Voortgang van de huidige stap, 0..1.
func voortgang() -> float:
	match stap:
		Stap.SCHUREN: return 0.4 * (1.0 - gemiddeld(schade)) + 0.6 * gemiddeld(fijn)
		Stap.WASSEN: return 1.0 - gemiddeld(vuil)
		Stap.SPOELEN: return 1.0 - gemiddeld(sop)
		Stap.DROGEN: return 1.0 - droog_t / DROOG_T
		Stap.VERVEN, Stap.GRONDEN: return gemiddeld(verf)
	return 1.0


# ------------------------------------------------------------------ bewaren
func bewaar() -> Dictionary:
	return {"zone": zone, "p": [p.x, p.y, p.z], "n": [n.x, n.y, n.z], "r": r, "zaad": zaad, "stap": int(stap), "gaaf": gaaf, "soort": soort, "ernst": ernst, "hoek": hoek, "id": id, "tijd": tijd}


## Leeg (null) als de gegevens niet kloppen.
static func laad(d: Dictionary) -> KlusPlek:
	var q: Variant = d.get("p")
	var m: Variant = d.get("n")
	if not (q is Array and m is Array and q.size() == 3 and m.size() == 3) or not str(d.get("zone")) in ["rood", "geel", "beige"]:
		return null
	var k := maak(str(d["zone"]), Vector3(q[0], q[1], q[2]), Vector3(m[0], m[1], m[2]), clampf(float(d.get("r", 0.2)), 0.08, 0.4), int(d.get("zaad", 0)))
	var st := int(d.get("stap", 0))
	k.stap = (st if st == Stap.GRONDEN else clampi(st, 0, Stap.VERVEN)) as Stap
	k.soort = str(d.get("soort", "schram")) if str(d.get("soort")) in ["schram", "kras", "schuur"] else "schram"
	k.ernst = clampf(float(d.get("ernst", 0.5)), 0.0, 1.0)
	k.hoek = float(d.get("hoek", 0.0))
	k.id = int(d.get("id", 0))
	k.tijd = int(d.get("tijd", 0))
	k.gaaf = d.get("gaaf", false) == true
	return k
