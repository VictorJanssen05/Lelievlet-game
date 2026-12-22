class_name CompassView
extends Control
## Top-down sailing compass: rotating compass rose, no-go zone, true & apparent wind arrows,
## lelievlet hull silhouette, curved mainsail & jib, D (CE) and L (CLR) markers, leeway track, AoA.

var env: EnvState
var phys: BoatPhysics
var model: ModelData
var jib_mode: String = "normal"
var last_vx: float = 0.0

var _aoa_shown: float = 0.0
var _jaoa_shown: float = 0.0
var _ce_side: float = 0.0
var _ce_shown: float = 0.3
var _clr_shown: float = 0.2
var _smooth_lee: float = 0.0


func setup(env_state: EnvState, boat_phys: BoatPhysics, model_data: ModelData) -> void:
	env = env_state
	phys = boat_phys
	model = model_data
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(cur_jib_mode: String, cur_vx: float) -> void:
	jib_mode = cur_jib_mode
	last_vx = cur_vx
	queue_redraw()


func _draw() -> void:
	if env == null or phys == null or model == null:
		return
	var w := minf(size.x, size.y)
	var center := size * 0.5
	var r := w * 0.5 - 20.0      # rand vrij voor de tekst buiten de cirkel
	var font := ThemeDB.fallback_font

	var hdg := phys.get_compass_heading()

	# Background circle
	draw_circle(center, r, Color(0.07, 0.11, 0.15, 0.58))
	draw_arc(center, r, 0.0, TAU, 64, Color(1, 1, 1, 0.25), 2.0, true)

	# No-go zone sector around true wind (rotated by -hdg)
	var wf := phys.wind_van      # de wind bij de boot, niet het gemiddelde van de plas: anders staat hij los van schijnbaar
	var nz := 0.62
	var nogo_pts := PackedVector2Array([center])
	for i in range(17):
		var a := (wf - hdg - PI * 0.5) + lerpf(-nz, nz, float(i) / 16.0)
		nogo_pts.append(center + Vector2(cos(a), sin(a)) * (r - 3.0))
	draw_colored_polygon(nogo_pts, Color(1.0, 0.27, 0.24, 0.22))

	# Compass ticks & cardinal letters (boat always points up)
	for d in range(0, 360, 10):
		var a := deg_to_rad(float(d)) - hdg
		var tick_len := 4.5 if d % 30 != 0 else 8.5
		var thick := 1.2 if d % 90 != 0 else 2.2
		var dir := Vector2(sin(a), -cos(a))
		draw_line(center + dir * (r - 3.0), center + dir * (r - 3.0 - tick_len), Color(1, 1, 1, 0.7), thick, true)

	for pair in [["N", 0.0], ["O", 90.0], ["Z", 180.0], ["W", 270.0]]:
		var a := deg_to_rad(float(pair[1])) - hdg
		var pos_l := center + Vector2(sin(a), -cos(a)) * (r - 19.0)
		var col := Color.html("#ff6b5a") if float(pair[1]) == 0.0 else Color.WHITE
		draw_string(font, pos_l + Vector2(-6.0, 5.0), str(pair[0]), HORIZONTAL_ALIGNMENT_CENTER, -1, 14, col)

	# True wind arrow (blue, pointing at boat from wind direction)
	var wa := wf - hdg
	var w_dir := Vector2(sin(wa), -cos(wa))
	var w_perp := Vector2(cos(wa), sin(wa))
	var arrow_pts := PackedVector2Array([
		center + w_dir * (r - 36.0),
		center + w_dir * (r - 22.0) - w_perp * 7.5,
		center + w_dir * (r - 22.0) - w_perp * 2.8,
		center + w_dir * (r - 5.0) - w_perp * 2.8,
		center + w_dir * (r - 5.0) + w_perp * 2.8,
		center + w_dir * (r - 22.0) + w_perp * 2.8,
		center + w_dir * (r - 22.0) + w_perp * 7.5,
	])
	draw_colored_polygon(arrow_pts, Color.html("#4fb3ff"))

	# Boat top-down silhouette (bow up)
	var sc := (r * 0.92) / model.hl
	var hull_pts := PackedVector2Array()
	for i in range(25):
		var t := float(i) / 24.0
		var hb := model.hull_hb(t)
		var x := model.xs + t * model.hl - 0.1
		hull_pts.append(center + Vector2(hb * sc, -x * sc))
	for i in range(24, -1, -1):
		var t := float(i) / 24.0
		var hb := model.hull_hb(t)
		var x := model.xs + t * model.hl - 0.1
		hull_pts.append(center + Vector2(-hb * sc, -x * sc))
	draw_colored_polygon(hull_pts, Color.html("#e6d2a6"))
	var hull_line := hull_pts.duplicate()
	hull_line.append(hull_pts[0])
	draw_polyline(hull_line, Color.html("#7a1e26"), 2.0, true)

	# Mainsail & boom curve
	var mast_x := float(model.meta.get("mastX", 0.895))
	var my := -(mast_x - 0.1) * sc
	var bl := (float(model.meta.get("boomLen", 2.88)) - 0.1) * sc
	var bx := sin(phys.boom) * bl
	var by := my + cos(phys.boom) * bl
	var cmb := (0.12 + 0.25 * clampf(phys.sail_force / 260.0, 0.0, 1.0)) * phys.side * sc
	var m_start := center + Vector2(0.0, my)
	var m_end := center + Vector2(bx, by)
	var m_ctrl := center + Vector2(bx * 0.5 + cos(phys.boom) * cmb, (my + by) * 0.5 - sin(phys.boom) * cmb)
	_draw_quad_bezier(m_start, m_ctrl, m_end, Color.html("#c0392b"), 3.2)
	draw_line(m_start, m_end, Color.html("#8a5a2e"), 1.6, true)

	# Jib curve
	var stem_arr: Array = model.meta.get("stem", [2.855, 0.754, 0.0])
	var sy := -(float(stem_arr[0]) - 0.1) * sc
	var jl := 1.8 * sc
	var jx := sin(phys.jib) * jl
	var jy := sy + cos(phys.jib) * jl
	var j_start := center + Vector2(0.0, sy)
	var j_end := center + Vector2(jx, jy)
	var j_ctrl := center + Vector2(jx * 0.5 + cos(phys.jib) * cmb * 0.8, (sy + jy) * 0.5 - sin(phys.jib) * cmb * 0.8)
	_draw_quad_bezier(j_start, j_ctrl, j_end, Color.html("#e0533f"), 2.4)
	draw_circle(m_start, 2.2, Color.html("#3a2a1a"))

	# D = zeilpunt: waar de echte zijkracht van grootzeil + fok samen aangrijpt (som van de paneelkrachten,
	# zelfde punt als de 3D-weergave K). Valt terug op het oppervlakte-zwaartepunt van het doek als de
	# zijkracht te klein is om een punt te bepalen. L = lateraal punt (CLR).
	var ce3: Vector3 = phys.telemetry.get("ce_local_m", Vector3.ZERO)
	if not bool(phys.telemetry.get("ce_resultant_defined", false)):
		ce3 = SailCentroid.of_rig(phys.main_cloth, phys.jib_cloth, jib_mode != "los")
	_ce_shown = lerpf(_ce_shown, clampf(ce3.x, -1.6, 2.4), 0.08)
	_ce_side = lerpf(_ce_side, clampf(ce3.z, -2.0, 2.0), 0.08)
	_clr_shown = lerpf(_clr_shown, clampf(phys.clr, -1.6, 2.4), 0.05)
	var l_col := Color.html("#ff4a3a") if (phys.board_load > 1.0 and last_vx > 0.3) else Color.html("#2f7de1")
	_draw_marker(center + Vector2(0.0, -(_clr_shown - 0.1) * sc), l_col, "L", font)
	_draw_marker(center + Vector2(_ce_side * sc, -(_ce_shown - 0.1) * sc), Color.html("#e07b1f"), "D", font)

	# Leeway track dashed line
	_smooth_lee = lerpf(_smooth_lee, phys.leeway if last_vx > 0.3 else 0.0, 0.05)
	var lee_end := center + Vector2(sin(_smooth_lee), -cos(_smooth_lee)) * (3.6 * sc)
	draw_dashed_line(center, lee_end, Color(1, 1, 1, 0.8), 1.4, 4.0)

	# Apparent wind arrow (yellow, boat frame: aa < 0 = from port/left, aa > 0 = from starboard/right)
	var aa := phys.schijn_hoek
	var aw_dir := Vector2(sin(aa), -cos(aa))
	var aw_perp := Vector2(cos(aa), sin(aa))
	var p_a := center + aw_dir * (r - 22.0)
	var p_b := center + aw_dir * (r - 45.0)
	draw_line(p_a, p_b, Color.html("#ffd23c"), 2.4, true)
	draw_line(p_b + aw_dir * 6.0 - aw_perp * 4.5, p_b, Color.html("#ffd23c"), 2.4, true)
	draw_line(p_b + aw_dir * 6.0 + aw_perp * 4.5, p_b, Color.html("#ffd23c"), 2.4, true)

	# Heading & AoA text
	var hdg_deg := int(roundf(fposmod(rad_to_deg(hdg), 360.0))) % 360
	_tekst(font, center + Vector2(-20.0, -r - 6.0), "%03d°" % hdg_deg, HORIZONTAL_ALIGNMENT_CENTER, 40, 13, Color.WHITE)

	_aoa_shown = lerpf(_aoa_shown, phys.aoa, 0.06)
	_jaoa_shown = lerpf(_jaoa_shown, phys.jaoa, 0.06)
	var aoa_d := int(roundf(rad_to_deg(_aoa_shown)))
	var jaoa_d := int(roundf(rad_to_deg(_jaoa_shown)))
	var aoa_col := Color.html("#7dff9a") if (aoa_d >= 12 and aoa_d <= 40) else (Color.html("#ffb347") if aoa_d < 12 else Color.html("#ffd23c"))
	var aoa_txt := "groot %d° · fok %s" % [aoa_d, ("%d°" % jaoa_d) if jib_mode == "normal" else jib_mode]
	_tekst(font, center + Vector2(-80.0, r + 15.0), aoa_txt, HORIZONTAL_ALIGNMENT_CENTER, 160, 12, aoa_col)

	_tekst(font, center + Vector2(-w * 0.5, -r - 6.0), "■ wind", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.html("#4fb3ff"))
	_tekst(font, center + Vector2(w * 0.5 - 76.0, -r - 6.0), "schijnbaar ■", HORIZONTAL_ALIGNMENT_RIGHT, 76, 11, Color.html("#ffd23c"))


## Tekst buiten de cirkel: met een donkere rand, want daar is geen achtergrond.
func _tekst(font: Font, plek: Vector2, t: String, uitlijnen: HorizontalAlignment, breed: float, maat: int, kleur: Color) -> void:
	draw_string_outline(font, plek, t, uitlijnen, breed, maat, 5, Color(0, 0, 0, 0.75))
	draw_string(font, plek, t, uitlijnen, breed, maat, kleur)


func _draw_quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in range(11):
		var t := float(i) / 10.0
		var u := 1.0 - t
		pts.append(u * u * p0 + 2.0 * u * t * p1 + t * t * p2)
	draw_polyline(pts, col, width, true)


func _draw_marker(pos_m: Vector2, col: Color, letter: String, font: Font) -> void:
	draw_circle(pos_m, 6.5, col)
	draw_string(font, pos_m + Vector2(-3.5, 4.0), letter, HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color.WHITE)
