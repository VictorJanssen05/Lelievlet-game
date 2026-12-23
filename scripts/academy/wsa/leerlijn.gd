class_name Leerlijn
extends RefCounted
## De diplomalijn WSA 1 tot en met 4: welke lessen er zijn (data/leerlijn/wsa1.json ...), wat je al gehaald hebt en wat er open
## is. De eisen komen uit het Handboek Instructeur 2026 van de zeilschool (praktijkeisen Kielboot 1 tot en met 4).
## Voortgang staat in SpelerProfiel: per les het aantal sterren, per niveau een diploma.

const NIVEAUS := 4
const STRAAL := 110.0            # m: zo ver van het midden kom je in een les hooguit

static var _alles: Array = []


static func alle() -> Array:
	if _alles.is_empty():
		for n in range(1, NIVEAUS + 1):
			var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/leerlijn/wsa%d.json" % n))
			for l: Dictionary in w["lessen"]:      # wat de les niet zelf zegt, komt van het niveau
				l["niveau"] = n
				l["wind"] = l.get("wind", w["wind"])
				l["tips"] = l.get("tips", w["tips"])
				var h: Dictionary = (w["hulp"] as Dictionary).duplicate()
				h.merge(l.get("hulp", {}), true)
				l["hulp"] = h
			_alles.append(w)
	return _alles


static func niveau(n: int) -> Dictionary:
	return alle()[clampi(n, 1, NIVEAUS) - 1]


static func les(id: String) -> Dictionary:
	for w: Dictionary in alle():
		for l: Dictionary in w["lessen"]:
			if l["id"] == id:
				return l
	return {}


## De lessen van een niveau zonder het examen.
static func oefeningen(n: int) -> Array:
	return (niveau(n)["lessen"] as Array).filter(func(l: Dictionary) -> bool: return not l.get("examen", false))


static func examen(n: int) -> Dictionary:
	return (niveau(n)["lessen"] as Array).filter(func(l: Dictionary) -> bool: return l.get("examen", false))[0]


static func sterren(id: String) -> int:
	return int(SpelerProfiel.les(id).get("sterren", 0))


static func gehaald(id: String) -> bool:
	return bool(SpelerProfiel.les(id).get("badge", false))


static func diploma_naam(n: int) -> String:
	return "WSA %d" % n


static func heeft_diploma(n: int) -> bool:
	return SpelerProfiel.heeft_diploma(diploma_naam(n))


static func aantal_gehaald(n: int) -> int:
	return oefeningen(n).filter(func(l: Dictionary) -> bool: return gehaald(l["id"])).size()


static func alles_open() -> bool:
	return bool(Voorkeuren.wil("lessen_open"))


static func niveau_open(n: int) -> bool:
	return n <= 1 or alles_open() or heeft_diploma(n - 1)


static func les_open(l: Dictionary) -> bool:
	var n := int(l["niveau"])
	return niveau_open(n) and (not l.get("examen", false) or alles_open() or aantal_gehaald(n) == oefeningen(n).size())


## Waar je verder kunt: de eerste les die nog niet gehaald is. {} = alles van dit niveau is klaar.
static func volgende(n: int) -> Dictionary:
	for l: Dictionary in niveau(n)["lessen"]:
		if not (heeft_diploma(n) if l.get("examen", false) else gehaald(l["id"])):
			return l
	return {}


## Het niveau waar je mee bezig bent.
static func bezig_met() -> int:
	for n in range(1, NIVEAUS + 1):
		if not heeft_diploma(n):
			return n
	return NIVEAUS


## Uitslag bewaren. Geeft true als dit een nieuw diploma oplevert.
static func bewaar(l: Dictionary, aantal: int, geslaagd: bool) -> bool:
	SpelerProfiel.les_klaar(l["id"], aantal, geslaagd)
	if not l.get("examen", false) or not geslaagd or heeft_diploma(int(l["niveau"])):
		return false
	SpelerProfiel.diploma(diploma_naam(int(l["niveau"])))
	return true
