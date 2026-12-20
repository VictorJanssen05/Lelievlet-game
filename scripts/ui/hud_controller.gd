class_name HudController
extends CanvasLayer
## Full Dutch sailing HUD, buttons, rudder/sheet/jib sliders, CompassView, MinimapView,
## Intro & Help dialogs, toggleable VLM+FSI+3D-Hydro Telemetry (T), 3D Pressure Heatmap (P),
## and interactive Trim & Bemanning panel (B: crew fore/aft, auto/manual hiking, piekeval, outhaul, jib lead).

signal wind_minus_pressed
signal wind_plus_pressed
signal wind_dir_pressed
signal cam_pressed
signal board_pressed
signal jib_pressed
signal sound_pressed
signal reset_pressed
signal start_pressed
signal heatmap_pressed
signal streamlines_pressed
signal bail_pressed
signal slider_rudder_changed(val: float, active: bool)
signal slider_sheet_changed(val: float)
signal slider_jib_changed(val: float)
signal trim_changed(key: String, val: Variant)
## Parkoertjes (WP-3.1): knoppen "Parkoertjes" en "Parkoers maken" (editor).
signal courses_pressed
signal course_editor_pressed

const PhysicsGraphsScript := preload("res://scripts/ui/physics_graphs.gd")

var compass: CompassView
var minimap: MinimapView
var graphs: Control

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
var _graphs_panel: PanelContainer
var _heatmap_legend: PanelContainer
var _trim_panel: PanelContainer

var _btn_wind_dir: Button
var _btn_cam: Button
var _btn_board: Button
var _btn_jib: Button
var _btn_sound: Button
var _btn_heatmap: Button
var _btn_streamlines: Button
var _btn_bail: Button

var _rudder_slider: HSlider
var _rudder_label: Label
var _sheet_slider: VSlider
var _jib_slider: VSlider
var _sl_crew_x: HSlider
var _sl_crew_z: HSlider
var _sl_crew_n: HSlider
var _chk_auto_hike: CheckBox
var _sl_piekeval: HSlider
var _sl_outhaul: HSlider
var _sl_jib_lead: HSlider
var _lbl_crew_x: Label
var _lbl_crew_z: Label
var _lbl_crew_n: Label
var _lbl_piekeval: Label
var _lbl_outhaul: Label
var _lbl_jib_lead: Label
var _updating_sliders: bool = false

var _intro_overlay: ColorRect
var _help_overlay: ColorRect
## Knop voor de 3D-uitlegpijlen (WP-1.3); ExplainOverlays koppelt en benoemt hem zelf.
var btn_explain: Button
var _parkoersrij: Control
var _muisknoppen: Array = []      # niet in beeld met de controller: daar zit dit in het boordmenu
var _boot_delen: Array[Control] = []   # alleen zichtbaar als je in de boot zit
var _aan_boord := true
var _hulp_wal: ColorRect                # uitleg voor als je loopt
var _druk_aan := false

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
	hud_panel.custom_minimum_size = Vector2(205, 0)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	hud_panel.add_child(vbox)

	_lbl_spd = _make_label("0.0 knopen", 24, Color.WHITE)
	_lbl_pos = _make_label("Halve wind", 15, Color.WHITE)
	_lbl_tack = _make_label("wind van bakboord", 12, Color(0.92, 0.95, 0.98))
	_lbl_wind = _make_label("4 Bft · 6.2 m/s", 12, Color(0.92, 0.95, 0.98))
	_lbl_heel = _make_label("helling 0° · trim 0° · drift —", 12, Color(0.92, 0.95, 0.98))
	_lbl_board = _make_label("", 12, Color.html("#ffb3a8"))
	_lbl_board.autowrap_mode = TextServer.AUTOWRAP_WORD
	for l in [_lbl_spd, _lbl_pos, _lbl_tack, _lbl_wind, _lbl_heel, _lbl_board]:
		vbox.add_child(l)

	# ---- Toggleable VLM + FSI + 3D Hydro Telemetry Panel (key T) ----
	_telemetry_panel = _make_glass_panel()
	_telemetry_panel.position = Vector2(12, 162)
	_telemetry_panel.custom_minimum_size = Vector2(300, 0)
	_telemetry_panel.visible = false
	_telemetry_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_telemetry_panel)
	_lbl_telemetry = _make_label("", 11, Color(0.86, 0.96, 1.0))
	_telemetry_panel.add_child(_lbl_telemetry)

	# ---- Toggleable Live Scientific Graphs Panel (key G: Polar + Δp(u) + GZ Stability!) ----
	_graphs_panel = _make_glass_panel()
	_graphs_panel.position = Vector2(12, 434)
	_graphs_panel.custom_minimum_size = Vector2(390, 192)
	_graphs_panel.visible = false
	_graphs_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_graphs_panel)
	graphs = PhysicsGraphsScript.new()
	graphs.custom_minimum_size = Vector2(370, 172)
	graphs.setup(phys, env)
	_graphs_panel.add_child(graphs)

	# ---- Collapsible Trim & Bemanning Panel (key B — anchored cleanly bottom-right left of sheet sliders, zero overlap!) ----
	_trim_panel = _make_glass_panel()
	_trim_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_trim_panel.offset_right = -146
	_trim_panel.offset_left = -396
	_trim_panel.offset_bottom = -14
	_trim_panel.offset_top = -318
	_trim_panel.visible = false
	root.add_child(_trim_panel)

	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 3)
	_trim_panel.add_child(tvb)
	tvb.add_child(_make_label("TRIM & BEMANNING (B)", 12, Color.html("#ffd23c")))

	_lbl_crew_n = _make_label("Bemanning: 2 scouts (900 kg)", 11, Color.WHITE)
	tvb.add_child(_lbl_crew_n)
	_sl_crew_n = _make_hslider(2.0, 4.0, 2.0)
	_sl_crew_n.step = 1.0
	_sl_crew_n.value_changed.connect(func(v: float):
		if not _updating_sliders:
			trim_changed.emit("crew_count", int(roundf(v)))
	)
	tvb.add_child(_sl_crew_n)

	_lbl_crew_x = _make_label("Bemanning voor/achter: 0% (midden)", 11, Color.WHITE)
	tvb.add_child(_lbl_crew_x)
	_sl_crew_x = _make_hslider(-1.0, 1.0, 0.0)
	_sl_crew_x.value_changed.connect(func(v: float):
		if not _updating_sliders:
			trim_changed.emit("crew_trim_x", v)
	)
	tvb.add_child(_sl_crew_x)

	_chk_auto_hike = CheckBox.new()
	_chk_auto_hike.text = "Auto-uitzitten (U)"
	_chk_auto_hike.button_pressed = true
	_chk_auto_hike.focus_mode = Control.FOCUS_NONE
	_chk_auto_hike.add_theme_font_size_override("font_size", 11)
	_chk_auto_hike.toggled.connect(func(on: bool):
		if not _updating_sliders:
			trim_changed.emit("auto_hike", on)
	)
	tvb.add_child(_chk_auto_hike)

	_lbl_crew_z = _make_label("Uitzitten BB / SB: auto", 11, Color.WHITE)
	tvb.add_child(_lbl_crew_z)
	_sl_crew_z = _make_hslider(-1.0, 1.0, 0.0)
	_sl_crew_z.value_changed.connect(func(v: float):
		if not _updating_sliders:
			trim_changed.emit("auto_hike", false)
			trim_changed.emit("crew_hike_z", v)
	)
	tvb.add_child(_sl_crew_z)

	_lbl_piekeval = _make_label("Piekeval (twist): 55%", 11, Color.WHITE)
	tvb.add_child(_lbl_piekeval)
	_sl_piekeval = _make_hslider(0.0, 1.0, 0.55)
	_sl_piekeval.value_changed.connect(func(v: float):
		if not _updating_sliders:
			trim_changed.emit("piekeval", v)
	)
	tvb.add_child(_sl_piekeval)

	_lbl_outhaul = _make_label("Onderlijk (bolling): 50%", 11, Color.WHITE)
	tvb.add_child(_lbl_outhaul)
	_sl_outhaul = _make_hslider(0.0, 1.0, 0.50)
	_sl_outhaul.value_changed.connect(func(v: float):
		if not _updating_sliders:
			trim_changed.emit("outhaul", v)
	)
	tvb.add_child(_sl_outhaul)

	_lbl_jib_lead = _make_label("Fok-leioog (spleet): 45%", 11, Color.WHITE)
	tvb.add_child(_lbl_jib_lead)
	_sl_jib_lead = _make_hslider(0.0, 1.0, 0.45)
	_sl_jib_lead.value_changed.connect(func(v: float):
		if not _updating_sliders:
			trim_changed.emit("jib_lead", v)
	)
	tvb.add_child(_sl_jib_lead)

	# ---- Top-center Tip Banner ----
	_tip_panel = _make_glass_panel()
	_tip_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tip_panel.offset_top = 12
	_tip_panel.offset_left = -220
	_tip_panel.offset_right = 220
	_tip_panel.visible = false
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tip_panel)
	_lbl_tip = _make_label("", 14, Color.WHITE)
	_lbl_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_panel.add_child(_lbl_tip)

	# ---- Heatmap Color Legend (visible when 3D Pressure Heatmap is active) ----
	_heatmap_legend = _make_glass_panel()
	_heatmap_legend.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_heatmap_legend.offset_top = 56
	_heatmap_legend.offset_left = -235
	_heatmap_legend.offset_right = 235
	_heatmap_legend.visible = false
	_heatmap_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_heatmap_legend)
	var leg_row := HBoxContainer.new()
	leg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	leg_row.add_theme_constant_override("separation", 12)
	_heatmap_legend.add_child(leg_row)
	leg_row.add_child(_make_label("■ Bakken (Δp<0)", 11, Color(0.25, 0.72, 1.0)))
	leg_row.add_child(_make_label("■ Klapperen (Δp≈0)", 11, Color(1.0, 0.95, 0.55)))
	leg_row.add_child(_make_label("■ Lift (optimaal)", 11, Color(0.22, 0.96, 0.48)))
	leg_row.add_child(_make_label("■ Overtrek", 11, Color(1.0, 0.25, 0.16)))

	# ---- Top-right Minimap + Controls ----
	var tr_box := VBoxContainer.new()
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.offset_left = -232
	tr_box.offset_right = -12
	tr_box.offset_top = 12
	tr_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	tr_box.add_theme_constant_override("separation", 5)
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

	var r_phys := HBoxContainer.new()
	r_phys.alignment = BoxContainer.ALIGNMENT_END
	_btn_heatmap = _make_btn("Druk (P)")
	_btn_heatmap.pressed.connect(func(): heatmap_pressed.emit())
	_btn_streamlines = _make_btn("Stroom (O)")
	_btn_streamlines.pressed.connect(func(): streamlines_pressed.emit())
	r_phys.add_child(_btn_heatmap)
	r_phys.add_child(_btn_streamlines)
	tr_box.add_child(r_phys)

	var r_phys2 := HBoxContainer.new()
	r_phys2.alignment = BoxContainer.ALIGNMENT_END
	var b_trim := _make_btn("Trim (B)")
	b_trim.pressed.connect(toggle_trim_panel)
	_btn_bail = _make_btn("Hozen (L)")
	_btn_bail.pressed.connect(func(): bail_pressed.emit())
	btn_explain = _make_btn("Pijlen (X)")
	r_phys2.add_child(btn_explain)
	r_phys2.add_child(b_trim)
	r_phys2.add_child(_btn_bail)
	tr_box.add_child(r_phys2)

	var r_course := HBoxContainer.new()
	_parkoersrij = r_course
	r_course.alignment = BoxContainer.ALIGNMENT_END
	var b_courses := _make_btn("Parkoertjes (Y)")
	b_courses.pressed.connect(func(): courses_pressed.emit())
	var b_editor := _make_btn("Parkoers maken (F4)")
	b_editor.pressed.connect(func(): course_editor_pressed.emit())
	r_course.add_child(b_courses)
	r_course.add_child(b_editor)
	tr_box.add_child(r_course)
	_muisknoppen = [r_phys, r_phys2, r_course]

	var r2 := HBoxContainer.new()
	r2.alignment = BoxContainer.ALIGNMENT_END
	_btn_sound = _make_btn("Geluid")
	_btn_sound.pressed.connect(func(): sound_pressed.emit())
	var b_rst := _make_btn("Reset")
	b_rst.pressed.connect(func(): reset_pressed.emit())
	var b_gr := _make_btn("Grafiek")
	b_gr.pressed.connect(toggle_graphs)
	var b_tel := _make_btn("Data")
	b_tel.pressed.connect(toggle_telemetry)
	var b_hlp := _make_btn("?")
	b_hlp.pressed.connect(toggle_help)
	for b in [_btn_sound, b_rst, b_gr, b_tel, b_hlp]:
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
	_rudder_label = rl
	rv.add_child(rl)
	_rudder_slider = HSlider.new()
	_rudder_slider.min_value = -1.0
	_rudder_slider.max_value = 1.0
	_rudder_slider.step = 1.0 / 85.0
	_rudder_slider.tooltip_text = "Kies een vaste roerhoek. A/D neemt over, 0 zet het roer midscheeps."
	_rudder_slider.value = 0.0
	_rudder_slider.value_changed.connect(func(val: float):
		if not _updating_sliders:
			slider_rudder_changed.emit(val, true)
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
	_jib_slider.min_value = 0.0; _jib_slider.max_value = 1.0; _jib_slider.step = 0.01; _jib_slider.value = 0.55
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
	_sheet_slider.min_value = 0.0; _sheet_slider.max_value = 1.0; _sheet_slider.step = 0.01; _sheet_slider.value = 0.55
	_sheet_slider.custom_minimum_size = Vector2(36, 140)
	_sheet_slider.value_changed.connect(func(val: float):
		if not _updating_sliders:
			slider_sheet_changed.emit(1.0 - val)
	)
	main_col.add_child(_sheet_slider)
	sh_row.add_child(main_col)

	for c: Control in [hud_panel, _btn_board, _btn_jib, r_phys, r_phys2, b_gr, b_tel, compass, rud_panel, sh_panel]:
		_boot_delen.append(c)

	# ---- Intro Overlay ----
	_intro_overlay = _build_modal(
		"Lelievlet · 3D VLM + FSI Zeilsimulator",
		"Je ligt bij Maasgroep 18 aan de Kralingse Plas met een volledig natuurkundig 3D-zeilmodel:\n" +
		"• 3D Vortex Lattice Method (VLM) + vervormbare FSI doek-mesh: echte lokale druk per paneel, echte Gentry-spleetwerking, dubbele wolletjes & voorlijk dat los van het achterlijk kan bakken/klapperen.\n" +
		"• 3D waterlijn-geclipte romp-hydrostatica: verschuif de bemanning naar voren ('blok in het water') of achteren ('spiegel sleept'), plus vollopen & vrij-vloeistofoppervlak.\n\n" +
		"De zeilknoppen zie je zodra je in de boot zit. Druk op H voor alle toetsen. Met een controller: View / Share voor de knoppen, Menu / Options voor alle opties.",
		"Uitvaren",
		func():
			_intro_overlay.visible = false
			start_pressed.emit()
	)
	root.add_child(_intro_overlay)

	# ---- Help Overlay ----
	_help_overlay = _build_modal(
		"Bediening & Geavanceerde Zeilfysica",
		"Basis:\n" +
		"• A/D (←/→): roer · schuif houdt hoek vast · 0: midscheeps · W/S (↑/↓): grootschoot · Q/E: fokkenschoot\n" +
		"• F: fok normaal/bak/los · Z: midzwaard op/neer · L: water hozen\n" +
		"• 7: grootzeil strijken/hijsen · 8: fok strijken/hijsen (bv. aanleggen aan lager wal)\n" +
		"• +/−: windkracht · V: windrichting · C: camera (Volgen / Vrij / Aan boord / Tactiekbord) · R: reset\n" +
		"• X: 3D-uitlegpijlen · K: 3D CE/CLR/CG-controlepunten (zeilpunt, lateraal punt, zwaartepunt) · F1–F6: wind/krachten/drift\n" +
		"• Y: parkoertjes (poortjes & boeien op tijd, 1–3 sterren) · Esc: parkoers stoppen · F4 of knop \"Parkoers maken\": parkoers-editor\n\n" +
		"Zeiltrim, Bemanning & 3D Windtunnel-visualisatie:\n" +
		"• P: 3D Drukkaart + drukpijlen + CG/CB stabiliteitspunten (blauw=bakken, geel=klapperen, groen=lift, rood=overtrek)\n" +
		"• O: 3D Biot-Savart Luchtstroomlijnen (zichtbare Gentry-spleetwerking rond fok & grootzeil!)\n" +
		"• B: Trim & Bemanning paneel · T: live VLM + koorde-drukprofiel + 3D-romp telemetrie\n" +
		"• I / J: bemanning naar voren / achteren schuiven (test voorover-trim vs. spiegel-slepen!)\n" +
		"• U: auto-uitzitten aan/uit · N / M: handmatig uitzitten bakboord / stuurboord\n" +
		"• 1 / 2: Piekeval (gaffel-twist) · 3 / 4: Onderlijk (bolling) · 5 / 6: Fok-leioog (spleet)",
		"Verder zeilen",
		func(): _help_overlay.visible = false
	)
	_help_overlay.visible = false
	root.add_child(_help_overlay)
	PadController.meld_menu(_intro_overlay)
	PadController.meld_menu(_help_overlay, toggle_help)
	_hulp_wal = _build_modal(
		"Aan wal",
		"• W/A/S/D of pijltjes: lopen · Shift: rennen · Spatie: springen\n" +
		"• Enter: in je boot stappen als je ernaast staat\n" +
		"• E: deur openen of iets gebruiken (je ziet dan een aanwijzing in beeld)\n" +
		"• R: terug naar de steiger · C: camera · muis: rondkijken, scrollen = afstand\n" +
		"• +/−: windkracht · V: windrichting\n" +
		"• Y: parkoertjes · F4: parkoers maken · Esc: hoofdmenu\n\n" +
		"De toetsen van de zeilboot staan hier zodra je in de boot zit.",
		"Verder",
		func(): _hulp_wal.visible = false
	)
	_hulp_wal.visible = false
	root.add_child(_hulp_wal)
	PadController.meld_menu(_hulp_wal, toggle_help)
	for s: Slider in [_rudder_slider, _jib_slider, _sheet_slider]:
		s.focus_mode = Control.FOCUS_NONE      # anders pakken ze de stick en de pijltjes af


func _make_hslider(mn: float, mx: float, val: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = 0.01
	s.value = val
	s.focus_mode = Control.FOCUS_NONE
	return s


func _make_glass_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.055, 0.10, 0.72)
	sb.border_color = Color(1.0, 0.86, 0.68, 0.24)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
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
	sb.bg_color = Color(0.04, 0.065, 0.12, 0.76)
	sb.border_color = Color(1.0, 0.84, 0.62, 0.26)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(5)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.10, 0.15, 0.24, 0.86)
	sb_h.border_color = Color(1.0, 0.78, 0.42, 0.65)
	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = Color(0.18, 0.10, 0.12, 0.90)
	sb_p.border_color = Color(1.0, 0.72, 0.30, 0.85)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_p)
	return b


func _build_modal(title: String, body: String, btn_txt: String, on_click: Callable) -> ColorRect:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.09, 0.14, 0.62)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)

	var card := _make_glass_panel()
	card.custom_minimum_size = Vector2(510, 0)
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
	_flash_until = Time.get_ticks_msec() / 1000.0 + 2.2


func toggle_help() -> void:
	var h := _help_overlay if _aan_boord else _hulp_wal
	h.visible = not h.visible


func hulp_open() -> bool:
	return _help_overlay.visible or _hulp_wal.visible


## Zeilknoppen, meters en schuiven alleen tonen als je in de boot zit.
## Bij samen zeilen zijn er geen parkoertjes: knoppen weg.
func zonder_parkoersen() -> void:
	_muisknoppen.erase(_parkoersrij)
	_parkoersrij.visible = false


func set_aan_boord(aan: bool) -> void:
	if aan == _aan_boord:
		return
	_aan_boord = aan
	for c in _boot_delen:
		c.visible = aan
	_heatmap_legend.visible = aan and _druk_aan
	_help_overlay.visible = false
	_hulp_wal.visible = false
	if not aan:
		for c: Control in [_telemetry_panel, _graphs_panel, _trim_panel]:
			c.visible = false


func toggle_telemetry() -> void:
	_telemetry_panel.visible = not _telemetry_panel.visible


func toggle_graphs() -> void:
	_graphs_panel.visible = not _graphs_panel.visible


func toggle_trim_panel() -> void:
	_trim_panel.visible = not _trim_panel.visible


func set_button_states(cam_name: String, board_down: bool, jib_mode: String, sound_on: bool, heatmap_on: bool = false, streamlines_on: bool = false, bailing_on: bool = false) -> void:
	_btn_cam.text = "Camera: " + cam_name
	_btn_board.text = "Zwaard: Neer" if board_down else "Zwaard: Op"
	var j_names := {"normal": "Fok: Normaal", "bak": "Fok: Bak", "los": "Fok: Los"}
	_btn_jib.text = j_names.get(jib_mode, "Fok: Normaal")
	_btn_sound.text = "Geluid" if sound_on else "Stil"
	_btn_heatmap.text = "Druk: AAN" if heatmap_on else "Druk (P)"
	_btn_streamlines.text = "Stroom: AAN" if streamlines_on else "Stroom (O)"
	_btn_bail.text = "Hozen: AAN" if bailing_on else "Hozen (L)"
	_druk_aan = heatmap_on
	_heatmap_legend.visible = heatmap_on and _aan_boord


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
	var pitch_d := rad_to_deg(phys.pitch)
	_lbl_heel.text = "helling %d° · trim %+.1f° · drift %s" % [int(roundf(absf(rad_to_deg(phys.phi)))), pitch_d, drift_str]
	_lbl_board.text = "zwaard overtrokken: te weinig vaart, je drijft af" if (phys.board_load > 1.0 and vx_now > 0.3) else ""

	var tip := ""
	var water_kg := float(phys.telemetry.get("water_in_boat_kg", 0.0))
	if not _aan_boord:
		pass   # zeiltips alleen in de boot
	elif phys.flooded:
		tip = "Water in de boot (%.0f kg)! Vier de schoot (S) en hoos met L!" % water_kg
	elif phys.boom_in_water:
		tip = "Giek sleept door het water! Haal de grootschoot iets aan (W) of zit uit!"
	elif phys.on_land:
		tip = "Aan de grond! Stuur van de kant af." + (" Tip: haal het zwaard op (Z)." if float(input_state.get("board", 1.0)) > 0.5 else "")
	elif absf(phys.phi) > 0.45:
		tip = "Veel helling — vier de schoot (S) of zit uit!"
	elif pitch_d < -1.8:
		tip = "Boeg te diep ('blok')! Schuif bemanning naar achteren (J)."
	elif pitch_d > 2.0:
		tip = "Spiegel sleept! Schuif bemanning iets naar voren (I)."
	if tip == "" and _flash_until > Time.get_ticks_msec() / 1000.0:
		tip = _flash_text
	_lbl_tip.text = Pad.tekst(tip)
	for r: Control in _muisknoppen:
		r.modulate.a = 0.0 if Pad.actief else 1.0
	_tip_panel.visible = tip != ""

	var deg_w := int(roundf(fposmod(rad_to_deg(env.wind_from), 360.0)))
	var dirs := ["N", "NO", "O", "ZO", "Z", "ZW", "W", "NW"]
	_btn_wind_dir.text = "Wind: " + dirs[int(roundf(float(deg_w) / 45.0)) % 8]

	_updating_sliders = true
	_rudder_slider.value = float(input_state.get("touch_rudder_val", 0.0)) if bool(input_state.get("touch_rudder", false)) else phys.rudder
	var helm_deg := rad_to_deg(phys.rudder * phys.rudder_max_angle_rad)
	var alpha_text := "%.0f°" % absf(float(phys.telemetry.get("roer_alpha_deg", 0.0))) if bool(phys.telemetry.get("roer_alpha_defined", false)) else "–"
	_rudder_label.text = "ROER %s %.0f°   ·   α %s" % ["SB" if helm_deg > 0.5 else ("BB" if helm_deg < -0.5 else ""), absf(helm_deg), alpha_text]
	_sheet_slider.value = 1.0 - float(input_state.get("sheet", 0.45))
	_jib_slider.value = 1.0 - float(input_state.get("jib_sheet", 0.45))

	var cx := float(input_state.get("crew_trim_x", 0.0))
	var cz := float(input_state.get("crew_hike_z", 0.0))
	var cn := int(input_state.get("crew_count", 2))
	var ah := bool(input_state.get("auto_hike", true))
	var pk := float(input_state.get("piekeval", 0.55))
	var oh := float(input_state.get("outhaul", 0.50))
	var jl := float(input_state.get("jib_lead", 0.45))
	_sl_crew_n.value = float(cn)
	_sl_crew_x.value = cx
	_chk_auto_hike.button_pressed = ah
	_sl_crew_z.value = cz
	_sl_piekeval.value = pk
	_sl_outhaul.value = oh
	_sl_jib_lead.value = jl
	_lbl_crew_n.text = "Bemanning: %d scouts (%.0f kg)" % [cn, phys.mass]
	var cx_txt := "voorin" if cx > 0.25 else ("achterin" if cx < -0.25 else "midden")
	_lbl_crew_x.text = "Bemanning voor/achter: %+.0f%% (%s)" % [cx * 100.0, cx_txt]
	_lbl_crew_z.text = "Uitzitten BB / SB: %s" % ("auto" if ah else ("%+.0f%% (%s)" % [cz * 100.0, "SB" if cz > 0.05 else ("BB" if cz < -0.05 else "mid")]))
	_lbl_piekeval.text = "Piekeval (twist): %.0f%%" % (pk * 100.0)
	_lbl_outhaul.text = "Onderlijk (bolling): %.0f%%" % (oh * 100.0)
	_lbl_jib_lead.text = "Fok-leioog (spleet): %.0f%% (%s)" % [jl * 100.0, "voor" if jl < 0.35 else ("achter" if jl > 0.65 else "mid")]
	_updating_sliders = false

	if _graphs_panel.visible:
		graphs.queue_redraw()

	if _telemetry_panel.visible and not phys.telemetry.is_empty():
		var t: Dictionary = phys.telemetry
		var c_dp: PackedFloat32Array = t.get("vlm_main_chord_dp", PackedFloat32Array())
		var chord_str := ""
		for i_c in range(c_dp.size()):
			chord_str += ("%+.0f" % c_dp[i_c]) + (" | " if i_c < c_dp.size() - 1 else "")
		var ce_text := "%.2f m" % float(t.get("ce_x_m", phys.ce))
		var clr_text := "%.2f m" % float(t.get("clr_x_m", phys.clr))
		var lead_text := "n.v.t."
		if not bool(t.get("ce_resultant_defined", false)):
			ce_text = "~" + ce_text
		if not bool(t.get("clr_resultant_defined", false)):
			clr_text = "~" + clr_text
		if bool(t.get("ce_resultant_defined", false)) and bool(t.get("clr_resultant_defined", false)):
			lead_text = "%+.2f m · dwars %+.2f m (SB+)" % [float(t.get("ce_clr_lead_m", 0.0)), float(t.get("ce_clr_cross_m", 0.0))]
		var aic_text := "OK"
		if not bool(t.get("vlm_aic_valid", true)):
			aic_text = "MISLUKT: " + str(t.get("vlm_aic_failure_reason", "onbekende matrixfout"))
		var icr_text := "ver weg (r ≈ 0)"
		if bool(t.get("icr_defined", false)):
			icr_text = "x %+.2f m · bakboord %+.2f m · R %.2f m" % [float(t.get("icr_x_m", 0.0)), float(t.get("icr_y_port_m", 0.0)), float(t.get("turn_radius_m", 0.0))]
		_lbl_telemetry.text = (
			"3D VLM + Kirchhoff + Romp Telemetrie\n" +
			"Schijnb. wind: %.1f m/s (%.0f° · drift ΔAWA %+.1f°)\n" % [float(t["schijnbare_wind"]), float(t["schijnbare_wind_hoek"]), float(t.get("awa_leeway_shift_deg", 0.0))] +
			"Groot Δp (V→A): [ %s ] Pa (f_sep %.0f%%)\n" % [chord_str, float(t.get("vlm_main_f_sep", 1.0)) * 100.0] +
			"VLM AIC: %s · fouten %d · pivotratio %.2e\n" % [aic_text, int(t.get("vlm_aic_failure_count", 0)), float(t.get("vlm_aic_pivot_ratio", 0.0))] +
			"Klapper: voor %.0f%% · achter %.0f%% · verkeerd %.0f%%\n" % [float(t["vlm_main_luff_front"]) * 100.0, float(t["vlm_main_luff_back"]) * 100.0, float(t.get("vlm_main_wrong_side_frac", 0.0)) * 100.0] +
			"Gentry Spleet: fok %+.1f° · groot %+.1f° (mastbel %.0f%%)\n" % [float(t["vlm_slot_upwash_jib_deg"]), -float(t["vlm_slot_downwash_main_deg"]), float(t.get("vlm_mast_bubble", 0.06)) * 100.0] +
			"Stuwkracht: groot %.0f N · fok %.0f N · VMG %+.1f kn\n" % [float(t["main_drive_N"]), float(t["jib_drive_N"]), float(t.get("vmg_kn", 0.0))] +
			"CE %s · CLR %s · lead %s\n" % [ce_text, clr_text, lead_text] +
			"Zwaard %.0f N · roer %.0f N · laterale romp/zwaard %.0f N\n" % [float(t.get("zwaard_lateral_force_N", phys.board_side_force)), float(t.get("roer_lateral_force_N", phys.rudder_side_force)), float(t.get("water_lateral_force_N", phys.lat_force))] +
			"Water zwaard %.2f m/s · α %.1f° · q %.0f Pa\n" % [float(t.get("zwaard_inflow_speed_ms", 0.0)), float(t.get("zwaard_alpha_deg", 0.0)), float(t.get("zwaard_dynamic_pressure_Pa", 0.0))] +
			"Zeilgier · groot %+.0f · fok %+.0f Nm · oploeven %+.1f°/s\n" % [float(t.get("main_yaw_Nm", 0.0)), float(t.get("jib_yaw_Nm", 0.0)), float(t.get("luff_rate_deg_s", 0.0))] +
			"Waarvan zijkracht %+.0f · voortstuwing %+.0f Nm\n" % [float(t.get("zeil_zij_gier_Nm", 0.0)), float(t.get("heel_drive_yaw_Nm", 0.0))] +
			"Gier (+ BB) · zeil %+.0f · romp/zwaard %+.0f · roer %+.0f Nm\n" % [float(t.get("zeilen_gier_Nm", 0.0)), float(t.get("romp_zwaard_gier_Nm", 0.0)), float(t.get("roer_gier_Nm", 0.0))] +
			"Romp extra · asymmetrie %+.0f · weerstand %+.0f Nm\n" % [float(t.get("hull_asym_yaw_Nm", 0.0)), float(t.get("hull_drag_yaw_Nm", 0.0))] +
			"Water roer %.2f m/s · α %.1f° · q %.0f Pa\n" % [float(t.get("roer_inflow_speed_ms", 0.0)), float(t.get("roer_alpha_deg", 0.0)), float(t.get("roer_dynamic_pressure_Pa", 0.0))] +
			"ΣF: vooruit %+.0f N · bakboord %+.0f N | ΣM: helling %+.0f · gieren %+.0f Nm\n" % [float(t.get("sum_force_surge_N", 0.0)), float(t.get("sum_force_sway_N", 0.0)), float(t.get("sum_moment_roll_Nm", 0.0)), float(t.get("sum_moment_yaw_Nm", 0.0))] +
			"Draaicentrum t.o.v. CG: %s\n" % icr_text +
			"Gieren: %.1f°/s · versnelling %.1f°/s²\n" % [rad_to_deg(float(t.get("yaw_rate_rad_s", 0.0))), rad_to_deg(float(t.get("yaw_acceleration_rad_s2", 0.0)))] +
			"Schoot: groot %.0f N · fok %.0f N · twist %.0f°\n" % [float(t.get("main_sheet_tension_N", 0.0)), float(t.get("jib_sheet_tension_N", 0.0)), float(t["gaff_twist_deg"])] +
			"Stabiliteit: GM_T %.2f m (FSC %.2f m) · GZ %.2f m\n" % [float(t.get("gm_t_fluid_m", 0.5)), float(t.get("fsc_m", 0.0)), float(t.get("gz_m", 0.0))] +
			"Romp: S_nat %.2f m² · Lwl %.2f m · T_e %.2f m · trim %+.1f°\n" % [float(t["S_nat_live"]), float(t["Lwl_live"]), float(t.get("effective_draft_m", 0.7)), float(t["pitch_deg"])] +
			"CG_x %+.2f m · CB_x %+.2f m · water %.0f kg · vent %.0f%%\n" % [float(t["cg_x"]), float(t["cb_x"]), float(t.get("water_in_boat_kg", 0.0)), float(t.get("roer_ventilatie", 0.0)) * 100.0] +
			"ITTC %.0f N · Delft %.0f N · Ind %.0f N · Fn %.2f\n" % [float(t["R_wrijving_N"]), float(t["R_golf_N"]), float(t.get("R_induced_N", 0.0)), float(t["froude"])] +
			"Boeg-blok %.0f N · Spiegel %.0f N · Golf %.0f N · orb %+.2f\n" % [float(t["R_bow_N"]), float(t["R_transom_N"]), float(t["golf_kracht_x_N"]), float(t.get("orb_surge_ms", 0.0))]
		)
