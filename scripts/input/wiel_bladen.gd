class_name WielBladen
extends RefCounted
## Wat er in het actiewiel van de controller staat (ActieWiel): per vaartuig een paar bladen met knoppen.
## voor(main) -> [{"titel", "knoppen": [knop, ...]}, ...], elke frame opnieuw, dus de namen kloppen met wat er nu aanstaat.
## Een knop: "naam", "stand" (kleine tekst eronder), "aan" (geel randje) en één van deze drie:
##   "toets"   standaardtoets die het spel al kent (Toetsen); "lang" = zoveel seconden vasthouden
##   "doe"     Callable
##   "schuif"  {"lees", "zet", "min", "max", "toon"}: met de triggers minder of meer, zolang het wiel open is


static func voor(m: Node) -> Array:
	if m.op_schip():
		return [_schip(m), _varen(m)]
	if m.tender != null and m.tender.driving:
		return [_rib(m), _varen(m)]
	return [_zeilen(m), _trim(m), _uitleg(m), _varen(m)]


static func _knop(naam: String, toets: int, stand := "", aan := false) -> Dictionary:
	return {"naam": naam, "toets": toets, "stand": stand, "aan": aan}


static func _schakel(naam: String, toets: int, aan: bool) -> Dictionary:
	return _knop(naam, toets, "aan" if aan else "uit", aan)


# ---------------------------------------------------------------- lelievlet

static func _zeilen(m: Node) -> Dictionary:
	var st: Dictionary = m.input_state
	var groot := float(st["main_hoist"]) > 0.5
	var fok := float(st["jib_hoist"]) > 0.5
	var uit := []
	var sleept: bool = m.thor != null and m.thor.aangehaakt()
	if sleept:
		uit.append(_knop("Sleep losgooien", KEY_9, "achter de Thor"))
	elif m.walker != null and m.walker.enabled:
		var vast: bool = m.walker.moor != null
		uit.append(_knop("Losgooien" if vast else "Vastmaken", KEY_9, "ligt vast" if vast else "vaart los"))
	elif m.net_spel != null and m.thor != null:
		uit.append(_knop("Aanhaken", KEY_9, "achter de Thor"))
	uit.append(_knop("Grootzeil strijken" if groot else "Grootzeil hijsen", KEY_7, "staat" if groot else "gestreken", groot))
	uit.append(_knop("Fok strijken" if fok else "Fok hijsen", KEY_8, "staat" if fok else "gestreken", fok))
	uit.append(_knop("Fok over", KEY_F))
	var neer := float(st["board"]) > 0.5
	uit.append(_knop("Zwaard ophalen" if neer else "Zwaard neerlaten", KEY_Z, "omlaag" if neer else "omhoog", neer))
	var wrikt := bool(st.get("wrikstand", false))
	uit.append({"naam": "Stoppen met wrikken" if wrikt else "Wrikken", "stand": "zeilen hijsen" if wrikt else "zeilen neer en los", "aan": wrikt, "doe": _wrikken.bind(m)})
	uit.append(_schakel("Water hozen", KEY_L, bool(st["bailing"])))
	return {"titel": "Zeilen", "knoppen": uit}


## In één keer klaar om te wrikken (zeilen gestreken en los van de kant), of weer terug onder zeil.
static func _wrikken(m: Node) -> void:
	var st: Dictionary = m.input_state
	if bool(st.get("wrikstand", false)):
		st["main_hoist"] = 1.0
		st["jib_hoist"] = 1.0
		m.hud.flash_tip("Zeilen hijsen")
		return
	if m.thor != null and m.thor.aangehaakt():
		m.hud.flash_tip("Gooi eerst de sleep los")
		return
	st["main_hoist"] = 0.0
	st["jib_hoist"] = 0.0
	if m.walker != null and m.walker.moor != null:
		m.walker.losgooien()
	m.hud.flash_tip("Wrikken: %s = vooruit, linkerstick = sturen" % Pad.naam(Pad.TRIGGER_R), 5.0)


static func _trim(m: Node) -> Dictionary:
	var st: Dictionary = m.input_state
	var scouts := int(st["crew_count"])
	return {"titel": "Trim en bemanning", "knoppen": [
		_stand(st, "Piekeval", "piekeval"),
		_stand(st, "Onderlijk", "outhaul"),
		_stand(st, "Fok-leioog", "jib_lead"),
		{"naam": "Plaats in de boot", "schuif": {"lees": func() -> float: return float(st["crew_trim_x"]), "zet": func(w: float) -> void: st["crew_trim_x"] = w,
			"min": -1.0, "max": 1.0, "toon": Boordpaneel._kant.bind("achterin", "voorin")}},
		{"naam": "Uitzitten", "schuif": {"lees": func() -> float: return float(st["crew_hike_z"]), "zet": func(w: float) -> void:
			st["auto_hike"] = false
			st["crew_hike_z"] = w,
			"min": -1.0, "max": 1.0, "toon": func(w: float) -> String: return "vanzelf" if bool(st["auto_hike"]) else Boordpaneel._kant(w, "bakboord", "stuurboord")}},
		_schakel("Vanzelf uitzitten", KEY_U, bool(st["auto_hike"])),
		{"naam": "Scouts aan boord", "stand": str(scouts), "doe": func() -> void: st["crew_count"] = 2 if scouts >= 4 else scouts + 1},
	]}


## Schuif 0..1 die rechtstreeks in input_state zit.
static func _stand(st: Dictionary, naam: String, sleutel: String) -> Dictionary:
	return {"naam": naam, "schuif": {"lees": func() -> float: return float(st[sleutel]), "zet": func(w: float) -> void: st[sleutel] = w,
		"min": 0.0, "max": 1.0, "toon": func(w: float) -> String: return "%d%%" % roundi(w * 100.0)}}


static func _uitleg(m: Node) -> Dictionary:
	return {"titel": "Uitleg en meten", "knoppen": [
		_schakel("Grafieken", KEY_G, m.hud.meetpaneel == 2),
		_schakel("Meetgegevens", KEY_T, m.hud.meetpaneel == 1),
		_schakel("Druk op het zeil", KEY_P, m.heatmap_on),
		_schakel("Luchtstroom", KEY_O, m.streamlines_on),
		_schakel("Zeilpunt en lateraal punt", KEY_K, m.force_centres.visible),
		_schakel("Uitlegpijlen", KEY_X, m.explain.active),
	]}


# ---------------------------------------------------------------- motorboten

static func _schip(m: Node) -> Dictionary:
	var sm: Node = m.schip_nu()
	var loopt: bool = sm.ship.running
	var uit := [
		_knop("Motor stoppen" if loopt else "Motor starten", KEY_E, "loopt" if loopt else "uit", loopt),
		_knop("Trossen losgooien" if sm.moored else "Trossen vastmaken", KEY_L, "ligt vast" if sm.moored else "vaart los", sm.moored)]
	if m.net_spel != null and sm == m.thor:      # samen zeilen: L hoort daar bij de sleep, de Thor ligt niet aan trossen
		uit.pop_back()
	uit.append(_knop("Handel in neutraal", KEY_Q))
	uit.append({"naam": "Scheepshoorn", "toets": KEY_SPACE, "lang": 1.2})
	if sm == m.thor:
		var sleept: bool = not m.net.lijnen().is_empty() if m.net_spel != null else m.thor.aangehaakt()
		uit.append(_knop("Sleep losgooien" if sleept else "Vlet aanhaken", KEY_9, "sleept" if sleept else "", sleept))
	else:
		uit.append(_knop("Stuurhut omhoog" if sm.hut_doel > 0.5 else "Stuurhut omlaag", KEY_U))
	uit.append(_knop("Terug in je vlet" if m.net_spel != null else "Stuurwiel loslaten", KEY_ENTER))
	return {"titel": "Thor" if sm == m.thor else "Avontuur", "knoppen": uit}


static func _rib(m: Node) -> Dictionary:
	var t: TenderMode = m.tender
	var uit := []
	for r: Array in [["Motor intrimmen", 0.0], ["Motor half", 0.4], ["Motor uittrimmen", 1.0]]:
		var w: float = r[1]
		uit.append({"naam": r[0], "stand": "%d%%" % roundi(w * 100.0), "aan": absf(t.trim_cmd - w) < 0.02, "doe": func() -> void:
			t.trim_cmd = w
			t.rib.trim = w})
	uit.append(_knop("Terug in je vlet" if m.net_spel != null else "Uitstappen", KEY_ENTER, "" if m.net_spel != null else "bij de kant"))
	if m.net_spel == null:
		uit.append(_knop("RIB opruimen", KEY_F6))
	return {"titel": "RIB", "knoppen": uit}


# ---------------------------------------------------------------- overal

static func _varen(m: Node) -> Dictionary:
	var wind: String = MenuCatalog.WIND_BFT[m.wind_level]
	var uit := [
		_knop("Andere camera", KEY_C, m.CAM_MODES[m.cam_mode]),
		_knop("Meer wind", KEY_EQUAL, wind),
		_knop("Wind draaien", KEY_V, "uit het " + Boordpaneel.RICHTINGEN[Boordpaneel.richting_van(m.env.wind_base_from)]),
		_knop("Minder wind", KEY_MINUS, wind),
		_knop("Boordpaneel", KEY_TAB, "alles op een rij")]
	if m.tender != null and m.in_vlet():
		uit.append(_knop("Naar de RIB", KEY_F6))
	return {"titel": "Camera en wind", "knoppen": uit}
