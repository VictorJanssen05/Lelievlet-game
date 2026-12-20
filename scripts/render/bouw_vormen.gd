class_name BouwVormen
extends RefCounted
## Vormen die de nagemaakte schepen (MS Bink, Avontuur) delen: wanden met afgeronde ramen in rubber, ringen en letters.

var b: TerreinBouwer
var rubber: Material
var fijn := true


func _init(bouwer: TerreinBouwer, rubber_mat: Material, detail: bool) -> void:
	b = bouwer
	rubber = rubber_mat
	fijn = detail


func ring(c: Vector3, as_: Vector3, r: float, dik: float, mat: Material, n := 24) -> void:
	var u := as_.cross(Vector3.UP if absf(as_.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := as_.cross(u)
	for i in n:
		var p := c + (u * cos(TAU * i / n) + v * sin(TAU * i / n)) * r
		var q := c + (u * cos(TAU * (i + 1) / n) + v * sin(TAU * (i + 1) / n)) * r
		b.buis(p, q, dik, dik, mat, 8)


func letter(ouder: Node3D, tekst: String, hoog: float, pos: Vector3, rechts: Vector3, n: Vector3, kleur := Color(0.86, 0.86, 0.84)) -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Cambria", "DejaVu Serif", "Liberation Serif", "serif"])
	f.font_weight = 700
	f.generate_mipmaps = true
	var l := Label3D.new()
	l.font = f
	l.text = tekst
	l.font_size = 96
	l.pixel_size = hoog / 67.0       # hoofdletters zijn ongeveer 0,7 x de lettergrootte
	l.modulate = kleur
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var op := n.cross(rechts).normalized()
	l.transform = Transform3D(Basis(op.cross(n).normalized(), op, n), pos)
	ouder.add_child(l)


## Veelhoek met afgeronde hoeken.
func rond(h: Array, r: float) -> Array:
	var uit := []
	var n := h.size()
	var stap := 6 if fijn else 3
	for i in n:
		var p: Vector2 = h[i]
		var a: Vector2 = p + ((h[(i + n - 1) % n] as Vector2) - p).limit_length(r)
		var c: Vector2 = p + ((h[(i + 1) % n] as Vector2) - p).limit_length(r)
		for k in stap + 1:
			var t := float(k) / stap
			uit.append(a.lerp(p, t).lerp(p.lerp(c, t), t))
	return uit


static func mid(v: Array) -> Vector2:
	var c := Vector2.ZERO
	for p: Vector2 in v:
		c += p
	return c / v.size()


## Waar de straal uit c onder `hoek` de veelhoek raakt.
static func straal(v: Array, c: Vector2, hoek: float) -> Vector2:
	var ver := c + Vector2(cos(hoek), sin(hoek)) * 20.0
	var beste := c
	for i in v.size():
		var q: Variant = Geometry2D.segment_intersects_segment(c, ver, v[i], v[(i + 1) % v.size()])
		if q != null and c.distance_to(q) > c.distance_to(beste):
			beste = q
	return beste


func schijf(vorm: Array, op: Callable, n: Vector3, uit: float, mat: Material) -> void:
	var c := mid(vorm)
	for i in vorm.size():
		b._vlak([op.call(c, uit), op.call(vorm[i], uit), op.call(vorm[(i + 1) % vorm.size()], uit)], n, mat)


## Rubber raamlijst van `br` breed die `dik` uitsteekt.
func lijst(vorm: Array, op: Callable, n: Vector3, br: float, dik: float) -> void:
	var c := mid(vorm)
	for i in vorm.size():
		var p: Vector2 = vorm[i]
		var q: Vector2 = vorm[(i + 1) % vorm.size()]
		if p.distance_to(q) < 1e-5:
			continue
		var pb := p + (p - c).normalized() * br
		var qb := q + (q - c).normalized() * br
		var pm := p.lerp(pb, 0.5)
		var qm := q.lerp(qb, 0.5)
		var zij: Vector3 = (op.call(pb, 0.0) - op.call(p, 0.0)).normalized()
		b._vlak([op.call(p, 0.0), op.call(q, 0.0), op.call(qm, dik), op.call(pm, dik)], (n - zij).normalized(), rubber)
		b._vlak([op.call(pm, dik), op.call(qm, dik), op.call(qb, -0.002), op.call(pb, -0.002)], (n + zij).normalized(), rubber)


## Vlakke wand met raamopening: buitenkant, binnenkant, dagkant, rubber en glas.
func wand(buiten: Array, raam: Array, op: Callable, n: Vector3, mat: Material, binnen: Material, ruit: Material) -> void:
	const D := 0.035
	var c := mid(raam)
	var hoeken := []
	for p: Vector2 in buiten + raam:
		hoeken.append(fposmod((p - c).angle(), TAU))
	hoeken.sort()
	for i in hoeken.size():
		var h0: float = hoeken[i]
		var h1: float = hoeken[(i + 1) % hoeken.size()]
		if absf(h1 - h0) < 1e-4:
			continue
		var r0 := straal(raam, c, h0)
		var r1 := straal(raam, c, h1)
		var w0 := straal(buiten, c, h0)
		var w1 := straal(buiten, c, h1)
		b._vlak([op.call(r0, 0.0), op.call(r1, 0.0), op.call(w1, 0.0), op.call(w0, 0.0)], n, mat)
		b._vlak([op.call(r0, -D), op.call(r1, -D), op.call(w1, -D), op.call(w0, -D)], -n, binnen)
		b._vlak([op.call(r0, 0.0), op.call(r1, 0.0), op.call(r1, -D), op.call(r0, -D)], (op.call(c, 0.0) - op.call(r0, 0.0)).normalized(), rubber)
	lijst(raam, op, n, 0.032, 0.016)
	schijf(raam, op, n, -0.018, ruit)
