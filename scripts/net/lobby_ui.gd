class_name LobbyUi
extends VBoxContainer
## Scherm "Samen zeilen" in het hoofdmenu (WP-8.1): je naam, de vaste servers, de andere spellen die er zijn, en met één knop een nieuw spel op
## de clubhuisserver. Een spel op deze computer openzetten, een adres intypen en alle keuzes voor een eigen spel staan
## apart, bij Instellingen onder "Voor begeleiders": setup(true).

const NAAM_BESTAND := "user://bijnaam.txt"

var eerste: Control
var _leiding := false           # ook de technische knoppen (Instellingen, Voor begeleiders)
var _naam: LineEdit
var _adres: LineEdit
var _lijst: VBoxContainer
var _servers := {}              # kaart -> MenuKaart: de twee vaste servers
var _meld: Label
var _zoeker: NetZoeker
var _knoppen: Array[Button] = []
var _bezig := false
var _eigen: VBoxContainer       # "Eigen spel op de clubhuisserver": alleen als een server dat toestaat
## Keuzes voor een eigen spel.
var _wens := {"kaart": Kaart.PLAS, "wind": NetWereld.RACE_WINDSTAND, "van": 5, "race": {"afstand": 120, "aftellen": 60, "zelf_start": true}}
var _eigen_naam := LineEdit.new()      # leeg: het spel heet naar de maker
var _begin := Time.get_ticks_msec()
var _gezocht := false           # lang genoeg gezocht om te zeggen dat er niets is
var _wacht_kamer := 0           # ms: tot wanneer we op het antwoord van de server wachten (0 = niet)


func setup(leiding := false) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_leiding = leiding
	_meld = MenuStijl.tekst("", 17, MenuStijl.GEEL)
	_meld.visible = false
	add_child(_meld)
	_naam = _invoer("Jouw naam", bijnaam(), "Zeiler")
	_naam.max_length = NetProtocol.NAAM_MAX
	_lijst = VBoxContainer.new()
	_lijst.add_theme_constant_override("separation", 8)
	_eigen = VBoxContainer.new()
	_eigen.add_theme_constant_override("separation", 8)
	_eigen.visible = false
	if leiding:
		_bouw_leiding()
	else:
		_bouw_servers()
		add_child(_lijst)
		add_child(_eigen)
	_eigen_naam.max_length = NetProtocol.NAAM_MAX
	_eigen.add_child(_knop("Nieuwe race maken", "beker", func() -> void: _maak_kamer("race")))
	_eigen.add_child(_knop("Nieuw spel: vrij zeilen", "plus", func() -> void: _maak_kamer("vrij")))

	_zoeker = NetZoeker.new()
	add_child(_zoeker)
	_zoeker.gevonden_anders.connect(_toon_lijst)
	_zoeker.kamer_gemaakt.connect(func(adres: String, poort: int, sleutel: String) -> void:
		if _wacht_kamer == 0:
			return
		_wacht_kamer = 0
		_zet_bezig(false)
		_verbind(adres, poort, sleutel))
	_zoeker.kamer_fout.connect(func(reden: String) -> void:
		if _wacht_kamer == 0:
			return
		_wacht_kamer = 0
		_zet_bezig(false)
		_zeg(reden))
	_toon_lijst()
	eerste = _knoppen[0] if leiding else _naam
	if NetClient.melding != "":
		_zeg(NetClient.melding)
		NetClient.melding = ""


static func bijnaam() -> String:
	if FileAccess.file_exists(NAAM_BESTAND):
		return NetProtocol.nette_naam(FileAccess.get_file_as_string(NAAM_BESTAND))
	var n := SailorStore.load_name()
	return NetProtocol.nette_naam(n) if n != "" else ""


## Regel om iets in te typen, met een kopje erboven.
func _invoer(kop: String, tekst: String, voorbeeld: String, bij: Node = self) -> LineEdit:
	bij.add_child(MenuStijl.tekst(kop, 15, MenuStijl.DIM))
	var l := LineEdit.new()
	l.text = tekst
	l.placeholder_text = voorbeeld
	l.custom_minimum_size = Vector2(0, 46)
	l.add_theme_font_size_override("font_size", 20)
	bij.add_child(l)
	return l


func _bouw_leiding() -> void:
	add_child(_knop("Spel openzetten op deze wifi", "plus", openzetten))
	add_child(MenuKeuze.nieuw("Vaargebied", "route", MenuStijl.SAMEN, MenuCatalog.kaarten(),
		func() -> String: return GameState.kaart, func(k: String) -> void: GameState.kaart = k))
	add_child(MenuKeuze.nieuw("Wind", "wind", MenuStijl.SAMEN, MenuCatalog.wind_kort(),
		func() -> int: return GameState.wind_level, func(i: int) -> void: GameState.wind_level = i))
	add_child(MenuStijl.tekst("Deze computer is dan de host, voor maximaal %d zeilers. Vraagt Windows om toestemming? Kies Toestaan." % NetProtocol.MAX_SPELERS, 15, MenuStijl.DIM))
	_adres = _invoer("Adres van een spel", "", "bv. 192.168.1.5")
	_adres.text_submitted.connect(func(_t: String) -> void: _mee_adres())
	add_child(_knop("Meedoen op dit adres", "verder", _mee_adres))
	add_child(_eigen)
	_eigen.add_child(MenuStijl.tekst("Spel op de server", 21, MenuStijl.WIT, true))
	_eigen_naam.free()
	_eigen_naam = _invoer("Naam van het spel", "", "bv. Race van Sam", _eigen)
	for r: Array in [["Vaargebied (niet bij een race)", "kompas", MenuCatalog.kaarten(), _wens, "kaart"], ["Wind", "wind", MenuCatalog.wind_kort(), _wens, "wind"], ["Wind uit het", "kompas", MenuCatalog.richting_kort(), _wens, "van"],
			["Race: afstand", "route", Boordpaneel.afstand_opties(), _wens["race"], "afstand"],
			["Race: aftellen", "beker", Boordpaneel.aftel_opties(), _wens["race"], "aftellen"],
			["Race: starten", "verder", [[true, "Ik druk op start"], [false, "Vanzelf"]], _wens["race"], "zelf_start"]]:
		var doos: Dictionary = r[3]
		_eigen.add_child(MenuKeuze.nieuw(r[0], r[1], MenuStijl.SAMEN, r[2], func() -> Variant: return doos[r[4]], func(w: Variant) -> void: doos[r[4]] = w))


## Kies je server: de Kralingse Plas of de Scouting Zeilschool, elk met een foto.
func _bouw_servers() -> void:
	add_child(MenuStijl.tekst("Kies je server", 15, MenuStijl.DIM))
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 10)
	add_child(rij)
	for k: String in Kaart.LIJST:
		var b := MenuKaart.new()
		b.kaart = k
		b.titel = Kaart.LIJST[k]["server"]
		b._bouw()
		b.pressed.connect(func() -> void:
			var s := vaste_server(k)
			if not s.is_empty():
				_verbind(s["adres"], s["poort"]))
		rij.add_child(b)
		_servers[k] = b


## Het spel van dit vaargebied dat altijd open is, of {}. Bij meer servers die met de meeste zeilers en nog plek.
func vaste_server(kaart: String) -> Dictionary:
	var beste := {}
	for s: Dictionary in _zoeker.spellen.values():
		if s.get("vast", false) and s["soort"] == "vrij" and Kaart.geldig(s.get("kaart")) == kaart and (beste.is_empty() or _waarde(s) > _waarde(beste)):
			beste = s
	return beste


static func _waarde(s: Dictionary) -> int:
	return -2 if s["versie"] != NetProtocol.spelversie() else -1 if s["spelers"] >= s["max"] else int(s["spelers"])


func _toon_servers() -> void:
	for k: String in _servers:
		var b: MenuKaart = _servers[k]
		var s := vaste_server(k)
		b.onder = ("Zoeken..." if Time.get_ticks_msec() - _begin < 6000 else "Niet gevonden") if s.is_empty() \
			else "Andere versie" if s["versie"] != NetProtocol.spelversie() else "Vol" if s["spelers"] >= s["max"] else "%d van %d zeilers" % [s["spelers"], s["max"]]
		b.disabled = _bezig or s.is_empty() or _waarde(s) < 0
		b.queue_redraw()


func _knop(t: String, icoon: String, doe: Callable) -> MenuKnop:
	var b := MenuKnop.maak(t, icoon, MenuStijl.SAMEN, doe)
	_knoppen.append(b)
	return b


## Mag je bijnaam? Zo niet, dan staat er waarom en begint er niets. Leeg mag: dan heet je Zeiler.
func _naam_goed() -> bool:
	var fout := NaamFilter.oordeel_speler(NetProtocol.nette_naam(_naam.text))
	if fout != "":
		_zeg(fout)
		_naam.grab_focus()
	return fout == ""


func _zeg(t: String) -> void:
	_meld.text = t
	_meld.visible = t != ""


func _toon_lijst() -> void:
	_eigen.visible = _maak_server() != ""
	if _leiding:
		return
	_toon_servers()
	var had := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var gekozen: String = had.get_meta("spel", "") if had != null and _lijst.is_ancestor_of(had) else ""
	for c in _lijst.get_children():
		if c is Button:
			_knoppen.erase(c)
		_lijst.remove_child(c)
		c.queue_free()
	if _zoeker.spellen.is_empty():
		_lijst.add_child(MenuStijl.tekst("Spellen zoeken..." if Time.get_ticks_msec() - _begin < 6000 else "Er is nu geen spel. Vraag je begeleider.", 18, MenuStijl.DIM))
	var ids: Array = _zoeker.spellen.keys()
	ids.sort()   # een eigen spel ("server:poort") komt zo meteen onder zijn server
	for id: String in ids:
		var s: Dictionary = _zoeker.spellen[id]
		if s.get("vast", false):      # staat al bovenaan als server
			continue
		var b := _knop(s["naam"], "beker" if s["soort"] == "race" else "zeilboot", func() -> void: _verbind(s["adres"], s["poort"]))
		var anders: bool = s["versie"] != NetProtocol.spelversie()
		var vol: bool = s["spelers"] >= s["max"]
		b.disabled = _bezig or anders or vol
		b.zet_rechts("andere versie" if anders else "vol" if vol else "%d / %d" % [s["spelers"], s["max"]])
		if Kaart.geldig(s.get("kaart")) != Kaart.PLAS:
			b.tooltip_text = Kaart.titel(s.get("kaart"))
		b.set_meta("spel", id)
		_lijst.add_child(b)
		if id == gekozen and not b.disabled:
			b.grab_focus()


func _zet_bezig(aan: bool) -> void:
	_bezig = aan
	for b in _knoppen + _servers.values():
		b.disabled = aan
	if not aan:
		_toon_lijst()


## Server waar je een eigen spel kunt openen (adres), of "" als er geen is. Bij meer: de eerste in de lijst.
func _maak_server() -> String:
	var ids: Array = _zoeker.spellen.keys()
	ids.sort()
	for id: String in ids:
		var s: Dictionary = _zoeker.spellen[id]
		if s["kan_maken"] and s["versie"] == NetProtocol.spelversie():
			return s["adres"]
	return ""


func _maak_kamer(soort: String) -> void:
	var adres := _maak_server()
	if _bezig or adres == "":
		return
	if not _naam_goed():
		return
	var naam := NetProtocol.nette_naam(_eigen_naam.text)
	if _eigen_naam.text.strip_edges() == "":
		var wie := NetProtocol.nette_naam(_naam.text)
		naam = NetProtocol.nette_naam(("Race " if soort == "race" else "Spel ") + wie)
	elif NaamFilter.ongepast(naam) or NaamFilter.onzin(naam):
		_zeg("Deze naam voor je spel is niet toegestaan. Kies een andere.")
		_eigen_naam.grab_focus()
		return
	_zet_bezig(true)
	_zeg("Je spel wordt geopend...")
	_wacht_kamer = Time.get_ticks_msec() + 5000
	_zoeker.maak_kamer(adres, naam, soort, {"kaart": _wens["kaart"], "wind": _wens["wind"], "wind_van": int(_wens["van"]) * PI * 0.25, "race": _wens["race"]})


func _process(_dt: float) -> void:
	if not _gezocht and Time.get_ticks_msec() - _begin >= 6000:
		_gezocht = true
		_toon_lijst()
	if _wacht_kamer != 0 and Time.get_ticks_msec() > _wacht_kamer:
		_wacht_kamer = 0
		_zet_bezig(false)
		_zeg("De server gaf geen antwoord. Probeer het nog eens.")


func _mee_adres() -> void:
	var a := NetProtocol.lees_adres(_adres.text)
	if a[0] == "":
		_zeg("Dat is geen goed adres. Vraag de host om het adres dat daar boven in beeld staat.")
		return
	_verbind(a[0], a[1])


func openzetten() -> void:
	if _bezig or not _naam_goed():
		return
	var naam := NetProtocol.nette_naam(_naam.text)
	var sleutel := Crypto.new().generate_random_bytes(12).hex_encode()
	var poort := NetServer.vrije_poort()
	var pid := NetServer.start_proces(naam, poort, sleutel, GameState.wind_level, GameState.kaart)
	if pid <= 0:
		_zeg("Het spel kon niet worden opengezet.")
		return
	_zeg("Spel klaarzetten...")
	_verbind("127.0.0.1", poort, sleutel, pid)


func _verbind(adres: String, poort: int, sleutel := "", pid := 0) -> void:
	if _bezig or not _naam_goed():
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
	if not _leiding and is_instance_valid(_eigen_naam):
		_eigen_naam.queue_free()
	var c := NetClient.huidig(get_tree())
	if c != null and c.staat == NetClient.Staat.VERBINDEN:
		c.stop()
