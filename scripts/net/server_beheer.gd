extends Control
## Beheervenster van de losse server (WP-8.5): staat hij aan, welk adres, wie is er, en een paar instellingen.
## De server draait los hiervan; dit venster leest alleen status.json en schrijft server.json.
## Gestart door de snelkoppeling met `-- --serverbeheer`.

const GROEN := Color(0.45, 0.85, 0.5)
const ORANJE := Color(1.0, 0.72, 0.36)
const RICHTINGEN := {"noord": 0, "noordoost": 45, "oost": 90, "zuidoost": 135, "zuid": 180, "zuidwest": 225, "west": 270, "noordwest": 315}
const MAAT := Vector2i(720, 740)

var map: ServerMap
var _staat: Label
var _uitleg: Label
var _adres: Label
var _kopieer: Button
var _spelers: Label
var _naam: LineEdit
var _wind: OptionButton
var _richting: OptionButton
var _max: OptionButton
var _aan: Button
var _onder: Label
var _beheer: Label
var _open: Button
var _meld: Label
var _inst := {}
var _teller := -1
var _stil := 0.0
var _acc := 1.0


func _ready() -> void:
	map = ServerMap.new()
	_inst = map.instellingen()
	OS.low_processor_usage_mode = true
	var w := get_window()
	w.title = "Lelievlet Server"
	w.content_scale_size = MAAT
	w.size = MAAT
	w.move_to_center()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bouw()
	_toon_status()


func _bouw() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.10, 0.18)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var rand := MarginContainer.new()
	rand.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		rand.add_theme_constant_override("margin_" + k, 24)
	add_child(rand)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	rand.add_child(v)

	var kop := HBoxContainer.new()
	v.add_child(kop)
	_staat = CourseUiStyle.label("", 26)
	_staat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kop.add_child(_staat)
	_aan = CourseUiStyle.button("", 16, true)
	_aan.pressed.connect(func() -> void: _zet("aan", not _inst["aan"]))
	kop.add_child(_aan)
	_uitleg = _tekst(v, "")

	v.add_child(CourseUiStyle.label("Adres", 18, CourseUiStyle.GOLD))
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 12)
	v.add_child(rij)
	_adres = CourseUiStyle.label("", 16)
	_adres.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rij.add_child(_adres)
	_kopieer = CourseUiStyle.button("Adres kopiëren", 14)
	rij.add_child(_kopieer)
	_kopieer.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(str(_kopieer.get_meta("adres", "")))
		_zeg("Adres gekopieerd"))

	v.add_child(CourseUiStyle.label("Wie is er", 18, CourseUiStyle.GOLD))
	_spelers = _tekst(v, "")

	v.add_child(CourseUiStyle.label("Beheerpagina", 18, CourseUiStyle.GOLD))
	var brij := HBoxContainer.new()
	brij.add_theme_constant_override("separation", 12)
	v.add_child(brij)
	_beheer = CourseUiStyle.label("", 16)
	_beheer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_beheer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brij.add_child(_beheer)
	_open = CourseUiStyle.button("Openen", 14)
	_open.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brij.add_child(_open)
	_open.pressed.connect(func() -> void: OS.shell_open("http://127.0.0.1:%d/#code=%s" % [BeheerWeb.POORT, map.lees(BeheerWeb.BESTAND).get("code", "")]))

	v.add_child(CourseUiStyle.label("Instellingen", 18, CourseUiStyle.GOLD))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	g.add_child(CourseUiStyle.label("Naam in de lijst", 15))
	_naam = LineEdit.new()
	_naam.max_length = NetProtocol.NAAM_MAX
	_naam.custom_minimum_size = Vector2(260, 0)
	_naam.text = _inst["naam"]
	_naam.text_submitted.connect(func(t: String) -> void: _zet("naam", NetProtocol.nette_naam(t)))
	_naam.focus_exited.connect(func() -> void:
		if _naam.text != _inst["naam"]:
			_zet("naam", NetProtocol.nette_naam(_naam.text)))
	g.add_child(_naam)
	_wind = _keuze(g, "Windkracht", MenuCatalog.WIND_BFT, _inst["wind"], func(i: int) -> void: _zet("wind", i))
	var r := RICHTINGEN.keys()
	_richting = _keuze(g, "Wind uit het", r, int(round(_inst["wind_van"] / 45.0)) % 8, func(i: int) -> void: _zet("wind_van", RICHTINGEN[r[i]]))
	_max = _keuze(g, "Hoeveel zeilers", range(1, NetProtocol.MAX_SPELERS + 1).map(func(n: int) -> String: return str(n)), _inst["max"] - 1,
		func(i: int) -> void: _zet("max", i + 1))
	_meld = _tekst(v, "")
	_meld.add_theme_color_override("font_color", GROEN)
	var leeg := Control.new()
	leeg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(leeg)
	_onder = _tekst(v, "")


func _tekst(ouder: Control, t: String) -> Label:
	var l := CourseUiStyle.label(t, 15, CourseUiStyle.TEXT_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ouder.add_child(l)
	return l


func _keuze(g: Control, naam: String, keuzes: Array, nu: int, doe: Callable) -> OptionButton:
	g.add_child(CourseUiStyle.label(naam, 15))
	var o := OptionButton.new()
	for k in keuzes:
		o.add_item(str(k))
	o.select(nu)
	o.custom_minimum_size = Vector2(260, 0)
	o.item_selected.connect(doe)
	g.add_child(o)
	return o


func _zeg(t: String) -> void:
	_meld.text = t


func _zet(wat: String, waarde: Variant) -> void:
	_inst = map.instellingen(_inst).duplicate()   # iemand kan het bestand ook met de hand hebben aangepast
	_inst[wat] = waarde
	if map.schrijf("server.json", _inst):
		_zeg("Opgeslagen" if wat != "aan" else "")
	else:
		_zeg("Opslaan lukt niet: geen toegang tot " + map.bestand("server.json"))
	if wat == "naam":
		_naam.text = waarde
	_toon_status()


func _process(dt: float) -> void:
	_acc += dt
	if _acc < 1.0:
		return
	var s := map.lees("status.json")
	if s.is_empty():
		_stil += _acc
	else:
		_stil = 0.0 if int(s.get("teller", 0)) != _teller else _stil + _acc
		_teller = int(s.get("teller", 0))
	_acc = 0.0
	_toon_status(s)


func _toon_status(s: Dictionary = map.lees("status.json")) -> void:
	_aan.text = "Server uitzetten" if _inst["aan"] else "Server aanzetten"
	var draait := _stil < 8.0 and not s.is_empty()
	var open: bool = draait and bool(s.get("aan", false))
	var fout := str(s.get("fout", ""))
	if not draait:
		_staat.text = "De server wordt gestart" if _stil < 60.0 else "De server draait niet"
		_uitleg.text = "Dit duurt meestal een paar seconden." if _stil < 60.0 else "Start de computer opnieuw. Helpt dat niet, voer dan Lelievlet-Server-Setup.exe nog een keer uit."
	elif open:
		_staat.text = "De server staat aan"
		_uitleg.text = "Je mag dit venster sluiten, de server draait gewoon door. Spelers kiezen in het spel Samen zeilen en zien hem in de lijst."
	elif fout != "":
		_staat.text = "De server kan niet starten"
		_uitleg.text = fout
	else:
		_staat.text = "De server staat uit"
		_uitleg.text = "Niemand kan nu meedoen."
	_staat.add_theme_color_override("font_color", GROEN if open else ORANJE)
	var poort := "" if int(s.get("poort", NetProtocol.POORT)) == NetProtocol.POORT else ":%d" % int(s["poort"])
	var a: Array = s.get("adressen", [])
	var t := (str(a[0]) + poort) if not a.is_empty() else "Geen netwerk gevonden. Zit deze computer op de wifi?"
	if str(s.get("internet", "")) != "":
		t += "\nVan buitenaf (internet): " + str(s["internet"]) + poort
	elif str(s.get("router", "")) != "":
		t += "\nVan buitenaf: " + str(s["router"])
	if str(s.get("tailscale", "")) != "":
		t += "\nVia Tailscale: " + str(s["tailscale"]) + poort
	_adres.text = t
	_kopieer.visible = not a.is_empty()
	_kopieer.set_meta("adres", str(a[0]) + poort if not a.is_empty() else "")
	_open.disabled = not draait or int(s.get("beheer", 0)) == 0
	_beheer.text = "Namen en races aanpassen, spelers wegsturen.\nOp je telefoon: http://%s:%d\nCode: %s" % [str(a[0]) if not a.is_empty() else "127.0.0.1", BeheerWeb.POORT,
		map.lees(BeheerWeb.BESTAND).get("code", "")] if not _open.disabled else "De beheerpagina is er zodra de server draait."
	if not _open.disabled and str(s.get("tailscale", "")) != "":
		_beheer.text += "\nVan huis uit, met Tailscale: http://%s:%d" % [s["tailscale"], BeheerWeb.POORT]
	var n: Array = s.get("spelers", []) if open else []
	_spelers.text = "%d van %d: %s" % [n.size(), _inst["max"], ", ".join(n)] if not n.is_empty() else "Nog niemand"
	_onder.text = "Versie %s. Updates: %s" % [s.get("versie", Launcher.version_text()), s.get("update", "nog niet gezocht")]
