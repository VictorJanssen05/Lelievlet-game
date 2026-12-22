class_name KlusPlek
extends RefCounted
## Eén beschadigde plek op de vlet of op houtwerk en wat je eraan kunt klussen. Zuivere spelregels op een raster van N x N vakjes,
## zonder beeld of invoer (KlusMode stuurt, BootSchade tekent).
##
## Volgorde op staal: schuren, ontvetten met ammonia in water, naspoelen met schoon water, laten drogen, zo nodig gronden
## (blank staal), verven. Op hout (zone "lak"): schuren, stof afnemen met een natte spons, laten drogen, blank lakken. Elke
## stap maakt zichzelf af als vrijwel alles gedaan is, zodat je nooit op het laatste stipje hoeft te jagen.
##
## Schuren doe je met één korrel naar keuze. Hoe fijner, hoe langzamer en hoe minder goede verf eromheen eraf gaat.
## Staal kan prima tegen korrel 80; op hout geeft alles grover dan 150 krassen die je door de blanke lak heen ziet, en die
## moet je er eerst met 150 of fijner weer uit schuren.

enum Stap { SCHUREN, WASSEN, SPOELEN, DROGEN, VERVEN, KLAAR, GRONDEN }      # GRONDEN achteraan: de nummers staan in oude bestanden

const NAMEN := ["Schuren", "Wassen", "Spoelen", "Drogen", "Verven", "Klaar", "Gronden"]
const NAMEN_HOUT := ["Schuren", "", "Stof afnemen", "Drogen", "Lakken", "Klaar", ""]
const N := 64
const KWAST_R := 0.062            # m, straal van wat je hand in één keer raakt
const GENOEG := 0.93              # deel van de vakjes dat goed moet zijn om de stap af te ronden
const WATER := 0.05               # m boven de waterlijn: tot hier kun je de romp doen
const DROOG_T := 12.0             # s
const KAAL := 0.7                 # vanaf deze ernst zit je op blank staal: dan moet er eerst grondverf op

## korrel -> [haalt oude verf weg (per s), hoe glad het wordt (0..1), hoe erg goede verf eromheen slijt (0..1), en hoe snel (per s)]
const KORREL := {80: [2.4, 0.15, 0.90, 1.6], 120: [1.7, 0.45, 0.50, 0.9], 150: [1.25, 0.80, 0.24, 0.5], 240: [0.75, 1.0, 0.0, 0.0]}
const GLAD := 0.7                 # ruwer dan dit zie je krassen door de blanke lak

var zone := "rood"                # "rood" (romp), "geel" (berghout), "beige" (dolboord) of "lak" (houtwerk)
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
var fijn := PackedFloat32Array()  # hoe glad, 1 = geen kras te zien
var vuil := PackedFloat32Array()  # schuurstof en vet
var sop := PackedFloat32Array()
var nat := PackedFloat32Array()
var verf := PackedFloat32Array()
var veranderd := true             # beeld bijwerken
var _doet_mee := PackedInt32Array()
var _kan := PackedByteArray()     # 1 = hier zit echt romp of hout onder
var _begin := 1.0                 # schade bij het begin, opgeteld


## raster = false: alleen de plaats en richting, zonder de vakjes om aan te klussen.
static func maak(z: String, op: Vector3, normaal: Vector3, straal: float, zd: int, raster := true) -> KlusPlek:
	var k := KlusPlek.new()
	k.zone = z
	k.p = op
	k.n = normaal.normalized()
	if z in ["geel", "beige"]:      # ronde randen: recht van opzij werken, anders kijk je tegen de achterkant van een plek op de onderrand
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
	_begin = 0.0
	_kan = romp.duplicate()
	if _kan.is_empty():
		_kan.resize(N * N)
		_kan.fill(1)
	for y in N:
		for x in N:
			var i := y * N + x
			if zone == "rood" and (p + t * (2.0 * x / N - 1.0) * r + b() * (2.0 * y / N - 1.0) * r).y < WATER:
				_kan[i] = 0      # daaronder wordt het onderwaterschip
			var v := vv[i]
			if _kan[i] == 0:
				v = 0.0
			vorm[i] = v
			schade[i] = v
			fijn[i] = 1.0
			if v > 0.05:
				_doet_mee.append(i)
				_begin += v
	_naar_stap(stap)


## Hoeveel vakjes horen bij de plek?
func grootte() -> int:
	return _doet_mee.size()


func hout() -> bool:
	return zone == "lak"


## Hoe een stap hier heet ("" = die sla je over).
func naam(s: int) -> String:
	return NAMEN_HOUT[s] if hout() else NAMEN[s]


## Hoeveel goede verf er mee afging, vergeleken met de schade zelf (0 = niets, 1 = nog eens zoveel).
func erbij() -> float:
	return gemiddeld(vorm) * _doet_mee.size() / maxf(0.001, _begin) - 1.0


## Krassen in het hout, 0..1.
func krassen() -> float:
	return _deel(func(i: int) -> bool: return fijn[i] < GLAD) if hout() and stap == Stap.SCHUREN else 0.0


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
	_zet(vuil, 1.0 if s == Stap.WASSEN or s == Stap.SPOELEN and hout() else 0.0)
	_zet(sop, 1.0 if s == Stap.SPOELEN and not hout() else 0.0)
	_zet(nat, 1.0 if s == Stap.DROGEN else 0.0)
	_zet(verf, 1.0 if s == Stap.KLAAR else 0.0)
	if s == Stap.DROGEN:
		droog_t = DROOG_T


# ------------------------------------------------------------------ gereedschap
## Welk gereedschap kun je nu gebruiken? Eén ervan is genoeg. (id's uit KlusSpullen)
func nodig() -> Array[String]:
	match stap:
		Stap.SCHUREN:
			if hout():
				return ["p150", "p240"]
			return ["p80", "p120", "p150", "p240"]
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
			if krassen() > 0.1:
				return "Krassen in het hout! Schuur ze weg met korrel 150 of fijner"
			if hout():
				return "Schuur de oude lak weg met korrel 150 of fijner"
			return "Schuur de %s verf weg. Kies één korrel: grof is snel, fijn is netjes" % ("oude" if gaaf else "losse")
		Stap.WASSEN: return "Was stof en vet eraf met de spons en ammonia"
		Stap.SPOELEN: return "Neem het stof af met een natte spons" if hout() else "Spoel na met schoon water"
		Stap.DROGEN: return "Even wachten: nog %d s nat" % ceili(droog_t)
		Stap.GRONDEN: return "Blank staal! Zet er eerst grondverf op"
		Stap.VERVEN: return "Zet het in de blanke lak" if hout() else "Verf eroverheen met %s" % zone
	return "Zo goed als nieuw!"


## Waarom dit gereedschap hier nu niets doet ("" = het werkt).
func bezwaar(id_: String) -> String:
	if stap == Stap.KLAAR:
		return "Deze plek is klaar."
	var spul := KlusSpullen.soort(id_)
	if stap == Stap.DROGEN:
		return ("Nog nat! Lak hecht niet op nat hout." if hout() else "Nog nat! Verf hecht niet op een natte romp.") if spul == "verf" else "Laat het eerst drogen."
	match spul:
		"schuur":
			return "" if stap == Stap.SCHUREN else "Het schuren is al klaar."
		"sop":
			if hout():
				return "Op hout geen ammonia. Een natte spons is genoeg."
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
			if id_ != zone and (hout() or id_ == "lak"):
				return "Op houtwerk gaat blanke lak." if hout() else "Blanke lak is voor het houtwerk."
			return "" if id_ == zone else "Verkeerde kleur: dit stuk is %s." % zone
	return "Daar kun je niet mee klussen."


## Werk dt seconden met gereedschap id rond (u, v). Geeft terug: "" (bezig), "stap" (stap klaar),
## "kras" (te grof papier op hout) of "niets" (dit gereedschap doet hier niets).
func werk(id_: String, op: Vector2, dt: float) -> String:
	if bezwaar(id_) != "":
		return "niets"
	var c := op * N
	var straal := KWAST_R / (2.0 * r) * N
	var schuur := KlusSpullen.soort(id_) == "schuur"
	var korrel: Array = KORREL[KlusSpullen.korrel(id_)] if schuur else []
	var geraakt := 0
	for y in range(maxi(0, floori(c.y - straal)), mini(N, ceili(c.y + straal))):
		for x in range(maxi(0, floori(c.x - straal)), mini(N, ceili(c.x + straal))):
			var i := y * N + x
			var d := Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() / straal
			if d > 1.0:
				continue
			var k := dt * (1.0 - 0.45 * d)
			if schuur and d < 0.30 + 0.75 * float(korrel[2]):      # fijn papier pakt alleen vlak onder je hand
				_slijt(i, x, y, korrel, k)
			if vorm[i] <= 0.05:
				continue
			geraakt += 1
			if schuur:
				schade[i] = maxf(0.0, schade[i] - float(korrel[0]) * k)
				vuil[i] = minf(1.0, vuil[i] + 1.5 * k)
				fijn[i] = move_toward(fijn[i], korrel[1], (3.0 if fijn[i] > float(korrel[1]) else 0.55 * float(korrel[0])) * k)
			elif stap == Stap.WASSEN:
				vuil[i] = maxf(0.0, vuil[i] - 2.4 * k)
				sop[i] = minf(1.0, sop[i] + 3.0 * k)
			elif stap == Stap.SPOELEN:
				sop[i] = maxf(0.0, sop[i] - 2.8 * k)
				vuil[i] = maxf(0.0, vuil[i] - 2.8 * k)
				nat[i] = minf(1.0, nat[i] + 4.0 * k)
			elif stap == Stap.VERVEN or stap == Stap.GRONDEN:
				verf[i] = minf(1.0, verf[i] + 2.2 * k)
	if geraakt == 0:
		return ""
	veranderd = true
	if _rond_af():
		return "stap"
	return "kras" if schuur and hout() and float(korrel[1]) < GLAD else ""


## Goede verf naast de plek gaat mee met het schuren, met een ronde, rafelige rand: hoe grover, hoe meer.
func _slijt(i: int, x: int, y: int, korrel: Array, k: float) -> void:
	var q := Vector2(x + 0.5 - N * 0.5, y + 0.5 - N * 0.5).length() / (N * 0.5) + 0.05 * (sin(x * 0.37 + zaad) + sin(y * 0.53 + x * 0.11))
	var tot := float(korrel[2]) * smoothstep(0.90, 0.66, q)
	if _kan.is_empty() or _kan[i] == 0 or vorm[i] >= tot:
		return
	var was := vorm[i]
	vorm[i] = minf(tot, was + float(korrel[3]) * k)
	if was <= 0.05 and vorm[i] > 0.05:
		_doet_mee.append(i)


func _rond_af() -> bool:
	var klaar := 0.0
	match stap:
		Stap.SCHUREN: klaar = _deel(func(i: int) -> bool: return schade[i] < 0.12 and (fijn[i] >= GLAD or zone != "lak"))
		Stap.WASSEN: klaar = _deel(func(i: int) -> bool: return vuil[i] < 0.1)
		Stap.SPOELEN: klaar = _deel(func(i: int) -> bool: return maxf(sop[i], vuil[i]) < 0.1)
		Stap.VERVEN, Stap.GRONDEN: klaar = _deel(func(i: int) -> bool: return verf[i] > 0.9)
	if klaar < GENOEG:
		return false
	_naar_stap(Stap.VERVEN if stap == Stap.GRONDEN else (Stap.SPOELEN if stap == Stap.SCHUREN and hout() else stap + 1))
	return true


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
		Stap.SCHUREN: return (1.0 - gemiddeld(schade) * _doet_mee.size() / maxf(0.001, _begin)) * (1.0 - 0.6 * krassen())
		Stap.WASSEN: return 1.0 - gemiddeld(vuil)
		Stap.SPOELEN: return 1.0 - maxf(gemiddeld(sop), gemiddeld(vuil))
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
	if not (q is Array and m is Array and q.size() == 3 and m.size() == 3) or not str(d.get("zone")) in ["rood", "geel", "beige", "lak"]:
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
