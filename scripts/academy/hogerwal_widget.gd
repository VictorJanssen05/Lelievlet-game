class_name HogerwalWidget
extends PanelContainer
## Compacte widget in ManoeuvreLab (M11) met de 114-runs 6-DOF hogerwal-kennis uit SailingKnowledge:
##   - Post-overstag verlijeren (COMBO 0,45 m / WSA 4 vs basis 1,77 m / WSA 3 vs lang bak 4,19 m / WSA 2)
##   - Gewicht vlak/loef (0,02 m!) vs lij (-1,22 m) & voorin (-1,93 m) + remprofiel per wind
##   - Eindcurve & schijnbare wind (AWA) + +45% zijvlaagveiligheid
##   - WSA 1–4 mikpuntgrenzen midden op de steiger + live telemetrie.

const SK := preload("res://scripts/academy/sailing_knowledge.gd")

const COL_BG := Color(0.08, 0.11, 0.19, 0.90)
const COL_BORDER := Color(0.32, 0.42, 0.62, 0.68)
const COL_ACCENT := Color(1.0, 0.68, 0.36)
const COL_GOOD := Color(0.45, 0.92, 0.58)
const COL_INFO := Color(0.66, 0.84, 1.0)
const COL_DIM := Color(0.76, 0.80, 0.90)

var _expanded: bool = true
var _toggle_btn: Button
var _body_lbl: Label
var _live_lbl: Label
var _stars_lbl: Label


func _init() -> void:
	name = "HogerwalWidget"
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
	var title := _lbl("HOGERWAL KENNISBANK (114 RUNS)", 11, COL_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_toggle_btn = Button.new()
	_toggle_btn.text = "Verberg"
	_toggle_btn.add_theme_font_size_override("font_size", 11)
	_toggle_btn.pressed.connect(_toggle_body)
	head.add_child(_toggle_btn)

	_stars_lbl = _lbl("Live: —", 12, Color(1.0, 0.84, 0.25))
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
		"Overstag → WSA-mikpunt (5 m/s):\n"
		+ "• COMBO: 0,45 m (WSA 4!) · basis: 1,77 m (WSA 3) · lang bak: 4,19 m\n"
		+ "Gewicht op sliplijn (5 m/s):\n"
		+ "• Vlak/loef: 0,02 m (0 bots!) · lij: 1,22 m tekort · voorin: 1,93 m\n"
		+ "Remmen per wind:\n"
		+ "• 2 Bft vroeg vieren · 3 Bft killend · 4–5 Bft langer druk houden!\n"
		+ "Eindcurve ~22°–28°: +45% zijvlaag (±12°) → 0 bots, vn 0,00 m/s\n"
		+ "Mikpunt midden: WSA1 steiger · WSA2 ±6 m · WSA3 ±3 m · WSA4 ±1,5 m"
	)


func update_live(phys: BoatPhysics, env: EnvState, clr: DockClearance, dock_center: Vector2, dock_dir: Vector2, tacked: bool) -> void:
	var f3 := phys.get_forward_xz()
	var f2 := Vector2(f3.x, f3.z).normalized() if f3.length() > 1e-4 else Vector2.RIGHT
	var vw := f2 * phys.u + Vector2(f2.y, -f2.x) * phys.v
	var twa := absf(rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI)))
	var app_from := -(env.wind_vec() * env.wind_speed - vw)
	var awa := absf(rad_to_deg(wrapf(CourseLoader.dir_to_compass(app_from.normalized()) - phys.get_compass_heading(), -PI, PI))) if app_from.length() > 0.05 else twa
	var lee := absf(rad_to_deg(atan2(phys.v, maxf(0.08, absf(phys.u)))))
	var along := absf((clr.last_closest_hull_pt - dock_center).dot(dock_dir)) if clr != null else 0.0
	var gap := clr.last_clearance_m if clr != null else 99.0
	var spd := vw.length()
	var wsa_hint := "WSA 4" if along <= 1.5 else ("WSA 3" if along <= 3.0 else ("WSA 2" if along <= 6.0 else "WSA 1"))
	var star_txt := "Overstag: %s · %s (%.1f m)" % ["✓" if tacked else "nog doen", wsa_hint, along]
	_stars_lbl.text = star_txt
	_stars_lbl.add_theme_color_override("font_color", COL_GOOD if (tacked and along <= 1.5) else COL_ACCENT)
	var wb := SK.wind_bucket(env.wind_speed)
	var wind_hint := "2 Bft: vroeg vieren" if wb == "2_bft" else ("4–5 Bft: langer druk!" if wb == "4_5_bft" else "3 Bft: killend remmen")
	_live_lbl.text = "TWA %.0f° · AWA %.0f° · drift %.1f° · %.2f m/s · speling %.2f m · %s" % [
		twa, awa, lee, spd, maxf(0.0, gap), wind_hint
	]


static func _lbl(t: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l
