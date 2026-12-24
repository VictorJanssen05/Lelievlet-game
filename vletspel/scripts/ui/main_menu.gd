extends Control
## Hoofdmenu (WP-1.1): hier kies je alleen WAT je gaat doen. Wind en bemanning kies je in het scherm vóór het
## uitvaren, al het andere staat in Instellingen. De keuze gaat via de autoload GameState naar scenes/main.tscn.

const KOLOM := 0.32      # deel van de breedte voor de knoppen; de rest is het livebeeld

var _home: Control
var _sub: Control
var _sub_title: Label
var _sub_icoon: Control
var _sub_list: VBoxContainer
var _sub_voet: VBoxContainer      # vaste knop onderaan (Uitvaren)
var _tip: Label                   # welke knop van de controller wat doet
var _first_button: Button
var _instellingen: InstellingenUi
var _terug_naar: Callable      # waar "Terug" heen gaat


const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const Opwarmen := preload("res://scripts/ui/opwarmen.gd")
var _traag := 0
var _stil := false
const MenuVaart := preload("res://scripts/ui/menu_vaart.gd")
var _vaart: MenuVaart
var _frame: TextureRect
var _view: SubViewport
var _elapsed := 0.0
const FRAME_TIME := 1.0 / 60.0
var _screen: MarginContainer
## Hoe scherp de vaart getekend wordt, per beeldniveau (Zeer laag t/m Ultra): hoogste aantal beeldlijnen en gladde randen.
const LIJNEN := [720, 900, 1080, 1440, 2160]
const RANDEN := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X, Viewport.MSAA_4X]
var _zuinig := true      # klein en zonder gladde randen: tijdens het laden en meten, en als de computer het niet bijhoudt
var _haperend := 0
var _vertrek := false      # het scherm voor het uitvaren staat open: het livebeeld laat je keuzes zien


func _ready() -> void:
	PadController.start(get_tree())
	Grafisch.pas_scherm_toe()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = MenuStijl.thema()
	set_process(false)
	set_process_unhandled_input(false)
	_build_background()
	var laden: Laadscherm
	if Laadscherm.actief:
		laden = Laadscherm.open(self)
		await laden.stap(1, 10, "Lelievlet voorbereiden")
		_vaart = MenuVaart.new()
		_view.add_child(_vaart)
		await _vaart.bouw(laden)
		# Laat de shaders en de waterbuffers hun eerste beelden maken vóór de knoppen verschijnen.
		_vaart.advance(FRAME_TIME)
		await Opwarmen.teken_eerst(_vaart, func() -> void:
			_vaart.schedule_water(true)
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE)
		var traag := true
		for i in 3:
			var begin := Time.get_ticks_msec()
			_vaart.advance(FRAME_TIME)
			_vaart.schedule_water(true)
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await laden.stap(7 + i, 10, "Eerste beeld opbouwen")
			# De eerste shadercompilatie zegt weinig over de normale beeldtijd.
			if i > 0 and Time.get_ticks_msec() - begin < 120:
				traag = false
		_stil = traag
		if Grafisch.meten_nodig():
			await _meet_computer(laden)
		if not _stil:
			_zuinig = false
		Grafisch.luister(_fit_view)
		for i in 2:      # de shaders voor gladde randen ook achter het laadscherm maken
			_vaart.advance(FRAME_TIME)
			_vaart.schedule_water(true)
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await (get_tree().process_frame if DisplayServer.get_name() == "headless" else RenderingServer.frame_post_draw)      # zonder scherm komt dat signaal nooit
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_vaart.schedule_water(false)
		_frame.modulate.a = 1.0
	_home = _build_home()
	add_child(_home)
	# De ene kolom blijft met beide assen van de D-pad bedienbaar.
	var vorige: Button
	for knop: Button in _home.find_children("*", "Button", true, false):
		if vorige != null:
			vorige.focus_neighbor_right = vorige.get_path_to(knop)
			knop.focus_neighbor_left = knop.get_path_to(vorige)
		vorige = knop
	_screen = _kolom()
	add_child(_screen)
	_sub = _build_sub()
	_screen.add_child(_sub)
	_screen.visible = false
	_sub.visible = false
	_instellingen = InstellingenUi.maak(self)
	_instellingen.gesloten.connect(func() -> void: _first_button.grab_focus())
	if laden != null:
		_home.hide()
		await laden.stap(10, 10, "Klaar")
		laden.sluit()
		_home.show()
	set_process(true)
	set_process_unhandled_input(true)
	_first_button.grab_focus.call_deferred()
	var lessen := GameState.open_lessen
	GameState.open_lessen = 0
	if NetClient.melding != "":
		open_samen()
	elif lessen > 0:
		_open_wsa(lessen)
	elif _vaart != null and not (SpelerProfiel.heeft_vlet() and SpelerProfiel.naam_goed()):
		open_mijn_vlet()      # eerste keer: neem je eigen vlet in ontvangst


var _mijn: MijnVlet


## Mijn Vlet: je eigen boot aan de steiger, met zijn paspoort.
func open_mijn_vlet() -> void:
	if _vaart != null and not _vaart.ligt:
		var laden := Laadscherm.open(self)
		await laden.stap(1, 3, "Je vlet aan de steiger leggen")
		_vaart.aan_steiger(true)
		for i in 2:
			_vaart.advance(FRAME_TIME)
			_vaart.schedule_water(true)
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await laden.stap(2 + i, 3, "Je vlet aan de steiger leggen")
		_frame.modulate.a = 1.0
		_stil = false
		laden.sluit()
	_home.visible = false
	_mijn = MijnVlet.new()
	add_child(_mijn)
	_mijn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mijn.setup(_vaart, _frame)
	_mijn.klaar.connect(_sluit_mijn_vlet)


func _sluit_mijn_vlet() -> void:
	_mijn.queue_free()
	_mijn = null
	if _vaart != null:
		_vaart.aan_steiger(false)
		_vaart.restyle(Vloot.opties(Vloot.gekozen()))
	_home.visible = true
	_first_button.grab_focus.call_deferred()


## Eerste keer op deze computer: meet hoe snel hij de menuvaart tekent en de zeilfysica rekent, en zet het
## beeldniveau dat daarbij past. Het duurt een paar seconden, op een heel trage computer hooguit twaalf.
func _meet_computer(laden: Laadscherm) -> void:
	await laden.stap(9, 10, "Je computer meten voor het beste beeld")
	var rid := _view.get_viewport_rid()
	var oud := _view.size
	_vaart.meetvaart(true)
	_view.size = Hardware.MEET_BEELD
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var vsync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)      # anders rust de videokaart tussendoor uit
	var gpu: Array[float] = []
	var cpu: Array[float] = []
	var eind := Time.get_ticks_msec() + 6000
	for i in 50:
		var b := Time.get_ticks_usec()
		_vaart.advance(FRAME_TIME)
		cpu.append((Time.get_ticks_usec() - b) / 1000.0)
		_vaart.schedule_water(true)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await get_tree().process_frame
		var ms := RenderingServer.viewport_get_measured_render_time_gpu(rid)
		if ms > 0.0:
			gpu.append(ms)
		if Time.get_ticks_msec() > eind and gpu.size() >= 3 or i > 5 and Time.get_ticks_msec() > eind + 6000:
			break
	gpu = gpu.slice(mini(10, gpu.size() / 3))      # het warmdraaien telt niet mee
	DisplayServer.window_set_vsync_mode(vsync)
	RenderingServer.viewport_set_measure_render_time(rid, false)
	_view.size = oud
	_vaart.meetvaart(false)
	_vaart.advance(FRAME_TIME)
	for i in 2:      # op de gewone maat opnieuw tekenen, anders blijft er rommel staan als het beeld stilstaat
		_vaart.schedule_water(true)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	Hardware.verwerk(Hardware.midden(gpu), Hardware.midden(cpu))


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#0c1c29")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_frame = TextureRect.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.modulate.a = 0.0
	add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.anchor_left = KOLOM
	_view = SubViewport.new()
	_view.world_3d = World3D.new()
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.gui_disable_input = true
	_frame.add_child(_view)
	_frame.texture = _view.get_texture()
	_frame.resized.connect(_fit_view)
	get_window().size_changed.connect(_fit_view)      # groter venster met dezelfde vorm: _frame.size blijft dan gelijk
	_fit_view()


## Teken de vaart op de echte schermpixels. _frame.size telt in menupunten (1280x720), hoe groot het scherm ook is.
func _fit_view() -> void:
	var n := Grafisch.niveau()
	var px := _frame.size * (1.0 if _zuinig else get_viewport().get_final_transform().get_scale().y)
	var hoogste: float = LIJNEN[0] if _zuinig else LIJNEN[n]
	_view.msaa_3d = Viewport.MSAA_DISABLED if _zuinig else RANDEN[n]
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if _zuinig else int(Grafisch.wil("randfilter")) as Viewport.ScreenSpaceAA
	var maat := Vector2i((px * minf(1.0, hoogste / maxf(1.0, px.y))).round()).maxi(2)
	if maat == _view.size:
		return
	_view.size = maat
	if _vaart != null and _stil:      # een stilstaand beeld is na een andere maat leeg
		_vaart.schedule_water(true)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if _vaart == null:
		return
	var anders := _vaart.toon_keuzes(_keuzes())
	if _stil and _mijn == null:      # aan je vlet kun je ook op een trage computer draaien
		if anders:      # stilstaand beeld: één keer opnieuw tekenen met de nieuwe keuze
			_vaart.advance(FRAME_TIME)
			_vaart.schedule_water(true)
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	# Alleen renderen op een menuframe, inclusief de spiegeling en golfbuffers.
	# In elk scherm van het menu blijft de boot varen; alleen in een geminimaliseerd venster staat hij stil.
	var paused := DisplayServer.get_name() != "headless" and get_window().mode == Window.MODE_MINIMIZED
	# Alleen langdurig trage animatie stilzetten. Een losse laadpiek telt niet.
	_traag = _traag + 1 if not paused and delta > 0.090 else 0
	if _traag >= 4 and _mijn == null:
		_stil = true
		_vaart.schedule_water(false)
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	# Onder de 25 beelden per seconde: eerst minder scherp tekenen.
	_haperend = _haperend + 1 if not paused and delta > 0.040 else 0
	if _haperend >= 20 and not _zuinig:
		_zuinig = true
		_fit_view()
	if not paused:
		_elapsed += delta
	var draw := not paused and _elapsed >= FRAME_TIME
	if draw:
		var frames := floorf(_elapsed / FRAME_TIME)
		_elapsed -= frames * FRAME_TIME
		_vaart.advance(minf(frames, 4.0) * FRAME_TIME)
		_frame.modulate.a = _vaart.opacity
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vaart.schedule_water(draw)


## Wat het livebeeld moet laten zien. De windrichting hoort er bewust niet bij: die geldt pas in het spel.
func _keuzes() -> Dictionary:
	if not _vertrek:
		return {}
	return {"wind": NetWereld.WINDKRACHT[GameState.wind_level], "scouts": GameState.scouts, "tijd": int(Grafisch.wil("tijdstip"))}


## De kolom links, naast het livebeeld. Startscherm en alle submenu's gebruiken dezelfde plek.
func _kolom() -> MarginContainer:
	var rail := MarginContainer.new()
	rail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rail.anchor_right = KOLOM
	for side in ["left", "right", "top", "bottom"]:
		rail.add_theme_constant_override("margin_" + side, 22)
	return rail


func _build_home() -> Control:
	var rail := _kolom()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	rail.add_child(col)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 12)
	col.add_child(brand)
	var mark := TextureRect.new()
	mark.texture = load("res://icon.png")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size = Vector2(52, 52)
	brand.add_child(mark)
	brand.add_child(MenuStijl.tekst("Lelievlet", 36, MenuStijl.WIT, true))
	_space(col)
	# Bij grote tekst (Instellingen) is het scherm in menupunten lager; de knoppen krimpen dan mee.
	var hoog := clampf((get_viewport_rect().size.y - 290.0) / 5.0, 54.0, 78.0)
	var eerste := true
	for r: Array in [["Vrij zeilen", "zeilboot", MenuStijl.ZEILEN, _voor_vrij], ["Leren", "boek", MenuStijl.LEREN, _open_leren],
			["Parkoersen", "route", MenuStijl.PARKOERS, _open_parkoersen], ["Wedstrijd", "beker", MenuStijl.WEDSTRIJD, _open_races],
			["Samen zeilen", "scouts", MenuStijl.SAMEN, open_samen]]:
		var b := MenuKnop.maak(r[0], r[1], r[2], r[3], hoog, 25)
		col.add_child(b)
		if eerste:
			_first_button = b
		eerste = false
	_space(col)
	col.add_child(_build_footer())
	return rail


func _space(col: Control) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)


func _build_footer() -> Control:
	var doos := VBoxContainer.new()
	doos.add_theme_constant_override("separation", 6)
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 6)
	doos.add_child(rij)
	rij.add_child(MenuKnop.klein("Mijn Vlet", "ster", open_mijn_vlet))      # je eigen boot en zijn paspoort (mijn_vlet.gd)
	rij.add_child(MenuKnop.klein("Jouw zeiler", "zeiler", func() -> void: get_tree().change_scene_to_file("res://scenes/menus/wardrobe.tscn")))
	rij.add_child(MenuKnop.klein("Instellingen", "tandwiel", func() -> void: _instellingen.open()))
	if not OS.has_feature("web"):
		rij.add_child(MenuKnop.klein("Stoppen", "stoppen", func() -> void: get_tree().quit()))
	# welke versie draait; wat de update-check deed, zie je als je de muis erop houdt
	var ver := MenuStijl.tekst("Versie " + Launcher.version_text(), 12, Color(MenuStijl.DIM, 0.7))
	ver.autowrap_mode = TextServer.AUTOWRAP_OFF
	ver.clip_text = true
	ver.tooltip_text = FileAccess.get_file_as_string(Launcher.STATUS) if FileAccess.file_exists(Launcher.STATUS) else ""
	ver.mouse_filter = Control.MOUSE_FILTER_PASS
	doos.add_child(ver)
	return doos


# ---------------------------------------------------------------- submenu's

func _build_sub() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	var terug := MenuKnop.maak("Terug", "terug", MenuStijl.RUSTIG, func() -> void: _terug_naar.call(), 48.0, 18)
	terug.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	terug.custom_minimum_size.x = 132
	vb.add_child(terug)
	var kop := HBoxContainer.new()
	kop.add_theme_constant_override("separation", 12)
	vb.add_child(kop)
	_sub_icoon = Control.new()
	_sub_icoon.custom_minimum_size = Vector2(38, 38)
	_sub_icoon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sub_icoon.draw.connect(func() -> void: MenuIconen.teken(_sub_icoon, str(_sub_icoon.get_meta("icoon", "")), Vector2(19, 19), 17.0))
	kop.add_child(_sub_icoon)
	_sub_title = MenuStijl.tekst("", 28, MenuStijl.WIT, true)
	kop.add_child(_sub_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	vb.add_child(scroll)
	var rand := MarginContainer.new()      # ruimte voor de schuifbalk
	rand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rand.add_theme_constant_override("margin_right", 14)
	scroll.add_child(rand)
	scroll.get_v_scroll_bar().visibility_changed.connect(func() -> void:
		rand.add_theme_constant_override("margin_right", 14 if scroll.get_v_scroll_bar().visible else 0))
	_sub_list = VBoxContainer.new()
	_sub_list.add_theme_constant_override("separation", 8)
	rand.add_child(_sub_list)
	_sub_voet = VBoxContainer.new()
	vb.add_child(_sub_voet)
	_tip = MenuStijl.tekst("", 14, MenuStijl.DIM)
	vb.add_child(_tip)
	return vb


func _knop(t: String, icoon: String, kleur: Color, doe: Callable) -> MenuKnop:
	var b := MenuKnop.maak(t, icoon, kleur, doe)
	_sub_list.add_child(b)
	return b


func _keuze(t: String, icoon: String, kleur: Color, opties: Array, lees: Callable, zet: Callable) -> MenuKeuze:
	var b := MenuKeuze.nieuw(t, icoon, kleur, opties, lees, zet)
	_sub_list.add_child(b)
	return b


## Het scherm vóór het uitvaren: omstandigheden voor deze tocht.
func _voor_vertrek(titel: String, icoon: String, kleur: Color, uitleg: String, vaar: Callable, terug: Callable, race := false, kaart := false) -> void:
	_clear_sub(titel, icoon, terug)
	_vertrek = true
	if uitleg != "":
		_sub_list.add_child(MenuStijl.tekst(uitleg, 17, MenuStijl.DIM))
	if kaart:
		_sub_list.add_child(MenuKaart.rij(func() -> String: return GameState.kaart, func(k: String) -> void: GameState.kaart = k))
	if race:
		_keuze("Tegenstanders", "boten", kleur, [[0, "Geen"], [1, "1 boot"], [2, "2 boten"], [3, "3 boten"], [4, "4 boten"]],
			func() -> int: return GameState.tegenstanders, func(i: int) -> void: GameState.tegenstanders = i)
	_keuze("Wind", "wind", kleur, MenuCatalog.wind_kort(), func() -> int: return GameState.wind_level, func(i: int) -> void: GameState.wind_level = i)
	_keuze("Wind uit het", "kompas", kleur, MenuCatalog.richting_kort(),
		func() -> int: return Boordpaneel.richting_van(GameState.wind_van), func(i: int) -> void: GameState.wind_van = i * PI * 0.25)
	_keuze("Scouts", "scouts", kleur, [[2, "2"], [3, "3"], [4, "4"]],
		func() -> int: return GameState.scouts, func(i: int) -> void: GameState.scouts = i)
	_keuze("Tijd", "zon", kleur, [[0, "Overdag"], [1, "Avondzon"], [2, "Schemering"], [3, "Donker"]], func() -> int: return int(Grafisch.wil("tijdstip")),
		func(i: int) -> void: Grafisch.zet_los("tijdstip", i))
	var ga := MenuKnop.maak("Uitvaren", "verder", kleur, vaar, 72.0, 26)
	_sub_voet.add_child(ga)
	_show_sub(ga)


func _voor_vrij() -> void:
	_voor_vertrek("Vrij zeilen", "zeilboot", MenuStijl.ZEILEN, "", func() -> void: GameState.start(GameState.Mode.VRIJ_VAREN), _show_home, false, true)


## Leren: de diplomalijn. Je begint bij WSA 1; met het diploma gaat de volgende open.
func _open_leren() -> void:
	_clear_sub("Zeilen leren", "boek")
	var eerste: Button = null
	var bezig := Leerlijn.bezig_met()
	for n in range(1, Leerlijn.NIVEAUS + 1):
		var open := Leerlijn.niveau_open(n)
		var b := _knop(Leerlijn.diploma_naam(n), "beker" if open else "slot", MenuStijl.LEREN if open else MenuStijl.RUSTIG, _open_wsa.bind(n))
		b.zet_rechts("%d / %d" % [Leerlijn.aantal_gehaald(n), Leerlijn.oefeningen(n).size()] if open else "", 0, Leerlijn.heeft_diploma(n))
		b.disabled = not open
		b.focus_mode = Control.FOCUS_ALL if open else Control.FOCUS_NONE
		_sub_list.add_child(MenuStijl.tekst(str(Leerlijn.niveau(n)["kort"]) if open else "Haal eerst %s." % Leerlijn.diploma_naam(n - 1), 15, MenuStijl.DIM))
		if n == bezig:
			eerste = b
	_knop("De boot van dichtbij", "zeilboot", MenuStijl.RUSTIG, func() -> void: GameState.open_boat_parts())
	_show_sub(eerste)


## De lessen van één niveau, met het examen onderaan. De les waar je gebleven bent, is gekozen.
func _open_wsa(n: int) -> void:
	_clear_sub("%s: %s" % [Leerlijn.diploma_naam(n), Leerlijn.niveau(n)["ondertitel"]], "boek", _open_leren)
	var straks: Dictionary = Leerlijn.volgende(n)
	var eerste: Button = null
	for l: Dictionary in Leerlijn.niveau(n)["lessen"]:
		var ex: bool = l.get("examen", false)
		var open := Leerlijn.les_open(l)
		var b := MenuKnop.maak(str(l["titel"]), str(l["icoon"]) if open else "slot", MenuStijl.ZEILEN if ex else MenuStijl.LEREN, _start_les.bind(l), 56.0, 19)
		b.disabled = not open
		b.focus_mode = Control.FOCUS_ALL if open else Control.FOCUS_NONE
		b.zet_rechts("" if open else "eerst alle lessen", Leerlijn.sterren(l["id"]), Leerlijn.heeft_diploma(n) if ex else false)
		(_sub_voet if ex else _sub_list).add_child(b)
		if eerste == null or l["id"] == straks.get("id", ""):
			eerste = b
	_show_sub(eerste)


var _kaarten: LesKaarten


func _start_les(l: Dictionary) -> void:
	if l.has("opdrachten"):
		GameState.start(GameState.Mode.WSA, l["id"], {"naam": l["titel"]})
		return
	# alleen uitleg en vragen: dat kan hier, zonder de plas te laden
	if _kaarten == null:
		_kaarten = LesKaarten.new()
		add_child(_kaarten)
		_kaarten.terug.connect(func() -> void:
			_kaarten.dicht()
			_open_wsa(int(_kaarten.les["niveau"])))
		_kaarten.volgende.connect(_start_les)
		_kaarten.opnieuw.connect(func() -> void: _kaarten.uitleg(_kaarten.les))
	_kaarten.uitleg(l)


func _open_parkoersen() -> void:
	_clear_sub("Parkoersen", "route")
	var banen := CourseLoader.load_all().filter(func(c: Dictionary) -> bool: return bool(c["valid"]))
	var eerste: Button = null
	for n: Array in MenuCatalog.NIVEAUS:
		var hier := banen.filter(func(c: Dictionary) -> bool: return int(c["tier"]) == int(n[0]))
		if hier.is_empty():
			continue
		var b := _knop(n[1], "potlood" if n[0] == 9 else "route", MenuStijl.PARKOERS, _open_banen.bind(n[1], hier)).zet_rechts("", n[2])
		if eerste == null:
			eerste = b
	_knop("Zelf een baan maken", "plus", MenuStijl.PARKOERS,
		func() -> void: GameState.start(GameState.Mode.PARKOERS, CourseMode.EDITOR_ID, {"naam": "Parkoers maken"}))
	_show_sub(eerste)


func _open_banen(titel: String, banen: Array) -> void:
	_clear_sub(titel, "route", _open_parkoersen)
	var eerste: Button = null
	for c: Dictionary in banen:
		var info := {"naam": c["name"], "uitleg": c["description"], "id": c["id"]}
		var b := _knop(str(c["name"]).trim_prefix("Testparkoers: ").capitalize() if int(c["tier"]) == 0 else str(c["name"]), "route", MenuStijl.PARKOERS,
			func() -> void: GameState.start(GameState.Mode.PARKOERS, str(info["id"]), info))
		if eerste == null:
			eerste = b
	_show_sub(eerste)


func _open_races() -> void:
	_clear_sub("Wedstrijd", "beker")
	var eerste: Button = null
	for r in MenuCatalog.RACES:
		if not r["speelbaar"]:
			continue
		var b := _knop(r["naam"], "beker", MenuStijl.WEDSTRIJD, func() -> void:
			_voor_vertrek(r["naam"], "beker", MenuStijl.WEDSTRIJD, r["kort"], func() -> void: GameState.start(GameState.Mode.RACE, r["id"], r), _open_races, true))
		if eerste == null:
			eerste = b
	_knop("Tegen vrienden", "scouts", MenuStijl.SAMEN, open_samen)
	_show_sub(eerste)


## Multiplayer (WP-8.1, scripts/net/lobby_ui.gd): meedoen met een spel dat er al is.
func open_samen() -> void:
	_open_lobby("Samen zeilen", "scouts", false)


## Voor begeleiders, via Instellingen: zelf een spel openzetten, een adres intypen, een spel op de server instellen.
func open_leiding() -> void:
	_open_lobby("Voor begeleiders", "slot", true)


func _open_lobby(titel: String, icoon: String, leiding: bool) -> void:
	_clear_sub(titel, icoon)
	var lobby := LobbyUi.new()
	_sub_list.add_child(lobby)
	lobby.setup(leiding)
	_show_sub(lobby.eerste)


func _clear_sub(titel: String, icoon := "", terug := Callable()) -> void:
	_vertrek = false
	_sub_title.text = titel
	_sub_icoon.set_meta("icoon", icoon)
	_sub_icoon.queue_redraw()
	_terug_naar = terug if terug.is_valid() else _show_home
	InstelRegels.leeg(_sub_list)
	InstelRegels.leeg(_sub_voet)


func _show_sub(focus: Control) -> void:
	_home.visible = false
	_screen.visible = true
	_sub.visible = true
	_tip.visible = Pad.actief
	_tip.text = "%s = kiezen     %s = terug" % [Pad.naam(JOY_BUTTON_A), Pad.naam(JOY_BUTTON_B)]
	if focus != null:
		focus.grab_focus.call_deferred()


func _show_home() -> void:
	_sub.visible = false
	_screen.visible = false
	_clear_sub("")
	_home.visible = true
	_first_button.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _sub.visible:
		_terug_naar.call()
		get_viewport().set_input_as_handled()
