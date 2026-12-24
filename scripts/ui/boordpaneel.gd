class_name Boordpaneel
extends CanvasLayer
## Boordpaneel (Tab): alles wat je tijdens déze tocht aanpast, terwijl je gewoon doorvaart.
## Omgeving (wind, camera), Boot en trim, en Uitleg in beeld. Wat altijd geldt staat in Instellingen (Esc).

enum Tab { OMGEVING, BOOT, UITLEG }
const RICHTINGEN := ["noord", "noordoost", "oost", "zuidoost", "zuid", "zuidwest", "west", "noordwest"]

var main: Node
var _paneel: PanelContainer
var _tabs: HBoxContainer
var _lijst: VBoxContainer
var _tab := 0
var _was := ""                  # waar de lijst voor gebouwd is: opnieuw bouwen als dat verandert
var _t := 0.0


func setup(m: Node) -> void:
	main = m


func _ready() -> void:
	layer = 8
	_paneel = PanelContainer.new()
	_paneel.add_theme_stylebox_override("panel", InstelRegels.vak(Color(InstelRegels.VLAK, 0.88), 12, 12))
	_paneel.anchor_left = 1.0
	_paneel.anchor_right = 1.0
	_paneel.anchor_bottom = 1.0
	_paneel.offset_left = -332
	_paneel.offset_right = -12
	_paneel.offset_top = 172       # onder het kaartje
	_paneel.offset_bottom = -12
	_paneel.theme = MenuStijl.thema()
	add_child(_paneel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_paneel.add_child(vb)
	var kop := HBoxContainer.new()
	vb.add_child(kop)
	var t := InstelRegels.tekst("Boordpaneel", 18)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kop.add_child(t)
	var dicht := InstelRegels.knop("Sluiten", false, 13)
	dicht.pressed.connect(sluit)
	kop.add_child(dicht)
	_tabs = InstelRegels.tabs(["Omgeving", "Boot en trim", "Uitleg"], toon, 14)
	vb.add_child(_tabs)
	_geen_focus(kop)
	_geen_focus(_tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true      # anders kom je met de controller niet onder de rand
	vb.add_child(scroll)
	var rand := MarginContainer.new()
	rand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rand.add_theme_constant_override("margin_right", 10)
	scroll.add_child(rand)
	_lijst = VBoxContainer.new()
	_lijst.add_theme_constant_override("separation", 11)
	rand.add_child(_lijst)
	_paneel.visible = false
	PadController.meld_menu(_paneel, sluit)


func is_open() -> bool:
	return _paneel.visible


func open(tab := -1) -> void:
	_paneel.visible = true
	main.hud.rechts_vrij(true)
	toon(_tab if tab < 0 else tab)


func sluit() -> void:
	_focus_los()
	_paneel.visible = false
	main.hud.rechts_vrij(false)


## Tab: open of dicht. Met een tabblad erbij (B): daarheen, of dicht als je daar al bent.
func wissel(tab := -1) -> void:
	if is_open() and (tab < 0 or tab == _tab):
		sluit()
	else:
		open(tab)


func _focus_los() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and _paneel.is_ancestor_of(f):
		f.release_focus()


func _process(dt: float) -> void:
	if not is_open():
		return
	# Met het toetsenbord blijven pijltjes en Enter voor de boot. Niet terwijl de muisknop nog ingedrukt is: een knop
	# die zijn focus kwijtraakt vergeet de klik (na gebruik van de controller kunnen deze knoppen focus krijgen).
	if not Pad.actief and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_focus_los()
	_t -= dt
	if _t <= 0.0:
		_t = 0.2
		if _was != _situatie():
			toon(_tab)
		else:
			InstelRegels.ververs(_lijst)


func toon(tab: int) -> void:
	_tab = tab
	_was = _situatie()
	InstelRegels.kies_tab(_tabs, tab)
	InstelRegels.leeg(_lijst)
	if tab != Tab.OMGEVING and not main.in_vlet():
		_lijst.add_child(InstelRegels.alinea(Pad.tekst("Dit werkt als je in de zeilboot zit. Loop erheen en stap in met Enter.")))
	else:
		match tab:
			Tab.OMGEVING: _omgeving()
			Tab.BOOT: _boot()
			Tab.UITLEG: _uitleg()
	_geen_focus(_lijst)


func _situatie() -> String:
	return "%s%s" % [main.in_vlet(), main.wind_op_slot()]


## Met het toetsenbord mag niets in dit paneel de pijltjes of Enter afpakken.
func _geen_focus(n: Node) -> void:
	if n is Control and not Pad.actief:
		(n as Control).focus_mode = Control.FOCUS_NONE
	for k in n.get_children():
		_geen_focus(k)


func _regel(d: Dictionary, lees: Callable, zet: Callable, toon_w := Callable()) -> void:
	_lijst.add_child(InstelRegels.regel(d, lees, zet, toon_w, true))


func _kop(t: String) -> void:
	_lijst.add_child(InstelRegels.tekst(t, 14, InstelRegels.GEEL))


## Schuif die rechtstreeks in input_state zit.
func _stand(naam: String, sleutel: String, uitleg: String) -> void:
	var st: Dictionary = main.input_state
	_regel({"naam": naam, "uitleg": uitleg, "soort": "schuif", "min": 0.0, "max": 1.0, "stap": 0.01},
		func() -> float: return float(st[sleutel]), func(w: float) -> void: st[sleutel] = w)


func _schakel(naam: String, uitleg: String, lees: Callable, wissel_om: Callable) -> void:
	_regel({"naam": naam, "uitleg": uitleg, "soort": "aanuit"}, lees, func(aan: bool) -> void:
		if bool(lees.call()) != aan:
			wissel_om.call())


# ---------------------------------------------------------------- de drie tabs

static func wind_opties() -> Array:
	var uit := []
	for i in MenuCatalog.WIND_BFT.size():
		uit.append([i, MenuCatalog.WIND_BFT[i]])
	return uit


static func richting_opties() -> Array:
	var uit := []
	for i in RICHTINGEN.size():
		uit.append([i, "uit het " + RICHTINGEN[i]])
	return uit


static func richting_van(rad: float) -> int:
	return posmod(roundi(rad / (PI * 0.25)), 8)


func _omgeving() -> void:
	var slot: String = main.wind_op_slot()
	if slot != "":
		_kop("Wind")
		_lijst.add_child(InstelRegels.alinea("%s, uit het %s" % [MenuCatalog.WIND_BFT[main.wind_level], RICHTINGEN[richting_van(main.env.wind_base_from)]], 15, InstelRegels.TEKST))
		_lijst.add_child(InstelRegels.alinea(slot))
	else:
		_regel({"naam": "Windkracht", "soort": "keuze", "opties": wind_opties()}, func() -> int: return main.wind_level, main._set_wind)
		_regel({"naam": "Wind", "soort": "keuze", "opties": richting_opties()}, func() -> int: return richting_van(main.env.wind_base_from),
			func(i: int) -> void: main._set_wind_van(i * PI * 0.25))
	if main.net_spel != null and main.net.soort == "race" and main.net.beheerder:
		_race()
	var cams := []
	for i in main.CAM_MODES.size():
		cams.append([i, main.CAM_MODES[i]])
	_regel({"naam": "Camera", "soort": "keuze", "opties": cams, "uitleg": "Slepen met de muis = rondkijken, scrollen = dichterbij."},
		func() -> int: return main.cam_mode, main._zet_cam)
	var adres: String = main.net_spel.adres_tekst() if main.net_spel != null else ""
	if adres != "":
		_kop("Samen zeilen")
		_lijst.add_child(InstelRegels.alinea(adres))


## Race in een eigen spel: de host stelt hem in.
func _race() -> void:
	var c: NetClient = main.net
	_kop("Race")
	_regel({"naam": "Afstand tot de loefboei", "soort": "keuze", "opties": afstand_opties(), "uitleg": "Past dat niet op de plas bij deze wind, dan ligt de boei dichterbij."},
		func() -> int: return int(c.race.get("afstand", 120)), func(w: int) -> void: c.vraag_race({"afstand": w}))
	_regel({"naam": "Aftellen tot de start", "soort": "keuze", "opties": aftel_opties(), "uitleg": "Geldt vanaf de volgende keer aftellen."},
		func() -> int: return int(c.race.get("aftellen", 60)), func(w: int) -> void: c.vraag_race({"aftellen": w}))
	_schakel("Zelf starten", "Aan: iedereen wacht in het startvak tot jij start. Uit: het aftellen begint vanzelf.",
		func() -> bool: return bool(c.race.get("zelf_start", false)), func() -> void: c.vraag_race({"zelf_start": not bool(c.race.get("zelf_start", false))}))
	_lijst.add_child(_race_knop("Nu starten", {"start": true}))
	_lijst.add_child(_race_knop("Iedereen terug in het startvak", {"opnieuw": true}))
	_kop("Beeld")


func _race_knop(t: String, wat: Dictionary) -> Button:
	var b := InstelRegels.knop(t)
	b.pressed.connect(func() -> void: main.net.vraag_race(wat))
	return b


static func afstand_opties() -> Array:
	return NetRace.AFSTANDEN.map(func(m: int) -> Array: return [m, "%d m" % m])


static func aftel_opties() -> Array:
	return NetRace.AFTELLEN.map(func(s: int) -> Array: return [s, "%d s" % s if s < 60 else "%d min" % (s / 60)])


func _boot() -> void:
	var st: Dictionary = main.input_state
	_kop("Zeilen en zwaard")
	_schakel("Grootzeil gehesen", "", func() -> bool: return float(st["main_hoist"]) > 0.5, main._toggle_hoist.bind("main_hoist", "Grootzeil"))
	_schakel("Fok gehesen", "", func() -> bool: return float(st["jib_hoist"]) > 0.5, main._toggle_hoist.bind("jib_hoist", "Fok"))
	_regel({"naam": "Stand van de fok", "soort": "keuze", "opties": [["bb", "Bakboord"], ["sb", "Stuurboord"]], "uitleg": "Welke schoot je aantrekt. Na een overstag zet je de fok zelf over."},
		func() -> String: return str(st["jib_mode"]) if str(st["jib_mode"]) in ["sb", "bb"] else main.phys.fok_kant(), func(w: String) -> void: st["jib_mode"] = w)
	if main.phys.kan_reven() and main.phys4 == null:
		_regel({"naam": "Reven", "soort": "keuze", "opties": range(main.phys.rif_max + 1).map(func(n: int) -> Array: return [n, MenuCatalog.rif_naam(n).capitalize()]),
			"uitleg": "Bij veel wind: maak het grootzeil kleiner. Elk rif is een slag van het zeil om de giek."},
			func() -> int: return roundi(float(st["rif"])), func(w: int) -> void: main.zet_rif(w))
	if main.phys.heeft_stormfok() and main.phys4 == null:
		_schakel("Stormfok", "Een kleine fok voor harde wind.", func() -> bool: return bool(st["stormfok"]), func() -> void: main.zet_stormfok(not bool(st["stormfok"])))
	_schakel("Zwaard omlaag", "", func() -> bool: return float(st["board"]) > 0.5, main._toggle_board)
	_schakel("Water hozen", "", func() -> bool: return bool(st["bailing"]), main._toggle_bailing)
	_kop("Bemanning")
	_regel({"naam": "Scouts aan boord", "soort": "keuze", "opties": [[2, "2"], [3, "3"], [4, "4"]]},
		func() -> int: return int(st["crew_count"]), func(w: int) -> void: st["crew_count"] = w)
	_schakel("Vanzelf uitzitten", "", func() -> bool: return bool(st["auto_hike"]), func() -> void: st["auto_hike"] = not bool(st["auto_hike"]))
	_regel({"naam": "Uitzitten", "soort": "schuif", "min": -1.0, "max": 1.0, "stap": 0.01}, func() -> float: return float(st["crew_hike_z"]),
		_zit_uit, func(w: float) -> String: return "vanzelf" if bool(st["auto_hike"]) else _kant(w, "bakboord", "stuurboord"))
	_regel({"naam": "Plaats in de boot", "soort": "schuif", "min": -1.0, "max": 1.0, "stap": 0.01}, func() -> float: return float(st["crew_trim_x"]),
		func(w: float) -> void: st["crew_trim_x"] = w, _kant.bind("achterin", "voorin"))
	_kop("Trim")
	_stand("Piekeval", "piekeval", "Strakker: het zeil draait bovenin minder open.")
	_stand("Onderlijk", "outhaul", "Strakker: een vlakker zeil.")
	_stand("Fok-leioog", "jib_lead", "0% is helemaal voor, 100% helemaal achter.")


func _zit_uit(w: float) -> void:
	main.input_state["auto_hike"] = false
	main.input_state["crew_hike_z"] = w


static func _kant(w: float, min_naam: String, plus_naam: String) -> String:
	return "midden" if absf(w) < 0.05 else "%d%% %s" % [roundi(absf(w) * 100.0), plus_naam if w > 0.0 else min_naam]


func _uitleg() -> void:
	var ex: ExplainOverlays = main.explain
	_regel({"naam": "Linksboven in beeld", "soort": "keuze", "opties": [[0, "Niets"], [1, "Cijfers"], [2, "Grafieken"]]},
		func() -> int: return main.hud.meetpaneel, main.hud.zet_meetpaneel)
	_schakel("Druk op het zeil in kleur", "", func() -> bool: return main.heatmap_on, main._toggle_heatmap)
	_schakel("Luchtstroom om de zeilen", "", func() -> bool: return main.streamlines_on, main._toggle_streamlines)
	_schakel("Zeilpunt en lateraal punt", "", func() -> bool: return main.force_centres.visible, main._toggle_punten)
	_schakel("Pijlen met uitleg", "Wind, krachten en drift. Kies hieronder welke.", func() -> bool: return ex.active, ex.toggle)
	for k: String in ExplainOverlays.LAYERS:
		var kleur: Color = ExplainOverlays.LAYER_INFO[k]["kleur"]
		var zet := func(aan: bool) -> void:
			if aan and not ex.active:
				ex.set_active(true)
			ex.set_layer(k, aan)
		var r := InstelRegels.regel({"naam": "    " + str(ExplainOverlays.LAYER_INFO[k]["naam"]), "soort": "aanuit"},
			func() -> bool: return ex.active and bool(ex.layers_on[k]), zet, Callable(), true)
		(r.get_child(0).get_child(0) as Label).add_theme_color_override("font_color", kleur.lightened(0.25))
		_lijst.add_child(r)
