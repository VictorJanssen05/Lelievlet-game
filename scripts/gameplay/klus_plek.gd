class_name KlusPlek
extends RefCounted
## Eén beschadigde plek op de vlet of op houtwerk en wat je eraan kunt klussen. Zuivere spelregels op een raster van N x N vakjes,
## zonder beeld of invoer (KlusMode stuurt, BootSchade tekent).
##
## Volgorde op staal: schuren, ontvetten met ammonia in water, naspoelen met schoon water, laten drogen, verven. Op hout
## (zone "lak"): schuren, stof afnemen met een natte spons, laten drogen, blank lakken. Elke stap maakt zichzelf af als
## vrijwel alles gedaan is, zodat je nooit op het laatste stipje hoeft te jagen.
##
## Schuren doe je met één korrel naar keuze. Hoe fijner, hoe langzamer en hoe minder goede verf eromheen eraf gaat.
## Staal kan prima tegen korrel 80; op hout geeft alles grover dan 150 krassen die je door de blanke lak heen ziet, en die
## moet je er eerst met 150 of fijner weer uit schuren.

enum Stap { SCHUREN, WASSEN, SPOELEN, DROGEN, VERVEN, KLAAR }

const NAMEN := ["Schuren", "Wassen", "Spoelen", "Drogen", "Verven", "Klaar"]
const NAMEN_HOUT := ["Schuren", "", "Stof afnemen", "Drogen", "Lakken", "Klaar"]
const N := 64
const KWAST_R := 0.062            # m, straal van wat je hand in één keer raakt
const GENOEG := 0.93              # deel van de vakjes dat goed moet zijn om de stap af te ronden
const WATER := 0.05               # m boven de waterlijn: tot hier kun je de romp doen
const DROOG_T := 12.0             # s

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


static func maak(z: String, op: Vector3, normaal: Vector3, straal: float, zd: int) -> KlusPlek:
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


## Bepaal de vorm van de schade. romp = per vakje 1 als daar echt romp zit (leeg = overal).
func vul(romp := PackedByteArray()) -> void:
	var ruis := FastNoiseLite.new()
	ruis.seed = zaad
	ruis.frequency = 0.05
	_doet_mee.clear()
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
			var q := Vector2(x + 0.5, y + 0.5) / N * 2.0 - Vector2.ONE
			# een schram: langer dan hoog, met rafelige randen
			var d := Vector2(q.x / 0.86, q.y / 0.50).length() + 0.42 * ruis.get_noise_2d(x * 0.55, y * 1.5)
			var v := clampf((1.0 - d) / 0.35, 0.0, 1.0)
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
		Stap.VERVEN: return "Zet het in de blanke lak" if hout() else "Verf eroverheen met %s" % zone
	return "Zo goed als nieuw!"


## Waarom dit gereedschap hier nu niets doet ("" = het werkt).
func bezwaar(id: String) -> String:
	if stap == Stap.KLAAR:
		return "Deze plek is klaar."
	var soort := KlusSpullen.soort(id)
	if stap == Stap.DROGEN:
		return ("Nog nat! Lak hecht niet op nat hout." if hout() else "Nog nat! Verf hecht niet op een natte romp.") if soort == "verf" else "Laat het eerst drogen."
	match soort:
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
			if stap < Stap.VERVEN:
				return "Eerst schoonmaken: op stof en vet hecht de verf niet."
			if id != zone and (hout() or id == "lak"):
				return "Op houtwerk gaat blanke lak." if hout() else "Blanke lak is voor het houtwerk."
			return "" if id == zone else "Verkeerde kleur: dit stuk is %s." % zone
	return "Daar kun je niet mee klussen."


## Werk dt seconden met gereedschap id rond (u, v). Geeft terug: "" (bezig), "stap" (stap klaar),
## "kras" (te grof papier op hout) of "niets" (dit gereedschap doet hier niets).
func werk(id: String, op: Vector2, dt: float) -> String:
	if bezwaar(id) != "":
		return "niets"
	var c := op * N
	var straal := KWAST_R / (2.0 * r) * N
	var schuur := KlusSpullen.soort(id) == "schuur"
	var korrel: Array = KORREL[KlusSpullen.korrel(id)] if schuur else []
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
			elif stap == Stap.VERVEN:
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
		Stap.VERVEN: klaar = _deel(func(i: int) -> bool: return verf[i] > 0.9)
	if klaar < GENOEG:
		return false
	_naar_stap(Stap.SPOELEN if stap == Stap.SCHUREN and hout() else stap + 1)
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
	_naar_stap(Stap.VERVEN)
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
		Stap.VERVEN: return gemiddeld(verf)
	return 1.0


# ------------------------------------------------------------------ bewaren
func bewaar() -> Dictionary:
	return {"zone": zone, "p": [p.x, p.y, p.z], "n": [n.x, n.y, n.z], "r": r, "zaad": zaad, "stap": int(stap), "gaaf": gaaf}


## Leeg (null) als de gegevens niet kloppen.
static func laad(d: Dictionary) -> KlusPlek:
	var q: Variant = d.get("p")
	var m: Variant = d.get("n")
	if not (q is Array and m is Array and q.size() == 3 and m.size() == 3) or not str(d.get("zone")) in ["rood", "geel", "beige", "lak"]:
		return null
	var k := maak(str(d["zone"]), Vector3(q[0], q[1], q[2]), Vector3(m[0], m[1], m[2]), clampf(float(d.get("r", 0.2)), 0.08, 0.4), int(d.get("zaad", 0)))
	k.stap = clampi(int(d.get("stap", 0)), 0, Stap.VERVEN) as Stap
	k.gaaf = d.get("gaaf", false) == true
	return k
