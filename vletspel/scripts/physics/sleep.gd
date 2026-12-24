class_name Sleep
extends RefCounted
## De sleep achter de Thor: welke vletten eraan hangen en de kracht in elke sleeplijn. Puur natuurkunde.
##
## Een lijn kan alleen trekken. Staat hij strak, dan rekt hij: 20 mm polypropyleen houdt ~54 kN met 20% rek, dus
## kracht = EA / lengte x rek met EA = 270 kN, plus wat demping in het touw. De kracht grijpt aan waar de lijn vastzit:
## op de beting van de Thor, aan de boeg van een vlet en aan de spiegel van de vlet ervoor. Alles wat een sleep doet
## (snokken, bochten afsnijden, slingeren, de Thor die minder goed stuurt) volgt daaruit; er is geen stuurhulp.

const TUSSEN := 4.0                         # m water tussen twee boten
const BETING := Vector3(-2.10, 1.14, 0.0)   # op de Thor
const THOR_HEK := -3.77
const BOEG := Vector3(2.72, 0.66, 0.0)      # sleepoog op de vlet
const HEK := Vector3(-2.68, 0.55, 0.0)      # midden van de spiegel (hanepoot aan beide hoeken)
const EA := 2.7e5                           # N
const C := 1500.0                           # N per m/s, nooit meer dan de veerkracht zelf
const VER := 1.3                            # x de lengte: alleen als een boot is teruggezet; dan is hij los (breken doet de lijn niet)
const HAAK_AF := 9.0                        # m: zo ver gooi je een lijn
const HAAK_V := 1.5                         # m/s verschil in vaart waarbij dat nog lukt
const HAAL_V := 0.6                         # m/s waarmee je de lijn inhaalt
const HAAL_F := 400.0                       # N: harder kun je met twee man niet trekken
const MAX := 8
const SLIP_VER := 5.0                       # m: zoveel lijn kan er om de beting naar buiten slippen, daarna houdt hij vast
const REST_T := 1.5                         # s waarover trek_mee gelijk loopt met de server

## Volgorde achter de Thor: [{id, lang, d (vorige afstand), f (kracht in N)}]
var links: Array = []
var beting := BETING               # op de sleper; standaard de Thor
var hek_x := THOR_HEK
var ea := EA                       # rekstijfheid van deze lijn (N)
var rest := 0.0                    # N: wat de server meer of minder aan de lijn meet dan wij (trek_mee)
var slip := INF                    # N: harder kan de voorste lijn niet trekken, dan slippen de slagen om de beting en viert hij
var hoogstens := MAX               # zoveel boten kan deze sleper hebben


static func rust(nr: int) -> float:
	return TUSSEN + (BETING.x - THOR_HEK if nr == 0 else 0.0)


func _rust(nr: int) -> float:
	return TUSSEN + (beting.x - hek_x if nr == 0 else 0.0)


## Kan de voorste lijn nog verder naar buiten slippen?
func _kan_slippen(lang: float) -> bool:
	return is_finite(slip) and lang < _rust(0) + SLIP_VER


func plek(id: Variant) -> int:
	for i in links.size():
		if links[i]["id"] == id:
			return i
	return -1


func ids() -> Array:
	return links.map(func(l: Dictionary) -> Variant: return l["id"])


## Punt waar de volgende lijn vast komt: de spiegel van de laatste vlet, of de beting.
func eind(thor: Transform3D, vletten: Dictionary) -> Vector3:
	return thor * beting if links.is_empty() else (vletten[links[-1]["id"]] as Transform3D) * HEK


static func kan(haakpunt: Vector3, boeg: Vector3, v_haak: Vector3, v_boeg: Vector3) -> bool:
	return Vector2(haakpunt.x - boeg.x, haakpunt.z - boeg.z).length() < HAAK_AF and (v_haak - v_boeg).length() < HAAK_V


func haak(id: Variant, afstand: float) -> void:
	if plek(id) < 0 and links.size() < hoogstens:
		links.append({"id": id, "lang": maxf(_rust(links.size()), afstand), "d": afstand, "f": 0.0})


## Maak deze vlet los; wat erachter hing, komt ook los.
func los(id: Variant) -> Array:
	var i := plek(id)
	if i < 0:
		return []
	var weg := links.slice(i).map(func(l: Dictionary) -> Variant: return l["id"])
	links.resize(i)
	return weg


## Eén stap. vletten: id -> Transform3D. Geeft {"thor": kracht op de beting, id: [kracht boeg, kracht spiegel]} (wereld, N).
func stap(thor: Transform3D, vletten: Dictionary, dt: float) -> Dictionary:
	var uit := {"thor": Vector3.ZERO}
	var a := thor * beting
	var vorige: Variant = "thor"
	for i in links.size():
		var l: Dictionary = links[i]
		var x: Transform3D = vletten[l["id"]]
		var b := x * BOEG
		var r := b - a
		var d := r.length()
		if float(l["f"]) < HAAL_F and float(l["lang"]) > _rust(i):
			l["lang"] = maxf(_rust(i), minf(float(l["lang"]), maxf(d, _rust(i))) - HAAL_V * dt)
		if i == 0 and _kan_slippen(float(l["lang"])):
			l["lang"] = maxf(float(l["lang"]), minf(d / (1.0 + slip / ea), _rust(0) + SLIP_VER))
		var rek := d - float(l["lang"])
		var veer := maxf(0.0, ea / float(l["lang"]) * rek)
		var f := veer + clampf(C * (d - float(l["d"])) / dt, -veer, veer)
		if i == 0 and _kan_slippen(float(l["lang"])):
			f = minf(f, slip)
		if d > float(l["lang"]) * VER:
			links.resize(i)
			break
		l["f"] = f
		l["d"] = d
		var k := r / maxf(d, 1e-3) * f      # trekt a naar b
		if vorige is String and vorige == "thor":
			uit["thor"] = k
		else:
			uit[vorige][1] = k
		uit[l["id"]] = [-k, Vector3.ZERO]
		a = x * HEK
		vorige = l["id"]
	return uit


## Samen zeilen: de kracht op het haakpunt (wereld, N) voor wie alleen de sleper zelf uitrekent. r en v zijn de afstand en het
## verschil in vaart van het haakpunt naar de boeg. De snelle rukken rekenen we zelf; de server zegt hoe hard de lijn gemiddeld
## trekt (gemeten). Zonder dat laatste scheelt een paar centimeter in de plek van de vlet al de hele trekkracht.
func trek_mee(r: Vector3, v: Vector3, lang: float, gemeten: float, dt: float) -> Vector3:
	var d := maxf(r.length(), 1e-3)
	var veer := maxf(0.0, ea / lang * (d - lang)) if d < lang * VER else 0.0
	var f := veer + clampf(C * v.dot(r / d), -veer, veer)
	rest += (gemeten - f - rest) * minf(dt / REST_T, 1.0)
	return r / d * clampf(f + rest, 0.0, slip if _kan_slippen(lang) else INF)


## Anker: houdt een onbemande boot zachtjes op zijn plek (kracht op de boeg).
static func anker(boeg: Vector3, plek_: Vector2) -> Vector3:
	var r := plek_ - Vector2(boeg.x, boeg.z)
	var d := r.length()
	return Vector3.ZERO if d < 3.0 else Vector3(r.x, 0.0, r.y) / d * minf(400.0 * (d - 3.0), 1500.0)
