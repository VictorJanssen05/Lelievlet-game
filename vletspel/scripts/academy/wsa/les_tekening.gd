class_name LesTekening
extends Control
## Bewegend plaatje bij de uitleg: een bootje van bovenaf dat de manoeuvre voordoet. De wind komt altijd van boven.
## Wat er te zien is, staat bij de kaart in data/leerlijn/*.json ("tekening"):
##   pad / pad2   route van de boot (en een tweede boot), punten in een vak van -8..8, y omhoog = de wind in
##   schoot       "los" = de zeilen wapperen          zeil   "neer" = geen zeil
##   steiger, boei, pop   plek van een steiger (links-midden-rechts), boei of drenkeling
##   geul         breedte van de vaargeul              vlaag  plek van een windvlaag
##   achteruit, vaan, koersen, onderdeel ("mast", "giek", "grootzeil", "fok", "roer", "schoot", "zwaard")

const WATER := Color("#1f6a94")
const LICHT := Color("#4fa3cb")
const HOUT := Color("#c99554")
const ROMP := Color("#fff8ec")
const ZEIL := Color("#d8493a")
const FOK := Color("#ef7b5f")
const RIJDT := 5.5       # s per rondje
const WACHT := 1.2

var d := {}
var _t := 0.0


func _init() -> void:
	clip_contents = true
	custom_minimum_size = Vector2(380, 330)


func toon(wat: Dictionary) -> void:
	d = wat
	_t = 0.0
	queue_redraw()


func _process(dt: float) -> void:
	if is_visible_in_tree():
		_t += dt
		queue_redraw()


func _px(p: Vector2) -> Vector2:
	return size * 0.5 + Vector2(p.x, -p.y) * _schaal()


func _schaal() -> float:
	return minf(size.x, size.y) / 19.0


static func _punt(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _draw() -> void:
	draw_style_box(MenuStijl.vak(WATER, 16, 0), Rect2(Vector2.ZERO, size))
	if d.has("onderdeel"):
		_zijkant(str(d["onderdeel"]))
		return
	for i in 14:      # golfjes
		var p := Vector2(fposmod(i * 97.3 + 20.0, size.x), fposmod(i * 61.7 + _t * 9.0, size.y))
		draw_arc(p, 9.0, PI * 1.15, PI * 1.85, 8, Color(LICHT, 0.4), 2.0, true)
	if d.has("koersen"):
		_koersen()
		return
	var k := _schaal()
	if d.has("vlaag"):
		draw_circle(_px(_punt(d["vlaag"]) + Vector2(0, -0.4 * sin(_t))), 3.0 * k, Color(0.03, 0.12, 0.22, 0.45))
	if d.has("geul"):
		for x: float in [-float(d["geul"]), float(d["geul"])]:
			for y in range(-8, 9, 4):
				_boei(Vector2(x, y), Color("#d8493a") if x < 0.0 else Color("#2fa35c"), 0.45)
	if d.has("steiger"):
		var m := _punt(d["steiger"])
		var kant := signf(m.y)
		var r := Rect2(_px(m + Vector2(-6.5, 1.1)), Vector2(13.0, 1.6) * k)
		draw_style_box(MenuStijl.vak(HOUT, 4, 0), r)
		for i in 9:
			var x := r.position.x + r.size.x * (i + 0.5) / 9.0
			draw_line(Vector2(x, r.position.y + 2), Vector2(x, r.end.y - 2), HOUT.darkened(0.2), 1.5)
		draw_rect(Rect2(_px(m + Vector2(-0.4, -0.5 * kant + 0.45)), Vector2(0.8, 0.5) * k), Color("#ff8a1f"))
	if d.has("boei"):
		_boei(_punt(d["boei"]), MenuStijl.GEEL, 0.7)
	if d.has("pop"):
		var p := _px(_punt(d["pop"]))
		draw_circle(p, 0.75 * k, Color("#ff7a18"))
		draw_circle(p, 0.36 * k, Color("#f3cda4"))
		draw_arc(p, (1.1 + 0.3 * sin(_t * 3.0)) * k, 0, TAU, 24, Color(1, 1, 1, 0.5), 2.0, true)
	for naam: String in ["pad2", "pad"]:
		if d.has(naam):
			_rijd(d[naam], naam == "pad2")
	_windpijl()


func _windpijl() -> void:
	var y := 8.0 + 5.0 * absf(sin(_t * 1.6))
	for x: float in [size.x - 34.0, size.x - 54.0, size.x - 14.0]:
		var hoog := y + (6.0 if x == size.x - 34.0 else 0.0)
		draw_line(Vector2(x, hoog), Vector2(x, hoog + 26.0), Color(1, 1, 1, 0.85), 3.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6, hoog + 24), Vector2(x + 6, hoog + 24), Vector2(x, hoog + 34)]), Color(1, 1, 1, 0.85))
	draw_string(MenuStijl.letter(true), Vector2(size.x - 64.0, 66.0), "WIND", HORIZONTAL_ALIGNMENT_CENTER, 60, 15, Color.WHITE)


func _boei(p: Vector2, kleur: Color, r: float) -> void:
	draw_circle(_px(p), r * _schaal(), kleur.darkened(0.25))
	draw_circle(_px(p), r * 0.62 * _schaal(), kleur)


## Boot over een vloeiende lijn door de punten, met de koers van de lijn.
func _rijd(punten: Array, tweede: bool) -> void:
	var c := Curve2D.new()
	c.bake_interval = 0.2
	for i in punten.size():
		var p := _punt(punten[i])
		var t := (_punt(punten[mini(i + 1, punten.size() - 1)]) - _punt(punten[maxi(i - 1, 0)])) / 6.0
		c.add_point(p, -t, t)
	var lijn := PackedVector2Array()
	for p in c.get_baked_points():
		lijn.append(_px(p))
	for i in range(0, lijn.size() - 3, 5):
		draw_line(lijn[i], lijn[i + 2], Color(1, 1, 1, 0.55), 2.5, true)
	var f := smoothstep(0.0, 1.0, clampf(fposmod(_t, RIJDT + WACHT) / RIJDT, 0.0, 1.0)) if punten.size() > 1 else 0.0
	var ver := c.get_baked_length()
	var hier := c.sample_baked(ver * f)
	var voor := c.sample_baked(minf(ver, ver * f + 0.5))
	var na := c.sample_baked(maxf(0.0, ver * f - 0.5))
	var richting := (voor - na).normalized() * (-1.0 if d.get("achteruit", false) and not tweede else 1.0)
	_boot(hier, richting, Color("#7fb7ff") if tweede else ZEIL)


## boeg = richting in het vlak (y omhoog). De zeilen staan aan lij, verder uit naarmate de wind meer van achteren komt.
func _boot(p: Vector2, boeg: Vector2, kleur: Color) -> void:
	var k := _schaal()
	var rel := rad_to_deg(atan2(boeg.x, boeg.y))
	draw_set_transform(_px(p), deg_to_rad(rel), Vector2.ONE * k * 1.25)      # daarna: -y = vooruit, +x = stuurboord
	var romp := PackedVector2Array([Vector2(0, -2.0), Vector2(0.55, -1.2), Vector2(0.75, 0.0), Vector2(0.6, 1.6), Vector2(-0.6, 1.6), Vector2(-0.75, 0.0), Vector2(-0.55, -1.2)])
	draw_colored_polygon(romp, ROMP)
	draw_polyline(romp + PackedVector2Array([romp[0]]), Color("#20485f"), 0.12, true)
	draw_circle(Vector2(0.0, 1.05), 0.3, Color("#f3cda4"))
	if d.get("zeil", "") != "neer":
		var los: bool = d.get("schoot", "") == "los"
		var lij := 1.0 if rel >= 0.0 else -1.0
		var uit := deg_to_rad(lerpf(8.0, 82.0, clampf((absf(rel) - 45.0) / 125.0, 0.0, 1.0)))
		if absf(rel) < 25.0 or los:      # wappert recht van de wind af
			uit = deg_to_rad(minf(absf(rel), 85.0)) + 0.12 * sin(_t * 14.0)
		_zeil(Vector2(0, -0.65), uit * lij, 2.1, 0.0 if los or absf(rel) < 25.0 else 0.38 * lij, kleur)
		_zeil(Vector2(0, -1.95), uit * lij * 0.9, 1.25, 0.0 if los or absf(rel) < 25.0 else 0.25 * lij, kleur.lightened(0.25))
	draw_circle(Vector2(0, -0.65), 0.16, Color("#5b3a1c"))
	if d.get("vaan", false):
		draw_set_transform(_px(p), 0.0, Vector2.ONE * k)      # het vaantje wijst naar de wind
		var w := sin(_t * 3.0) * 0.12
		draw_line(Vector2(0, 0.9), Vector2(w, -1.7), MenuStijl.GEEL, 0.22, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-0.5, -1.6), Vector2(0.5, -1.6), Vector2(w, -2.7)]), MenuStijl.GEEL)
	draw_set_transform(Vector2.ZERO)


func _zeil(mast: Vector2, hoek: float, lang: float, bol: float, kleur: Color) -> void:
	var r := Vector2(sin(hoek), cos(hoek))
	var dwars := Vector2(r.y, -r.x)
	var pts := PackedVector2Array()
	for i in 9:
		var f := i / 8.0
		pts.append(mast + r * lang * f + dwars * bol * sin(PI * f) * 1.0)
	draw_polyline(pts, kleur.darkened(0.25), 0.34, true)
	draw_polyline(pts, kleur, 0.22, true)


## Waaier met de koersen; het rode stuk kun je niet bezeilen.
func _koersen() -> void:
	var m := size * 0.5 + Vector2(-42, 6)
	var r := minf(size.x, size.y) * 0.37
	for z: Array in [[-42, 42, "#d8493a", ""], [42, 78, "#e8a33a", "aan de wind"], [78, 102, "#f2d24a", "halve wind"], [102, 165, "#5fbf72", "ruime wind"], [165, 195, "#3fa7d6", "voor de wind"],
			[195, 258, "#5fbf72", ""], [258, 282, "#f2d24a", ""], [282, 318, "#e8a33a", ""]]:
		var pts := PackedVector2Array([m])
		for i in 13:
			var a := deg_to_rad(lerpf(z[0], z[1], i / 12.0))
			pts.append(m + Vector2(sin(a), -cos(a)) * r)
		draw_colored_polygon(pts, Color(z[2]))
		if z[3] != "":
			var a := deg_to_rad((z[0] + z[1]) * 0.5)
			var bij := m + Vector2(sin(a), -cos(a)) * (r + 12.0)
			var breed := MenuStijl.letter(true).get_string_size(z[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(MenuStijl.letter(true), bij + Vector2(-breed * 0.5 if z[0] == 165 else 0.0, 14.0 if z[0] == 165 else 5.0), z[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	draw_string(MenuStijl.letter(true), m + Vector2(-50, -r * 0.62), "kan niet", HORIZONTAL_ALIGNMENT_CENTER, 100, 16, Color.WHITE)
	var hoek := 100.0 + 58.0 * sin(_t * 0.7)
	_boot(Vector2((m.x - size.x * 0.5) / _schaal(), -(m.y - size.y * 0.5) / _schaal()), Vector2(sin(deg_to_rad(hoek)), cos(deg_to_rad(hoek))), ZEIL)
	_windpijl()


## De vlet van opzij, met één onderdeel geel en knipperend.
func _zijkant(welk: String) -> void:
	draw_style_box(MenuStijl.vak(Color("#9fd0ea"), 16, 0), Rect2(Vector2.ZERO, size))
	var k := minf(size.x, size.y) / 100.0
	draw_set_transform(size * 0.5 + Vector2(0, 6) * k, 0.0, Vector2.ONE * k)
	var fel := MenuStijl.GEEL.lerp(Color("#ff8a1f"), 0.5 + 0.5 * sin(_t * 5.0))
	var kl := func(naam: String, gewoon: Color) -> Color: return fel if naam == welk else gewoon
	var w := size / k
	draw_rect(Rect2(-w.x, 26, w.x * 2.0, 80), WATER)
	draw_colored_polygon(PackedVector2Array([Vector2(2, 30), Vector2(14, 30), Vector2(10, 46), Vector2(0, 46)]), kl.call("zwaard", Color("#48606e")))
	draw_colored_polygon(PackedVector2Array([Vector2(-41, 14), Vector2(-36, 14), Vector2(-35, 40), Vector2(-43, 40)]), kl.call("roer", Color("#8a5a2c")))
	draw_line(Vector2(-38, 14), Vector2(-24, 11), kl.call("roer", Color("#8a5a2c")), 2.2, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-37, 15), Vector2(40, 12), Vector2(34, 29), Vector2(-33, 30)]), ROMP)
	draw_line(Vector2(-37, 15.5), Vector2(40, 12.5), Color("#20485f"), 2.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(8, 4), Vector2(8, -30), Vector2(-17, -47), Vector2(-31, 5)]), kl.call("grootzeil", ZEIL))
	draw_colored_polygon(PackedVector2Array([Vector2(12, 6), Vector2(11, -29), Vector2(38, 9)]), kl.call("fok", FOK))
	draw_line(Vector2(10, 14), Vector2(10, -34), kl.call("mast", Color("#7a4a1e")), 3.0, true)
	draw_line(Vector2(9, 6), Vector2(-33, 7), kl.call("giek", Color("#7a4a1e")), 2.8, true)
	draw_line(Vector2(-26, 8), Vector2(-20, 18), kl.call("schoot", Color("#f7f0dc")), 1.8, true)
	draw_line(Vector2(13, 7), Vector2(-4, 15), kl.call("schoot", Color("#f7f0dc")), 1.8, true)
	draw_set_transform(Vector2.ZERO)
