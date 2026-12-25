class_name WielBladen
extends RefCounted
## Wat er in het actiewiel van de controller staat (ActieWiel): per vaartuig een paar bladen met knoppen.
## voor(main) -> [{"titel", "knoppen": [knop, ...]}, ...], elke frame opnieuw, dus de namen kloppen met wat er nu aanstaat.
## Een knop: "naam", "stand" (kleine tekst eronder), "aan" (geel randje) en één van deze drie:
## Elke knop heeft ook een "icoon" (WielIconen). Een icoon laat zien wat er gebéúrt: groot_op = grootzeil gaat omhoog.
##   "toets"   standaardtoets die het spel al kent (Toetsen); "lang" = zoveel seconden vasthouden
##   "doe"     Callable
##   "schuif"  {"lees", "zet", "min", "max", "toon"}: met de triggers minder of meer, zolang het wiel open is


static func voor(m: Node) -> Array:
	if m.op_schip():
		var lijnen: Node = m.schip_nu().get("lijnen")
		return [_schip(m), _varen(m)] if lijnen == null else [_schip(m), _landvasten(lijnen), _varen(m)]
	if m.tender != null and m.tender.driving:
		return [_rib(m), _varen(m)]
	return [_zeilen(m), _trim(m), _uitleg(m), _varen(m)]


static func _knop(icoon: String, naam: String, toets: int, stand := "", aan := false) -> Dictionary:
	return {"icoon": icoon, "naam": naam, "toets": toets, "stand": stand, "aan": aan}


static func _schakel(icoon: String, naam: String, toets: int, aan: bool) -> Dictionary:
	return _knop(icoon, naam, toets, "aan" if aan else "uit", aan)


# ---------------------------------------------------------------- lelievlet

static func _zeilen(m: Node) -> Dictionary:
	var st: Dictionary = m.input_state
	var groot := float(st["main_hoist"]) > 0.5
	var fok := float(st["jib_hoist"]) > 0.5
	var uit := []
	var sleept: bool = m.thor != null and m.thor.aangehaakt()
	if m.in_sleep():
		uit.append(_knop("sleep_los", "Sleep losgooien", KEY_9, "achter de Thor" if sleept else "achter de %s" % m.motorboten.filter(func(b: BaldurMode) -> bool: return b.aangehaakt())[0].naam))
	elif m.net_spel != null and m.thor != null and m.walker.moor == null and m.thor.kan_aanhaken():
		uit.append(_knop("sleep_vast", "Aanhaken", KEY_9, "achter de Thor"))
	elif m.net_spel != null and m.walker.moor == null and m.motorboten.any(func(b: BaldurMode) -> bool: return b.kan_aanhaken()):
		uit.append(_knop("sleep_vast", "Aanhaken", KEY_9, "achter de %s" % m.motorboten.filter(func(b: BaldurMode) -> bool: return b.kan_aanhaken())[0].naam))
	elif m.walker != null and m.walker.enabled:
		var vast: bool = m.walker.moor != null
		if NeusLijn.is_anker(m.walker.neuslijn):
			uit.append(_knop("los", "Anker op", KEY_9, "ligt voor anker"))
		elif m.ponton != null and m.ponton.bezig() and m.ponton.loop.opdracht().soort == "anker" and not vast:
			uit.append(_knop("vast", "Anker laten zakken", KEY_9, "eerst stilliggen"))
		elif m.walker.neuslijn != null:
			uit.append(_knop("los", "Los van de paal", KEY_9, "neus aan de paal"))
		elif m.walker.paal_lijn.keus() != Vector2.INF:
			uit.append(_knop("vast", "Lijn om de paal", KEY_9, "neus bij de paal"))
		else:
			uit.append(_knop("los" if vast else "vast", "Losgooien" if vast else "Vastmaken", KEY_9, "ligt vast" if vast else "vaart los"))
	uit.append(_knop("groot_neer" if groot else "groot_op", "Grootzeil strijken" if groot else "Grootzeil hijsen", KEY_7, "staat" if groot else "gestreken", groot))
	uit.append(_knop("fok_neer" if fok else "fok_op", "Fok strijken" if fok else "Fok hijsen", KEY_8, "staat" if fok else "gestreken", fok))
	uit.append(_knop("fok_over", "Fok over", KEY_F))
	if m.phys.kan_reven() and m.phys4 == null:
		var rif := roundi(float(st["rif"]))
		if rif < m.phys.rif_max:
			uit.append({"icoon": "reven", "naam": "Rif erbij" if rif > 0 else "Reven", "stand": MenuCatalog.rif_naam(rif), "aan": rif > 0, "doe": m.zet_rif.bind(rif + 1)})
		if rif > 0:
			uit.append({"icoon": "rif_eruit", "naam": "Rif eruit", "stand": MenuCatalog.rif_naam(rif), "aan": false, "doe": m.zet_rif.bind(rif - 1)})
	if m.phys.heeft_stormfok() and m.phys4 == null:
		var storm := bool(st["stormfok"])
		uit.append(_knop("stormfok", "Gewone fok" if storm else "Stormfok", KEY_SLASH, "stormfok staat" if storm else "gewone fok staat", storm))
	var neer := float(st["board"]) > 0.5
	uit.append(_knop("zwaard_op" if neer else "zwaard_neer", "Zwaard ophalen" if neer else "Zwaard neerlaten", KEY_Z, "omlaag" if neer else "omhoog", neer))
	var wrikt := bool(st.get("wrikstand", false))
	if m.net == null or m.net.soort != "race":      # in een race mag je niet wrikken
		uit.append({"icoon": "wrikken_stop" if wrikt else "wrikken", "naam": "Stoppen met wrikken" if wrikt else "Wrikken", "stand": "zeilen hijsen" if wrikt else "zeilen neer en los", "aan": wrikt, "doe": _wrikken.bind(m)})
	uit.append(_schakel("hozen", "Water hozen", KEY_L, bool(st["bailing"])))
	if m.ponton != null and m.ponton.kan_kiezen():
		uit.append(_knop("oefenen", "Andere oefening" if m.ponton.bezig() else "Oefenen", KEY_SPACE, "bij het ponton", m.ponton.bezig()))
	return {"titel": "Zeilen", "knoppen": uit}


## In één keer klaar om te wrikken (zeilen gestreken en los van de kant), of weer terug onder zeil.
static func _wrikken(m: Node) -> void:
	var st: Dictionary = m.input_state
	if bool(st.get("wrikstand", false)):
		st["main_hoist"] = 1.0
		st["jib_hoist"] = 1.0
		m.hud.flash_tip("Zeilen hijsen")
		return
	if m.in_sleep():
		m.hud.flash_tip("Gooi eerst de sleep los")
		return
	st["main_hoist"] = 0.0
	st["jib_hoist"] = 0.0
	if m.walker != null and m.walker.moor != null:
		m.walker.losgooien()
	m.hud.flash_tip("Wrikken: %s = vooruit, %s = achteruit of afduwen, linkerstick = sturen" % [Pad.naam(Pad.TRIGGER_R), Pad.naam(Pad.TRIGGER_L)], 5.0)


static func _trim(m: Node) -> Dictionary:
	var st: Dictionary = m.input_state
	var scouts := int(st["crew_count"])
	return {"titel": "Trim en bemanning", "knoppen": [
		_stand(st, "piekeval", "Piekeval", "piekeval"),
		_stand(st, "onderlijk", "Onderlijk", "outhaul"),
		_stand(st, "leioog", "Fok-leioog", "jib_lead"),
		{"icoon": "plaats", "naam": "Plaats in de boot", "schuif": {"lees": func() -> float: return float(st["crew_trim_x"]), "zet": func(w: float) -> void: st["crew_trim_x"] = w,
			"min": -1.0, "max": 1.0, "toon": Boordpaneel._kant.bind("achterin", "voorin")}},
		{"icoon": "uitzitten", "naam": "Uitzitten", "schuif": {"lees": func() -> float: return float(st["crew_hike_z"]), "zet": func(w: float) -> void:
			st["auto_hike"] = false
			st["crew_hike_z"] = w,
			"min": -1.0, "max": 1.0, "toon": func(w: float) -> String: return "vanzelf" if bool(st["auto_hike"]) else Boordpaneel._kant(w, "bakboord", "stuurboord")}},
		_schakel("uitzitten_auto", "Vanzelf uitzitten", KEY_U, bool(st["auto_hike"])),
		{"icoon": "scouts", "naam": "Scouts aan boord", "stand": str(scouts), "doe": func() -> void: st["crew_count"] = 2 if scouts >= 4 else scouts + 1},
	]}


## Schuif 0..1 die rechtstreeks in input_state zit.
static func _stand(st: Dictionary, icoon: String, naam: String, sleutel: String) -> Dictionary:
	return {"icoon": icoon, "naam": naam, "schuif": {"lees": func() -> float: return float(st[sleutel]), "zet": func(w: float) -> void: st[sleutel] = w,
		"min": 0.0, "max": 1.0, "toon": func(w: float) -> String: return "%d%%" % roundi(w * 100.0)}}


static func _uitleg(m: Node) -> Dictionary:
	return {"titel": "Uitleg en meten", "knoppen": [
		_schakel("grafiek", "Grafieken", KEY_G, m.hud.meetpaneel == 2),
		_schakel("meten", "Meetgegevens", KEY_T, m.hud.meetpaneel == 1),
		_schakel("druk", "Druk op het zeil", KEY_P, m.heatmap_on),
		_schakel("stroom", "Luchtstroom", KEY_O, m.streamlines_on),
		_schakel("punten", "Zeilpunt en lateraal punt", KEY_K, m.force_centres.visible),
		_schakel("pijlen", "Uitlegpijlen", KEY_X, m.explain.active),
	]}


# ---------------------------------------------------------------- motorboten

static func _schip(m: Node) -> Dictionary:
	var sm: Node = m.schip_nu()
	var loopt: bool = sm.ship.running
	var uit := [
		_knop("motor_stop" if loopt else "motor_start", "Motor stoppen" if loopt else "Motor starten", KEY_E, "loopt" if loopt else "uit", loopt),
		_knop("alles_los" if sm.moored else "alles_vast", "Trossen losgooien" if sm.moored else "Trossen vastmaken", KEY_L, "ligt vast" if sm.moored else "vaart los", sm.moored)]
	if m.net_spel != null and sm == m.thor:      # samen zeilen: daar gaan de trossen van de Thor vanzelf
		uit.pop_back()
	uit.append(_knop("neutraal", "Handel in neutraal", KEY_Q))
	if sm is BaldurMode:
		var hangt: bool = not sm.lijnen().is_empty()
		uit.append(_knop("sleep_los" if hangt else "sleep_vast", "Sleep losgooien" if hangt else "Vlet aanhaken", KEY_9, "sleept" if hangt else "", hangt))
		uit.append(_knop("uitstappen", "Uitstappen", KEY_ENTER, "bij de kant"))
		return {"titel": sm.naam, "knoppen": uit}
	uit.append({"icoon": "hoorn", "naam": "Scheepshoorn", "toets": KEY_SPACE, "lang": 1.2})
	if sm == m.thor:
		var sleept: bool = not m.net.lijnen().is_empty() if m.net_spel != null else m.thor.aangehaakt()
		uit.append(_knop("sleep_los" if sleept else "sleep_vast", "Sleep losgooien" if sleept else "Vlet aanhaken", KEY_9, "sleept" if sleept else "", sleept))
	else:
		uit.append(_knop("hut_op" if sm.hut_doel > 0.5 else "hut_neer", "Stuurhut omhoog" if sm.hut_doel > 0.5 else "Stuurhut omlaag", KEY_U))
	uit.append(_knop("stuurwiel_los", "Stuurwiel loslaten", KEY_ENTER))
	return {"titel": "Thor" if sm == m.thor else "Avontuur", "knoppen": uit}


## Landvasten één voor één (toets 1-4), zodra het schip ze heeft (AvontuurLijnen: "vast" per lijn).
static func _landvasten(lijnen: Node) -> Dictionary:
	var uit := []
	for l: Array in [["Voorlijn", "voorlijn", KEY_1], ["Voorspring", "voorspring", KEY_2], ["Achterspring", "achterspring", KEY_3], ["Achterlijn", "achterlijn", KEY_4]]:
		var vast: bool = lijnen.vast[uit.size()]
		uit.append(_knop(l[1] + ("_los" if vast else "_vast"), l[0] + (" los" if vast else " vast"), l[2], "", vast))
	return {"titel": "Landvasten", "knoppen": uit}


static func _rib(m: Node) -> Dictionary:
	var t: TenderMode = m.tender
	var uit := []
	for r: Array in [["Motor intrimmen", 0.0, "trim_in"], ["Motor half", 0.4, "trim_half"], ["Motor uittrimmen", 1.0, "trim_uit"]]:
		var w: float = r[1]
		uit.append({"icoon": r[2], "naam": r[0], "stand": "%d%%" % roundi(w * 100.0), "aan": absf(t.trim_cmd - w) < 0.02, "doe": func() -> void:
			t.trim_cmd = w
			t.rib.trim = w})
	uit.append(_knop("uitstappen", "Uitstappen", KEY_ENTER, "bij de kant"))
	uit.append(_knop("rib_weg", "RIB opruimen", KEY_F6))
	return {"titel": "RIB", "knoppen": uit}


# ---------------------------------------------------------------- overal

static func _varen(m: Node) -> Dictionary:
	var wind: String = MenuCatalog.WIND_BFT[m.wind_level]
	var uit := [
		_knop("camera", "Andere camera", KEY_C, m.CAM_MODES[m.cam_mode]),
		_knop("wind_meer", "Meer wind", KEY_EQUAL, wind),
		_knop("wind_draai", "Wind draaien", KEY_V, "uit het " + Boordpaneel.RICHTINGEN[Boordpaneel.richting_van(m.env.wind_base_from)]),
		_knop("wind_minder", "Minder wind", KEY_MINUS, wind),
		_knop("paneel", "Boordpaneel", KEY_TAB, "alles op een rij")]
	if m.tender != null and m.in_vlet():
		uit.append(_knop("rib", "Naar de RIB", KEY_F6))
	if m.route_gids != null and m.route_gids.bij_sluis() >= 0:
		uit.append(_knop("sluis", "Sluis bedienen", KEY_F5, m.route_gids.sluis_stand()))
	return {"titel": "Camera en wind", "knoppen": uit}
