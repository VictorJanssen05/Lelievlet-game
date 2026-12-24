class_name Voorkeuren
extends RefCounted
## Wat de speler instelt en wat voor alle spelvormen geldt: geluid, scherm, besturing en eigen toetsen.
## Bewaard in user://instellingen.cfg. Beeldkwaliteit staat apart in Grafisch (scripts/core/grafisch.gd).
## De velden zijn dezelfde als in BeeldLijst, zodat het instellingenscherm ze op dezelfde manier tekent.

const BESTAND := "user://instellingen.cfg"

const LIJST := {
	"kijk_snelheid": {"groep": "besturing", "naam": "Snelheid van rondkijken", "uitleg": "Hoe snel de camera draait met de muis of de rechterstick.",
		"soort": "schuif", "min": 0.4, "max": 2.0, "stap": 0.1, "vast": 1.0},
	"kijk_omgekeerd": {"groep": "besturing", "naam": "Op en neer kijken omdraaien", "uitleg": "", "soort": "aanuit", "vast": false},
	"trillen": {"groep": "besturing", "naam": "Controller laat je voelen wat er gebeurt", "uitleg": "Trillen bij een botsing, een gijp of in de RIB.", "soort": "aanuit", "vast": true},
	"muis_sturen": {"groep": "besturing", "naam": "Sturen met de muis", "uitleg": "Toont schuiven voor roer en schoten in beeld.", "soort": "aanuit", "vast": false},

	"vol_alles": {"groep": "geluid", "naam": "Alles", "uitleg": "", "soort": "schuif", "min": 0.0, "max": 1.0, "stap": 0.05, "vast": 1.0},
	"vol_natuur": {"groep": "geluid", "naam": "Wind en water", "uitleg": "", "soort": "schuif", "min": 0.0, "max": 1.0, "stap": 0.05, "vast": 1.0},
	"vol_motor": {"groep": "geluid", "naam": "Motoren", "uitleg": "De RIB en de schepen.", "soort": "schuif", "min": 0.0, "max": 1.0, "stap": 0.05, "vast": 1.0},
	"vol_effect": {"groep": "geluid", "naam": "Lopen, botsen en klussen", "uitleg": "", "soort": "schuif", "min": 0.0, "max": 1.0, "stap": 0.05, "vast": 1.0},

	"hud": {"groep": "scherm", "naam": "Informatie in beeld", "uitleg": "Rustig: alleen snelheid en kompas. Alles: ook helling, drift, roer en schoten.",
		"soort": "keuze", "opties": [[0, "Rustig"], [1, "Normaal"], [2, "Alles"]], "vast": 1},
	"hints": {"groep": "scherm", "naam": "Toetsen in beeld", "uitleg": "Kort: alleen als je net bent ingestapt of uitgestapt.",
		"soort": "keuze", "opties": [[0, "Uit"], [1, "Kort"], [2, "Altijd"]], "vast": 1},
	"vaarregels": {"groep": "scherm", "naam": "Hulp bij voorrang", "uitleg": "Laat zien wie moet wijken als je bij een computerboot in de buurt komt.",
		"soort": "aanuit", "vast": true},
	"snelheid": {"groep": "scherm", "naam": "Snelheid in", "uitleg": "", "soort": "keuze", "opties": [[0, "Knopen"], [1, "km/u"]], "vast": 0},
	"tekst": {"groep": "scherm", "naam": "Grootte van tekst en knoppen", "uitleg": "Geldt voor het menu en tijdens het varen.",
		"soort": "keuze", "opties": [[1.0, "Normaal"], [1.1, "Groot"], [1.2, "Extra groot"]], "vast": 1.0},
	"lessen_open": {"groep": "scherm", "naam": "Alle WSA-lessen open", "uitleg": "Voor begeleiders: je hoeft niet eerst de lessen en het examen ervoor te halen.",
		"soort": "aanuit", "vast": false},
	"ontwikkel": {"groep": "scherm", "naam": "Ontwikkelmodus", "uitleg": "Tijdens het zeilen staan alle trimschuiven, knoppen en schuiven voor roer en schoten vast in beeld.",
		"soort": "aanuit", "vast": false},
	"rib_turbo": {"groep": "scherm", "naam": "Turbo voor de RIB (100 pk)", "uitleg": "Ongeveer 130 km/u. Werkt alleen als je in je eentje vaart. F6 zet je in de RIB.",
		"soort": "aanuit", "vast": false, "alleen_bij": "ontwikkel"},
	"fps": {"groep": "scherm", "naam": "FPS-teller", "uitleg": "Klein tellertje linksonder met beelden per seconde.",
		"soort": "aanuit", "vast": false},
}

static var bestand := BESTAND      # tests zetten hier een eigen bestand neer
static var _los := {}
static var _toetsen := {}          # actie -> toets, alleen wat afwijkt van de standaard
static var _geladen := false
static var _luisteraars: Array[Callable] = []


static func wil(sleutel: String) -> Variant:
	_laad()
	return _los.get(sleutel, LIJST[sleutel]["vast"])


static func zet(sleutel: String, w: Variant) -> void:
	_laad()
	w = _netjes(sleutel, w)
	if w == LIJST[sleutel]["vast"]:
		_los.erase(sleutel)
	else:
		_los[sleutel] = w
	_bewaar()
	_meld()


static func in_groep(groep: String) -> Array[String]:
	var uit: Array[String] = []
	for s: String in LIJST:
		if LIJST[s]["groep"] == groep:
			uit.append(s)
	return uit


static func tekst(sleutel: String, w: Variant) -> String:
	return "%d%%" % roundi(float(w) * 100.0)


static func toetsen() -> Dictionary:
	_laad()
	return _toetsen


static func zet_toetsen(t: Dictionary) -> void:
	_laad()
	_toetsen = t
	_bewaar()
	_meld()


## Uitleg bij de eerste tocht: komt maar één keer.
static func welkom_gezien(zet_gezien := false) -> bool:
	_laad()
	var was: bool = _los.get("_welkom", false)
	if zet_gezien and not was:
		_los["_welkom"] = true
		_bewaar()
	return was


## Hoeveel de camera draait bij een muisbeweging of stick: x = opzij, y = op en neer.
static func kijk(v: Vector2) -> Vector2:
	var s := float(wil("kijk_snelheid"))
	return Vector2(v.x * s, v.y * (-s if wil("kijk_omgekeerd") else s))


## Alles wat niet bij één scène hoort (PadController roept dit aan bij elke wijziging).
static func pas_toe(venster: Window) -> void:
	Pad.trillen = wil("trillen")
	venster.content_scale_factor = float(wil("tekst"))
	var v := float(wil("vol_alles"))
	AudioServer.set_bus_mute(0, v <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))


## Laat een functie (zonder argumenten) aanroepen bij elke wijziging, en nu meteen een keer. Geen lambda gebruiken:
## een gewone functie van je node vervalt vanzelf na queue_free().
static func luister(f: Callable) -> void:
	if not _luisteraars.has(f):
		_luisteraars.append(f)
	f.call()


static func _meld() -> void:
	_luisteraars = _luisteraars.filter(func(f: Callable) -> bool: return f.is_valid())
	for f in _luisteraars:
		f.call()


## Juiste type en binnen het bereik; onzin in het bestand wordt de standaard.
static func _netjes(sleutel: String, w: Variant) -> Variant:
	var d: Dictionary = LIJST[sleutel]
	var getal: bool = w is int or w is float
	match d["soort"]:
		"aanuit":
			return bool(w) if w is bool or getal else d["vast"]
		"schuif":
			return clampf(snappedf(float(w), d["stap"]), d["min"], d["max"]) if getal else d["vast"]
	for o: Array in d["opties"]:
		if getal and is_equal_approx(float(o[0]), float(w)):
			return o[0]
	return d["vast"]


static func _laad() -> void:
	if _geladen:
		return
	_geladen = true
	_los = {}
	_toetsen = {}
	var cfg := ConfigFile.new()
	if _test() or cfg.load(bestand) != OK:
		return
	if cfg.has_section("los"):
		for s in cfg.get_section_keys("los"):
			if LIJST.has(s):
				var w: Variant = _netjes(s, cfg.get_value("los", s))
				if w != LIJST[s]["vast"]:
					_los[s] = w
	if cfg.get_value("spel", "welkom", false) is bool and cfg.get_value("spel", "welkom", false):
		_los["_welkom"] = true
	if cfg.has_section("toetsen"):
		for id in cfg.get_section_keys("toetsen"):
			var k: Variant = cfg.get_value("toetsen", id)
			if Toetsen.ACTIES.has(id) and k is int and k != KEY_ESCAPE:
				_toetsen[id] = k


static func _bewaar() -> void:
	if _test():
		return
	var cfg := ConfigFile.new()
	for s: String in _los:
		if s == "_welkom":
			cfg.set_value("spel", "welkom", true)
		else:
			cfg.set_value("los", s, _los[s])
	for id: String in _toetsen:
		cfg.set_value("toetsen", id, _toetsen[id])
	cfg.save(bestand)


## Voor tests: alles opnieuw uit het bestand lezen.
static func herlaad() -> void:
	_geladen = false


## Headless tests blijven van het bestand van de speler af.
static func _test() -> bool:
	return DisplayServer.get_name() == "headless" and bestand == BESTAND
