class_name SpelerProfiel
extends RefCounted
## Wie je bent en welke vlet van jou is (Mijn Vlet). Eén bestand: user://profiel.json, met naam, nummer en beslagkleur van je
## vlet, alle schade, vaaruren, reparaties, lessen en diploma's. Alle spelmodi lezen hier; er is dus maar één eigen vlet.
##
## Je vlet neemt in de vloot (Vloot) de plaats in van de boot die je vroeger in het menu koos.
##
## Veilig bewaren: eerst naar .tmp, dan het oude bestand naar .bak, dan pas op zijn plek. Bij het laden telt het geldige
## bestand met de hoogste volgorde (rev); een kapot bestand wordt .kapot en je reservekopie neemt het over.
##
## Let op: dit staat op de computer van de speler. De controlesom vindt een beschadigd bestand, geen valsspeler: wie wil, kan
## zijn eigen schade wegpoetsen. Een server onthoudt daarom zelf de laatste stand van elke vlet (NetVloot).

const PAD := "user://profiel.json"
const FORMAAT := 1
const MAX_BYTES := 512 * 1024
const WACHT := 1.5                 # s: wijzigingen vlak na elkaar gaan samen naar de schijf
const ZEKER := 120.0               # s: zo vaak vaaruren en afstand bewaren als er verder niets gebeurt

const KLEUREN := ["#1d7a3a", "#141414", "#6b3e1f", "#c8102e", "#f0be00", "#1f4fa8", "#e8e8e4", "#7d8286", "#e8700a", "#7a2a8c", "#e2679c", "#1a9aa0"]
const KLEUR_NAMEN := ["Groen", "Zwart", "Bruin", "Rood", "Geel", "Blauw", "Wit", "Grijs", "Oranje", "Paars", "Roze", "Turkoois"]

static var pad := PAD
static var bewaren := DisplayServer.get_name() != "headless"      # tests raken je eigen vlet niet aan
static var d := {}                 # het hele profiel; leeg = nog niet geladen of nog geen vlet
static var _geladen := false
static var _vuil := false
static var _t := 0.0
static var _t_zeker := 0.0


# ------------------------------------------------------------------ is er een vlet?
static func heeft_vlet() -> bool:
	laad()
	return d.has("vlet")


static func vlet() -> Dictionary:
	laad()
	return d.get("vlet", {})


## Plek van je vlet in Vloot.BOTEN, of -1 als je er nog geen hebt.
static func plek() -> int:
	return int(vlet().get("plek", -1))


## Neem een vlet in ontvangst: één keer per speler. Schade die je oude boot al had, gaat mee.
static func ontvang(naam: String, nummer: String, beslag: String, op_plek: int, oude_schade: Array = []) -> bool:
	laad()
	if d.has("vlet") or not NaamFilter.mag(naam) or not NaamFilter.nummer_mag(nummer) or not beslag in KLEUREN:
		return false
	if not d.has("speler"):
		d = {"formaat": FORMAAT, "speler": _id(), "geheim": _id() + _id(), "rev": 0, "lessen": {}, "diplomas": {}}
	d["vlet"] = {"id": _id(), "eigenaar": d["speler"], "naam": NaamFilter.net(naam), "nummer": nummer, "beslag": beslag, "plek": clampi(op_plek, 0, Vloot.KEUS - 1),
		"versie": 1, "gemaakt": int(Time.get_unix_time_from_system()), "plekken": oude_schade, "deuken": [], "vuil": 0.0,
		"uren": 0.0, "meters": 0.0, "botsingen": 0, "reparaties": 0}
	schrijf()
	return true


## Naam, nummer of beslagkleur veranderen (in de loods of in Mijn Vlet). De schade blijft zoals hij is.
static func wijzig(naam: String, nummer: String, beslag: String) -> bool:
	if not heeft_vlet() or not NaamFilter.mag(naam) or not NaamFilter.nummer_mag(nummer) or not beslag in KLEUREN:
		return false
	var v := vlet()
	v["naam"] = NaamFilter.net(naam)
	v["nummer"] = nummer
	v["beslag"] = beslag
	v.erase("naam_afgekeurd")
	nieuwe_versie()
	return true


## Mag de naam nog? Een nieuwere woordenlijst of een beheerder kan hem afkeuren; dan moet de speler een andere kiezen.
static func naam_goed() -> bool:
	var v := vlet()
	return not v.is_empty() and not v.has("naam_afgekeurd") and NaamFilter.mag(v["naam"])


static func keur_naam_af() -> void:
	if heeft_vlet() and not vlet().has("naam_afgekeurd"):
		vlet()["naam_afgekeurd"] = true
		nieuwe_versie()


## De beheerder van een server gaf je vlet een andere naam. Geen nieuwe versie: de server weet dit al.
static func neem_naam(naam: String) -> bool:
	if not heeft_vlet() or not NaamFilter.mag(naam):
		return false
	vlet()["naam"] = NaamFilter.net(naam)
	vlet().erase("naam_afgekeurd")
	_vuil = true
	return true


## De naam die iedereen mag zien.
static func toon_naam() -> String:
	return str(vlet()["naam"]) if naam_goed() else NaamFilter.NEUTRAAL


static func beginner() -> Dictionary:      # voorstel voor het personalisatiescherm
	var b: Dictionary = Vloot.BOTEN[Vloot.gekozen()]
	return {"naam": "", "nummer": str(b["nummer"]), "beslag": str(b["beslag"]), "plek": Vloot.gekozen()}


# ------------------------------------------------------------------ wat er met je vlet gebeurt
static func tel(wat: String, erbij: float) -> void:
	if heeft_vlet():
		var v := vlet()
		v[wat] = float(v.get(wat, 0.0)) + erbij


## Er is iets blijvends veranderd (schade, reparatie, naam). De versie gaat alleen omhoog: zo weet een server wat nieuwer is.
static func nieuwe_versie() -> void:
	if heeft_vlet():
		vlet()["versie"] = int(vlet()["versie"]) + 1
		_vuil = true


## Verwerk een gebeurtenis van SchadeMeter op je eigen vlet: niveau 0..5.
static func botsing(k: Dictionary) -> int:
	if not heeft_vlet():
		return 0
	if k["soort"] == "klap" and float(k["v"]) > 0.25:
		tel("botsingen", 1.0)
		_vuil = true
	var niveau := SchadeSysteem.niveau(SchadeSysteem.verwerk(vlet(), k, int(Time.get_unix_time_from_system())))
	if niveau > 0:
		nieuwe_versie()
	return niveau


## Naam, zeilnummer, beslag en schade zoals anderen ze mogen zien (samen zeilen). Vaaruren en lessen blijven van jou.
static func pas() -> Dictionary:
	var v := vlet()
	return {} if v.is_empty() else {"id": v["id"], "eigenaar": v["eigenaar"], "geheim": d["geheim"], "naam": v["naam"], "nummer": v["nummer"], "beslag": v["beslag"],
		"plek": v["plek"], "versie": v["versie"], "plekken": v["plekken"], "deuken": v["deuken"], "vuil": snappedf(v["vuil"], 0.01)}


## Een poging in een les is gelukt. Met badge = de les is gehaald; heb je alle lessen van een niveau, dan krijg je het speldiploma.
static func les_klaar(id: String, sterren: int, badge := false) -> void:
	if not heeft_vlet():
		return
	var l: Dictionary = d["lessen"].get(id, {"keer": 0, "sterren": 0})
	l["keer"] = int(l["keer"]) + 1
	l["sterren"] = maxi(int(l["sterren"]), sterren)
	l["badge"] = badge or l.get("badge", false)
	d["lessen"][id] = l
	for m: Dictionary in MenuCatalog.MANOEUVRES:
		if m["id"] == id and badge and MenuCatalog.MANOEUVRES.all(func(a: Dictionary) -> bool: return a.get("wsa") != m.get("wsa") or not a["speelbaar"] or d["lessen"].get(a["id"], {}).get("badge", false)):
			diploma("Speldiploma " + str(m["wsa"]))
	_vuil = true


## Wat je van een les gehaald hebt: {keer, sterren, badge}, of {} als je hem nog niet deed.
static func les(id: String) -> Dictionary:
	laad()
	return d.get("lessen", {}).get(id, {})


static func heeft_diploma(id: String) -> bool:
	laad()
	return d.get("diplomas", {}).has(id)


static func diploma(id: String) -> void:
	if heeft_vlet() and not d["diplomas"].has(id):
		d["diplomas"][id] = int(Time.get_unix_time_from_system())
		_vuil = true


## Onderhoudsstaat in woorden, voor het bootpaspoort. Alleen een samenvatting van echte plekken, geen getal dat iets doet.
static func staat() -> String:
	var v := vlet()
	if v.is_empty():
		return ""
	var plekken: Array = v["plekken"]
	var deuken: Array = v["deuken"]
	if deuken.is_empty() and plekken.is_empty():
		return "Als nieuw" if float(v.get("vuil", 0.0)) < 0.35 else "Gaaf, wel toe aan een sopje"
	var erg := 0.0
	for p: Dictionary in plekken:
		erg += float(p.get("ernst", 0.6)) * float(p.get("r", 0.2))
	for k: Dictionary in deuken:
		erg += float(k.get("diep", 0.01)) * 40.0
	return "Netjes, met wat gebruikssporen" if erg < 0.5 else ("Toe aan een klusdag" if erg < 2.0 else "Heeft veel te verduren gehad")


# ------------------------------------------------------------------ laden en bewaren
static func laad() -> void:
	if _geladen:
		return
	_geladen = true
	d = {}
	if not bewaren:
		return
	var best := {}
	for p: String in [pad, pad + ".tmp", pad + ".bak"]:
		var x := _lees(p)
		if not x.is_empty() and (best.is_empty() or int(x["rev"]) > int(best["rev"])):
			best = x
	if best.is_empty() and FileAccess.file_exists(pad):
		push_warning("Profiel is beschadigd en er is geen reservekopie: " + pad)
		DirAccess.rename_absolute(pad, pad + ".kapot")
	d = best


## Voor tests en na het wisselen van pad: vergeet wat er in het geheugen staat.
static func vergeet() -> void:
	_geladen = false
	_vuil = false
	d = {}


static func _lees(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	var t := f.get_as_text()
	var i := t.find("\n")
	if i != 64 or t.substr(i + 1).sha256_text() != t.left(i):
		return {}
	var j := JSON.new()
	if j.parse(t.substr(i + 1)) != OK or not j.data is Dictionary:
		return {}
	return _zet_om(j.data)


## Oudere vormen van het bestand omzetten, en onzin eruit. {} = niet te gebruiken.
static func _zet_om(x: Dictionary) -> Dictionary:
	if int(x.get("formaat", 0)) < 1 or int(x.get("formaat", 0)) > FORMAAT or not x.get("speler") is String:
		return {}
	x["rev"] = int(x.get("rev", 0))
	for k: String in ["lessen", "diplomas"]:
		if not x.get(k) is Dictionary:
			x[k] = {}
	var v: Variant = x.get("vlet")
	if not v is Dictionary or not (v as Dictionary).get("id") is String:
		x.erase("vlet")
		return x
	if not NaamFilter.nummer_mag(v.get("nummer")):
		v["nummer"] = "0"
	if not v.get("beslag") in KLEUREN:
		v["beslag"] = KLEUREN[0]
	if not v.get("naam") is String:
		v["naam"] = ""
	v["eigenaar"] = x["speler"]
	v["plek"] = clampi(int(v.get("plek", Vloot.STANDAARD)), 0, Vloot.KEUS - 1)
	v["versie"] = maxi(1, int(v.get("versie", 1)))
	for k: String in ["plekken", "deuken"]:
		if not v.get(k) is Array:
			v[k] = []
	v.merge(SchadeSysteem.keur(v), true)
	for k: String in ["uren", "meters", "vuil", "botsingen", "reparaties"]:
		var g: Variant = v.get(k, 0.0)
		v[k] = maxf(0.0, float(g)) if (g is float or g is int) and is_finite(float(g)) else 0.0
	return x


static func schrijf() -> bool:
	_vuil = false
	_t = 0.0
	_t_zeker = 0.0
	if not bewaren or d.is_empty():
		return false
	d["rev"] = int(d["rev"]) + 1
	var t := JSON.stringify(d)
	var f := FileAccess.open(pad + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Profiel bewaren lukt niet: " + pad)
		_vuil = true
		return false
	f.store_string(t.sha256_text() + "\n" + t)
	f.close()
	if _lees(pad + ".tmp").is_empty():      # schijf vol of kapot: het oude bestand laten staan
		_vuil = true
		return false
	if FileAccess.file_exists(pad) and not _lees(pad).is_empty():
		DirAccess.rename_absolute(pad, pad + ".bak")
	return DirAccess.rename_absolute(pad + ".tmp", pad) == OK


## Er is iets te bewaren; het gaat met het volgende rondje mee.
static func bewaar_straks() -> void:
	_vuil = true


## Elk beeldje: schrijft alleen als er iets veranderd is, en dan hoogstens eens per WACHT seconden.
static func tik(dt: float) -> void:
	_t_zeker += dt
	if _vuil:
		_t += dt
	if _vuil and _t >= WACHT or _t_zeker >= ZEKER and heeft_vlet():
		schrijf()


static func sluit() -> void:
	if heeft_vlet():
		schrijf()


static func _id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()
