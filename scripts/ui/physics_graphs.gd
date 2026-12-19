class_name PhysicsGraphs
extends Control
## Real-time Naval Architecture Dashboard (key G):
##  1. Lelievlet Polar Diagram (VletSim 4 Bft reference curve + live TWA/speed vector & VMG)
##  2. Chordwise Sail Pressure Δp(u) (0% Voorlijk -> 100% Achterlijk + Kirchhoff separation line f_sep)
##  3. Live GZ(φ) Stability Curve (from Lelievlet KN table minus live Free-Surface Correction FSC + GM_T)

const REF_POLAR_4BFT: Array = [
	[36.0, 1.96], [40.0, 2.68], [44.0, 3.24], [48.0, 3.65], [52.0, 3.96],
	[56.0, 4.11], [60.0, 4.20], [70.0, 4.32], [80.0, 4.38], [90.0, 4.44],
	[100.0, 4.46], [110.0, 4.44], [120.0, 4.40], [130.0, 4.32], [140.0, 4.09],
	[150.0, 4.07], [160.0, 4.03], [170.0, 3.99], [175.0, 3.97],
]

var phys: BoatPhysics
var env: EnvState


func setup(boat_phys: BoatPhysics, env_state: EnvState) -> void:
	phys = boat_phys
	env = env_state
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if phys == null or phys.telemetry.is_empty():
		return
	var font := ThemeDB.fallback_font
	var w := size.x
	var h := size.y
	var pad := 6.0
	var col_w := (w - pad * 4.0) / 3.0
	var inner_h := h - 10.0

	_draw_polar(Rect2(pad, 5.0, col_w, inner_h), font)
	_draw_chord_dp(Rect2(pad * 2.0 + col_w, 5.0, col_w, inner_h), font)
	_draw_gz_curve(Rect2(pad * 3.0 + col_w * 2.0, 5.0, col_w, inner_h), font)


func _draw_polar(r: Rect2, font: Font) -> void:
	draw_rect(r, Color(0.05, 0.08, 0.12, 0.48), true)
	draw_string(font, r.position + Vector2(4, 12), "POLAIR (kn)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.html("#ffd23c"))
	var cx := r.position.x + 18.0
	var cy := r.position.y + r.size.y * 0.54
	var rad := minf(r.size.x - 24.0, r.size.y * 0.42)
	var max_kn := 6.0

	# Concentric speed rings (2, 4, 6 kn)
	for kn_ring: float in [2.0, 4.0, 6.0]:
		var rr: float = rad * (kn_ring / max_kn)
		draw_arc(Vector2(cx, cy), rr, -PI * 0.5, PI * 0.5, 24, Color(1, 1, 1, 0.18), 1.0, true)
	# Spokes at 45, 90, 135 deg
	for deg_s: float in [45.0, 90.0, 135.0]:
		var a: float = deg_to_rad(deg_s) - PI * 0.5
		draw_line(Vector2(cx, cy), Vector2(cx + cos(a) * rad, cy + sin(a) * rad), Color(1, 1, 1, 0.14), 1.0, true)

	# Reference VletSim polar curve scaled smoothly by current wind speed (ref = 6.0 m/s)
	var w_scale := clampf(env.wind_speed / 6.0, 0.35, 1.35) if env != null else 1.0
	var pts := PackedVector2Array()
	for entry in REF_POLAR_4BFT:
		var ang := deg_to_rad(float(entry[0])) - PI * 0.5
		var kn := minf(float(entry[1]) * pow(w_scale, 0.72), max_kn)
		pts.append(Vector2(cx + cos(ang) * rad * (kn / max_kn), cy + sin(ang) * rad * (kn / max_kn)))
	if pts.size() >= 2:
		draw_polyline(pts, Color(0.32, 0.82, 1.0, 0.85), 1.6, true)

	# Live boat speed vector & dot
	var twa := clampf(float(phys.telemetry.get("twa_deg", 90.0)), 0.0, 180.0)
	var spd_kn := sqrt(phys.u * phys.u + phys.v * phys.v) * 1.94384
	var ang_now := deg_to_rad(twa) - PI * 0.5
	var r_now := rad * clampf(spd_kn / max_kn, 0.0, 1.0)
	var p_now := Vector2(cx + cos(ang_now) * r_now, cy + sin(ang_now) * r_now)
	draw_line(Vector2(cx, cy), p_now, Color(0.25, 1.0, 0.50), 2.0, true)
	draw_circle(p_now, 3.8, Color(1.0, 0.92, 0.25))

	var vmg := float(phys.telemetry.get("vmg_kn", 0.0))
	draw_string(font, r.position + Vector2(4, r.size.y - 4), "VMG %+.1f kn" % vmg, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.96, 1.0))


func _draw_chord_dp(r: Rect2, font: Font) -> void:
	draw_rect(r, Color(0.05, 0.08, 0.12, 0.48), true)
	draw_string(font, r.position + Vector2(4, 12), "DRUK Δp(u) V→A", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.html("#ffd23c"))
	var gx0 := r.position.x + 10.0
	var gx1 := r.position.x + r.size.x - 8.0
	var gy0 := r.position.y + 22.0
	var gy1 := r.position.y + r.size.y - 20.0
	var gw := gx1 - gx0
	var gh := gy1 - gy0

	# Pressure range: -12 Pa .. +42 Pa
	var dp_min := -12.0
	var dp_max := 42.0
	var y_zero := gy1 - ((0.0 - dp_min) / (dp_max - dp_min)) * gh
	draw_dashed_line(Vector2(gx0, y_zero), Vector2(gx1, y_zero), Color(1, 1, 1, 0.45), 1.0, 3.0)

	# Kirchhoff trailing-edge separation line f_sep
	var f_sep := float(phys.telemetry.get("vlm_main_f_sep", 1.0))
	var x_sep := gx0 + clampf(f_sep, 0.0, 1.0) * gw
	if f_sep < 0.96:
		draw_dashed_line(Vector2(x_sep, gy0), Vector2(x_sep, gy1), Color(1.0, 0.35, 0.22, 0.85), 1.2, 3.0)

	# Plot mainsail chordwise Δp bars + polyline
	var c_dp: PackedFloat32Array = phys.vlm.main_chord_dp
	var n_c := c_dp.size()
	if n_c >= 2:
		var pts := PackedVector2Array()
		var bar_w := gw / float(n_c)
		for i in range(n_c):
			var dp_v := clampf(c_dp[i], dp_min, dp_max)
			var u_c := (float(i) + 0.5) / float(n_c)
			var px := gx0 + u_c * gw
			var py := gy1 - ((dp_v - dp_min) / (dp_max - dp_min)) * gh
			pts.append(Vector2(px, py))
			var col_b: Color
			if dp_v < -0.3:
				col_b = Color(0.20, 0.65, 1.0, 0.70)
			elif dp_v < 2.2:
				col_b = Color(1.0, 0.92, 0.40, 0.72)
			elif u_c > f_sep:
				col_b = Color(1.0, 0.32, 0.18, 0.72)
			else:
				col_b = Color(0.22, 0.95, 0.48, 0.72)
			var top_y := minf(py, y_zero)
			var bot_y := maxf(py, y_zero)
			draw_rect(Rect2(gx0 + float(i) * bar_w + 2.0, top_y, bar_w - 4.0, maxf(bot_y - top_y, 1.5)), col_b, true)
		draw_polyline(pts, Color.WHITE, 1.6, true)

	draw_string(font, r.position + Vector2(4, r.size.y - 4), "f_sep %.0f%%" % (f_sep * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.96, 1.0))


func _draw_gz_curve(r: Rect2, font: Font) -> void:
	draw_rect(r, Color(0.05, 0.08, 0.12, 0.48), true)
	draw_string(font, r.position + Vector2(4, 12), "STABILITEIT GZ(φ)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.html("#ffd23c"))
	var gx0 := r.position.x + 10.0
	var gx1 := r.position.x + r.size.x - 8.0
	var gy0 := r.position.y + 22.0
	var gy1 := r.position.y + r.size.y - 20.0
	var gw := gx1 - gx0
	var gh := gy1 - gy0

	var max_deg := 50.0
	var gz_max := 0.45
	var y_zero := gy1 - 0.10 * gh
	draw_line(Vector2(gx0, y_zero), Vector2(gx1, y_zero), Color(1, 1, 1, 0.35), 1.0)

	# Gunwale immersion angle (~33 deg for 900 kg Lelievlet)
	var x_flood := gx0 + (33.0 / max_deg) * gw
	draw_dashed_line(Vector2(x_flood, gy0), Vector2(x_flood, gy1), Color(1.0, 0.35, 0.30, 0.75), 1.2, 3.0)

	# Plot Lelievlet GZ(φ) = KN(φ) - (KG + FSC) * sin(φ) from vlet_physics.json!
	var kg := float(phys.telemetry.get("kg_m", 0.50))
	var fsc := float(phys.telemetry.get("fsc_m", 0.0))
	var gm_fl := float(phys.telemetry.get("gm_t_fluid_m", 0.50))
	var kn_tab: Dictionary = phys.cfg.get("hydrostatica", {}).get("kn_tabel", {})
	var hoeken: Array = kn_tab.get("hoeken_graden", [0, 10, 20, 30, 40, 50])
	var kn_rows: Array = kn_tab.get("kn_m", [])
	var kn_arr: Array = kn_rows[kn_rows.size() - 1] if kn_rows.size() > 0 else [0.0, 0.18, 0.37, 0.51, 0.60, 0.64]

	var pts := PackedVector2Array()
	for i in range(mini(hoeken.size(), kn_arr.size())):
		var deg_h := float(hoeken[i])
		if deg_h > max_deg:
			break
		var rad_h := deg_to_rad(deg_h)
		var gz_v := float(kn_arr[i]) - (kg + fsc) * sin(rad_h)
		if deg_h > 33.0:
			gz_v *= 0.45 # Open boat gunwale under water
		var px := gx0 + (deg_h / max_deg) * gw
		var py := y_zero - (clampf(gz_v, -0.05, gz_max) / gz_max) * (y_zero - gy0)
		pts.append(Vector2(px, py))
	if pts.size() >= 2:
		draw_polyline(pts, Color(0.28, 0.86, 1.0), 1.8, true)

	# Live operating dot (|heel|, |GZ|)
	var cur_deg := clampf(absf(rad_to_deg(phys.phi)), 0.0, max_deg)
	var cur_gz := clampf(absf(float(phys.telemetry.get("gz_m", 0.0))), -0.05, gz_max)
	var px_c := gx0 + (cur_deg / max_deg) * gw
	var py_c := y_zero - (cur_gz / gz_max) * (y_zero - gy0)
	draw_circle(Vector2(px_c, py_c), 3.8, Color(1.0, 0.55, 0.12))

	draw_string(font, r.position + Vector2(4, r.size.y - 4), "GM %.2fm" % gm_fl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.96, 1.0))
