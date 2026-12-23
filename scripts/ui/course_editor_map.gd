class_name CourseEditorMap
extends Control
## Parkoers-editor (admin-modus) — grote 2D-kaart van de plas (noord boven) waarop je het parkoers tekent.
## Tekent land/water, het parkoers (poortjes, boeien, richtingpijlen, startplek boot) en vertaalt muisklikken
## naar wereldposities. Linkermuis = klikken/slepen, rechter- of middenmuis = schuiven, wiel = zoomen.

signal pressed(world: Vector2)
signal dragged(world: Vector2)
signal released

const COL_WATER := Color(0.16, 0.33, 0.47)
const COL_PORT := Color(0.92, 0.22, 0.20)
const COL_STB := Color(0.20, 0.78, 0.36)
const COL_START := Color(1.0, 0.55, 0.12)
const COL_FINISH := Color(0.97, 0.97, 0.97)
const COL_MARK := Color(1.0, 0.84, 0.10)
const COL_SEL := Color(0.45, 0.95, 1.0)

static var _base_tex: ImageTexture = null
static var _base_rect: Rect2

var lake: LakeData
var env: EnvState
var course: Dictionary = {}
var selected: int = -1
var center: Vector2 = Vector2.ZERO       # wereld-XZ in het midden van de kaart
var px_per_m: float = 1.6

var _left_down: bool = false
var _panning: bool = false


func setup(lake_data: LakeData, env_state: EnvState) -> void:
	lake = lake_data
	env = env_state
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _base_tex == null:
		_build_base()


func world_to_px(w: Vector2) -> Vector2:
	return size * 0.5 + (w - center) * px_per_m


func px_to_world(p: Vector2) -> Vector2:
	return center + (p - size * 0.5) / px_per_m


## Zoom zo dat de rechthoek (wereld) in beeld past, met ruimte links voor het paneel.
func frame(mn: Vector2, mx: Vector2, panel_px: float = 350.0) -> void:
	var avail := Vector2(maxf(200.0, size.x - panel_px - 40.0), maxf(200.0, size.y - 80.0))
	var span := (mx - mn).abs() + Vector2(60.0, 60.0)
	px_per_m = clampf(minf(avail.x / span.x, avail.y / span.y), 0.25, 8.0)
	center = (mn + mx) * 0.5 - Vector2(panel_px * 0.5, 0.0) / px_per_m


## Kaart verschuiven in schermpixels (controller).
func schuif(px: Vector2) -> void:
	center += px / px_per_m
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_left_down = mb.pressed
				if mb.pressed:
					pressed.emit(px_to_world(mb.position))
				else:
					released.emit()
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					var before := px_to_world(mb.position)
					px_per_m = clampf(px_per_m * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.25, 8.0)
					center += before - px_to_world(mb.position)
					queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panning:
			center -= mm.relative / px_per_m
			queue_redraw()
		elif _left_down:
			dragged.emit(px_to_world(mm.position))
		accept_event()


## Afstand in meters die overeenkomt met `px` schermpixels (voor aanklik-tolerantie).
func meters(px: float) -> float:
	return px / px_per_m


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COL_WATER)
	if _base_tex != null:
		var tl := world_to_px(_base_rect.position)
		draw_texture_rect(_base_tex, Rect2(tl, _base_rect.size * px_per_m), false)
	_draw_grid()
	if course.is_empty():
		return
	var font := ThemeDB.fallback_font
	var gates: Array = course["gates"]
	# Ideale lijn
	var prev := world_to_px(course["start"]["pos"])
	for g in gates:
		var c := world_to_px(g["center"])
		draw_dashed_line(prev, c, Color(1, 1, 1, 0.55), 1.5, 6.0)
		prev = c
	for i in range(gates.size()):
		var g: Dictionary = gates[i]
		var c := world_to_px(g["center"])
		var sel := i == selected
		var r := maxf(4.0, CourseLoader.BUOY_RADIUS * 2.0 * px_per_m)
		if g["type"] == "mark":
			if sel:
				draw_circle(c, r + 7.0, COL_SEL)
			draw_circle(c, r + 2.0, COL_MARK)
			var sgn := 1.0 if g["rounding"] == "port" else -1.0
			# Rondingspijl: tegen de klok in (scherm) = bakboord.
			var rr := 22.0
			draw_arc(c, rr, 0.0, -PI * 1.4 * sgn, 24, COL_MARK, 2.0, true)
			var tip := c + Vector2(cos(-PI * 1.4 * sgn), sin(-PI * 1.4 * sgn)) * rr
			var tang := Vector2(sin(-PI * 1.4 * sgn), -cos(-PI * 1.4 * sgn)) * sgn
			draw_line(tip, tip - tang * 8.0 + (tip - c).normalized() * 5.0, COL_MARK, 2.0, true)
			draw_line(tip, tip - tang * 8.0 - (tip - c).normalized() * 5.0, COL_MARK, 2.0, true)
		else:
			var l := world_to_px(g["left"])
			var rt := world_to_px(g["right"])
			var lc := COL_PORT
			var rc := COL_STB
			match g["type"]:
				"start":
					lc = COL_START; rc = COL_START
				"finish":
					lc = COL_FINISH; rc = COL_FINISH
			if sel:
				draw_line(l, rt, COL_SEL, 9.0, true)
			draw_line(l, rt, Color(lc, 0.8) if g["type"] != "gate" else Color(1, 1, 1, 0.35), 2.0, true)
			draw_circle(l, r + 2.0, lc)
			draw_circle(rt, r + 2.0, rc)
			# Richtingpijl door het poortje
			var d: Vector2 = g["dir"]
			var n := Vector2(-d.y, d.x)
			var a0 := c - d * 16.0
			var a1 := c + d * 16.0
			draw_line(a0, a1, Color.WHITE, 2.0, true)
			draw_colored_polygon(PackedVector2Array([a1 + d * 6.0, a1 - n * 6.0, a1 + n * 6.0]), Color.WHITE)
		var txt := "%d %s" % [i + 1, g["label"]]
		draw_string_outline(font, c + Vector2(12, -12), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.8))
		draw_string(font, c + Vector2(12, -12), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COL_SEL if sel else Color.WHITE)
	# Startplek boot
	var sp := world_to_px(course["start"]["pos"])
	var sd := CourseLoader.compass_to_dir(float(course["start"]["heading"]))
	var sn := Vector2(-sd.y, sd.x)
	var boat := PackedVector2Array([sp + sd * 14.0, sp - sd * 9.0 - sn * 7.0, sp - sd * 9.0 + sn * 7.0])
	draw_colored_polygon(boat, COL_START)
	draw_polyline(PackedVector2Array([boat[0], boat[1], boat[2], boat[0]]), Color.WHITE, 1.5, true)
	draw_string_outline(font, sp + Vector2(12, 18), "Boot start", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
	draw_string(font, sp + Vector2(12, 18), "Boot start", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_START)


func set_wind_from(deg: float) -> void:
	_wind_from = deg
	queue_redraw()

var _wind_from: float = 225.0


func _draw_grid() -> void:
	var font := ThemeDB.fallback_font
	# Windpijl + N rechtsboven
	var wc := Vector2(size.x - 60.0, 70.0)
	draw_circle(wc, 38.0, Color(0, 0, 0, 0.35))
	var wto := -CourseLoader.compass_to_dir(deg_to_rad(_wind_from))   # waait náár
	draw_line(wc - wto * 26.0, wc + wto * 26.0, Color.WHITE, 3.0, true)
	var wn := Vector2(-wto.y, wto.x)
	draw_colored_polygon(PackedVector2Array([wc + wto * 30.0, wc + wto * 16.0 - wn * 8.0, wc + wto * 16.0 + wn * 8.0]), Color.WHITE)
	draw_string(font, wc + Vector2(-5, -42), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	draw_string(font, wc + Vector2(-30, 58), "wind %d°" % int(_wind_from), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	# Schaalbalk rechtsonder
	var meters_bar := 100.0 if px_per_m > 0.9 else (200.0 if px_per_m > 0.45 else 500.0)
	var p0 := Vector2(size.x - 40.0 - meters_bar * px_per_m, size.y - 30.0)
	draw_line(p0, p0 + Vector2(meters_bar * px_per_m, 0), Color.WHITE, 3.0)
	draw_string(font, p0 + Vector2(0, -8), "%d m" % int(meters_bar), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


## Eenmalig: land/water-kaart uit de land_sdf + landgebruik van plas.json (zelfde kleuren als de minikaart).
## De ondergrond alvast tekenen, op de bouwdraad van het laadscherm.
static func bereid_voor(lake_data: LakeData) -> void:
	if _base_tex == null:
		var kaart := CourseEditorMap.new()
		kaart.lake = lake_data
		kaart._build_base()
		kaart.free()


func _build_base() -> void:
	var n := lake.sdf_n
	var cell := lake.sdf_cell
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var pal: Array[Color] = [
		COL_WATER, Color(0.15, 0.27, 0.14), Color(0.28, 0.44, 0.20), Color(0.44, 0.43, 0.41),
		Color(0.59, 0.57, 0.51), Color(0.77, 0.71, 0.52), Color(0.67, 0.35, 0.24),
	]
	for j in range(n):
		var z := lake.sdf_min + float(j) * cell
		for i in range(n):
			var x := lake.sdf_min + float(i) * cell
			var s := lake.sdf_grid[j * n + i]
			var col: Color
			if s < 0.0:
				var depth := clampf(-s / 120.0, 0.0, 1.0)
				col = COL_WATER.lerp(Color(0.10, 0.22, 0.36), depth)
				if s > -6.0:
					col = col.lerp(Color(0.55, 0.70, 0.78), 0.5)
			else:
				col = pal[clampi(lake.lu_at(x, z), 1, pal.size() - 1)] if lake.has_lu else pal[1]
			img.set_pixel(i, j, col)
	_base_tex = ImageTexture.create_from_image(img)
	var lo := lake.sdf_min - cell * 0.5
	_base_rect = Rect2(Vector2(lo, lo), Vector2(cell * n, cell * n))
