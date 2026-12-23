class_name BeeldStand
extends RefCounted
## Vloeiend beeld tussen de vaste rekenstappen (1/60 s). Het beeld loopt nooit precies gelijk met die stappen: bij 55
## beelden per seconde zitten er soms twee in één beeld, bij 240 meestal geen. Een RIB op 50 km/u sprong daardoor
## telkens 23 cm heen of terug.
##
## Vóór elke stap onthoudt bewaar() waar een boot was. Tijdens het bijwerken van het beeld zet toon() hem tussen die
## stand en de nieuwste in (alfa 0..1); terug() geeft de fysica daarna haar eigen stand weer, op de bit gelijk.

const NAMEN: Array[StringName] = [&"pos", &"vel", &"basis", &"yaw", &"pitch", &"phi", &"roll", &"heave", &"sim_time"]
const HOEKEN: Array[StringName] = [&"yaw", &"pitch", &"phi", &"roll"]
const SPRONG := 1.5                # m in één stap: verzet (reset, terug naar de box), dus niet ertussenin tekenen
const VERZET := 0.5                # m of rad: zoveel verandert het beeld een boot nooit, dan is hij ergens neergezet

var _vorige := {}                  # boot -> {naam: waarde} vóór de laatste stap
var _echt := {}                    # boot -> [{naam: waarde} van de fysica, {naam: waarde} die nu getoond wordt]


static func _lees(ding: Object) -> Dictionary:
	var uit := {}
	for n in NAMEN:
		var w: Variant = ding.get(n)
		if w != null:
			uit[n] = w
	return uit


## Vlak voor een rekenstap van deze boot (of van de klok: EnvState).
func bewaar(ding: Object) -> void:
	if _vorige.size() > 12 and not _vorige.has(ding):      # van boot gewisseld: oude boten niet vasthouden
		_vorige.clear()
	_vorige[ding] = _lees(ding)


func toon(ding: Object, alfa: float) -> void:
	if ding == null or not _vorige.has(ding) or _echt.has(ding):
		return
	var a: Dictionary = _vorige[ding]
	var b := _lees(ding)
	if b.has(&"pos") and not ((a[&"pos"] as Vector3).distance_to(b[&"pos"]) < SPRONG):
		return
	if b.has(&"sim_time") and absf(float(b[&"sim_time"]) - float(a[&"sim_time"])) > 0.1:
		return
	var nu := {}
	for n: StringName in b:
		if n in HOEKEN:
			nu[n] = float(a[n]) + angle_difference(a[n], b[n]) * alfa
		elif b[n] is Basis:
			nu[n] = (a[n] as Basis).slerp(b[n], alfa)
		else:
			nu[n] = lerp(a[n], b[n], alfa)
		ding.set(n, nu[n])
	_echt[ding] = [b, _lees(ding)]


## Alles weer zoals de fysica het had. Heeft het spel de boot intussen verplaatst, dan telt dat mee: een klein stukje
## (landvasten) komt erbij, een sprong (naar de box) blijft zoals hij is.
func terug() -> void:
	for ding: Object in _echt:
		var echt: Dictionary = _echt[ding][0]
		var getoond: Dictionary = _echt[ding][1]
		for n: StringName in echt:
			var nu: Variant = ding.get(n)
			if nu == getoond[n]:
				ding.set(n, echt[n])
			elif nu is Vector3 and n == &"pos" and (nu as Vector3).distance_to(getoond[n]) < VERZET:
				ding.set(n, (echt[n] as Vector3) + ((nu as Vector3) - (getoond[n] as Vector3)))
			elif nu is float and n != &"sim_time" and absf(angle_difference(getoond[n], nu)) < VERZET:
				ding.set(n, float(echt[n]) + (float(nu) - float(getoond[n])))
	_echt.clear()


## Camera die een doel volgt met een vaste vertraging (k per seconde), voor een doel dat in dt van "van" naar "naar"
## beweegt. Gewoon lerp(doel, k * dt) blijft bij een lang beeld minder ver achter dan bij een kort: dat schokt.
static func volg(cam: Vector3, van: Vector3, naar: Vector3, k: float, dt: float) -> Vector3:
	if dt < 1e-5:
		return cam
	var achter := (naar - van) / (k * dt)
	return naar - achter + (cam - van + achter) * exp(-k * dt)
