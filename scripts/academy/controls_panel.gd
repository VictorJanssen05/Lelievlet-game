class_name LabControlsPanel
extends Control
## WP-2.1 — Visueel live bedieningspaneel voor het Manoeuvre-Lab.
## Tekent in realtime:
##   - Helmstok (bovenaanzicht met uitslag links/rechts)
##   - Grootschoot & Fokkeschoot (strak ↔ los) + fokstand (normaal/bak/los) + midzwaard
##   - Bemanning (waar de scouts zitten + helling in graden)

var rudder: float = 0.0           # -1..1 (+ = stuurboord draaien → helmstok naar bakboord)
var main_sheet: float = 0.35      # 0..1
var jib_sheet: float = 0.35       # 0..1
var jib_mode: String = "normal"
var main_struck: bool = false
var jib_struck: bool = false
var board_down: bool = true
var crew_z: float = 0.0           # -1 = bakboord, +1 = stuurboord
var heel_deg: float = 0.0
var speed_kn: float = 0.0
var twa_deg: float = 0.0
var koers_tekst: String = "aan de wind"

const COL_BG := Color(0.08, 0.11, 0.19, 0.86)
const COL_BORDER := Color(0.32, 0.42, 0.62, 0.65)
const COL_ACCENT := Color(1.0, 0.68, 0.36)
const COL_CYAN := Color(0.35, 0.85, 0.96)
const COL_GREEN := Color(0.36, 0.88, 0.52)
const COL_WARN := Color(0.96, 0.45, 0.36)
const COL_TEXT := Color(0.92, 0.94, 0.98)
const COL_DIM := Color(0.68, 0.74, 0.86)


func _init() -> void:
	custom_minimum_size = Vector2(228, 310)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func update_state(phys: BoatPhysics, inp: Dictionary, detector: ManoeuvreDetector) -> void:
	rudder = clampf(phys.rudder, -1.0, 1.0)
	main_sheet = clampf(float(inp.get("sheet", phys.sheet)), 0.0, 1.0)
	jib_sheet = clampf(float(inp.get("jib_sheet", phys.jib_sheet)), 0.0, 1.0)
	jib_mode = str(inp.get("jib_mode", "normal"))
	main_struck = phys.main_hoist < 0.5
	jib_struck = phys.jib_hoist < 0.5
	board_down = float(inp.get("board", phys.board)) > 0.5
	crew_z = clampf(phys.crew_side, -1.0, 1.0)
	heel_deg = rad_to_deg(phys.phi)
	speed_kn = sqrt(phys.u * phys.u + phys.v * phys.v) * 1.94384
	twa_deg = detector.twa_deg if detector != null else phys.twa_deg
	koers_tekst = ManoeuvreDetector.koers_naam(detector.koers) if detector != null else ""
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var h := size.y
	var bg := Rect2(Vector2.ZERO, Vector2(w, h))
	draw_rect(bg, COL_BG, true)
	draw_rect(bg, COL_BORDER, false, 1.5)

	# Kopregel + live koers/snelheid
	draw_string(font, Vector2(12, 22), "LIVE BEDIENING", HORIZONTAL_ALIGNMENT_LEFT, w - 24, 13, COL_ACCENT)
	draw_string(font, Vector2(12, 40), "%.1f kn  ·  %s" % [speed_kn, koers_tekst], HORIZONTAL_ALIGNMENT_LEFT, w - 24, 12, COL_TEXT)
	var boeg := "wind van SB" if twa_deg >= 0.0 else "wind van BB"
	draw_string(font, Vector2(12, 55), "TWA %+.0f° (%s)" % [twa_deg, boeg], HORIZONTAL_ALIGNMENT_LEFT, w - 24, 11, COL_DIM)

	# 1. Helmstok (bovenaanzicht achtersteven)
	var cy_helm := 110.0
	var cx := w * 0.5
	draw_string(font, Vector2(12, 76), "Helmstok", HORIZONTAL_ALIGNMENT_LEFT, w - 24, 11, COL_DIM)
	# Halve boog voor stuur-uitslag
	draw_arc(Vector2(cx, cy_helm + 12.0), 38.0, PI + 0.35, TAU - 0.35, 24, Color(0.35, 0.42, 0.58, 0.5), 2.0)
	draw_string(font, Vector2(cx - 72, cy_helm + 14), "BB", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, COL_DIM)
	draw_string(font, Vector2(cx + 52, cy_helm + 14), "SB", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, COL_DIM)
	# Helmstok wijst naar voren (omhoog); rudder > 0 = boeg naar SB → helmstok naar BB (links)
	var tiller_angle := -rudder * deg_to_rad(85.0)
	var pivot := Vector2(cx, cy_helm + 14.0)
	var tip := pivot + Vector2(sin(tiller_angle), -cos(tiller_angle)) * 38.0
	draw_line(pivot, tip, COL_ACCENT, 4.5, true)
	draw_circle(pivot, 5.0, COL_TEXT)
	draw_circle(tip, 4.0, COL_ACCENT)

	# 2. Schoten (Grootschoot & Fokkeschoot balken: 100% = strak aangetrokken, 0% = helemaal los)
	var y_sheets := 152.0
	var main_pull := 1.0 - main_sheet
	var jib_pull := 1.0 - jib_sheet
	var main_lbl := "Grootschoot (gestreken, strak)" if main_struck else "Grootschoot aangetrokken"
	var jib_lbl := "Fokkeschoot (los)" if (not jib_struck and jib_pull <= 0.02) else "Fokkeschoot aangetrokken"
	_draw_bar(font, Vector2(12, y_sheets), w - 24, main_lbl, main_pull, COL_CYAN)
	_draw_bar(font, Vector2(12, y_sheets + 34), w - 24, jib_lbl, jib_pull, COL_GREEN)

	# Badges: Fok-stand & Midzwaard
	var y_badge := 224.0
	var jib_col := COL_ACCENT if jib_mode == "bak" else (COL_WARN if jib_mode == "los" else COL_GREEN)
	if jib_struck:
		jib_col = COL_WARN
	draw_string(font, Vector2(12, y_badge), "Fok: %s" % ("GESTREKEN" if jib_struck else jib_mode.to_upper()), HORIZONTAL_ALIGNMENT_LEFT, 110, 12, jib_col)
	var z_col := COL_CYAN if board_down else COL_WARN
	draw_string(font, Vector2(118, y_badge), "Zwaard: %s" % ("NEER" if board_down else "OP"), HORIZONTAL_ALIGNMENT_LEFT, 100, 12, z_col)

	# 3. Bemanning & Helling (dwarsdoorsnede romp)
	var y_crew := 274.0
	draw_string(font, Vector2(12, 248), "Bemanning & Helling (%+.0f°)" % heel_deg, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 11, COL_DIM)
	# Waterlijn
	draw_line(Vector2(20, y_crew + 10), Vector2(w - 20, y_crew + 10), Color(0.28, 0.62, 0.88, 0.55), 1.5)
	# Gekantelde romp-doorsnede
	var tilt := clampf(deg_to_rad(heel_deg), -0.7, 0.7)
	var hull_pts := PackedVector2Array([
		Vector2(-38, -8), Vector2(-30, 10), Vector2(30, 10), Vector2(38, -8)
	])
	var xform := Transform2D(tilt, Vector2(cx, y_crew + 4))
	var pts := PackedVector2Array()
	for p in hull_pts:
		pts.append(xform * p)
	draw_polyline(pts, COL_TEXT, 2.5, true)
	draw_line(pts[0], pts[3], Color(0.5, 0.58, 0.72, 0.6), 1.5)
	# Scouts op het dolboord
	var scout_local := Vector2(crew_z * 28.0, -13.0)
	var scout_pos := xform * scout_local
	draw_circle(scout_pos, 6.5, COL_ACCENT)
	draw_circle(scout_pos + Vector2(0, -10).rotated(tilt), 3.5, COL_TEXT)


func _draw_bar(font: Font, pos: Vector2, width: float, label: String, val: float, col: Color) -> void:
	draw_string(font, pos, "%s  %d%%" % [label, int(round(val * 100.0))], HORIZONTAL_ALIGNMENT_LEFT, width, 11, COL_DIM)
	var r := Rect2(pos.x, pos.y + 5.0, width, 10.0)
	draw_rect(r, Color(0.16, 0.20, 0.30, 0.9), true)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x * clampf(val, 0.0, 1.0), r.size.y), col, true)
	draw_rect(r, COL_BORDER, false, 1.0)
