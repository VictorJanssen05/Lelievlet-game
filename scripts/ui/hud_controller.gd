class_name HudController
extends CanvasLayer
## Full Dutch sailing HUD, buttons, rudder/sheet/jib sliders, CompassView, MinimapView,
## Intro & Help dialogs, and toggleable VletSim Naval Physics Telemetry overlay (T key).

signal wind_minus_pressed
signal wind_plus_pressed
signal wind_dir_pressed
signal cam_pressed
signal board_pressed
signal jib_pressed
signal sound_pressed
signal reset_pressed
signal start_pressed
signal slider_rudder_changed(val: float, active: bool)
signal slider_sheet_changed(val: float)
signal slider_jib_changed(val: float)

var compass: CompassView
var minimap: MinimapView

var _lbl_spd: Label
var _lbl_pos: Label
var _lbl_tack: Label
var _lbl_wind: Label
var _lbl_heel: Label
var _lbl_board: Label
var _lbl_tip: Label
var _tip_panel: PanelContainer
var _telemetry_panel: PanelContainer
var _lbl_telemetry: Label

var _btn_wind_dir: Button
var _btn_cam: Button
var _btn_board: Button
var _btn_jib: Button
var _btn_sound: Button

var _rudder_slider: HSlider
var _sheet_slider: VSlider
var _jib_slider: VSlider
var _updating_sliders: bool = false

var _intro_overlay: ColorRect
var _help_overlay: ColorRect

var _flash_text: String = ""
var _flash_until: float = 0.0


func build_ui(env: EnvState, lake: LakeData, phys: BoatPhysics, model: ModelData) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)

	# ---- Top-left HUD Panel ----
	var hud_panel := _make_glass_panel()
	hud_panel.position = Vector2(12, 12)
	hud_panel.custom_minimum_size = Vector2(185, 0)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	hud_panel.add_child(vbox)

	_lbl_spd = _make_label("0.0 knopen", 24, Color.WHITE)
	_lbl_pos = _make_label("Halve wind", 15, Color.WHITE)
	_lbl_tack = _make_label("wind van bakboord", 12, Color(0.92, 0.95, 0.98))
	_lbl_wind = _make_label("4 Bft · 6.2 m/s", 12, Color(0.92, 0.95, 0.98))
	_lbl_heel = _make_label("helling 0° · drift —", 12, Color(0.92, 0.95, 0.98))
	_lbl_board = _make_label("", 12, Color.html("#ffb3a8"))
	_lbl_board.autowrap_mode = TextServer.AUTOWRAP_WORD
	for l in [_lbl_spd, _lbl_pos, _lbl_tack, _lbl_wind, _lbl_heel, _lbl_board]:
		vbox.add_child(l)

	# ---- Toggleable Naval Telemetry Panel (under HUD, key T) ----
	_telemetry_panel = _make_glass_panel()
	_telemetry_panel.position = Vector2(12, 165)
	_telemetry_panel.custom_minimum_size = Vector2(240, 0)
	_telemetry_panel.visible = false
	_telemetry_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_telemetry_panel)
	_lbl_telemetry = _make_label("", 11, Color(0.86, 0.96, 1.0))
	_telemetry_panel.add_child(_lbl_telemetry)

	# ---- Top-center Tip Banner ----
	_tip_panel = _make_glass_panel()
	_tip_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tip_panel.offset_top = 12
	_tip_panel.offset_left = -200
	_tip_panel.offset_right = 200
	_tip_panel.visible = false
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tip_panel)
	_lbl_tip = _make_label("", 14, Color.WHITE)
	_lbl_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_panel.add_child(_lbl_tip)

	# ---- Top-right Minimap + Controls ----
	var tr_box := VBoxContainer.new()
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.offset_left = -165
	tr_box.offset_right = -12
	tr_box.offset_top = 12
	tr_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	tr_box.add_theme_constant_override("separation", 6)
	root.add_child(tr_box)

	minimap = MinimapView.new()
	minimap.custom_minimum_size = Vector2(148, 148)
	minimap.size_flags_horizontal = Control.SIZE_SHRINK_END
	minimap.setup(env, lake, phys)
	tr_box.add_child(minimap)

	var r1 := HBoxContainer.new()
	r1.alignment = BoxContainer.ALIGNMENT_END
	var b_wm := _make_btn("Wind −")
	b_wm.pressed.connect(func(): wind_minus_pressed.emit())
	var b_wp := _make_btn("Wind +")
	b_wp.pressed.connect(func(): wind_plus_pressed.emit())
	r1.add_child(b_wm)
	r1.add_child(b_wp)
	tr_box.add_child(r1)

	_btn_wind_dir = _make_btn("Wind: ZW")
	_btn_wind_dir.pressed.connect(func(): wind_dir_pressed.emit())
	tr_box.add_child(_btn_wind_dir)

	_btn_cam = _make_btn("Camera: Volgen")
	_btn_cam.pressed.connect(func(): cam_pressed.emit())
	tr_box.add_child(_btn_cam)

	_btn_board = _make_btn("Zwaard: Neer")
	_btn_board.pressed.connect(func(): board_pressed.emit())
	tr_box.add_child(_btn_board)

	_btn_jib = _make_btn("Fok: Normaal")
	_btn_jib.pressed.connect(func(): jib_pressed.emit())
	tr_box.add_child(_btn_jib)

	var r2 := HBoxContainer.new()
	r2.alignment = BoxContainer.ALIGNMENT_END
	_btn_sound = _make_btn("Geluid")
	_btn_sound.pressed.connect(func(): sound_pressed.emit())
	var b_rst := _make_btn("Reset")
	b_rst.pressed.connect(func(): reset_pressed.emit())
	var b_tel := _make_btn("Data")
	b_tel.pressed.connect(toggle_telemetry)
	var b_hlp := _make_btn("?")
	b_hlp.pressed.connect(toggle_help)
	for b in [_btn_sound, b_rst, b_tel, b_hlp]:
		r2.add_child(b)
	tr_box.add_child(r2)

	# ---- Bottom-center Compass ----
	compass = CompassView.new()
	compass.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	compass.offset_left = -95
	compass.offset_right = 95
	compass.offset_top = -202
	compass.offset_bottom = -12
	compass.setup(env, phys, model)
	root.add_child(compass)

	# ---- Bottom-left Rudder Slider ----
	var rud_panel := _make_glass_panel()
	rud_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	rud_panel.offset_left = 14
	rud_panel.offset_bottom = -14
	rud_panel.offset_top = -82
	rud_panel.offset_right = 234
	root.add_child(rud_panel)
	var rv := VBoxContainer.new()
	rud_panel.add_child(rv)
	var rl := _make_label("ROER (A / D)", 11, Color(0.9, 0.9, 0.9))
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rl)
	_rudder_slider = HSlider.new()
	_rudder_slider.min_value = -1.0
	_rudder_slider.max_value = 1.0
	_rudder_slider.step = 0.01
	_rudder_slider.value = 0.0
	_rudder_slider.value_changed.connect(func(val: float):
		if not _updating_sliders:
			slider_rudder_changed.emit(val, true)
	)
	_rudder_slider.drag_ended.connect(func(_changed: bool):
		slider_rudder_changed.emit(0.0, false)
	)
	rv.add_child(_rudder_slider)

	# ---- Bottom-right Sheet Sliders (Fok + Groot) ----
	var sh_panel := _make_glass_panel()
	sh_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sh_panel.offset_right = -14
	sh_panel.offset_left = -134
	sh_panel.offset_bottom = -14
	sh_panel.offset_top = -200
	root.add_child(sh_panel)
	var sh_row := HBoxContainer.new()
	sh_row.add_theme_constant_override("separation", 14)
	sh_panel.add_child(sh_row)

	var jib_col := VBoxContainer.new()
	jib_col.add_child(_make_label("FOK", 11, Color(0.95, 0.78, 0.72)))
	_jib_slider = VSlider.new()
	_jib_slider.min_value = 0.0
	_jib_slider.max_value = 1.0
	_jib_slider.step = 0.01
	_jib_slider.value = 0.55
	_jib_slider.custom_minimum_size = Vector2(36, 140)
	_jib_slider.value_changed.connect(func(val: float):
		if not _updating_sliders:
			slider_jib_changed.emit(1.0 - val)
	)
	jib_col.add_child(_jib_slider)
	sh_row.add_child(jib_col)

	var main_col := VBoxContainer.new()
	main_col.add_child(_make_label("GROOT", 11, Color(0.95, 0.78, 0.72)))
	_sheet_slider = VSlider.new()
	_sheet_slider.min_value = 0.0
	_sheet_slider.max_value = 1.0
	_sheet_slider.step = 0.01
	_sheet_slider.value = 0.55
	_sheet_slider.custom_minimum_size = Vector2(36, 140)
	_sheet_slider.value_changed.connect(func(val: float):
		if not _updating_sliders:
			slider_sheet_changed.emit(1.0 - val)
	)
	main_col.add_child(_sheet_slider)
	sh_row.add_child(main_col)

	# ---- Intro Overlay ----
	_intro_overlay = _build_modal(
		"Lelievlet · Kralingse Plas (Godot 4.8)",
		"Je ligt bij de steiger van de Maasgroep aan de westkant van de Kralingse Plas.\n" +
		"Wind uit het zuidwesten (~4 Bft), met volledige gecombineerde VletSim + 6-DOF golf-physics.\n\n" +
		"• Roer: A / D (of ← / →) of sleep de roer-schuif\n" +
		"• Grootschoot: W / S (of ↑ / ↓) · Fokkenschoot: Q / E\n" +
		"• F: fok normaal / bak / los · Z: midzwaard op/neer · K: koers houden\n" +
		"• Sleep over het water voor camera, scroll om te zoomen (C = camerastand)\n" +
		"• T: live VletSim fysica-telemetrie (spleet, ITTC, Delft, Faltinsen, Munk)",
		"Uitvaren",
		func():
			_intro_overlay.visible = false
			start_pressed.emit()
	)
	root.add_child(_intro_overlay)

	# ---- Help Overlay ----
	_help_overlay = _build_modal(
		"Bediening & Zeilfysica",
		"• A/D of ←/→: sturen · W/S of ↑/↓: grootschoot aan/vieren\n" +
		"• Q/E: fokkenschoot aan/vieren · F: fok normaal / bak / los · Z: zwaard op/neer\n" +
		"• +/−: windkracht · V: windrichting · C: camera · K: koers houden · R: reset · T: telemetrie\n\n" +
		"• Donkere, ruwe plekken op het water zijn vlagen; lichte gladde plekken zijn luwtes.\n" +
		"• Spleetwerking: met goed getrimde fok en grootzeil krijgt het grootzeil extra lift; te strak geeft bakken.\n" +
		"• D = drukkingspunt (zeilen), L = lateraalpunt (zwaard + romp). D achter L = loefgierig.\n" +
		"• Klik op de minimap rechtsboven om hem te vergroten.",
		"Verder zeilen",
		func(): _help_overlay.visible = false
	)
	_help_overlay.visible = false
	root.add_child(_help_overlay)


func _make_glass_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.11, 0.15, 0.56)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_label(txt: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


func _make_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.11, 0.15, 0.62)
	sb.border_color = Color(1, 1, 1, 0.22)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(6)
	b.add_theme_stylebox_override("normal", sb)
	return b


func _build_modal(title: String, body: String, btn_txt: String, on_click: Callable) -> ColorRect:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.09, 0.14, 0.6)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)

	var card := _make_glass_panel()
	card.custom_minimum_size = Vector2(460, 0)
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	vb.add_child(_make_label(title, 20, Color.WHITE))
	var lbl := _make_label(body, 13, Color(0.93, 0.95, 0.97))
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(lbl)

	var go := Button.new()
	go.text = btn_txt
	go.add_theme_font_size_override("font_size", 15)
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color.html("#c0392b")
	gsb.set_corner_radius_all(10)
	gsb.set_content_margin_all(10)
	go.add_theme_stylebox_override("normal", gsb)
	go.pressed.connect(on_click)
	vb.add_child(go)
	return bg


func flash_tip(txt: String) -> void:
	_flash_text = txt
	_flash_until = Time.get_ticks_msec() / 1000.0 + 2.0


func toggle_help() -> void:
	_help_overlay.visible = not _help_overlay.visible


func toggle_telemetry() -> void:
	_telemetry_panel.visible = not _telemetry_panel.visible


func set_button_states(cam_name: String, board_down: bool, jib_mode: String, sound_on: bool) -> void:
	_btn_cam.text = "Camera: " + cam_name
	_btn_board.text = "Zwaard: Neer" if board_down else "Zwaard: Op"
	var j_names := {"normal": "Fok: Normaal", "bak": "Fok: Bak", "los": "Fok: Los"}
	_btn_jib.text = j_names.get(jib_mode, "Fok: Normaal")
	_btn_sound.text = "Geluid" if sound_on else "Stil"


static func _bft(v: float) -> int:
	var thresholds := [0.3, 1.6, 3.4, 5.5, 8.0, 10.8, 13.9, 17.2]
	for i in range(thresholds.size()):
		if v < thresholds[i]:
			return i
	return thresholds.size()


static func _point_of_sail(twa_deg: float) -> Array:
	if twa_deg < 32.0:
		return ["In de wind!", Color.html("#ff7b6b")]
	if twa_deg < 70.0:
		return ["Aan de wind", Color.WHITE]
	if twa_deg < 110.0:
		return ["Halve wind", Color.WHITE]
	if twa_deg < 158.0:
		return ["Ruime wind", Color.WHITE]
	return ["Voor de wind", Color.WHITE]


func update_hud(env: EnvState, phys: BoatPhysics, last_out: Dictionary, input_state: Dictionary) -> void:
	var hdg := fposmod(phys.get_compass_heading(), TAU)
	var rel := atan2(sin(env.wind_from - hdg), cos(env.wind_from - hdg))
	var twa := rad_to_deg(absf(rel))
	var from_port := sin(env.wind_from - hdg) < 0.0
	var pos_info := _point_of_sail(twa)

	_lbl_spd.text = "%.1f knopen" % (float(last_out.get("speed", 0.0)) * 1.94384)
	_lbl_pos.text = str(pos_info[0])
	_lbl_pos.add_theme_color_override("font_color", pos_info[1])
	_lbl_tack.text = "wind van %s" % ("bakboord" if from_port else "stuurboord")

	var gust := float(last_out.get("gust", 1.0))
	var ws := env.wind_speed * gust
	_lbl_wind.text = "%d Bft · %.1f m/s%s" % [_bft(ws), ws, " · vlaag!" if gust > 1.15 else ""]

	var vx_now := float(last_out.get("vx", 0.0))
	var drift_str := ("%d°" % int(roundf(absf(rad_to_deg(phys.leeway))))) if vx_now > 0.3 else "—"
	_lbl_heel.text = "helling %d° · drift %s" % [int(roundf(absf(rad_to_deg(phys.phi)))), drift_str]
	_lbl_board.text = "zwaard overtrokken: te weinig vaart, je drijft af" if (phys.board_load > 1.0 and vx_now > 0.3) else ""

	var tip := ""
	if phys.flooded:
		tip = "Dolboord onder water! Vier direct de grootschoot (S)!"
	elif phys.on_land:
		tip = "Aan de grond! Stuur van de kant af." + (" Tip: haal het zwaard op (Z)." if float(input_state.get("board", 1.0)) > 0.5 else "")
	elif absf(phys.phi) > 0.45:
		tip = "Veel helling — vier de schoot (S)!"
	if tip == "" and _flash_until > Time.get_ticks_msec() / 1000.0:
		tip = _flash_text
	_lbl_tip.text = tip
	_tip_panel.visible = tip != ""

	var deg_w := int(roundf(fposmod(rad_to_deg(env.wind_from), 360.0)))
	var dirs := ["N", "NO", "O", "ZO", "Z", "ZW", "W", "NW"]
	_btn_wind_dir.text = "Wind: " + dirs[int(roundf(float(deg_w) / 45.0)) % 8]

	_updating_sliders = true
	_rudder_slider.value = phys.rudder
	_sheet_slider.value = 1.0 - float(input_state.get("sheet", 0.45))
	_jib_slider.value = 1.0 - float(input_state.get("jib_sheet", 0.45))
	_updating_sliders = false

	if _telemetry_panel.visible and not phys.telemetry.is_empty():
		var t: Dictionary = phys.telemetry
		var gz_t: Dictionary = t.get("grootzeil", {})
		var fk_t: Dictionary = t.get("fok", {})
		var sp_str := ("%.2f m (fac %.2f, bak %.0f%%)" % [float(t["spleet_m"]), float(t["spleet_factor"]), float(t["bakken"]) * 100.0]) if bool(t.get("spleet_geldig", false)) else "—"
		_lbl_telemetry.text = (
			"VletSim + 6-DOF Telemetrie\n" +
			"Schijnb. wind: %.1f m/s (%.0f°)\n" % [float(t["schijnbare_wind"]), float(t["schijnbare_wind_hoek"])] +
			"Groot: %.0f Pa · CL %.2f · twist %.0f°\n" % [float(gz_t.get("drukverschil_Pa", 0.0)), float(gz_t.get("CL", 0.0)), float(gz_t.get("twist_graden", 0.0))] +
			"Fok: %.0f Pa · CL %.2f · twist %.0f°\n" % [float(fk_t.get("drukverschil_Pa", 0.0)), float(fk_t.get("CL", 0.0)), float(fk_t.get("twist_graden", 0.0))] +
			"Spleet: %s\n" % sp_str +
			"ITTC: %.0f N · Delft: %.0f N (Fn %.2f)\n" % [float(t["R_wrijving_N"]), float(t["R_golf_N"]), float(t["froude"])] +
			"JONSWAP Hs %.2f m · Faltinsen %.0f N\n" % [float(t["golf_Hs"]), float(t["golf_kracht_x_N"])] +
			"Munk: %.0f Nm · Neerstr: %.1f°\n" % [float(t["munk_moment_Nm"]), float(t["roer_neerstroming_graden"])] +
			"Roer: %.0f N (kick %.0f N)" % [float(t["roer_N"]), float(t["roer_kick_N"])]
		)
