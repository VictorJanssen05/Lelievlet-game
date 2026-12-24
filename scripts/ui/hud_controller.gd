class_name HudController
extends CanvasLayer
## Wat je tijdens het varen in beeld ziet: linksboven snelheid en koers ten opzichte van de wind, rechtsboven het
## kaartje, onderin het kompas, en korte tips. Hoeveel er staat kiest de speler (Instellingen > Scherm en hulp).
## Dingen instellen gebeurt niet hier maar in het boordpaneel (Tab, scripts/ui/boordpaneel.gd).

signal slider_rudder_changed(val: float, active: bool)
signal slider_sheet_changed(val: float)
signal slider_jib_changed(val: float)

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
var _rudder_slider: HSlider
var _rudder_label: Label
var _sheet_slider: VSlider
var _jib_slider: VSlider
var _updating_sliders: bool = false

var _lbl_stand: Label                  # wat er afwijkt: zwaard omhoog, fok bak, ...
var _lbl_meer: Label                   # alleen bij "Alles": roer en schoten
var _hud_panel: Control
var _schuiven: Array[Control] = []     # alleen bij sturen met de muis
var _hint: Label
var _hint_t := 0.0                     # hoe lang de lange toetshint nog staat
var _welkom: PanelContainer
var _aan_boord := true
var _les := false
var _druk_aan := false
var _paneel_open := false
## Wat er linksboven onder de snelheid staat: 0 niets, 1 meetgegevens, 2 grafieken.
var meetpaneel := 0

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
	hud_panel.custom_minimum_size = Vector2(170, 0)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_panel = hud_panel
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
	_lbl_stand = _make_label("", 13, Color.html("#ffd23c"))
	_lbl_meer = _make_label("", 12, Color(0.92, 0.95, 0.98))
	for l in [_lbl_spd, _lbl_pos, _lbl_tack, _lbl_wind, _lbl_stand, _lbl_heel, _lbl_meer, _lbl_board]:
		vbox.add_child(l)

	# ---- Meetgegevens (T) of grafieken (G): één tegelijk, op dezelfde plek ----
	_telemetry_panel = _make_glass_panel()
	_telemetry_panel.position = Vector2(12, 190)
	_telemetry_panel.custom_minimum_size = Vector2(300, 0)
	_telemetry_panel.visible = false
	_telemetry_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_telemetry_panel)
	_lbl_telemetry = _make_label("", 11, Color(0.86, 0.96, 1.0))
	_lbl_telemetry.add_theme_constant_override("line_spacing", 0)      # past dan boven de roerschuif
	_telemetry_panel.add_child(_lbl_telemetry)

	_graphs_panel = _make_glass_panel()
	_graphs_panel.position = Vector2(12, 190)
	_graphs_panel.custom_minimum_size = Vector2(390, 192)
	_graphs_panel.visible = false
	_graphs_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_graphs_panel)
	graphs = PhysicsGraphsScript.new()
	graphs.custom_minimum_size = Vector2(370, 172)
	graphs.setup(phys, env)
	_graphs_panel.add_child(graphs)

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
	_heatmap_legend.offset_left = -285
	_heatmap_legend.offset_right = 285
	_heatmap_legend.visible = false
	_heatmap_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_heatmap_legend)
	var leg_row := HBoxContainer.new()
	leg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	leg_row.add_theme_constant_override("separation", 12)
	_heatmap_legend.add_child(leg_row)
	leg_row.add_child(_make_label("■ Bak", 11, Color(0.25, 0.72, 1.0)))
	leg_row.add_child(_make_label("■ Klappert", 11, Color(1.0, 0.95, 0.55)))
	leg_row.add_child(_make_label("■ Trekt goed", 11, Color(0.22, 0.96, 0.48)))
	leg_row.add_child(_make_label("■ Te strak", 11, Color(1.0, 0.25, 0.16)))
	leg_row.add_child(_make_label("■ Drukzeil", 11, Color(0.80, 0.50, 1.0)))

	# ---- Kaartje rechtsboven (klik = groter) ----
	minimap = MinimapView.new()
	minimap.custom_minimum_size = Vector2(148, 148)
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	minimap.offset_left = -160
	minimap.offset_right = -12
	minimap.offset_top = 12
	minimap.offset_bottom = 160
	minimap.setup(env, lake, phys)
	root.add_child(minimap)

	# ---- Bottom-center Compass ----
	compass = CompassView.new()
	compass.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	compass.offset_left = -102
	compass.offset_right = 102
	compass.offset_top = -212
	compass.offset_bottom = -8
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
	var rl := _make_label("ROER", 11, Color(0.9, 0.9, 0.9))
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rudder_label = rl
	rv.add_child(rl)
	_rudder_slider = HSlider.new()
	_rudder_slider.min_value = -1.0
	_rudder_slider.max_value = 1.0
	_rudder_slider.step = 1.0 / 85.0
	_rudder_slider.tooltip_text = "Kies een vaste roerhoek. De stuurtoetsen nemen het weer over."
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

	_schuiven = [rud_panel, sh_panel]
	for s: Slider in [_rudder_slider, _jib_slider, _sheet_slider]:
		s.focus_mode = Control.FOCUS_NONE      # anders pakken ze de stick en de pijltjes af

	# ---- Toetsen in beeld, rechtsonder ----
	_hint = _make_label("", 14, Color(1, 1, 1, 0.85))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -16
	_hint.offset_bottom = -12
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint)
	_hint_t = HINT_KORT
	Voorkeuren.luister(_voorkeuren)


const HINT_KORT := 25.0      # s


## De speler veranderde iets in Instellingen.
func _voorkeuren() -> void:
	var stand := int(Voorkeuren.wil("hud"))
	_hud_panel.visible = _aan_boord
	compass.visible = _aan_boord
	_lbl_tack.visible = stand >= 1
	_lbl_wind.visible = stand >= 1
	_lbl_heel.visible = stand >= 2
	_lbl_meer.visible = stand >= 2
	for c in _schuiven:
		c.visible = _aan_boord and (bool(Voorkeuren.wil("muis_sturen")) or OntwikkelPaneel.staat_aan())
	_schuiven[1].visible = _schuiven[1].visible and not _paneel_open
	_hint.visible = not _paneel_open and not (_aan_boord and OntwikkelPaneel.staat_aan())
	_hint.offset_right = -150.0 if _schuiven[1].visible else -16.0
	_hint.offset_left = _hint.offset_right


## Uitleg bij je allereerste tocht: wat je moet doen en waar je alles vindt. Daarna nooit meer.
func welkom() -> void:
	if Voorkeuren.welkom_gezien():
		return
	_welkom = _make_glass_panel()
	_welkom.set_anchors_preset(Control.PRESET_CENTER_LEFT)      # zeiler en aanwijzingen in het midden vrij
	_welkom.offset_left = 24
	_welkom.grow_vertical = Control.GROW_DIRECTION_BOTH
	_welkom.custom_minimum_size = Vector2(380, 0)
	add_child(_welkom)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_welkom.add_child(vb)
	vb.add_child(InstelRegels.tekst("Welkom op de steiger", 20))
	vb.add_child(InstelRegels.alinea("Loop naar je boot en stap in. Daarna zie je rechtsonder hoe je stuurt.\n\n%s: boordpaneel, voor wind, trim en uitleg tijdens het varen.\nEsc: menu, met alle instellingen en toetsen." % Toetsen.naam("boordpaneel"), 15, InstelRegels.TEKST))
	var b := InstelRegels.knop("Begrepen", true)
	b.pressed.connect(_welkom_weg)
	vb.add_child(b)
	PadController.meld_menu(_welkom, _welkom_weg)


func _welkom_weg() -> void:
	if _welkom != null:
		Voorkeuren.welkom_gezien(true)
		_welkom.queue_free()
		_welkom = null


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


func flash_tip(txt: String, duur := 2.2) -> void:
	_flash_text = txt
	_flash_until = Time.get_ticks_msec() / 1000.0 + duur


## Zeilmeters en kompas alleen tonen als je in de boot zit.
func set_aan_boord(aan: bool) -> void:
	if aan == _aan_boord:
		return
	_aan_boord = aan
	_hint_t = HINT_KORT
	if aan:
		_welkom_weg()
	else:
		zet_meetpaneel(0)
	toon_druk(_druk_aan)
	_voorkeuren()


## Tijdens een WSA-les staat de opdracht bovenin en de besturing linksonder: tips lager, en de toetshint weg.
func zet_les(aan: bool) -> void:
	_les = aan
	_tip_panel.offset_top = 190 if aan else 12


func zet_meetpaneel(wat: int) -> void:
	meetpaneel = wat
	_telemetry_panel.visible = wat == 1
	_graphs_panel.visible = wat == 2


func wissel_meetpaneel(wat: int) -> void:
	zet_meetpaneel(0 if meetpaneel == wat else wat)


## Legenda bij de druk op het zeil.
func toon_druk(aan: bool) -> void:
	_druk_aan = aan
	_heatmap_legend.visible = aan and _aan_boord


## Het boordpaneel staat rechts: daar even niets anders.
func rechts_vrij(aan: bool) -> void:
	_paneel_open = aan
	_voorkeuren()


func _process(dt: float) -> void:
	_hint_t = maxf(_hint_t - dt, 0.0)


func _hint_tekst() -> String:
	var keuze := int(Voorkeuren.wil("hints"))
	if keuze == 0 or _les or Pad.muis_vast:      # tijdens het klussen staan de toetsen al in het klusbalkje
		return ""
	if Pad.actief:
		return ("%s vasthouden  actiewiel\n" % Pad.naam(JOY_BUTTON_LEFT_STICK) if _aan_boord else "") + "%s  menu     %s  alle knoppen" % [Pad.naam(JOY_BUTTON_START), Pad.naam(JOY_BUTTON_BACK)]
	var n := func(id: String) -> String: return Toetsen.naam(id)
	var t := ""
	var net := NetClient.huidig(get_tree())
	if keuze == 2 or _hint_t > 0.0:
		if _aan_boord:
			t = "%s %s  sturen\n%s %s  grootschoot aan / los\n%s %s  fokkenschoot aan / los\n%s  %s\n" % [n.call("roer_bb"), n.call("roer_sb"), n.call("groot_aan"), n.call("groot_vier"), n.call("fok_aan"), n.call("fok_vier"), n.call("instappen"),
				"uitstappen bij de kant" if net == null else "naar de sleepboot Thor"]
			if net != null and net.soort == "race":
				t = t.left(t.rfind("\n", t.length() - 2) + 1)      # race: geen Thor
		else:
			t = "%s %s %s %s  lopen\n%s  rennen     %s  bukken\n%s  in je boot stappen\n" % [n.call("loop_voor"), n.call("loop_links"), n.call("loop_achter"), n.call("loop_rechts"), n.call("rennen"), n.call("bukken"), n.call("instappen")]
	return t + "%s  boordpaneel     Esc  menu" % n.call("boordpaneel")


## Alleen wat afwijkt van normaal varen: dan hoeft er geen knop voor in beeld.
func _stand_tekst(st: Dictionary, bak: bool) -> String:
	var uit: Array[String] = []
	if float(st.get("board", 1.0)) < 0.5:
		uit.append("zwaard omhoog")
	if float(st.get("main_hoist", 1.0)) < 0.5:
		uit.append("grootzeil gestreken")
	elif float(st.get("rif", 0.0)) > 0.1:
		uit.append(MenuCatalog.RIF_NAAM[roundi(float(st["rif"]) * 2.0)])
	if bool(st.get("stormfok", false)):
		uit.append("stormfok")
	if float(st.get("jib_hoist", 1.0)) < 0.5:
		uit.append("fok gestreken")
	elif bak:
		uit.append("fok bak: %s = fok over" % (Pad.naam(JOY_BUTTON_A) if Pad.actief else Toetsen.naam("fok_stand")))
	if bool(st.get("bailing", false)):
		uit.append("hozen")
	return "\n".join(uit)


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
	var rel := atan2(sin(phys.wind_van - hdg), cos(phys.wind_van - hdg))
	var twa := rad_to_deg(absf(rel))
	var from_port := sin(phys.wind_van - hdg) < 0.0
	var pos_info := _point_of_sail(twa)

	var ms := float(last_out.get("speed", 0.0))
	_lbl_spd.text = ("%.1f km/u" % (ms * 3.6) if int(Voorkeuren.wil("snelheid")) == 1 else "%.1f knopen" % (ms * 1.94384)).replace(".", ",")
	_lbl_pos.text = str(pos_info[0])
	_lbl_pos.add_theme_color_override("font_color", pos_info[1])
	_lbl_tack.text = "wind van %s" % ("bakboord" if from_port else "stuurboord")

	var gust := float(last_out.get("gust", 1.0))
	var ws := env.wind_speed * gust
	_lbl_wind.text = ("%d Bft · %.1f m/s%s" % [_bft(ws), ws, " · vlaag!" if gust > 1.15 else ""]).replace(".", ",")

	var vx_now := float(last_out.get("vx", 0.0))
	var drift_str := ("%d°" % int(roundf(absf(rad_to_deg(phys.leeway))))) if vx_now > 0.3 else "—"
	var pitch_d := rad_to_deg(phys.pitch)
	_lbl_heel.text = "helling %d° · trim %+.1f° · drift %s" % [int(roundf(absf(rad_to_deg(phys.phi)))), pitch_d, drift_str]
	_lbl_board.text = "Te weinig vaart: je drijft af" if (phys.board_load > 1.0 and vx_now > 0.3) else ""
	_lbl_board.visible = _lbl_board.text != ""
	_lbl_stand.text = _stand_tekst(input_state, phys.fok_staat_bak(str(input_state.get("jib_mode", "normal"))))
	_lbl_stand.visible = _lbl_stand.text != ""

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
	_tip_panel.visible = tip != ""
	_hint.text = _hint_tekst()
	_hud_panel.reset_size()

	_updating_sliders = true
	_rudder_slider.value = float(input_state.get("touch_rudder_val", 0.0)) if bool(input_state.get("touch_rudder", false)) else phys.rudder
	var helm_deg := rad_to_deg(phys.rudder * phys.rudder_max_angle_rad)
	var alpha_text := "%.0f°" % absf(float(phys.telemetry.get("roer_alpha_deg", 0.0))) if bool(phys.telemetry.get("roer_alpha_defined", false)) else "–"
	_rudder_label.text = "ROER %s %.0f°   ·   α %s" % ["SB" if helm_deg > 0.5 else ("BB" if helm_deg < -0.5 else ""), absf(helm_deg), alpha_text]
	_lbl_meer.text = "roer %.0f°%s · groot %d%% · fok %d%%" % [absf(helm_deg), " sb" if helm_deg > 0.5 else (" bb" if helm_deg < -0.5 else ""), roundi(_sheet_slider.value * 100.0), roundi(_jib_slider.value * 100.0)]
	_sheet_slider.value = 1.0 - float(input_state.get("sheet", 0.45))
	_jib_slider.value = 1.0 - float(input_state.get("jib_sheet", 0.45))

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
			"VLM AIC: %s · fouten %d · pivotratio %s\n" % [aic_text, int(t.get("vlm_aic_failure_count", 0)), String.num_scientific(float(t.get("vlm_aic_pivot_ratio", 0.0)))] +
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
