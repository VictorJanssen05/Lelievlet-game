class_name SailArt
## Drawing of the lelievlet sails (Dacron) and the lines that hold them to the spars.
##
## Textures (1024 px, in the sail's own plane, metres -> pixels like the mesh UVs):
##   albedo: cloth colour, cross-cut panels with double-stitched seams, black edge tape with stainless
##           eyelets (mainsail: luff, foot and head; jib: luff only), Dacron hems on the free edges,
##           batten pockets on the mainsail leech, corner patches, lily and sail number.
##   dikte:  1 = single cloth, lower = more layers (seams, hems, tape, pockets, patches), 0 = metal eye.
##           The sail shader lets the sun shine through by this, so double layers show up against the light.
## Lines (3D, ropes): marling on boom and gaff through every eyelet of foot and head, and the lacing
## line round the mast through the luff eyelets, with a gap between luff and mast.

const S := 1024
const TAPE_M := 0.035        # black tape on the edges (m)
const HEM_M := 0.025         # Dacron hem on the free edges
const PANEL_M := 0.75        # panel width (cross-cut)
const OOG_AFSTAND := 0.28    # eyelet spacing along taped edges (m)
const LIJN_R := 0.003        # marling / lacing line radius

const ZWART := Color(0.035, 0.035, 0.04)
const RVS := Color(0.80, 0.81, 0.83)
const WIT := Color(0.965, 0.95, 0.92)

static var _cache := {}


## Eyelet positions (0..1 along an edge of this length), corners included.
static func oog_t(lengte: float) -> Array[float]:
	var n := maxi(2, int(ceilf(lengte / OOG_AFSTAND)))
	var out: Array[float] = []
	for i in range(n + 1):
		out.append(float(i) / float(n))
	return out


# ------------------------------------------------------------------------------- textures

## Mainsail: corners [tack, clew, peak, throat] in the sail frame (metres), frame from
## BoatBuilder._sail_uv_frame. Returns [albedo, dikte] ImageTextures.
## spiegel: for the starboard face (back mesh, whose UVs run 1 - u). Letters are always drawn
## mirrored in the image: both faces show the image flipped, so the number reads right on both.
static func grootzeil(corners: Array, frame: Dictionary, kleur: Color, logo: bool, spiegel: bool, nummer := "95", schouw := false) -> Array:
	var key := "G%s%s%s%s%s%s%s" % [str(corners), str(frame), kleur.to_html(), logo, spiegel, nummer, schouw]
	if _cache.has(key):
		return _cache[key]
	var t := _Tekening.new(frame, spiegel)
	var a: Vector2 = _v(corners[0]); var b: Vector2 = _v(corners[1]); var c: Vector2 = _v(corners[2]); var d: Vector2 = _v(corners[3])
	t.vul(kleur)
	t.banen(minf(a.y, b.y), maxf(c.y, d.y), kleur)
	# hoekversterkingen
	for hoek in [[a, b, d], [b, a, c], [c, d, b], [d, c, a]]:
		t.hoeklap(hoek[0], hoek[1], hoek[2], kleur)
	# drie latzakken (zwart, op een wit zeil wit) op het achterlijk (b -> c), evenwijdig aan de giek, naar binnen (zoals op de foto)
	var leech := (c - b)
	var binnen := Vector2(-leech.y, leech.x).normalized()
	if binnen.dot((a + d) * 0.5 - b) < 0.0:
		binnen = -binnen
	var naar_mast := Vector2(signf(a.x - b.x), 0.0)
	for f: float in ([] if schouw else [0.25, 0.5, 0.75]):      # de schouw heeft geen latten
		var p := b + leech * f
		t.strook(p, p + naar_mast * 0.6, 0.025, t.tape, maxf(0.25, t.tape_d))
	# rij rifogen ca. 0,7 m boven het onderlijk, met een rond versterkingslapje
	var ry := minf(a.y, b.y) + 0.72
	var rx0 := a.x - naar_mast.x * 0.45
	var rx1 := _x_op(b, c, ry) + naar_mast.x * 0.5
	var n_rif := maxi(2, int(roundf(absf(rx1 - rx0) / 0.5)))
	for i in range(n_rif + 1):
		var rp := Vector2(lerpf(rx0, rx1, float(i) / n_rif), ry)
		t.lapje(rp, 0.035, kleur)
		t.oog(rp, 0.009)
	# zeilmakerslabel bij de hals
	t.label(a + Vector2(-naar_mast.x * 0.35, 0.22))
	# zoom van Dacron op het achterlijk, zwarte tape met rvs ogen op voorlijk, onderlijk en bovenlijk
	t.rand(b, c, HEM_M, kleur.darkened(0.12), 0.5, binnen)
	if schouw:      # losse broek: het onderlijk heeft een gewone zoom
		t.rand(a, b, HEM_M, kleur.darkened(0.12), 0.5, _naar_binnen(a, b, (a + b + c + d) * 0.25))
	for rnd in ([[a, d], [d, c]] if schouw else [[a, d], [a, b], [d, c]]):
		var p0: Vector2 = rnd[0]; var p1: Vector2 = rnd[1]
		var inw := _naar_binnen(p0, p1, (a + b + c + d) * 0.25)
		t.rand(p0, p1, TAPE_M, t.tape, t.tape_d, inw)
		for f: float in oog_t(p0.distance_to(p1)):
			t.oog(p0.lerp(p1, f) + inw * TAPE_M * 0.5, 0.011 if (f > 0.0 and f < 1.0) else 0.02)
	if logo and schouw:
		# naar de foto's: grote lelie zonder V op ~60 % van de hoogte, het nummer eronder
		var hs := c.y - minf(a.y, b.y)
		for q: Array in [[0.60, true], [0.47, false]]:
			var qy := minf(a.y, b.y) + hs * float(q[0])
			var mid := Vector2(lerpf(_x_voor(a, d, c, qy), _x_op(b, c, qy), 0.5), qy)
			if q[1]:
				t.lelie(mid, 0.95, false)
			else:
				t.nummer(mid, 0.36, nummer)
	elif logo:
		# zoals op de foto: lelie met de V eronder op ~72 % van de hoogte, midden tussen gaffel en achterlijk;
		# het nummer daaronder op ~60 %, iets naar het achterlijk
		var y0 := minf(a.y, b.y)
		var hoog := c.y - y0
		var ly := y0 + hoog * 0.72
		var ny := y0 + hoog * 0.585
		t.lelie(Vector2(0.5 * (_x_voor(a, d, c, ly) + _x_op(b, c, ly)), ly), 0.46)
		t.nummer(Vector2(lerpf(_x_voor(a, d, c, ny), _x_op(b, c, ny), 0.55), ny), 0.30 if nummer.length() <= 3 else 0.26, nummer)
	var res := t.klaar()
	_cache[key] = res
	return res


## Jib: corners [tack, clew, head] in its own plane (metres). Black tape and eyelets on the luff only.
static func fok(corners: Array, frame: Dictionary, kleur: Color, spiegel: bool) -> Array:
	var key := "F%s%s%s%s" % [str(corners), str(frame), kleur.to_html(), spiegel]
	if _cache.has(key):
		return _cache[key]
	var t := _Tekening.new(frame, spiegel)
	var a: Vector2 = _v(corners[0]); var b: Vector2 = _v(corners[1]); var h: Vector2 = _v(corners[2])
	var mid := (a + b + h) / 3.0
	t.vul(kleur)
	t.banen(minf(a.y, b.y), h.y, kleur)
	for hoek in [[a, b, h], [b, a, h], [h, a, b]]:
		t.hoeklap(hoek[0], hoek[1], hoek[2], kleur)
	t.rand(a, b, HEM_M, kleur.darkened(0.12), 0.5, _naar_binnen(a, b, mid))
	t.rand(b, h, HEM_M, kleur.darkened(0.12), 0.5, _naar_binnen(b, h, mid))
	var inw := _naar_binnen(a, h, mid)
	t.rand(a, h, TAPE_M, t.tape, t.tape_d, inw)
	for f: float in oog_t(a.distance_to(h)):
		t.oog(a.lerp(h, f) + inw * TAPE_M * 0.5, 0.011 if (f > 0.0 and f < 1.0) else 0.02)
	t.label(a + (b - a).normalized() * 0.3 + inw * 0.15)
	var res := t.klaar()
	_cache[key] = res
	return res


## x of the edge p0-p1 at height y
static func _x_op(p0: Vector2, p1: Vector2, y: float) -> float:
	if absf(p1.y - p0.y) < 1e-6:
		return p0.x
	return lerpf(p0.x, p1.x, clampf((y - p0.y) / (p1.y - p0.y), 0.0, 1.0))


## x of the front edge of the mainsail at height y: luff (tack a -> throat d), above the throat the head (d -> peak c)
static func _x_voor(a: Vector2, d: Vector2, c: Vector2, y: float) -> float:
	return _x_op(a, d, y) if y <= d.y else _x_op(d, c, y)


static func _v(p: Variant) -> Vector2:
	if p is Vector2:
		return p
	return Vector2(float(p[0]), float(p[1]))


static func _naar_binnen(p0: Vector2, p1: Vector2, mid: Vector2) -> Vector2:
	var e := (p1 - p0)
	var n := Vector2(-e.y, e.x).normalized()
	return n if n.dot(mid - p0) > 0.0 else -n


class _Tekening:
	var alb: Image
	var inkt := SailArt.WIT      # lelie en nummer
	var tape := SailArt.ZWART    # tape op de randen en latzakken
	var tape_d := 0.15           # hoeveel licht die doorlaten (dikte)
	var stiksel := 0.14          # zoveel donkerder zijn de stiknaden
	var dik: Image
	var x0: float
	var y0: float
	var sch: float
	var spiegel: bool

	func _init(frame: Dictionary, p_spiegel: bool) -> void:
		alb = Image.create_empty(SailArt.S, SailArt.S, false, Image.FORMAT_RGBA8)
		dik = Image.create_empty(SailArt.S, SailArt.S, false, Image.FORMAT_R8)
		x0 = float(frame["x0"]); y0 = float(frame["y0"]); sch = float(frame["s"])
		spiegel = p_spiegel

	## metres (sail frame) -> pixel
	func px(p: Vector2) -> Vector2:
		var u := (p.x - x0) / sch
		if spiegel:
			u = 1.0 - u
		return Vector2(u * SailArt.S, (1.0 - (p.y - y0) / sch) * SailArt.S)

	func m(len_m: float) -> float:
		return len_m / sch * SailArt.S

	func vul(k: Color) -> void:
		if k.get_luminance() > 0.93:      # een wit zeil (zeilschool): lelie en nummer zwart, latten, randen en naden wit zoals het doek
			inkt = SailArt.ZWART
			tape = k.darkened(0.03)
			tape_d = 0.6
			stiksel = 0.05
		alb.fill(k)
		dik.fill(Color(1, 1, 1))

	## Cross-cut panels: slightly different shade per panel, seams with a double stitch, double cloth.
	func banen(y_onder: float, y_boven: float, k: Color) -> void:
		var y := y_onder + SailArt.PANEL_M
		var i := 0
		while y < y_boven:
			var py := int(px(Vector2(0.0, y)).y)
			var hb := maxi(3, int(m(0.02)))
			var height := maxi(1, roundi(m(SailArt.PANEL_M)))
			# Fractional shade differences between successive rolls of cloth.
			var panel := k.darkened(0.011 + 0.009 * sin(2.4 * i))
			alb.fill_rect(Rect2i(0, py, SailArt.S, mini(height, SailArt.S - py)), panel)
			alb.fill_rect(Rect2i(0, py - hb, SailArt.S, hb), k.darkened(0.015 if i % 2 == 0 else 0.0))
			alb.fill_rect(Rect2i(0, py - hb, SailArt.S, 1), k.darkened(stiksel))
			alb.fill_rect(Rect2i(0, py - 1, SailArt.S, 1), k.darkened(stiksel))
			dik.fill_rect(Rect2i(0, py - hb, SailArt.S, hb), Color(0.55, 0, 0))
			y += SailArt.PANEL_M
			i += 1

	## Triangular corner patch in three layers.
	func hoeklap(h: Vector2, p1: Vector2, p2: Vector2, k: Color) -> void:
		for laag: float in [0.42, 0.30, 0.18]:
			var l := float(laag)
			var q1 := h + (p1 - h).normalized() * l
			var q2 := h + (p2 - h).normalized() * l
			var pts := PackedVector2Array([px(h), px(q1), px(q2)])
			BoatBuilder._draw_filled_poly(alb, pts, Color(k.darkened(0.12), 0.35))
			BoatBuilder._draw_filled_poly(dik, pts, Color(0, 0, 0, 0.3))

	## Edge band of width w (m) on the inside of the edge p0-p1.
	func rand(p0: Vector2, p1: Vector2, w: float, k: Color, d: float, inw: Vector2) -> void:
		var q0 := p0 + inw * w
		var q1 := p1 + inw * w
		var o0 := p0 - inw * w
		var o1 := p1 - inw * w
		var pts := PackedVector2Array([px(o0), px(o1), px(q1), px(q0)])
		BoatBuilder._draw_filled_poly(alb, pts, k)
		BoatBuilder._draw_filled_poly(dik, pts, Color(d, 0, 0))

	## Strip (batten pocket) from p0 to p1, half width hw.
	func strook(p0: Vector2, p1: Vector2, hw: float, k: Color, d: float) -> void:
		var e := (p1 - p0).normalized()
		var n := Vector2(-e.y, e.x) * hw
		var pts := PackedVector2Array([px(p0 + n), px(p1 + n), px(p1 - n), px(p0 - n)])
		BoatBuilder._draw_filled_poly(alb, pts, k)
		BoatBuilder._draw_filled_poly(dik, pts, Color(d, 0, 0))

	## Stainless eyelet: ring with a hole, blocks the light completely.
	func oog(p: Vector2, r: float) -> void:
		var c := px(p)
		var rp := maxf(2.2, m(r))
		BoatBuilder._draw_thick_line(alb, c, c, SailArt.RVS, rp)
		BoatBuilder._draw_thick_line(alb, c, c, Color(0.1, 0.1, 0.11), rp * 0.5)
		BoatBuilder._draw_thick_line(dik, c, c, Color(0, 0, 0), rp)

	## Lily (h_m = height of lily + V) with the V-shaped band under it, as on the lelievlet sails.
	func lelie(p: Vector2, h_m: float, met_v := true) -> void:
		var c := px(p)
		var lh := h_m * 0.62
		var sc := m(lh) / 72.0
		var top := c.y - m(h_m) * 0.5
		BoatBuilder._draw_fleur_de_lis(alb, c.x, top + m(lh) * 0.95, sc, inkt)
		BoatBuilder._draw_fleur_de_lis(dik, c.x, top + m(lh) * 0.95, sc, Color(0.8, 0, 0))
		if not met_v:
			return
		# V: two bands from the sides of the lily's foot down to a point under it
		var w := m(h_m) * 0.32
		var vy0 := top + m(lh) * 1.45
		var vy1 := vy0 + m(h_m) * 0.24
		var dikte := maxf(2.0, m(0.022))
		for img: Image in [alb, dik]:
			var kl: Color = inkt if img == alb else Color(0.8, 0, 0)
			BoatBuilder._draw_thick_line(img, Vector2(c.x - w, vy0), Vector2(c.x, vy1), kl, dikte)
			BoatBuilder._draw_thick_line(img, Vector2(c.x + w, vy0), Vector2(c.x, vy1), kl, dikte)

	## Small round reinforcing patch (around a reef eyelet).
	func lapje(p: Vector2, r_m: float, k: Color) -> void:
		var c := px(p)
		BoatBuilder._draw_thick_line(alb, c, c, k.darkened(0.12), m(r_m))
		BoatBuilder._draw_thick_line(dik, c, c, Color(0.55, 0, 0), m(r_m))

	## Sailmaker's label: small white patch with a red and a blue stripe.
	func label(p: Vector2) -> void:
		var c := px(p)
		var w := m(0.13)
		var h := m(0.06)
		var r := Rect2i(int(c.x - w * 0.5), int(c.y - h * 0.5), int(w), int(h))
		alb.fill_rect(r, SailArt.WIT)
		alb.fill_rect(Rect2i(r.position.x, r.position.y + int(h * 0.55), r.size.x, maxi(1, int(h * 0.18))), Color(0.75, 0.1, 0.1))
		alb.fill_rect(Rect2i(r.position.x, r.position.y + int(h * 0.75), r.size.x, maxi(1, int(h * 0.18))), Color(0.1, 0.2, 0.6))
		dik.fill_rect(r, Color(0.6, 0, 0))

	func nummer(p: Vector2, h_m: float, tekst: String) -> void:
		var c := px(p)
		BoatBuilder._draw_sail_number(alb, c.x, c.y, m(h_m), true, inkt, tekst)
		BoatBuilder._draw_sail_number(dik, c.x, c.y, m(h_m), true, Color(0.8, 0, 0), tekst)

	func klaar() -> Array:
		alb.generate_mipmaps()
		dik.generate_mipmaps()
		return [ImageTexture.create_from_image(alb), ImageTexture.create_from_image(dik)]


# ------------------------------------------------------------------------------- lines

## Tube mesh along polylines (each an Array of Vector3), 6 sides. UV: x = around (0..1), y = metres
## along the line (for the rope shader).
static func buizen(lijnen: Array, r: float = LIJN_R) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zijden := 6
	for lijn: Array in lijnen:
		var lengte := 0.0
		var n1 := Vector3.ZERO
		for i in range(lijn.size() - 1):
			var p0: Vector3 = lijn[i]
			var p1: Vector3 = lijn[i + 1]
			var ax := p1 - p0
			var l := ax.length()
			if l < 1e-6:
				continue
			ax /= l
			# carry the side vector along so the tube does not twist between segments
			if n1 == Vector3.ZERO or absf(n1.dot(ax)) > 0.95:
				n1 = ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
			n1 = (n1 - ax * n1.dot(ax)).normalized()
			var n2 := ax.cross(n1)
			for k in range(zijden):
				var u0 := float(k) / zijden
				var u1 := float(k + 1) / zijden
				var d0 := n1 * cos(u0 * TAU) + n2 * sin(u0 * TAU)
				var d1 := n1 * cos(u1 * TAU) + n2 * sin(u1 * TAU)
				for v in [[p0, d0, u0, lengte], [p1, d0, u0, lengte + l], [p1, d1, u1, lengte + l],
						[p0, d0, u0, lengte], [p1, d1, u1, lengte + l], [p0, d1, u1, lengte]]:
					st.set_normal(v[1])
					st.set_uv(Vector2(v[2], v[3]))
					st.add_vertex(v[0] + v[1] * r)
			lengte += l
	st.generate_tangents()
	return st.commit()


## Marling (marlsteek) along a spar, in the spar's own frame: s = along the spar, u = from the spar
## axis towards the sail, w = across. Every eyelet sits at (s_i, oog_u, 0). At each eyelet the line
## goes tight round the spar and through the eyelet (a turn that hugs the wood and the bolt of the
## sail), then crosses under its own standing part and runs along the far side to the next eyelet.
## spar_r = radius of the wood; returns one polyline, in (s, u, w).
static func marlsteek(ss: Array, oog_u: float, spar_r: float) -> Array:
	var r := spar_r + LIJN_R
	var th := acos(clampf(r / oog_u, -1.0, 1.0))      # tangent from the eyelet to the spar
	var lijn := []
	for i in range(ss.size()):
		var s0: float = ss[i]
		# from the eyelet down the -w side, round the far side of the spar, up the +w side, back through it
		lijn.append(Vector3(s0, oog_u, -0.002))
		var n := 14
		for k in range(n + 1):
			var a := lerpf(-th, -TAU + th, float(k) / n)        # angle from +u, round through -u
			lijn.append(Vector3(s0 + 0.02 * signf(ss[ss.size() - 1] - ss[0]) * float(k) / n, r * cos(a), r * sin(a)))
		lijn.append(Vector3(s0, oog_u, 0.002))
		if i + 1 < ss.size():
			# under the standing part (the hitch) and along the -w side of the spar to the next eyelet
			var s1: float = ss[i + 1]
			var a2 := -th - 0.35
			lijn.append(Vector3(s0 + 0.006 * signf(s1 - s0), r * cos(a2) + 0.002, r * sin(a2) - 0.003))
			lijn.append(Vector3(s1 - 0.01 * signf(s1 - s0), r * cos(a2), r * sin(a2)))
	return [lijn]


## Lacing line (rijglijn) round the mast, in the boom frame: luff eyelets at x = lx, heights ys[i]
## (above the boom axis). Mast centre x and radius per height from mast(y) -> Vector2(x, r). From each
## eyelet the line goes to the side of the mast, tight round its front and back on the other side to
## the next eyelet: inside the halyards, which run further out.
static func rijglijn(ys: Array, lx: float, mast: Callable) -> Array:
	var lijn := []
	for i in range(ys.size() - 1):
		var y0: float = ys[i]
		var y1: float = ys[i + 1]
		lijn.append(Vector3(lx, y0, 0.0))
		var n := 12
		for k in range(n + 1):
			var f := float(k) / n
			var y := lerpf(y0, y1, 0.1 + 0.8 * f)
			var m: Vector2 = mast.call(y)
			var r := m.y + LIJN_R
			var de := absf(m.x - lx)
			var th := acos(clampf(r / maxf(de, r), -1.0, 1.0))   # tangent from the eyelet, measured from aft
			# angle from aft (-x): +z tangent -> round the front (pi) -> -z tangent
			var a := lerpf(th, TAU - th, f)
			lijn.append(Vector3(m.x - r * cos(a), y, r * sin(a)))
	lijn.append(Vector3(lx, float(ys[ys.size() - 1]), 0.0))
	return [lijn]
