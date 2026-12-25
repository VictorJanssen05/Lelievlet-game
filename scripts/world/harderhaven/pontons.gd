class_name Pontons
extends RefCounted
## De drie oefenpontons van de zeilschool, naar de foto's en de stippen op de kaart van Victor (24-12-2026). Ze liggen dwars op de
## wind en draaien mee als de ingestelde windrichting verandert (niet bij vlagen of kleine shifts), zodat de ene lange kant altijd
## hogerwal is (lij, daar leg je tegen de wind in aan) en de andere altijd lagerwal (loef). Alles volgt uit de windrichting, dus
## de server en alle spelers hebben ze op dezelfde plek.
## Hier staan de gegevens en de botsing; het beeld is PontonBeeld en het oefenen PontonOefening.

## Maten in vletlengtes (5,7 m) volgens Victor: groot 3 bij 1, banden 2 bij 1, klein 1,5 bij 0,5. dek = m boven het water (geschat).
const LIJST: Array[Dictionary] = [
	{"soort": "groot", "naam": "het grote ponton", "plek": Vector2(-131.7, -422.4), "lang": 17.4, "breed": 5.8, "dek": 0.62, "mat": "hout"},
	{"soort": "banden", "naam": "het bandenponton", "plek": Vector2(-406.9, -304.6), "lang": 11.8, "breed": 5.7, "dek": 0.56, "mat": "rubber"},
	{"soort": "klein", "naam": "het kleine ponton", "plek": Vector2(-26.7, -134.4), "lang": 8.6, "breed": 2.9, "dek": 0.5, "mat": "staal"},
]
const RAND := 0.3                # straal van de stootrand
const BEREIK := Havens.BEREIK + 9.0

var wind := NAN                  # kompas (rad): waar de wind vandaan komt
var _vormen: Array = []          # per ponton een lijst capsules


static func plek(i: int) -> Vector2:
	return LIJST[i]["plek"]


static func lang(i: int) -> float:
	return LIJST[i]["lang"]


static func breed(i: int) -> float:
	return LIJST[i]["breed"]


static func naam(i: int) -> String:
	return LIJST[i]["naam"]


## langs = de lange kant op, op = de wind in.
static func langs(van: float) -> Vector2:
	var op := CourseLoader.compass_to_dir(van)
	return Vector2(-op.y, op.x)


static func yaw(van: float) -> float:
	var l := langs(van)
	return atan2(-l.y, l.x)


func zet_wind(van: float) -> void:
	if van == wind:
		return
	var l := langs(van)
	var op := CourseLoader.compass_to_dir(van)
	var nieuw: Array = []
	for d in LIJST:
		var p: Vector2 = d["plek"]
		var la: float = d["lang"]
		var br: float = d["breed"]
		var x := l * (la * 0.5 - RAND)
		var y := op * (br * 0.5 - RAND)
		var hart := l * (la - br) * 0.5
		var uit: Array = [_vorm(p - hart, p + hart, br * 0.5, d["mat"])]
		for s: float in [-1.0, 1.0]:      # rechte randen, anders is hij aan de hoeken rond
			uit.append(_vorm(p - x + y * s, p + x + y * s, RAND, d["mat"]))
			uit.append(_vorm(p - y + x * s, p + y + x * s, RAND, d["mat"]))
		nieuw.append(uit)
	_vormen = nieuw
	wind = van


static func _vorm(a: Vector2, b: Vector2, r: float, mat: String) -> Dictionary:
	return {"a": a, "b": b, "r": r, "mat": mat}


## Het ponton binnen bereik van (x, z), of -1.
static func welke(x: float, z: float, bereik := BEREIK) -> int:
	for i in LIJST.size():
		if plek(i).distance_squared_to(Vector2(x, z)) < bereik * bereik:
			return i
	return -1


## Botsvormen bij (x, z), voor Havens.bij().
func bij(x: float, z: float) -> Array:
	var i := welke(x, z)
	return _vormen[i] if i >= 0 and i < _vormen.size() else []


## Hoogte van het dek op (x, z), of NAN als daar geen ponton ligt.
func dek_h(x: float, z: float) -> float:
	var i := welke(x, z)
	if i < 0 or is_nan(wind):
		return NAN
	var d := Vector2(x, z) - plek(i)
	var l := langs(wind)
	return float(LIJST[i]["dek"]) if absf(d.dot(l)) <= lang(i) * 0.5 and absf(d.dot(l.orthogonal())) <= breed(i) * 0.5 else NAN
