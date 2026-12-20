extends Control
## Hoofdmenu (WP-1.1): kies vrij rondzeilen, parkoers varen of CWO-oefenen. Alles in code opgebouwd,
## net als de HUD. De keuze gaat via de autoload GameState naar scenes/main.tscn.

const BG_TOP := Color(0.07, 0.09, 0.17)
const BG_BOTTOM := Color(0.20, 0.16, 0.26)
const ACCENT := Color(1.0, 0.68, 0.36)
const CARD := Color(0.10, 0.13, 0.22, 0.92)
const TEXT_DIM := Color(0.78, 0.82, 0.92)

var _home: Control
var _sub: Control
var _sub_title: Label
var _sub_list: VBoxContainer
var _wind_label: Label
var _first_button: Button


func _ready() -> void:
	PadController.start(get_tree())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	center.add_child(row)
	_first_button = _mode_card(row, "Vrij rondzeilen",
		"Vaar vrij over de Kralingse Plas. Geen opdrachten, gewoon lekker zeilen en uitproberen.",
		"Uitvaren", func(): GameState.start(GameState.Mode.VRIJ_VAREN))
	_mode_card(row, "WSA-oefenen & Parkoersen",
		"Leer & oefen 3D bootonderdelen (WSA 1–4), de 5 kernmanoeuvres met uitleg én de praktijkparkoersen.",
		"Kies oefening of parkoers", _open_wsa_and_courses)
	_mode_card(row, "Wedstrijdzeilen",
		"Start met aftellen en race over een wedstrijdbaan. Later ook tegen AI-vletten.",
		"Kies wedstrijd", _open_races)
	_mode_card(row, "Samen zeilen",
		"Vaar met elkaar over de plas, ieder op een eigen computer op dezelfde wifi. Zet een spel open of doe mee.",
		"Samen zeilen", open_samen)
	return center


func _mode_card(parent: Control, title: String, text: String, button: String, on_press: Callable) -> Button:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 300)   # vier kaarten passen net naast elkaar
	panel.add_theme_stylebox_override("panel", _box(CARD, 16, 20))
	parent.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	vb.add_child(_label(title, 22, ACCENT))
	var t := _label(text, 16, TEXT_DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(t)
	var b := _button(button, true)
	b.pressed.connect(on_press)
	vb.add_child(b)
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
	back.pressed.connect(_show_home)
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
	row.add_child(_label("Wind:", 16, TEXT_DIM))
	var minus := _button(" - ", false)
	minus.pressed.connect(func(): _change_wind(-1))
	row.add_child(minus)
	_wind_label = _label("", 16, Color.WHITE)
	_wind_label.custom_minimum_size = Vector2(170, 0)
	_wind_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_wind_label)
	var plus := _button(" + ", false)
	plus.pressed.connect(func(): _change_wind(1))
	row.add_child(plus)
	_change_wind(0)
	var beeld := _button("Beeld: " + Grafisch.naam(), false)   # beeldkwaliteit (scripts/core/grafisch.gd)
	beeld.tooltip_text = "Laag: voor laptops zonder losse videokaart. Ultra: alles aan, voor een sterke videokaart."
	beeld.pressed.connect(func():
		Grafisch.zet((Grafisch.niveau() + 1) % Grafisch.NAMEN.size())
		beeld.text = "Beeld: " + Grafisch.naam())
	row.add_child(beeld)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(_label("In het spel: Esc = terug naar dit menu", 14, TEXT_DIM))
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

func _open_wsa_and_courses() -> void:
	_clear_sub("WSA-oefenen & Parkoersen")
	_sub_list.add_child(_label("1. 3D Bootonderdelen (WSA 1–4)", 20, ACCENT))
	var parts_btn := _entry("3D Bootonderdelen oefenen (WSA 1–4)",
		"Interactieve 3D-lelievlet: ontdek en quiz alle 40 onderdelen uit het Maasgroep 18-boekje per WSA-niveau.", true)
	parts_btn.pressed.connect(func(): GameState.open_boat_parts())

	_sub_list.add_child(_label("2. Manoeuvre-Lab (Uitleg & \"Nu jij!\")", 20, ACCENT))
	_sub_list.add_child(_note("De 5 kernmanoeuvres openen het Manoeuvre-Lab met 4-stappen tijdlijn, pauze, slow-motion, camera's en zelf oefenen op echte steigers / MOB."))
	var first: Button = parts_btn
	for m in MenuCatalog.MANOEUVRES:
		var tag := "  [Manoeuvre-Lab]" if DemoAutopilot.has_manoeuvre(m["id"]) else ""
		var wsa_tag := ("  [%s]" % str(m["wsa"])) if m.has("wsa") else ""
		var b := _entry(m["id"] + "  " + m["naam"] + wsa_tag + tag, m["uitleg"], m["speelbaar"])
		if m["speelbaar"]:
			var info: Dictionary = m
			b.pressed.connect(func(): GameState.start(GameState.Mode.MANOEUVRE_LAB, info["id"], info))

	_sub_list.add_child(_label("3. Parkoersen (Praktijkbanen)", 20, ACCENT))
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
		b.pressed.connect(func(): GameState.start(GameState.Mode.PARKOERS, cid, info))
	for tier in MenuCatalog.TIERS:
		var todo: Array = tier["parkoersen"].filter(func(n: String) -> bool: return not n.to_lower() in have_names)
		if todo.is_empty():
			continue
		_sub_list.add_child(_label(tier["naam"], 16, ACCENT))
		for naam in todo:
			_entry(naam, "", false)
	var make := _entry("Zelf een parkoers maken (editor)", "Klik op de kaart van de plas poortjes en boeien neer, testvaar meteen en sla op.", true)
	make.pressed.connect(func(): GameState.start(GameState.Mode.PARKOERS, CourseMode.EDITOR_ID, {"naam": "Parkoers maken"}))
	_sub_list.add_child(_note("In een parkoers: knoppen Parkoertjes / Parkoers maken rechtsboven, Y = ander parkoers, R = opnieuw, Esc = stoppen."))
	_show_sub(first)


func _open_races() -> void:
	_clear_sub("Wedstrijdzeilen: kies een baan")
	_sub_list.add_child(_note("Je start met het officiële aftellen (30 s, 10 s, toeter) en de klok loopt tot je stopt. Boeien, startlijn en tegenstanders komen later (Fase 7)."))
	_sub_list.add_child(_label("Wedstrijdbanen", 18, ACCENT))
	var first: Button = null
	for r in MenuCatalog.RACES:
		var b := _entry(r["naam"], r["uitleg"], r["speelbaar"])
		if r["speelbaar"]:
			var info: Dictionary = r
			b.pressed.connect(func(): GameState.start(GameState.Mode.RACE, info["id"], info))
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


func _clear_sub(title: String) -> void:
	_sub_title.text = title
	for c in _sub_list.get_children():
		c.queue_free()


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
		_show_home()
		get_viewport().set_input_as_handled()


func _change_wind(d: int) -> void:
	GameState.wind_level = clampi(GameState.wind_level + d, 0, MenuCatalog.WIND_BFT.size() - 1)
	_wind_label.text = MenuCatalog.WIND_BFT[GameState.wind_level]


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
