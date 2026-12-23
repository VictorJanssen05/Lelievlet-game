class_name OverstagWidget
extends PanelContainer
## Compacte widget in ManoeuvreLab (M06) met de 258-runs 6-DOF overstag-kennis uit SailingKnowledge
## (2 / 3 / 4–5 Bft, lij-zitten vs. zwaard-verlijeren, voor/achter trim, windvlagen)
## + live 1–5 sterren overstag-score (via ArrivalScorer.score_tack).

const SK := preload("res://scripts/academy/sailing_knowledge.gd")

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
var _tip_lbl: Label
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
	custom_minimum_size = Vector2(292, 0)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	var title := _lbl("OVERSTAG KENNISBANK (258 RUNS)", 11, COL_ACCENT)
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

	_tip_lbl = _lbl("", 10, COL_GOOD)
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.custom_minimum_size = Vector2(272, 0)
	_tip_lbl.visible = false
	v.add_child(_tip_lbl)

	_body_lbl = _lbl(_analysis_text(), 10, COL_DIM)
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(272, 0)
	v.add_child(_body_lbl)


func _toggle_body() -> void:
	_expanded = not _expanded
	_body_lbl.visible = _expanded
	_toggle_btn.text = "Verberg" if _expanded else "Analyse"


static func _analysis_text() -> String:
	return (
		"Lij zitten vs. zwaard (cos φ) — BEVESTIGD:\n"
		+ "• Vlak (licht loef): +3,70 m / 1,15 m/s · lee 12,0° (4–5 Bft)\n"
		+ "• Sterk lij: -1,27 m hoogte · -0,36 m/s · lee 14,2° (cbSep 0,99)\n"
		+ "Roer per wind (Monte Carlo r = -0,51):\n"
		+ "• 3 Bft: 55–65% · 2 & 4–5 Bft: 65–70% · 100% kost -2,3 m!\n"
		+ "• Aanspringen: roer 0% (4,6° vs 6,5° lee bij bijsturen)\n"
		+ "Voor/achter: 2–3 Bft midden · 4–5 Bft heel licht achterin (-15%)\n"
		+ "Vlagen: nooit middenin draaiende vlaag! Recht? Direct loef.\n"
		+ "5★: min ≥0,66 m/s · lee ≤7,5° · roer ≤75% · vlak · midden"
	)


func update_live(stats: Dictionary, show_analysis: bool) -> void:
	_body_lbl.visible = show_analysis and _expanded
	_toggle_btn.visible = show_analysis
	var tacked := bool(stats.get("tack_done", false))
	var min_spd := float(stats.get("min_spd_ms", 0.0))
	var avg_lee := float(stats.get("avg_lee_deg", 0.0))
	var max_rud := float(stats.get("max_rudder", 0.0))
	var max_tx := float(stats.get("max_trim_x", 0.0))
	var max_heel := float(stats.get("max_heel_deg", 0.0))
	if tacked:
		var res := ArrivalScorer.score_tack(stats)
		var st := int(res["stars"])
		_stars_lbl.text = "%s (%d/5 · %s)" % [ArrivalScorer.star_text(st), st, str(res["wsa_label"])]
		_stars_lbl.add_theme_color_override("font_color", COL_GOOD if st >= 4 else Color(1.0, 0.84, 0.25))
		var tips: Array = res.get("tips", [])
		if not tips.is_empty():
			_tip_lbl.text = "Tip: " + str(tips[0])
			_tip_lbl.visible = true
		else:
			_tip_lbl.visible = false
	else:
		var ws := float(stats.get("wind_ms", 5.0))
		var wb := SK.wind_bucket(ws)
		var wtxt := "2 Bft (roer 65–70%)" if wb == "2_bft" else ("4–5 Bft (licht achterin, roer 65–70%)" if wb == "4_5_bft" else "3 Bft (roer 55–65%, midden)")
		_stars_lbl.text = "Bezig… · " + wtxt
		_stars_lbl.add_theme_color_override("font_color", COL_ACCENT)
		_tip_lbl.visible = false
	_live_lbl.text = "Min %.2f m/s · lee %.1f° · hel %.0f° · roer %.0f%% · trim %.0f%%" % [
		min_spd, avg_lee, max_heel, max_rud * 100.0, max_tx * 100.0
	]


static func _lbl(t: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l
