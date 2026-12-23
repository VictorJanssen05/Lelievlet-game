class_name NetVletten
extends RefCounted
## De persoonlijke vletten bij samen zeilen, aan de kant van de server. De server beslist: welke plek in de vloot van wie is,
## of een naam mag, wat een botsing aanricht en of een reparatie telt. Een speler krijgt alleen te horen wat er veranderde.
##
## Terugzetten van een oud profiel helpt niet: de server onthoudt per vlet de laatste versie en schade (register). Helemaal
## dicht is dat niet: wie een nieuwe vlet begint of zijn profiel met een hogere versie namaakt, komt erdoor. Daarvoor is een
## centrale database nodig, en die is er bewust niet.

const MAX_REGISTER := 400
const MELDERS := 3                 # zoveel verschillende spelers melden een naam: dan is hij voorlopig neutraal

static var pad := ""               # waar het register staat; leeg = alleen in het geheugen (tests)
static var _register := {}         # nummer van de vlet -> {geheim, versie, schade, vuil, afgekeurd, tijd}
static var _geladen := false

var van := {}                      # speler -> pas (BootPas.lees), met "plek", "speler", "neutraal", "stoot"
var post: Array = []               # [ontvanger (0 = iedereen, -id = iedereen behalve id), soort, inhoud]
var _melders := {}                 # nummer van de vlet -> {speler: true}


# ------------------------------------------------------------------ komen en gaan
## Een speler komt binnen met zijn eigen vlet op deze plek. Geeft "" of waarom hij een clubvlet krijgt.
func erbij(speler: int, ruw: Variant, plek: int) -> String:
	var p := BootPas.lees(ruw)
	if p.is_empty() or plek < 0:
		return "" if ruw == null or ruw is Dictionary and ruw.is_empty() else "Je vlet kon niet worden ingelezen. Je vaart nu met een clubvlet."
	if van.values().any(func(q: Dictionary) -> bool: return q["id"] == p["id"]):
		return "Je eigen vlet is hier al. Je vaart nu met een clubvlet."
	_laad()
	var oud: Dictionary = _register.get(p["id"], {})
	if not oud.is_empty():
		if oud["geheim"] != p["geheim"]:
			return "Deze vlet hoort bij iemand anders. Je vaart nu met een clubvlet."
		if int(oud["versie"]) >= int(p["versie"]):      # hier weten we meer dan in zijn profiel staat
			p.merge(BootPas.lees_schade(oud["schade"]), true)
			p["versie"] = int(oud["versie"])
	p["plek"] = plek
	p["speler"] = speler
	p["stoot"] = false
	p["neutraal"] = not NaamFilter.mag(p["naam"]) or _plat(p["naam"]) == str(oud.get("afgekeurd", "\n"))
	p["naam"] = NaamFilter.net(p["naam"])
	van[speler] = p
	_onthoud(p)
	_stuur_pas(p, 0)
	return ""


## Alles wat er al is, voor wie net binnenkomt.
func alles_voor(speler: int) -> void:
	for p: Dictionary in van.values():
		if int(p["speler"]) != speler:
			post.append([speler, NetProtocol.PAS, bericht(p, speler)])


func weg(speler: int) -> void:
	if not van.has(speler):
		return
	_onthoud(van[speler])
	_melders.erase(van[speler]["id"])
	post.append([-speler, NetProtocol.PAS, {"plek": van[speler]["plek"]}])      # die plek is weer een gewone clubvlet
	van.erase(speler)
	bewaar()


## Van wie is de boot op deze plek? 0 = van de club, dus voor iedereen.
func eigenaar(plek: int) -> int:
	for id: int in van:
		if int(van[id]["plek"]) == plek:
			return id
	return 0


func plekken() -> Array:
	return van.values().map(func(p: Dictionary) -> int: return p["plek"])


func bericht(p: Dictionary, voor: int) -> Dictionary:
	var d := {"plek": p["plek"], "speler": p["speler"], "id": p["id"], "naam": NaamFilter.NEUTRAAL if p["neutraal"] else p["naam"], "nummer": p["nummer"], "beslag": p["beslag"],
		"versie": p["versie"], "vuil": p["vuil"], "stoot": p["stoot"], "schade": BootPas.pak_schade(p["plekken"], p["deuken"])}
	if voor == int(p["speler"]) and p["neutraal"]:
		d["afgekeurd"] = true
	return d


func _stuur_pas(p: Dictionary, behalve: int) -> void:
	for wie: int in ([] if behalve == int(p["speler"]) else [int(p["speler"])]):
		post.append([wie, NetProtocol.PAS, bericht(p, wie)])
	post.append([-int(p["speler"]), NetProtocol.PAS, bericht(p, 0)])


# ------------------------------------------------------------------ de eigenaar verandert iets
## Naam, nummer en kleur mogen altijd anders; schade alleen als de vlet binnen of op de kar staat (repareren).
func wijzig(speler: int, ruw: Variant, droog: bool) -> void:
	var p: Dictionary = van.get(speler, {})
	var n := BootPas.lees(ruw)
	if p.is_empty() or n.is_empty() or n["id"] != p["id"] or n["geheim"] != p["geheim"]:
		return
	var oud: Dictionary = _register.get(p["id"], {})
	if int(n["versie"]) < int(p["versie"]):      # er kwam net schade bij die hij nog niet kent
		post.append([speler, NetProtocol.PAS, bericht(p, speler)])
		return
	p["nummer"] = n["nummer"]
	p["beslag"] = n["beslag"]
	if n["naam"] != p["naam"] or not p["neutraal"]:
		p["neutraal"] = not NaamFilter.mag(n["naam"]) or _plat(n["naam"]) == str(oud.get("afgekeurd", "\n"))
		if n["naam"] != p["naam"]:
			_melders.erase(p["id"])
		p["naam"] = NaamFilter.net(n["naam"])
	p["versie"] = n["versie"]
	var zelfde := BootPas.pak_schade(n["plekken"], n["deuken"]) == BootPas.pak_schade(p["plekken"], p["deuken"])
	if droog:
		p["plekken"] = n["plekken"]
		p["deuken"] = n["deuken"]
		p["vuil"] = n["vuil"]
	_onthoud(p)
	_stuur_pas(p, speler if (droog or zelfde) and not p["neutraal"] else 0)


func stootwillen(speler: int, uit: bool) -> void:
	if van.has(speler) and van[speler]["stoot"] != uit:
		van[speler]["stoot"] = uit
		_stuur_pas(van[speler], speler)


# ------------------------------------------------------------------ botsingen
## Na elke rekenstap: wat is er geraakt? Eén keer berekend, hier, en daarna naar iedereen. zit = speler -> plek in de vloot.
func stap(boten: Dictionary, liggers: Dictionary, zit: Dictionary) -> void:
	var raakt := []
	for id: int in boten:
		var b: Dictionary = boten[id]
		for k: Dictionary in b["phys"].meter.haal():
			if k["soort"] == "klap" and k["mat"] in ["vlet", "boot"]:
				raakt.append([b["phys"], k])
			if van.has(id) and int(van[id]["plek"]) == int(zit.get(id, -1)) and ((b["moor"] as Dictionary).is_empty() or aangevaren(k)):
				k["stoot"] = van[id]["stoot"]
				botsing(id, k)
	if raakt.is_empty():
		return
	# een vlet die ligt afgemeerd terwijl de eigenaar in een andere boot zit, heeft geen eigen fysica: die krijgt dezelfde
	# klap als wie er tegenaan vaart
	for id: int in van:
		var l: Dictionary = liggers.get(int(van[id]["plek"]), {})
		if l.is_empty() or int(l["loods"]) >= 0:
			continue
		var xf := Transform3D(Basis(Vector3.UP, PI * 0.5 - float(l["hdg"])), Vector3(l["x"], 0.0, l["z"]))
		for r: Array in raakt:
			var k: Dictionary = r[1]
			var t: Transform3D = (r[0] as BoatPhysics).get_boat_transform()
			var q := xf.affine_inverse() * (t * Vector3(k["x"], 0.0, k["z"]))
			if absf(q.x) < 2.9 and absf(q.z) < 1.3:
				var n := xf.basis.inverse() * (t.basis * Vector3(k["nx"], 0.0, k["nz"]))
				botsing(id, k.merged({"x": q.x, "z": q.z, "nx": -n.x, "nz": -n.z, "stoot": van[id]["stoot"], "mat": "vlet"}, true))


## Een vastgelegde boot wrijft de hele dag langs de steiger; daar telt alleen een ander die ertegenaan vaart.
static func aangevaren(k: Dictionary) -> bool:
	return k["soort"] == "klap" and k["mat"] in ["vlet", "staal", "boot", "rubber"]


func botsing(id: int, k: Dictionary) -> void:
	var p: Dictionary = van[id]
	var was := int(p["versie"])
	var anders := SchadeSysteem.verwerk(p, k, int(Time.get_unix_time_from_system()))
	if anders.is_empty():
		return
	p["versie"] = was + 1
	var bij := {"plekken": [], "deuken": []}
	for x: Array in anders:
		var lijst: Array = bij["plekken" if x[0] == "plek" else "deuken"]
		if not x[1] in lijst:
			lijst.append(x[1])
	var d := {"plek": p["plek"], "van": was, "versie": p["versie"], "bij": BootPas.pak_schade(bij["plekken"], bij["deuken"])}
	post.append([-id, NetProtocol.SCHADE, d])
	var klein := {}
	for n: String in ["soort", "v", "x", "z", "stoot", "wal"]:
		if k.has(n):
			klein[n] = k[n]
	post.append([id, NetProtocol.SCHADE, d.merged({"klap": klein, "niveau": SchadeSysteem.niveau(anders)})])
	_onthoud(p)


# ------------------------------------------------------------------ namen: melden en afkeuren
static func _plat(n: String) -> String:
	return n.to_lower().replace(" ", "")


## De beheerder keurt een naam af: iedereen ziet meteen een neutrale naam en de eigenaar moet een andere kiezen.
func keur_af(speler: int) -> bool:
	if not van.has(speler):
		return false
	var p: Dictionary = van[speler]
	p["neutraal"] = true
	_onthoud(p)
	_register[p["id"]]["afgekeurd"] = _plat(p["naam"])
	bewaar()
	_stuur_pas(p, 0)
	return true


## De beheerder geeft een vlet een andere naam; het spel van de eigenaar neemt die over in zijn profiel.
func hernoem(speler: int, naam: String) -> void:
	var p: Dictionary = van[speler]
	p["naam"] = NaamFilter.net(naam)
	p["neutraal"] = false
	_melders.erase(p["id"])
	_onthoud(p)
	_register[p["id"]]["afgekeurd"] = ""
	bewaar()
	_stuur_pas(p, speler)
	post.append([speler, NetProtocol.PAS, bericht(p, speler).merged({"nieuwe_naam": true})])


## Hoe vaak is de naam van deze vlet gemeld?
func gemeld(speler: int) -> int:
	return (_melders.get(van[speler]["id"], {}) as Dictionary).size() if van.has(speler) else 0


## Een speler meldt een naam. Zijn het er genoeg, dan is de naam weg tot de eigenaar een andere kiest.
func meld(wie: int, speler: int) -> Dictionary:
	if wie == speler or not van.has(speler) or van[speler]["neutraal"]:
		return {}
	var p: Dictionary = van[speler]
	var m: Dictionary = _melders.get_or_add(p["id"], {})
	if m.has(wie):
		return {}
	m[wie] = true
	if m.size() >= MELDERS:
		keur_af(speler)
	return {"naam": p["naam"], "keer": m.size()}


## Er kwam een woord bij in het filter: kijk alle namen nog eens na.
func keur_opnieuw() -> void:
	for p: Dictionary in van.values():
		if not p["neutraal"] and not NaamFilter.mag(p["naam"]):
			p["neutraal"] = true
			_stuur_pas(p, 0)


# ------------------------------------------------------------------ onthouden
func _onthoud(p: Dictionary) -> void:
	var oud: Dictionary = _register.get(p["id"], {})
	_register[p["id"]] = {"geheim": p["geheim"], "versie": p["versie"], "schade": BootPas.pak_schade(p["plekken"], p["deuken"]), "vuil": p["vuil"],
		"afgekeurd": oud.get("afgekeurd", ""), "tijd": int(Time.get_unix_time_from_system())}


static func _laad() -> void:
	if _geladen or pad == "":
		return
	_geladen = true
	for f: String in [pad, pad + ".bak"]:
		var b := FileAccess.get_file_as_bytes(f) if FileAccess.file_exists(f) else PackedByteArray()
		var d: Variant = bytes_to_var(b) if b.size() >= 8 else null
		if d is Dictionary:
			for id: Variant in d:
				var r: Variant = d[id]
				if id is String and r is Dictionary and r.get("geheim") is String and r.get("versie") is int and r.get("schade") is PackedByteArray and r.get("tijd") is int:
					_register[id] = r
			return


static func bewaar() -> void:
	if pad == "":
		return
	_laad()
	if _register.size() > MAX_REGISTER:      # de vletten die het langst niet geweest zijn eruit
		var oudst := _register.keys()
		oudst.sort_custom(func(a: String, b: String) -> bool: return int(_register[a]["tijd"]) < int(_register[b]["tijd"]))
		for id: String in oudst.slice(0, _register.size() - MAX_REGISTER):
			_register.erase(id)
	var f := FileAccess.open(pad + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(var_to_bytes(_register))
	f.close()
	if FileAccess.file_exists(pad):
		DirAccess.rename_absolute(pad, pad + ".bak")
	DirAccess.rename_absolute(pad + ".tmp", pad)
