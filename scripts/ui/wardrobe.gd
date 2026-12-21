extends Node3D
## "Jouw zeiler": choose how your sailor looks (from the main menu). A 3D preview of your sailor on a bit of jetty,
## slowly turning (drag to turn), and a panel with tabs: Gezicht, Haar, Hoofd, Kleding, Scouting, Naam, Boot.
## Boot: one of the six lelievletten (scripts/core/vloot.gd), told apart by the colour of their fittings and sail number.
## Every choice shows at once; Klaar saves (SailorStore) and goes back to the menu, where your sailor waves goodbye.

const TABS := [["gezicht", "Gezicht"], ["haar", "Haar"], ["hoofd", "Hoofd"], ["kleding", "Kleding"], ["scouting", "Scouting"], ["naam", "Naam"], ["boot", "Boot"]]
const NAMES := {"kort": "Kort", "lang": "Lang", "staart": "Staart", "krullen": "Krullen", "knot": "Knot", "kaal": "Kaal", "pony": "Pony", "stekels": "Stekeltjes",
	"geen": "Geen", "pet": "Pet", "muts": "Muts", "zonnehoed": "Zonnehoed", "scoutshoed": "Scoutshoed"}
const ACCENT := Color(0.95, 0.78, 0.35)
const CARD := Color(0.07, 0.10, 0.16, 0.88)

var sailor: Sailor
var tab := "gezicht"
var undo: Array = []
var turn := 0.6
var _drag := false
var _wave := 0.0
var _t := 0.0
var _body: VBoxContainer
var _name_edit: LineEdit
var _undo_btn: Button


func _ready() -> void:
	PadController.start(get_tree())
	_build_scene()
	_build_ui()
	_render()


func _build_scene() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.88)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.look_at_from_position(Vector3(3, 5, 2), Vector3.ZERO, Vector3.UP)
	add_child(sun)
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, 0.15, 1.8)
	deck.mesh = bm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.36, 0.26)
	wood.roughness = 0.9
	deck.material_override = wood
	deck.position = Vector3(0, -0.075, 0)
	add_child(deck)
	sailor = Sailor.new(SailorStore.load_look())
	add_child(sailor)
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.current = true
	add_child(cam)
	# your sailor a bit left of the middle, the panel is on the right
	cam.look_at_from_position(Vector3(3.6, 1.35, 0.9), Vector3(0, 0.85, -0.55), Vector3.UP)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0; panel.anchor_right = 1.0; panel.anchor_top = 0.0; panel.anchor_bottom = 1.0
	panel.offset_left = -420; panel.offset_right = -16; panel.offset_top = 16; panel.offset_bottom = -16
	panel.add_theme_stylebox_override("panel", _box(CARD, 16, 18))
	layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	vb.add_child(_label("Jouw zeiler", 28, ACCENT))
	var flow := HFlowContainer.new()   # tabs wrap onto two rows
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	vb.add_child(flow)
	for tdef in TABS:
		var b := _button(tdef[1], false)
		b.name = "tab_" + tdef[0]
		b.pressed.connect(func(): tab = tdef[0]; _render())
		flow.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 14
	_name_edit.placeholder_text = "Jouw naam"
	_name_edit.text = SailorStore.load_name()
	_name_edit.add_theme_font_size_override("font_size", 18)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	vb.add_child(foot)
	var rnd := _button("Willekeurig", false)
	rnd.name = "random"
	rnd.pressed.connect(func(): _apply(Sailor.random_look()))
	foot.add_child(rnd)
	_undo_btn = _button("Terug", false)
	_undo_btn.name = "undo"
	_undo_btn.pressed.connect(_undo)
	foot.add_child(_undo_btn)
	var done := _button("Klaar", true)
	done.name = "done"
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.pressed.connect(_done)
	foot.add_child(done)


func _render() -> void:
	for c in _body.get_children():
		if c == _name_edit:
			_body.remove_child(c)
		else:
			c.queue_free()
	var l := sailor.look
	match tab:
		"gezicht": _swatches("skin", Sailor.LOOK_SKIN, l["skin"], "Huidskleur")
		"haar":
			_choices("hair", Sailor.LOOK_HAIR, l["hair"], "Kapsel")
			_swatches("hairCol", Sailor.LOOK_HAIRCOL, l["hairCol"], "Haarkleur")
		"hoofd":
			_choices("hat", Sailor.LOOK_HAT, l["hat"], "Op je hoofd")
			if Sailor.LOOK_HAT[l["hat"]] != "geen":
				_swatches("hatCol", Sailor.LOOK_COL, l["hatCol"], "Kleur")
		"kleding":
			_swatches("jacket", Sailor.LOOK_COL, l["jacket"], "Jas")
			_choices("shorts", ["Lang", "Kort"], 1 if l["shorts"] else 0, "Broek")
			_swatches("pants", Sailor.LOOK_COL, l["pants"], "Kleur broek")
		"scouting":
			_choices("vest", ["Zonder", "Met"], 1 if l["vest"] else 0, "Zwemvest")
			_swatches("das0", Sailor.LOOK_COL, l["das"][0], "Das")
			_swatches("das1", Sailor.LOOK_COL, l["das"][1], "Rand van de das")
		"naam":
			_body.add_child(_label("Jouw naam (zien andere zeilers)", 15, Color(0.8, 0.84, 0.9)))
			_body.add_child(_name_edit)
		"boot": _boten()
	_undo_btn.disabled = undo.is_empty()


func _boten() -> void:
	_body.add_child(_label("JOUW BOOT", 13, Color(0.8, 0.84, 0.9)))
	var cur := Vloot.gekozen()
	for i in Vloot.BOTEN.size():
		var bt: Dictionary = Vloot.BOTEN[i]
		var rij := HBoxContainer.new()
		rij.add_theme_constant_override("separation", 10)
		var vlak := Panel.new()
		vlak.custom_minimum_size = Vector2(40, 40)
		var sb := _box(Color.html(bt["beslag"]), 20, 0)
		sb.set_border_width_all(2)
		sb.border_color = Color(1, 1, 1, 0.6)
		vlak.add_theme_stylebox_override("panel", sb)
		rij.add_child(vlak)
		var b := _button("%s   %s   (%s)" % [bt["naam"], bt["nummer"], bt["kleur"]], i == cur)
		b.name = "boot_%d" % i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func(): Vloot.kies(i); _render())
		rij.add_child(b)
		_body.add_child(rij)
	_body.add_child(_label("Je herkent de boten aan de kleur van het beslag\nop mast en giek en aan het zeilnummer.", 14, Color(0.7, 0.75, 0.82)))


func _swatches(key: String, cols: Array, cur: int, title: String) -> void:
	_body.add_child(_label(title.to_upper(), 13, Color(0.8, 0.84, 0.9)))
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	_body.add_child(g)
	for i in cols.size():
		var b := Button.new()
		b.name = "%s_%d" % [key, i]
		b.custom_minimum_size = Vector2(48, 48)
		var sb := _box(Color.html(cols[i]), 24, 0)
		if i == cur:
			sb.set_border_width_all(4)
			sb.border_color = Color.WHITE
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func(): _pick(key, i))
		g.add_child(b)


func _choices(key: String, opts: Array, cur: int, title: String) -> void:
	_body.add_child(_label(title.to_upper(), 13, Color(0.8, 0.84, 0.9)))
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	_body.add_child(f)
	for i in opts.size():
		var b := _button(NAMES.get(opts[i], opts[i]), i == cur)
		b.name = "%s_%d" % [key, i]
		b.pressed.connect(func(): _pick(key, i))
		f.add_child(b)


func _pick(key: String, v: int) -> void:
	var nxt: Dictionary = sailor.look.duplicate(true)
	match key:
		"vest": nxt["vest"] = v == 1
		"shorts": nxt["shorts"] = v == 1
		"das0": nxt["das"][0] = v
		"das1": nxt["das"][1] = v
		_: nxt[key] = v
	_apply(nxt)


func _apply(nxt: Dictionary) -> void:
	undo.append(sailor.look.duplicate(true))
	if undo.size() > 40:
		undo.pop_front()
	sailor.set_look(nxt)
	SailorStore.save(sailor.look, _name_edit.text)
	_render()


func _undo() -> void:
	if undo.is_empty():
		return
	sailor.set_look(undo.pop_back())
	SailorStore.save(sailor.look, _name_edit.text)
	_render()


func _done() -> void:
	SailorStore.save(sailor.look, _name_edit.text)
	_wave = 1.6
	await get_tree().create_timer(1.2).timeout
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("back_to_menu"):
		gs.back_to_menu()
	else:
		get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		turn += event.relative.x * 0.01
	elif event.is_action_pressed("ui_cancel"):
		_done()


func _process(dt: float) -> void:
	_t += dt
	if not _drag:
		turn += dt * 0.25
	sailor.rotation.y = turn
	_wave = maxf(0.0, _wave - dt)
	sailor.pose({"mode": "wave" if _wave > 0.0 else "stand", "t": _t})


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(t: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", 17)
	var base := Color(0.75, 0.22, 0.17) if primary else Color(0.18, 0.22, 0.34)
	b.add_theme_stylebox_override("normal", _box(base, 10, 10))
	b.add_theme_stylebox_override("hover", _box(base.lightened(0.15), 10, 10))
	b.add_theme_stylebox_override("pressed", _box(base.darkened(0.15), 10, 10))
	b.add_theme_stylebox_override("disabled", _box(Color(0.14, 0.16, 0.22, 0.7), 10, 10))
	return b


func _box(col: Color, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb
