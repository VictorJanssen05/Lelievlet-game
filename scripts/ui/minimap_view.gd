class_name MinimapView
extends Control
## Interactive minimap of the sailing area: pre-rendered land-use base, live gust/lull heatmap,
## local wind arrows, player boat marker, and click-to-enlarge toggle.

## Halve breedte van de kaart (m): de Kralingse Plas is kleiner dan het Veluwemeer.
var map_r := 760.0
const BASE_N := 256
const GUST_N := 72

var env: EnvState
var lake: LakeData
var phys: BoatPhysics
var enlarged: bool = false
## Optionele extra laag (bv. parkoers, WP-3.1): func(canvas: CanvasItem, origin_px: float, scale_px_per_m: float).
var overlay_cb: Callable = Callable()

var _base_tex: ImageTexture = null
var _gust_img: Image = null
var _gust_tex: ImageTexture = null
var _rij := 0
## Voorbij de sluis (Vaarroute) schuift de kaart met de boot mee.
const ROUTE_VANAF := -745.0
const ROUTE_R := 380.0
const ROUTE_CEL := 5.0
var _route_tex: ImageTexture = null


func setup(env_state: EnvState, lake_data: LakeData, boat_phys: BoatPhysics) -> void:
	env = env_state
	lake = lake_data
	phys = boat_phys
	if lake.kaart == Kaart.HARDERHAVEN:
		map_r = 1180.0
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_base_map()
	_gust_img = Image.create_empty(GUST_N, GUST_N, false, Image.FORMAT_RGBA8)
	_gust_tex = ImageTexture.create_from_image(_gust_img)
	update_gust_map()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		enlarged = not enlarged
		var sz := 340.0 if enlarged else 148.0
		custom_minimum_size = Vector2(sz, sz)
		size = Vector2(sz, sz)
		queue_redraw()
		accept_event()


func _build_base_map() -> void:
	var img := Image.create_empty(BASE_N, BASE_N, false, Image.FORMAT_RGBA8)
	var pal: Array[Color] = [
		Color(46.0 / 255.0, 92.0 / 255.0, 128.0 / 255.0),
		Color(38.0 / 255.0, 70.0 / 255.0, 36.0 / 255.0),
		Color(72.0 / 255.0, 112.0 / 255.0, 52.0 / 255.0),
		Color(112.0 / 255.0, 110.0 / 255.0, 104.0 / 255.0),
		Color(150.0 / 255.0, 146.0 / 255.0, 130.0 / 255.0),
		Color(196.0 / 255.0, 180.0 / 255.0, 132.0 / 255.0),
		Color(170.0 / 255.0, 90.0 / 255.0, 60.0 / 255.0),
	]
	for j in range(BASE_N):
		var z := (float(j) / float(BASE_N) * 2.0 - 1.0) * map_r
		for i in range(BASE_N):
			var x := (float(i) / float(BASE_N) * 2.0 - 1.0) * map_r
			var s := lake.land_sdf(x, z)
			var l := 0 if s < 0.0 else clampi(lake.lu_at(x, z), 0, pal.size() - 1)
			var c := pal[l]
			if s < 0.0:
				var edge := clampf(1.0 + s / 25.0, 0.0, 1.0) * 0.25
				c = Color(clampf(c.r + edge * 0.47, 0.0, 1.0), clampf(c.g + edge * 0.47, 0.0, 1.0), clampf(c.b + edge * 0.35, 0.0, 1.0), 1.0)
			img.set_pixel(i, j, c)
	_base_tex = ImageTexture.create_from_image(img)


func update_gust_map() -> void:
	_vlagen(0, GUST_N)


## Elk beeld een paar rijen: samen elke halve seconde een nieuwe kaart, zonder dat één beeld blijft hangen.
func ververs_vlagen() -> void:
	const RIJEN := 3
	_vlagen(_rij, mini(_rij + RIJEN, GUST_N))
	_rij = 0 if _rij + RIJEN >= GUST_N else _rij + RIJEN


func _vlagen(van: int, tot: int) -> void:
	if env == null or lake == null or _gust_img == null:
		return
	for j in range(van, tot):
		var z := ((float(j) + 0.5) / float(GUST_N) * 2.0 - 1.0) * map_r
		for i in range(GUST_N):
			var x := ((float(i) + 0.5) / float(GUST_N) * 2.0 - 1.0) * map_r
			if lake.land_sdf(x, z) > 0.0:
				_gust_img.set_pixel(i, j, Color(0, 0, 0, 0))
				continue
			var g := env.gust_at(x, z, env.sim_time)
			var d := clampf((g - 1.0) / 0.45, -1.0, 1.0)
			if d > 0.0:
				_gust_img.set_pixel(i, j, Color(8.0 / 255.0, 18.0 / 255.0, 48.0 / 255.0, 0.78 * d))
			else:
				_gust_img.set_pixel(i, j, Color(215.0 / 255.0, 235.0 / 255.0, 245.0 / 255.0, -0.66 * d))
	if tot == GUST_N:
		_gust_tex.update(_gust_img)


## Kaartje van de route, met rechts de strook van de plas tot aan de haven eraan vast.
func _maak_route_kaart() -> void:
	var bron := Image.new()
	bron.load_png_from_buffer(Vaarroute.kaart)
	bron.convert(Image.FORMAT_RGBA8)
	var x0 := Vaarroute.sdf_xf().x
	var z0 := Vaarroute.sdf_xf().y
	var van := int((Vaarroute.RAND_X - x0) / ROUTE_CEL)
	var img := Image.create_empty(van + 170, bron.get_height(), false, Image.FORMAT_RGBA8)
	img.fill(bron.get_pixel(0, 0))
	img.blit_rect(bron, Rect2i(0, 0, van, bron.get_height()), Vector2i.ZERO)
	for j in range(maxi(0, int((-1190.0 - z0) / ROUTE_CEL)), int((1190.0 - z0) / ROUTE_CEL)):
		for i in range(van, van + 170):
			if lake.land_sdf(x0 + (i + 0.5) * ROUTE_CEL, z0 + (j + 0.5) * ROUTE_CEL) < 0.0:
				img.set_pixel(i, j, Color8(58, 104, 140))
	_route_tex = ImageTexture.create_from_image(img)


func _draw_route(rect: Rect2) -> void:
	if _route_tex == null:
		_maak_route_kaart()
	var hoek := Vector2(Vaarroute.sdf_xf().x, Vaarroute.sdf_xf().y)
	var p := Vector2(phys.pos.x, phys.pos.z)
	var s := rect.size.x / (2.0 * ROUTE_R)
	draw_rect(rect, Color8(112, 116, 98))
	# alleen het deel van de kaart dat bestaat, anders schuift het beeld
	var vak := Rect2((p - hoek - Vector2.ONE * ROUTE_R) / ROUTE_CEL, Vector2.ONE * 2.0 * ROUTE_R / ROUTE_CEL)
	var heel := vak.intersection(Rect2(Vector2.ZERO, _route_tex.get_size()))
	draw_texture_rect_region(_route_tex, Rect2((heel.position - vak.position) * ROUTE_CEL * s, heel.size * ROUTE_CEL * s), heel)
	var midden := rect.size * 0.5
	var lijn: Array = Vaarroute.route["lijn"]
	for i in lijn.size() - 1:
		var a := (Vaarroute._v(lijn[i]) - p) * s + midden
		var b := (Vaarroute._v(lijn[i + 1]) - p) * s + midden
		var knip := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), PackedVector2Array([Vector2.ZERO, Vector2(rect.size.x, 0), rect.size, Vector2(0, rect.size.y)]))
		for k: PackedVector2Array in knip:
			draw_polyline(k, Color(1.0, 0.85, 0.35, 0.75), 1.6, true)
	for b: Dictionary in Vaarroute.bruggen:
		var q: Vector2 = ((b["midden"] as Vector2) - p) * s + midden
		if rect.grow(-4.0).has_point(q):
			draw_rect(Rect2(q - Vector2.ONE * 2.5, Vector2.ONE * 5.0), Color(0.95, 0.45, 0.2))


func _draw() -> void:
	if _base_tex == null or phys == null or env == null:
		return
	var rect := Rect2(Vector2.ZERO, size)
	if lake.route != null and phys.pos.x < ROUTE_VANAF:
		_draw_route(rect)
		_draw_boot(size * 0.5)
		return
	draw_texture_rect(_base_tex, rect, false)
	if _gust_tex != null:
		draw_texture_rect(_gust_tex, rect, false)

	var w := size.x
	var s := w / (2.0 * map_r)
	var o := w * 0.5

	# Local wind direction arrows over water
	var step := 10
	for j in range(5, GUST_N, step):
		var z := (float(j) / float(GUST_N) * 2.0 - 1.0) * map_r
		for i in range(5, GUST_N, step):
			var x := (float(i) / float(GUST_N) * 2.0 - 1.0) * map_r
			if lake.land_sdf(x, z) > -15.0:
				continue
			var wv := env.wind_vec_at(x, z, env.sim_time)
			var cp := Vector2(o + x * s, o + z * s)
			var p0 := cp - wv * 4.5
			var p1 := cp + wv * 4.5
			draw_line(p0, p1, Color(1, 1, 1, 0.5), 1.0, true)

	if not lake.grens.is_empty():      # tot hier loopt het oefengebied
		var rand := PackedVector2Array()
		for p: Vector2 in lake.grens:
			rand.append(Vector2(o, o) + p * s)
		rand.append(rand[0])
		draw_polyline(rand, Color(1.0, 0.85, 0.35, 0.7), 1.4, true)

	if overlay_cb.is_valid():
		overlay_cb.call(self, o, s)

	_draw_boot(Vector2(o + phys.pos.x * s, o + phys.pos.z * s))


func _draw_boot(bp: Vector2) -> void:
	var w := size.x
	var rect := Rect2(Vector2.ZERO, size)
	# Player boat red triangle
	var fwd := phys.get_forward_xz()
	var b_ang := atan2(fwd.z, fwd.x)
	var dir := Vector2(cos(b_ang), sin(b_ang))
	var perp := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([bp + dir * 7.5, bp - dir * 5.5 - perp * 4.5, bp - dir * 5.5 + perp * 4.5])
	draw_colored_polygon(tri, Color.html("#ff4a2e"))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color.WHITE, 1.4, true)

	# Global wind arrow (top right)
	var gw := env.wind_vec()
	var wc := Vector2(w - 20.0, 20.0)
	var wa0 := wc - gw * 10.0
	var wa1 := wc + gw * 10.0
	var wp := Vector2(-gw.y, gw.x)
	draw_line(wa0, wa1, Color.WHITE, 2.2, true)
	draw_line(wa1 - gw * 5.0 - wp * 4.0, wa1, Color.WHITE, 2.2, true)
	draw_line(wa1 - gw * 5.0 + wp * 4.0, wa1, Color.WHITE, 2.2, true)

	# North label + frame border
	draw_string(ThemeDB.fallback_font, Vector2(8.0, 18.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	draw_rect(rect, Color(1, 1, 1, 0.3), false, 2.0)
