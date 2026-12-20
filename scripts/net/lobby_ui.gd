class_name LobbyUi
extends VBoxContainer
## Scherm "Samen zeilen" in het hoofdmenu (WP-8.1): spel openzetten, spellen op de wifi vinden, of een adres
## intypen (werkt ook voor een losse server). Knoppen en letters komen van het hoofdmenu zelf.

const NAAM_BESTAND := "user://bijnaam.txt"

var menu: Control
var eerste: Button
var _naam: LineEdit
var _adres: LineEdit
var _lijst: VBoxContainer
var _meld: Label
var _zoeker: NetZoeker
var _knoppen: Array[Button] = []
var _bezig := false


func setup(hoofdmenu: Control) -> void:
	menu = hoofdmenu
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_meld = menu._label("", 16, Color(1.0, 0.85, 0.55))
	_meld.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meld.visible = false
	add_child(_meld)

	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 10)
	add_child(rij)
	rij.add_child(menu._label("Jouw bijnaam:", 16, menu.TEXT_DIM))
	_naam = LineEdit.new()
	_naam.max_length = NetProtocol.NAAM_MAX
	_naam.custom_minimum_size = Vector2(220, 0)
	_naam.text = bijnaam()
	_naam.placeholder_text = "Zeiler"
	rij.add_child(_naam)
	rij.add_child(menu._label("De anderen zien deze naam boven je boot.", 14, menu.TEXT_DIM))

	add_child(menu._label("Zelf een spel openzetten", 18, menu.ACCENT))
	eerste = _knop("Spel openzetten op deze wifi", openzetten)
	add_child(eerste)
	add_child(InstelRegels.regel({"naam": "Windkracht", "soort": "keuze", "opties": Boordpaneel.wind_opties()},
		func() -> int: return GameState.wind_level, func(i: int) -> void: GameState.wind_level = i))
	add_child(menu._note("Jouw computer rekent dan de wind en de boten uit voor maximaal %d zeilers. Vraagt Windows om toestemming voor het netwerk? Kies dan Toestaan, anders kan niemand meedoen. De wind kun je onderweg nog veranderen in het boordpaneel." % NetProtocol.MAX_SPELERS))

	add_child(menu._label("Meedoen", 18, menu.ACCENT))
	_lijst = VBoxContainer.new()
	_lijst.add_theme_constant_override("separation", 6)
	add_child(_lijst)
	var rij2 := HBoxContainer.new()
	rij2.add_theme_constant_override("separation", 10)
	add_child(rij2)
	rij2.add_child(menu._label("Staat het er niet bij? Adres:", 16, menu.TEXT_DIM))
	_adres = LineEdit.new()
	_adres.placeholder_text = "bv. 192.168.1.5"
	_adres.custom_minimum_size = Vector2(260, 0)
	_adres.text_submitted.connect(func(_t: String) -> void: _mee_adres())
	rij2.add_child(_adres)
	rij2.add_child(_knop("Meedoen", _mee_adres))

	_zoeker = NetZoeker.new()
	add_child(_zoeker)
	_zoeker.gevonden_anders.connect(_toon_lijst)
	_toon_lijst()
	if NetClient.melding != "":
		_zeg(NetClient.melding)
		NetClient.melding = ""


static func bijnaam() -> String:
	if FileAccess.file_exists(NAAM_BESTAND):
		return NetProtocol.nette_naam(FileAccess.get_file_as_string(NAAM_BESTAND))
	var n := SailorStore.load_name()
	return NetProtocol.nette_naam(n) if n != "" else ""


func _knop(t: String, doe: Callable) -> Button:
	var b: Button = menu._button(t, false)
	b.pressed.connect(doe)
	_knoppen.append(b)
	return b


func _zeg(t: String) -> void:
	_meld.text = t
	_meld.visible = t != ""


func _toon_lijst() -> void:
	for c in _lijst.get_children():
		if c is Button:
			_knoppen.erase(c)
		c.queue_free()
	if _zoeker.spellen.is_empty():
		_lijst.add_child(menu._note("Zoeken naar spellen op deze wifi..."))
	for id: String in _zoeker.spellen:
		var s: Dictionary = _zoeker.spellen[id]
		var tekst := "%s   (%d van %d zeilers)" % [s["naam"], s["spelers"], s["max"]]
		var anders: bool = s["versie"] != NetProtocol.spelversie()
		if anders:
			tekst += "   andere versie van het spel"
		var b := _knop(tekst, func() -> void: _verbind(s["adres"], s["poort"]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = _bezig or anders or s["spelers"] >= s["max"]
		_lijst.add_child(b)


func _zet_bezig(aan: bool) -> void:
	_bezig = aan
	for b in _knoppen:
		b.disabled = aan
	if not aan:
		_toon_lijst()


func _mee_adres() -> void:
	var a := NetProtocol.lees_adres(_adres.text)
	if a[0] == "":
		_zeg("Dat is geen goed adres. Vraag de host om het adres dat daar boven in beeld staat.")
		return
	_verbind(a[0], a[1])


func openzetten() -> void:
	if _bezig:
		return
	var naam := NetProtocol.nette_naam(_naam.text)
	var sleutel := Crypto.new().generate_random_bytes(12).hex_encode()
	var poort := NetServer.vrije_poort()
	var pid := NetServer.start_proces(naam, poort, sleutel, GameState.wind_level)
	if pid <= 0:
		_zeg("Het spel kon niet worden opengezet.")
		return
	_zeg("Spel klaarzetten...")
	_verbind("127.0.0.1", poort, sleutel, pid)


func _verbind(adres: String, poort: int, sleutel := "", pid := 0) -> void:
	if _bezig:
		return
	var naam := NetProtocol.nette_naam(_naam.text)
	var f := FileAccess.open(NAAM_BESTAND, FileAccess.WRITE)
	if f != null:
		f.store_string(naam)
		f.close()
	_zet_bezig(true)
	if pid == 0:
		_zeg("Verbinden met %s..." % adres)
	var c := NetClient.maak(get_tree())
	c.eigen_server = pid
	c.binnen.connect(func() -> void: GameState.start(GameState.Mode.SAMEN, "", {"naam": c.spelnaam}))
	c.mislukt.connect(_niet_gelukt)
	if not c.verbind(adres, poort, naam, SailorStore.load_look(), sleutel):
		_niet_gelukt("Dit adres is niet te bereiken: %s" % adres)


func _niet_gelukt(reden: String) -> void:
	NetClient.melding = ""
	_zeg(reden)
	_zet_bezig(false)


## Terug naar het hoofdmenu terwijl er nog verbinding wordt gezocht: stoppen.
func _exit_tree() -> void:
	var c := NetClient.huidig(get_tree())
	if c != null and c.staat == NetClient.Staat.VERBINDEN:
		c.stop()
