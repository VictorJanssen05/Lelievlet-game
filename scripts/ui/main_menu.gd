extends Control
## Hoofdmenu (WP-1.1): hier kies je alleen WAT je gaat doen. Wind en bemanning kies je in het scherm vóór het
## uitvaren, al het andere staat in Instellingen. De keuze gaat via de autoload GameState naar scenes/main.tscn.

const BG_TOP := Color(0.07, 0.09, 0.17)
const BG_BOTTOM := Color(0.20, 0.16, 0.26)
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


func _ready() -> void:
	PadController.start(get_tree())
	Grafisch.pas_scherm_toe()   # venster, vsync en maximum fps
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48 if side in ["left", "right"] else 30)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	margin.add_child(col)

	var title := _label("Lelievlet op de Kralingse Plas", 40, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := _label("Zeilen met een scouting-lelievlet bij Maasgroep 18", 18, ACCENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	_home = _build_home()
	body.add_child(_home)
	_sub = _build_sub()
	body.add_child(_sub)
	_sub.visible = false

	col.add_child(_build_footer())
	_instellingen = InstellingenUi.maak(self)
	_instellingen.gesloten.connect(func() -> void: _first_button.grab_focus())
	_first_button.grab_focus.call_deferred()
	if NetClient.melding != "":   # samen zeilen viel weg: laat zien waarom
		open_samen()


# ---------------------------------------------------------------- opbouw

func _build_background() -> void:
	var grad := Gradient.new()
	grad.set_color(0, BG_TOP)
	grad.set_color(1, BG_BOTTOM)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var bg := TextureRect.new()
	bg.texture = tex
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)


func _build_home() -> Control:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var lijst := VBoxContainer.new()
	lijst.add_theme_constant_override("separation", 8)
	center.add_child(lijst)
	_first_button = _spelvorm(lijst, "Vrij zeilen", "Vaar over de plas zonder opdracht.", _voor_vrij, true)
	_spelvorm(lijst, "Leren", "Onderdelen van de boot en de manoeuvres, met uitleg en zelf oefenen.", _open_leren)
	_spelvorm(lijst, "Parkoersen", "Poortjes en boeien op tijd. Je kunt er ook zelf een maken.", _open_parkoersen)
	_spelvorm(lijst, "Wedstrijd", "Start met aftellen en vaar een wedstrijdbaan.", _open_races)
	_spelvorm(lijst, "Samen zeilen", "Met anderen op dezelfde wifi, ieder op een eigen computer.", open_samen)
	return center


## Eén spelvorm: de hele balk is de knop, met de uitleg eronder.
func _spelvorm(parent: Control, titel: String, uitleg: String, doe: Callable, hoofd := false) -> Button:
	var b := _button(titel, hoofd)
	b.add_theme_font_size_override("font_size", 20)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(640, 64)      # vijf passen ook bij "Extra groot"
	for st in ["normal", "hover", "pressed"]:      # titel bovenin, zodat de uitleg eronder past
		var sb := b.get_theme_stylebox(st) as StyleBoxFlat
		sb.content_margin_left = 20
		sb.content_margin_top = 6
		sb.content_margin_bottom = 28
	var l := _label(uitleg, 15, Color(1, 1, 1, 0.82) if hoofd else TEXT_DIM)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_left = 20
	l.offset_top = -29
	l.offset_bottom = -7
	b.add_child(l)
	b.pressed.connect(doe)
	parent.add_child(b)
	return b


func _build_sub() -> Control:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var me_btn := _button("Jouw zeiler", false)   # choose how your sailor looks (scripts/ui/wardrobe.gd)
	me_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/menus/wardrobe.tscn"))
	row.add_child(me_btn)
	var inst := _button("Instellingen", false)
	inst.pressed.connect(func() -> void: _instellingen.open())
	row.add_child(inst)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	# welke versie draait, en wat de update-check bij het opstarten deed
	var st := FileAccess.get_file_as_string(Launcher.STATUS) if FileAccess.file_exists(Launcher.STATUS) else ""
	# zonder bestandspad: een lange regel maakt het hele menu breder dan het scherm
	var ver := _label("Versie " + Launcher.version_text() + ("\nUpdate " + st.get_slice(" - gestart", 0).substr(11).strip_edges() if st != "" else ""), 12, TEXT_DIM)
	ver.custom_minimum_size = Vector2(230, 0)
	ver.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ver.clip_text = true
	ver.tooltip_text = st
	ver.mouse_filter = Control.MOUSE_FILTER_PASS
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(ver)
	if not OS.has_feature("web"):
		var quit := _button("Afsluiten", false)
		quit.pressed.connect(func(): get_tree().quit())
		row.add_child(quit)
	return row


# ---------------------------------------------------------------- submenu's

## Het scherm vóór het uitvaren: omstandigheden voor deze tocht.
func _voor_vertrek(titel: String, uitleg: String, vaar: Callable, terug: Callable) -> void:
	_clear_sub(titel, terug)
	_sub_list.add_child(_note(uitleg))
	var kolom := VBoxContainer.new()
	kolom.add_theme_constant_override("separation", 14)
	kolom.custom_minimum_size = Vector2(640, 0)
	kolom.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sub_list.add_child(kolom)
	kolom.add_child(InstelRegels.regel({"naam": "Windkracht", "soort": "keuze", "opties": Boordpaneel.wind_opties()},
		func() -> int: return GameState.wind_level, func(i: int) -> void: GameState.wind_level = i))
	kolom.add_child(InstelRegels.regel({"naam": "Wind", "soort": "keuze", "opties": Boordpaneel.richting_opties()},
		func() -> int: return Boordpaneel.richting_van(GameState.wind_van), func(i: int) -> void: GameState.wind_van = i * PI * 0.25))
	kolom.add_child(InstelRegels.regel({"naam": "Scouts aan boord", "soort": "keuze", "opties": [[2, "2"], [3, "3"], [4, "4"]],
		"uitleg": "Meer scouts houden de boot rechter, maar hij is zwaarder."},
		func() -> int: return GameState.scouts, func(i: int) -> void: GameState.scouts = i))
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
	_sub_list.add_child(_note("Je start met aftellen (30 seconden, 10 seconden, toeter) en de klok loopt tot je stopt. Boeien, startlijn en tegenstanders komen later."))
	_sub_list.add_child(_label("Wedstrijdbanen", 18, ACCENT))
	var first: Button = null
	for r in MenuCatalog.RACES:
		var b := _entry(r["naam"], r["uitleg"], r["speelbaar"])
		if r["speelbaar"]:
			var info: Dictionary = r
			b.pressed.connect(func(): _voor_vertrek(info["naam"], info["uitleg"], func() -> void: GameState.start(GameState.Mode.RACE, info["id"], info), _open_races))
			if first == null:
				first = b
	_sub_list.add_child(_label("Tegenstanders", 18, ACCENT))
	for t in MenuCatalog.RACE_OPPONENTS:
		_entry(t["naam"], t["uitleg"], false)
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
	_sub.visible = true
	if focus != null:
		focus.grab_focus.call_deferred()


func _show_home() -> void:
	_sub.visible = false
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
