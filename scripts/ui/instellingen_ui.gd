class_name InstellingenUi
extends CanvasLayer
## Het instellingenscherm: alles wat voor elke tocht geldt. Hetzelfde scherm vanuit het hoofdmenu en het Esc-menu.
## Wat alleen voor déze tocht geldt (wind, trim, uitleg in beeld) staat in het boordpaneel (Tab).
## Openen: InstellingenUi.maak(ouder) en dan open(tab).

signal gesloten

enum Tab { BESTURING, BEELD, GELUID, SCHERM }
const TABS := ["Besturing", "Beeld", "Geluid", "Scherm en hulp"]

var _bg: ColorRect
var _tabs: HBoxContainer
var _scroll: ScrollContainer
var _lijst: VBoxContainer
var _meld: Label
var _terugzet: Button
var _tab := 0
var _uitgebreid := false
var _wacht := ""                 # actie die op een nieuwe toets wacht
var _toetsknoppen := {}          # actie -> Button
var _zeker := -1                 # gekozen beeldniveau dat nog bevestigd moet worden


static func maak(ouder: Node) -> InstellingenUi:
	var i := InstellingenUi.new()
	ouder.add_child(i)
	return i


func _ready() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.03, 0.05, 0.09, 0.72)
	add_child(_bg)
	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for kant in ["top", "bottom"]:
		marge.add_theme_constant_override("margin_" + kant, 36)
	_bg.add_child(marge)
	var kaart := PanelContainer.new()
	kaart.custom_minimum_size = Vector2(860, 0)
	kaart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	kaart.add_theme_stylebox_override("panel", InstelRegels.vak(Color(InstelRegels.VLAK, 1.0), 14, 20))
	marge.add_child(kaart)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	kaart.add_child(vb)
	var kop := HBoxContainer.new()
	vb.add_child(kop)
	var titel := InstelRegels.tekst("Instellingen", 24)
	titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kop.add_child(titel)
	var terug := InstelRegels.knop("Terug (Esc)")
	terug.pressed.connect(sluit)
	kop.add_child(terug)
	_tabs = InstelRegels.tabs(TABS, toon)
	vb.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	vb.add_child(_scroll)
	var rand := MarginContainer.new()      # ruimte voor de schuifbalk
	rand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rand.add_theme_constant_override("margin_right", 14)
	_scroll.add_child(rand)
	_lijst = VBoxContainer.new()
	_lijst.add_theme_constant_override("separation", 12)
	rand.add_child(_lijst)
	var voet := HBoxContainer.new()
	vb.add_child(voet)
	_meld = InstelRegels.alinea("", 14, InstelRegels.GEEL)
	_meld.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	voet.add_child(_meld)
	_terugzet = InstelRegels.knop("Standaard terugzetten")
	_terugzet.pressed.connect(_herstel)
	voet.add_child(_terugzet)
	_bg.visible = false
	PadController.meld_menu(_bg, sluit)


func is_open() -> bool:
	return _bg.visible


func open(tab := -1) -> void:
	_bg.visible = true
	toon(_tab if tab < 0 else tab)
	(_tabs.get_child(_tab) as Button).grab_focus()


func sluit() -> void:
	if not is_open():
		return
	_stop_wachten()
	_bg.visible = false
	gesloten.emit()


func toon(tab: int) -> void:
	_stop_wachten()
	_tab = tab
	_zeker = -1
	_zeg("")
	InstelRegels.kies_tab(_tabs, tab)
	InstelRegels.leeg(_lijst)
	_toetsknoppen.clear()
	_scroll.scroll_vertical = 0
	match tab:
		Tab.BESTURING: _bouw_besturing()
		Tab.BEELD: _bouw_beeld()
		Tab.GELUID: _voorkeuren("geluid")
		Tab.SCHERM: _voorkeuren("scherm")


func _zeg(t: String) -> void:
	_meld.text = t


func _kop(t: String) -> void:
	_lijst.add_child(InstelRegels.tekst(t, 17, InstelRegels.GEEL))


func _voorkeuren(groep: String) -> void:
	for s in Voorkeuren.in_groep(groep):
		_lijst.add_child(InstelRegels.regel(Voorkeuren.LIJST[s], Voorkeuren.wil.bind(s), func(w: Variant) -> void: Voorkeuren.zet(s, w)))


func _herstel() -> void:
	match _tab:
		Tab.BESTURING:
			Toetsen.herstel()
			_naar_standaard("besturing")
		Tab.BEELD: Grafisch.herstel()
		Tab.GELUID: _naar_standaard("geluid")
		Tab.SCHERM: _naar_standaard("scherm")
	toon(_tab)
	_zeg("%s staat weer op de standaard." % TABS[_tab])


func _naar_standaard(groep: String) -> void:
	for s in Voorkeuren.in_groep(groep):
		Voorkeuren.zet(s, Voorkeuren.LIJST[s]["vast"])


# ---------------------------------------------------------------- besturing

func _bouw_besturing() -> void:
	_lijst.add_child(InstelRegels.alinea("Klik op een toets om hem te veranderen. De pijltjestoetsen doen ook mee voor sturen, schoten en lopen. Esc is altijd het menu."))
	for g: String in Toetsen.GROEPEN:
		_kop(Toetsen.GROEPEN[g][0])
		var rooster := GridContainer.new()
		rooster.columns = 2
		rooster.add_theme_constant_override("h_separation", 26)
		rooster.add_theme_constant_override("v_separation", 5)
		_lijst.add_child(rooster)
		for id in Toetsen.in_groep(g):
			var rij := HBoxContainer.new()
			rij.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var l := InstelRegels.alinea(Toetsen.ACTIES[id][1], 15, InstelRegels.TEKST)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rij.add_child(l)
			var b := InstelRegels.knop(Toetsen.naam(id), false, 14)
			b.custom_minimum_size = Vector2(112, 0)
			b.pressed.connect(_vraag_toets.bind(id))
			_toetsknoppen[id] = b
			rij.add_child(b)
			rooster.add_child(rij)
	_kop("Muis en controller")
	_voorkeuren("besturing")


func _vraag_toets(id: String) -> void:
	_stop_wachten()
	_wacht = id
	_toetsknoppen[id].text = "Druk een toets"
	InstelRegels.kleur_knop(_toetsknoppen[id], InstelRegels.ROOD)
	_zeg("%s: druk op de nieuwe toets. Esc = laat maar." % Toetsen.ACTIES[id][1])


func _stop_wachten() -> void:
	if _wacht == "":
		return
	if _toetsknoppen.has(_wacht):
		InstelRegels.kleur_knop(_toetsknoppen[_wacht], InstelRegels.KNOP)
	_wacht = ""
	for id: String in _toetsknoppen:
		_toetsknoppen[id].text = Toetsen.naam(id)
	_zeg("")


func _input(ev: InputEvent) -> void:
	if not is_open() or _wacht == "":
		return
	if ev is InputEventMouseButton and ev.pressed:
		_stop_wachten()
		return
	if not (ev is InputEventKey and ev.pressed and not ev.echo) or ev.device == PadController.APPARAAT:
		return
	get_viewport().set_input_as_handled()
	var id := _wacht
	if ev.keycode == KEY_ESCAPE or ev.keycode == KEY_NONE:
		_stop_wachten()
		return
	var anders := Toetsen.zet(id, int(ev.keycode))
	_stop_wachten()
	var t := "%s zit nu onder %s." % [Toetsen.ACTIES[id][1], Toetsen.naam(id)]
	for a in anders:
		t += " %s heeft nu: %s." % [Toetsen.ACTIES[a][1], Toetsen.naam(a)]
	_zeg(t)


func _unhandled_input(ev: InputEvent) -> void:
	if is_open() and ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		sluit()


# ---------------------------------------------------------------- beeld

func _bouw_beeld() -> void:
	var opties := []
	for i in Grafisch.NAMEN.size():
		opties.append([i, Grafisch.NAMEN[i]])
	_lijst.add_child(InstelRegels.regel({"naam": "Beeldkwaliteit", "soort": "keuze", "opties": opties,
		"uitleg": "Laag voor een laptop zonder losse videokaart, Ultra voor een sterke."}, Grafisch.niveau, _zet_niveau))
	for s in ["venster", "max_fps", "tijdstip"]:
		_beeldregel(s)
	var meer := InstelRegels.knop("Minder tonen" if _uitgebreid else "Alle beeldinstellingen tonen")
	meer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	meer.pressed.connect(func() -> void:
		_uitgebreid = not _uitgebreid
		toon(Tab.BEELD))
	_lijst.add_child(meer)
	if _uitgebreid:
		for g: String in BeeldLijst.GROEPEN:
			var ss := Grafisch.in_groep(g).filter(func(s: String) -> bool: return not s in ["venster", "max_fps", "tijdstip"])
			if ss.is_empty():
				continue
			_kop(BeeldLijst.GROEPEN[g])
			for s: String in ss:
				_beeldregel(s)
	_herlaadtip()


func _beeldregel(s: String) -> void:
	_lijst.add_child(InstelRegels.regel(BeeldLijst.LIJST[s], Grafisch.wil.bind(s), func(w: Variant) -> void:
		Grafisch.zet_los(s, w)
		_herlaadtip(), func(w: float) -> String: return Grafisch.tekst(s, w)))


func _zet_niveau(n: int) -> void:
	if Grafisch.is_aangepast() and _zeker != n:
		_zeker = n
		_zeg("Dit wist wat je zelf hebt aangepast. Klik nog een keer op %s om door te gaan." % Grafisch.NAMEN[n])
		return
	_zeker = -1
	Grafisch.zet(n)
	InstelRegels.ververs(_lijst)
	_herlaadtip()


func _herlaadtip() -> void:
	_zeg("Een deel hiervan zie je pas als je opnieuw uitvaart." if Grafisch.herladen_nodig() else "")
