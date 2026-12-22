class_name OverstagWidget
extends PanelContainer
## Compacte widget in ManoeuvreLab (M06) met de volledige 33-varianten 6-DOF overstag-analyse
## + live 1–5 sterren overstag-score (via ArrivalScorer.score_tack).

const COL_BG := Color(0.08, 0.11, 0.19, 0.90)
const COL_BORDER := Color(0.32, 0.42, 0.62, 0.68)
const COL_ACCENT := Color(1.0, 0.68, 0.36)
const COL_GOOD := Color(0.45, 0.92, 0.58)
const COL_INFO := Color(0.66, 0.84, 1.0)
const COL_DIM := Color(0.76, 0.80, 0.90)

var _expanded: bool = true
var _toggle_btn: Button
var _stars_lbl: Label
var _live_lbl: Label
var _body_lbl: Label


func _init() -> void:
	name = "OverstagWidget"
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BG
	sb.border_color = COL_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(280, 0)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	var title := _lbl("OVERSTAG ANALYSE & SCORE", 12, COL_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_toggle_btn = Button.new()
	_toggle_btn.text = "Verberg"
	_toggle_btn.add_theme_font_size_override("font_size", 11)
	_toggle_btn.pressed.connect(_toggle_body)
	head.add_child(_toggle_btn)

	_stars_lbl = _lbl("Score: ☆☆☆☆☆ (—)", 13, Color(1.0, 0.84, 0.25))
	v.add_child(_stars_lbl)

	_live_lbl = _lbl("", 11, COL_INFO)
	_live_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_live_lbl)

	_body_lbl = _lbl(_analysis_text(), 10, COL_DIM)
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(262, 0)
	v.add_child(_body_lbl)


func _toggle_body() -> void:
	_expanded = not _expanded
	_body_lbl.visible = _expanded
	_toggle_btn.text = "Verberg" if _expanded else "Analyse"


static func _analysis_text() -> String:
	return (
		"Roer (oploeven / tijdens bak):\n"
		+ "• 30/40%: 0,57 m/s · lee 6,2° · +14,6 m (traag!)\n"
		+ "• 45–56%: 0,68 m/s · lee 8,3–10° (optimaal!)\n"
		+ "• 100%: 0,62 m/s · lee 12,8° · -1,8 m (remt!)\n"
		+ "Zeilen & bak:\n"
		+ "• Grootzeil druk houden (+0,67 m hoogte)\n"
		+ "• Fok kort bak -18° + mBak 0,22: -44% verlijeren!\n"
		+ "• Lang bak (-35°..-45°): -1,5 tot -2,8 m hoogte\n"
		+ "Gewicht: midden! Voorin -1,4 m · achterin -1,3 m\n"
		+ "5★: min ≥0,66 m/s · lee ≤7,5° · roer ≤75% · midden"
	)


func update_live(stats: Dictionary, show_analysis: bool) -> void:
	_body_lbl.visible = show_analysis and _expanded
	_toggle_btn.visible = show_analysis
	var tacked := bool(stats.get("tack_done", false))
	var min_spd := float(stats.get("min_spd_ms", 0.0))
	var avg_lee := float(stats.get("avg_lee_deg", 0.0))
	var max_rud := float(stats.get("max_rudder", 0.0))
	var max_tx := float(stats.get("max_trim_x", 0.0))
	if tacked:
		var res := ArrivalScorer.score_tack(stats)
		var st := int(res["stars"])
		_stars_lbl.text = "%s (%d/5 · %s)" % [ArrivalScorer.star_text(st), st, str(res["wsa_label"])]
		_stars_lbl.add_theme_color_override("font_color", COL_GOOD if st >= 4 else Color(1.0, 0.84, 0.25))
	else:
		_stars_lbl.text = "Bezig… (wacht op overstag)"
		_stars_lbl.add_theme_color_override("font_color", COL_ACCENT)
	_live_lbl.text = "Min %.2f m/s · lee %.1f° · roer max %.0f%% · trim %.0f%%" % [
		min_spd, avg_lee, max_rud * 100.0, max_tx * 100.0
	]


static func _lbl(t: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l
