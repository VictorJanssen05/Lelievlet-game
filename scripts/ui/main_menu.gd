extends Control
## Hoofdmenu (WP-1.1): hier kies je alleen WAT je gaat doen. Wind en bemanning kies je in het scherm vóór het
## uitvaren, al het andere staat in Instellingen. De keuze gaat via de autoload GameState naar scenes/main.tscn.

const ACCENT := Color(1.0, 0.68, 0.36)
const CARD := Color(0.10, 0.13, 0.22, 0.92)
const TEXT_DIM := Color(0.78, 0.82, 0.92)

var _home: Control
var _sub: Control
var _sub_title: Label
var _sub_list: VBoxContainer
var _first_button: Button
var _instellingen: InstellingenUi
var _terug_naar: Callable      # waar "Terug" heen gaat


const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const Opwarmen := preload("res://scripts/ui/opwarmen.gd")
var _traag := 0
var _gemeten := ""      # boodschap na het meten van de computer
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


func _ready() -> void:
	PadController.start(get_tree())
	Grafisch.pas_scherm_toe()
	set_anchors_preset(Control.PRESET_FULL_RECT)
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
	_screen = MarginContainer.new()
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		_screen.add_theme_constant_override("margin_" + side, 44 if side in ["left", "right"] else 28)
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
	if _gemeten != "":
		_toon_gemeten()
	_first_button.grab_focus.call_deferred()
	if NetClient.melding != "":
		open_samen()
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
	var n := Hardware.verwerk(Hardware.midden(gpu), Hardware.midden(cpu))
	_gemeten = "Beeldkwaliteit staat op %s: dat past bij jouw computer. Aanpassen kan bij Instellingen, Beeld." % Grafisch.NAMEN[n]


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
	_frame.anchor_left = 0.25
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
	if _vaart == null or _stil and _mijn == null:      # aan je vlet kun je ook op een trage computer draaien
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


func _build_home() -> Control:
	var rail := MarginContainer.new()
	rail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rail.anchor_right = 0.25
	for side in ["left", "right", "top", "bottom"]:
		rail.add_theme_constant_override("margin_" + side, 24)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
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
	var wordmark := VBoxContainer.new()
	wordmark.add_theme_constant_override("separation", 0)
	brand.add_child(wordmark)
	wordmark.add_child(_label("Lelievlet", 31, Color("#fff4e0")))
	wordmark.add_child(_label("KRALINGSE PLAS", 13, ACCENT))
	_space(col)
	_first_button = _spelvorm(col, "Vrij zeilen", "Vaar over de plas zonder opdracht.", _voor_vrij, true)
	_spelvorm(col, "Leren", "Leer je boot kennen en oefen manoeuvres.", _open_leren)
	_spelvorm(col, "Parkoersen", "Vaar op tijd of maak zelf een baan.", _open_parkoersen)
	_spelvorm(col, "Wedstrijd", "Start met aftellen en vaar een wedstrijdbaan.", _open_races)
	_spelvorm(col, "Samen zeilen", "Zeil met anderen op hetzelfde netwerk.", open_samen)
	_space(col)
	col.add_child(HSeparator.new())
	col.add_child(_build_footer())
	return rail


func _toon_gemeten() -> void:
	var kaart := PanelContainer.new()
	kaart.add_theme_stylebox_override("panel", _box(CARD, 8, 14))
	kaart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kaart.add_child(_label(_gemeten, 15, Color("#fff4e0")))
	add_child(kaart)
	kaart.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	kaart.grow_horizontal = Control.GROW_DIRECTION_BOTH
	get_tree().create_timer(12.0).timeout.connect(kaart.queue_free)


func _space(col: Control) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)


func _spelvorm(parent: Control, titel: String, uitleg: String, doe: Callable, hoofd := false) -> Button:
	var b := _button(titel, hoofd)
	b.tooltip_text = uitleg
	b.add_theme_font_size_override("font_size", 19)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 51)
	b.add_theme_stylebox_override("normal", _box(Color("#b93e30") if hoofd else Color("#132b3a"), 7, 13))
	b.add_theme_stylebox_override("hover", _box(Color("#d95338") if hoofd else Color("#214354"), 7, 13))
	b.pressed.connect(doe)
	parent.add_child(b)
	return b


func _build_sub() -> Control:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _box(CARD, 16, 20))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var back := _button("< Terug", false)
	back.pressed.connect(func() -> void: _terug_naar.call())
	head.add_child(back)
	_sub_title = _label("", 26, ACCENT)
	_sub_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_sub_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	_sub_list = VBoxContainer.new()
	_sub_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_sub_list)
	return panel


func _build_footer() -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var vlet := _button("Mijn Vlet", false)      # je eigen boot en zijn paspoort (scripts/ui/mijn_vlet.gd)
	vlet.pressed.connect(open_mijn_vlet)
	row.add_child(vlet)
	var me_btn := _button("Jouw zeiler", false)   # choose how your sailor looks (scripts/ui/wardrobe.gd)
	me_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/menus/wardrobe.tscn"))
	row.add_child(me_btn)
	var inst := _button("Instellingen", false)
	inst.pressed.connect(func() -> void: _instellingen.open())
	row.add_child(inst)
	# welke versie draait, en wat de update-check bij het opstarten deed
	var st := FileAccess.get_file_as_string(Launcher.STATUS) if FileAccess.file_exists(Launcher.STATUS) else ""
	# zonder bestandspad: een lange regel maakt het hele menu breder dan het scherm
	var ver := _label("Versie " + Launcher.version_text() + ("\nUpdate " + st.get_slice(" - gestart", 0).substr(11).strip_edges() if st != "" else ""), 12, TEXT_DIM)
	ver.custom_minimum_size = Vector2(0, 0)
	ver.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ver.clip_text = true
	ver.tooltip_text = st
	ver.mouse_filter = Control.MOUSE_FILTER_PASS
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not OS.has_feature("web"):
		var quit := _button("Afsluiten", false)
		quit.pressed.connect(func(): get_tree().quit())
		row.add_child(quit)
	for item in row.get_children():
		var b := item as Button
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_stylebox_override("normal", _box(Color.TRANSPARENT, 6, 8))
		b.add_theme_stylebox_override("hover", _box(Color("#214354"), 6, 8))
		b.add_theme_color_override("font_color", TEXT_DIM)
	row.add_child(ver)
	return row


# ---------------------------------------------------------------- submenu's

## Het scherm vóór het uitvaren: omstandigheden voor deze tocht.
func _voor_vertrek(titel: String, uitleg: String, vaar: Callable, terug: Callable, race := false) -> void:
	_clear_sub(titel, terug)
	_sub_list.add_child(_note(uitleg))
	var kolom := VBoxContainer.new()
	kolom.add_theme_constant_override("separation", 14)
	kolom.custom_minimum_size = Vector2(640, 0)
	kolom.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sub_list.add_child(kolom)
	if race:
		kolom.add_child(InstelRegels.regel({"naam": "Computerboten", "soort": "keuze", "opties": [[0, "Geen"], [1, "1"], [2, "2"], [3, "3"], [4, "4"]],
			"uitleg": "Zonder computerboten vaar je alleen tegen de klok."},
			func() -> int: return GameState.tegenstanders, func(i: int) -> void: GameState.tegenstanders = i))
	kolom.add_child(InstelRegels.regel({"naam": "Windkracht", "soort": "keuze", "opties": Boordpaneel.wind_opties()},
		func() -> int: return GameState.wind_level, func(i: int) -> void: GameState.wind_level = i))
	kolom.add_child(InstelRegels.regel({"naam": "Wind", "soort": "keuze", "opties": Boordpaneel.richting_opties()},
		func() -> int: return Boordpaneel.richting_van(GameState.wind_van), func(i: int) -> void: GameState.wind_van = i * PI * 0.25))
	kolom.add_child(InstelRegels.regel({"naam": "Scouts aan boord", "soort": "keuze", "opties": [[2, "2"], [3, "3"], [4, "4"]],
		"uitleg": "Meer scouts houden de boot rechter, maar hij is zwaarder."},
		func() -> int: return GameState.scouts, func(i: int) -> void: GameState.scouts = i))
	kolom.add_child(InstelRegels.regel(BeeldLijst.LIJST["tijdstip"], Grafisch.wil.bind("tijdstip"),
		func(i: int) -> void: Grafisch.zet_los("tijdstip", i)))
	var ga := _button("Uitvaren", true)
	ga.pressed.connect(vaar)
	kolom.add_child(ga)
	kolom.add_child(_note("Onderweg kun je dit nog veranderen in het boordpaneel (%s)." % Toetsen.naam("boordpaneel")))
	_show_sub(ga)


func _voor_vrij() -> void:
	_voor_vertrek("Vrij zeilen", "Je begint op de steiger van Maasgroep 18 en stapt daar in je boot.",
		func() -> void: GameState.start(GameState.Mode.VRIJ_VAREN), _show_home)


func _open_leren() -> void:
	_clear_sub("Leren")
	_sub_list.add_child(_label("De boot", 20, ACCENT))
	var parts_btn := _entry("Onderdelen van de boot (WSA 1 tot en met 4)",
		"Bekijk de lelievlet van alle kanten, leer de 40 onderdelen uit het boekje en overhoor jezelf.", true)
	parts_btn.pressed.connect(func(): GameState.open_boat_parts())

	_sub_list.add_child(_label("Manoeuvres", 20, ACCENT))
	_sub_list.add_child(_note("Eerst zie je stap voor stap hoe het moet, daarna doe je het zelf."))
	var first: Button = parts_btn
	for m in MenuCatalog.MANOEUVRES:
		var wsa_tag := ("  [%s]" % str(m["wsa"])) if m.has("wsa") else ""
		var b := _entry(m["id"] + "  " + m["naam"] + wsa_tag, m["uitleg"], m["speelbaar"])
		if m["speelbaar"]:
			var info: Dictionary = m
			b.pressed.connect(func(): GameState.start(GameState.Mode.MANOEUVRE_LAB, info["id"], info))

	_sub_list.add_child(_label("Theorie en extra oefeningen", 20, ACCENT))
	_sub_list.add_child(_note("Ook hier eerst de uitleg. Daarna oefen je zelf, of beantwoord je vragen."))
	var groep := ""
	for les in MenuCatalog.extra_lessen():
		if les["groep"] != groep:
			groep = les["groep"]
			_sub_list.add_child(_label(groep, 16, ACCENT))
		var info: Dictionary = les
		_entry(les["id"] + "  " + les["naam"], les["uitleg"], true).pressed.connect(func(): GameState.start(GameState.Mode.MANOEUVRE_LAB, info["id"], info))

	_show_sub(first)


func _open_parkoersen() -> void:
	_clear_sub("Parkoersen")
	var make := _entry("Zelf een parkoers maken", "Klik poortjes en boeien neer op de kaart van de plas, vaar het meteen en sla het op.", true)
	make.pressed.connect(func(): GameState.start(GameState.Mode.PARKOERS, CourseMode.EDITOR_ID, {"naam": "Parkoers maken"}))
	var first: Button = null
	var have_names: Array[String] = []
	var last_tier := -1
	for c: Dictionary in CourseLoader.load_all():
		if not bool(c["valid"]):
			continue
		if int(c["tier"]) != last_tier:
			last_tier = int(c["tier"])
			_sub_list.add_child(_label(CourseSelectUi._tier_name(last_tier), 16, ACCENT))
		have_names.append(str(c["name"]).to_lower())
		var b := _entry(str(c["id"]) + "  " + str(c["name"]), str(c["description"]), true)
		var info := {"naam": c["name"], "uitleg": c["description"], "id": c["id"]}
		var cid := str(c["id"])
		if first == null:
			first = b
		b.pressed.connect(func(): GameState.start(GameState.Mode.PARKOERS, cid, info))
	for tier in MenuCatalog.TIERS:
		var todo: Array = tier["parkoersen"].filter(func(n: String) -> bool: return not n.to_lower() in have_names)
		if todo.is_empty():
			continue
		_sub_list.add_child(_label(tier["naam"], 16, ACCENT))
		for naam in todo:
			_entry(naam, "", false)
	_show_sub(first)


func _open_races() -> void:
	_clear_sub("Wedstrijd: kies een baan")
	_sub_list.add_child(_note("Na 30 seconden aftellen gaat de toeter. Wie het eerst alle boeien rondt en over de finish vaart, wint. Computerboten kennen de voorrangsregels; een overtreding kost jou tijd."))
	_sub_list.add_child(_label("Wedstrijdbanen", 18, ACCENT))
	var first: Button = null
	for r in MenuCatalog.RACES:
		var b := _entry(r["naam"], r["uitleg"], r["speelbaar"])
		if r["speelbaar"]:
			var info: Dictionary = r
			b.pressed.connect(func(): _voor_vertrek(info["naam"], info["uitleg"], func() -> void: GameState.start(GameState.Mode.RACE, info["id"], info), _open_races, true))
			if first == null:
				first = b
	_sub_list.add_child(_label("Met anderen", 18, ACCENT))
	_entry("Race tegen vrienden", "Zet bij Samen zeilen een spel open en kies Race.", true).pressed.connect(open_samen)
	_show_sub(first)


## Multiplayer op de wifi (WP-8.1, scripts/net/lobby_ui.gd)
func open_samen() -> void:
	_clear_sub("Samen zeilen")
	var lobby := LobbyUi.new()
	_sub_list.add_child(lobby)
	lobby.setup(self)
	_show_sub(lobby.eerste)


func _clear_sub(title: String, terug := Callable()) -> void:
	_sub_title.text = title
	_terug_naar = terug if terug.is_valid() else _show_home
	InstelRegels.leeg(_sub_list)


func _entry(title: String, text: String, enabled: bool) -> Button:
	var b := _button(title if enabled else title + "   (binnenkort)", false)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = not enabled
	b.tooltip_text = text
	_sub_list.add_child(b)
	if text != "":
		var l := _label(text, 14, TEXT_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_sub_list.add_child(l)
	return b


func _show_sub(focus: Button) -> void:
	_home.visible = false
	_screen.visible = true
	_sub.visible = true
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


# ---------------------------------------------------------------- stijl

func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _note(t: String) -> Label:
	var l := _label(t, 15, TEXT_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(t: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", 18 if primary else 16)
	var base := Color(0.75, 0.22, 0.17) if primary else Color(0.18, 0.22, 0.34)
	b.add_theme_stylebox_override("normal", _box(base, 10, 10))
	b.add_theme_stylebox_override("hover", _box(base.lightened(0.15), 10, 10))
	b.add_theme_stylebox_override("pressed", _box(base.darkened(0.15), 10, 10))
	b.add_theme_stylebox_override("disabled", _box(Color(0.14, 0.16, 0.22, 0.7), 10, 10))
	var focus := _box(Color(0, 0, 0, 0), 10, 10)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = ACCENT
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.66))
	return b


func _box(col: Color, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb
