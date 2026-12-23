class_name TerreinGroen
extends RefCounted
## Gras, bloemetjes, hagen en bomen van het terrein, in de assen van de schets (X = richting water, Z = naar Aeolus).
## Aantallen komen uit Grafisch (beeldkwaliteit).

const GEBIED := Vector4(-34.0, -22.0, 34.0, 40.0)   # x, z, breedte, diepte van het grasmasker
const MAXS := 11000

static var _rng := RandomNumberGenerator.new()


## Rand van het grote grasveld aan de kant van het hoofdgebouw.
static func rand_z(x: float, r: FastNoiseLite) -> float:
	var z := 1.15 + r.get_noise_2d(x * 14.0, 0.0) * 0.45
	if x < -32.6:
		z += (-32.6 - x) * 1.6
	if x > -21.6:
		z += (x + 21.6) * 1.2
	return z


static func _vak(x: float, z: float, x0: float, x1: float, z0: float, z1: float) -> float:
	return minf(minf(x - x0, x1 - x), minf(z - z0, z1 - z))


## Afstand tot de rand van het gras (positief = in het gras).
static func afstand(x: float, z: float, r: FastNoiseLite) -> float:
	var groot := minf(z - rand_z(x, r), minf(16.95 - z, minf(x + 33.6, -14.0 - x)))
	groot = minf(groot, -_vak(x, z, -21.0, -10.0, 6.35, 10.75))     # bootenhelling
	groot = minf(groot, -maxf(_vak(x, z, -40.0, -30.7, 10.9, 18.0), _vak(x, z, -31.5, -26.6, 11.85, 18.0)))   # overkapping en fietsen
	return maxf(groot, maxf(_vak(x, z, -13.7, -0.75, 11.0, 16.95), _vak(x, z, -30.0, -9.2, -20.8, -11.0)))


static func masker(r: FastNoiseLite) -> Image:
	var im := Image.create(512, 512, false, Image.FORMAT_L8)
	for j in 512:
		for i in 512:
			var x := GEBIED.x + GEBIED.z * (i + 0.5) / 512.0
			var z := GEBIED.y + GEBIED.w * (j + 0.5) / 512.0
			var s := afstand(x, z, r)
			if s > -0.8 and s < 0.8:
				s += r.get_noise_2d(x * 70.0, z * 70.0) * 0.10
			var v := clampf(0.5 + s * 0.9, 0.0, 1.0)
			im.set_pixel(i, j, Color(v, v, v))
	return im

## 1 m² gras. Elk detailniveau gebruikt de eerste n sprieten van dezelfde reeks, zodat de overgang niet opvalt.
static func lapje(n: int, segs: int, seed_: int, n_vol: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var pollen: Array[Vector2] = []
	for i in 420:
		pollen.append(Vector2(rng.randf(), rng.randf()))
	for i in n:
		var pol := pollen[rng.randi() % 420]
		var los := rng.randf() < 0.45
		var p := Vector2(rng.randf(), rng.randf())
		var off := Vector2(rng.randfn(0, 0.022), rng.randfn(0, 0.022))
		var col := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		var len_ := rng.randf()
		if not los:
			p = pol + off
			col.r = fposmod(off.angle() / TAU, 1.0)
		var b := Vector3(p.x - 0.5, 0, p.y - 0.5)
		var u2 := Vector2(float(i) / n_vol, len_)
		var start := v.size()
		for s in segs:
			var t := float(s) / segs
			for k in [-1.0, 1.0]:
				v.append(b)
				uv.append(Vector2(k, t))
				uv2.append(u2)
				c.append(col)
		v.append(b)
		uv.append(Vector2(0, 1))
		uv2.append(u2)
		c.append(col)
		for s in segs - 1:
			var q := start + s * 2
			ix.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
		var l := start + (segs - 1) * 2
		ix.append_array([l, l + 1, l + 2])
	var nn := PackedVector3Array()
	nn.resize(v.size())
	nn.fill(Vector3.UP)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-0.6, -0.02, -0.6), Vector3(1.2, 0.3, 1.2))
	return m

static func gras(ouder: Node3D, mat: ShaderMaterial, mask: Image) -> int:
	var top: int = Grafisch.wil("sprieten")
	if top <= 0:
		return 0
	mat.set_shader_parameter("dicht", float(top) / MAXS)
	var niveaus := [[top, 4 if top > 4000 else 2, 0.0, 5.1], [int(top * 0.41), 2 if top > 4000 else 1, 5.1, 13.2], [int(top * 0.146), 1, 13.2, float(Grafisch.wil("gras_ver"))]]
	var meshes := []
	for nv in niveaus:
		var rij := []
		for s in 3:
			rij.append(lapje(nv[0], nv[1], 11 + s, top))
		meshes.append(rij)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := 0
	for zi in int(GEBIED.w):
		for xi in int(GEBIED.z):
			var mx := 0.0
			for q in 5:
				for w in 5:
					mx = maxf(mx, mask.get_pixel(mini(511, int((xi + q / 4.0) / GEBIED.z * 512)), mini(511, int((zi + w / 4.0) / GEBIED.w * 512))).r)
			if mx < 0.36:
				continue
			n += 1
			var s := rng.randi() % 3
			var hoek := rng.randi() % 4
			for l in 3:
				var mi := MeshInstance3D.new()
				mi.mesh = meshes[l][s]
				mi.material_override = mat
				mi.position = Vector3(GEBIED.x + xi + 0.5, 0.012, GEBIED.y + zi + 0.5)
				mi.rotation.y = hoek * PI / 2
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				mi.layers = LAAG_KLEIN
				mi.visibility_range_begin = niveaus[l][2]
				mi.visibility_range_end = niveaus[l][3]
				ouder.add_child(mi)
	return n

## heg: dichte wand van blaadjes rond een donkere kern
static func heg(ouder: Node3D, a: Vector3, b: Vector3, hoog: float, dik: float, wereld: Transform3D, bladmat: ShaderMaterial, kern: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	var l := b - a
	var r := l.normalized()
	var z := Vector3(-r.z, 0, r.x)
	var tr := []
	var cu := []
	for i in int(l.length() * hoog * 520.0 * float(Grafisch.wil("bladeren"))):
		var kant := rng.randi() % 5
		var t := rng.randf()
		var y := rng.randf_range(0.02, hoog)
		var q := rng.randf_range(-0.5, 0.5) * dik
		var uit := Vector3.UP
		if kant < 2:
			uit = z * (1.0 if kant == 0 else -1.0)
			q = (0.5 if kant == 0 else -0.5) * dik + rng.randfn(0, 0.025)
		elif kant < 4:
			uit = -z if l.dot(Vector3.RIGHT) > 0 else z
			q = -0.5 * dik + rng.randfn(0, 0.025)
		else:
			y = hoog + rng.randfn(0, 0.035)
		var ld := (uit * 0.6 + Vector3(rng.randfn(0, 0.6), rng.randfn(0.3, 0.5), rng.randfn(0, 0.6))).normalized()
		var lx := Vector3.UP.cross(ld).normalized()
		var sc := rng.randf_range(0.08, 0.14)
		tr.append(Transform3D(Basis(lx * sc, ld.cross(lx).normalized() * sc, ld * sc), a + l * t + z * q + Vector3(0, y, 0)))
		cu.append(Color(rng.randf(), rng.randf(), 0, 0))
	var bm: ShaderMaterial = bladmat.duplicate()
	bm.set_shader_parameter("kroon", wereld * ((a + b) / 2 - Vector3(0, 30, 0)))
	bm.set_shader_parameter("tint", Vector3(0.62, 0.78, 0.45))
	# in stukken van ~8 m, zodat elk stuk zijn eigen afstand heeft (de lijst staat al in willekeurige volgorde)
	var delen := maxi(1, roundi(l.length() / 8.0))
	for d in delen:
		var dt := []
		var dc := []
		for i in tr.size():
			if clampi(int(((tr[i] as Transform3D).origin - a).dot(r) / l.length() * delen), 0, delen - 1) == d:
				dt.append(tr[i]); dc.append(cu[i])
		blad_lod(veel(ouder, _blad_simpel(), bm, dt, dc), dt, dc, {})
	var bx := BoxMesh.new()
	bx.size = Vector3(l.length(), hoog, dik * 0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = bx
	mi.material_override = kern
	mi.position = (a + b) / 2 + Vector3(0, hoog / 2, 0)
	ouder.add_child(mi)

const LAAG_KLEIN := 4     # laag 3: gras en bloemetjes, die tellen niet mee in de weerspiegeling van het water

static func _instanties(mesh: Mesh, tr: Array, custom: Array, aantal: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom.size() > 0
	mm.mesh = mesh
	mm.instance_count = aantal
	for i in aantal:
		mm.set_instance_transform(i, tr[i])
		if custom.size() > 0:
			mm.set_instance_custom_data(i, custom[i])
	return mm


static func veel(ouder: Node3D, mesh: Mesh, mat: Material, tr: Array, custom: Array = [], schaduw := true) -> MultiMeshInstance3D:
	var mm := _instanties(mesh, tr, custom, tr.size())
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if schaduw else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ouder.add_child(mi)
	return mi

## Heel kleine dingen (klaver, madeliefjes, onkruid) in vakken van 6 m, alleen getekend tot `ver` meter.
## Als één geheel werden alle 14.000 klaverblaadjes ook getekend als je midden op de plas voer.
static func veel_dichtbij(ouder: Node3D, mesh: Mesh, mat: Material, tr: Array, ver: float) -> void:
	var vakken := {}
	for t: Transform3D in tr:
		var k := Vector2i(floori(t.origin.x / 6.0), floori(t.origin.z / 6.0))
		if not vakken.has(k):
			vakken[k] = []
		vakken[k].append(t)
	for k in vakken:
		var mi := veel(ouder, mesh, mat, vakken[k], [], false)
		mi.layers = LAAG_KLEIN
		mi.visibility_range_end = ver + 4.0


## Bladeren op afstand: minder maar grotere, zodat de kroon even vol blijft. De bladeren zijn al door elkaar
## gehusseld, dus het eerste deel is een eerlijke steekproef. [tot m, deel, grootte]
const BLAD_LOD := [[18.0, 1.0, 1.0], [45.0, 0.52, 1.32], [120.0, 0.28, 1.75], [0.0, 0.12, 2.6]]

static func blad_lod(lv: MultiMeshInstance3D, bl: Array, cu: Array, bewaard: Dictionary) -> void:
	var tel := lv.multimesh.instance_count
	var bron := lv.multimesh
	var groot: Variant = (lv.material_override as ShaderMaterial).get_shader_parameter("groot")
	var basis := float(groot) if groot != null else 1.0
	if tel < 200:
		return
	if not bewaard.has(bron):
		var lijst := []
		for i in range(1, BLAD_LOD.size()):
			lijst.append(_instanties(_blad_simpel() if i == 1 else _blad_vlak(), bl, cu, maxi(60, int(tel * BLAD_LOD[i][1]))))
		bewaard[bron] = lijst
	var van := 0.0
	for i in range(BLAD_LOD.size()):
		var mi := lv
		if i > 0:
			mi = MultiMeshInstance3D.new()
			mi.multimesh = bewaard[bron][i - 1]
			mi.transform = lv.transform
			mi.cast_shadow = lv.cast_shadow
			mi.gi_mode = lv.gi_mode
			mi.layers = lv.layers
			var m: ShaderMaterial = lv.material_override.duplicate()
			m.set_shader_parameter("groot", basis * float(BLAD_LOD[i][2]))
			mi.material_override = m
			lv.get_parent().add_child(mi)
		mi.visibility_range_begin = van
		mi.visibility_range_end = BLAD_LOD[i][0]
		van = BLAD_LOD[i][0]


## krans van blaadjes rond de oorsprong, kijkt omhoog
static func _rozet(st: SurfaceTool, n: int, r0: float, r1: float, br: float, op: float, col: Color, y: float) -> void:
	for i in n:
		var a := TAU * i / n
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		var mid := d * lerpf(r0, r1, 0.55) + Vector3(0, op * 0.6, 0)
		var pts := [d * r0, mid + s * br, d * r1 + Vector3(0, op, 0), mid - s * br]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal((Vector3.UP + d * 0.25).normalized())
			st.set_color(col)
			st.add_vertex(pts[k] + Vector3(0, y, 0))

## drie ronde, licht gevouwen blaadjes met de bleke v-vlek
static func _klaver(st: SurfaceTool, y: float) -> void:
	for b in 3:
		var a := TAU * b / 3.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		var punt := func(r: float, h: float) -> Vector3:
			var u := sin(h) * 0.0068 * r
			var l := 0.0075 - cos(h) * 0.0070 * r - (0.0016 * r if absf(h - PI) < 0.1 else 0.0)
			return d * (0.0007 + l) + s * u + Vector3(0, y + absf(u) * 0.35 + l * 0.15, 0)
		for ring in 3:
			var r0 := ring / 3.0
			var r1 := (ring + 1) / 3.0
			var kl: Color = [Color(0.062, 0.130, 0.014), Color(0.092, 0.165, 0.030), Color(0.052, 0.115, 0.012)][ring]
			for i in 12:
				var h0 := TAU * i / 12.0
				var h1 := TAU * (i + 1) / 12.0
				var q := [punt.call(r0, h0), punt.call(r1, h0), punt.call(r1, h1), punt.call(r0, h1)]
				for k in [0, 2, 1, 0, 3, 2]:
					st.set_normal((Vector3.UP + (s if h0 < PI else -s) * -0.25).normalized())
					st.set_color(kl)
					st.add_vertex(q[k])

static func _steel(st: SurfaceTool, h: float, br: float, col: Color) -> void:
	for s in [Vector3(br, 0, 0), Vector3(0, 0, br)]:
		for p in [-s, s, s + Vector3(0, h, 0), -s, s + Vector3(0, h, 0), -s + Vector3(0, h, 0)]:
			st.set_normal(Vector3.UP)
			st.set_color(col)
			st.add_vertex(p)

static func _nieuw() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func bloemetjes(ouder: Node3D, mask: Image, ruis: FastNoiseLite) -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.7
	m.backlight_enabled = true
	m.backlight = Color(0.05, 0.07, 0.01)
	m.metallic_specular = 0.15
	var soorten := []
	var st := _nieuw()   # madeliefje
	_rozet(st, 17, 0.003, 0.0125, 0.0022, 0.002, Color(0.86, 0.86, 0.84), 0.050)
	_rozet(st, 9, 0.0, 0.0042, 0.002, 0.001, Color(0.82, 0.50, 0.03), 0.0525)
	_steel(st, 0.050, 0.0007, Color(0.10, 0.18, 0.04))
	soorten.append([st.commit(), 900, 0.25, 22.0])
	st = _nieuw()        # paardenbloem
	for q in 4:
		_rozet(st, 22 - q * 4, 0.0, 0.019 - q * 0.004, 0.0017, 0.002 + q * 0.0035, Color(0.85, 0.56 + q * 0.02, 0.01), 0.09)
	_steel(st, 0.09, 0.0015, Color(0.16, 0.22, 0.06))
	_rozet(st, 8, 0.004, 0.070, 0.008, 0.014, Color(0.060, 0.125, 0.014), 0.01)
	soorten.append([st.commit(), 80, 0.05, 40.0])
	st = _nieuw()        # klaver
	_klaver(st, 0.027)
	_steel(st, 0.027, 0.0006, Color(0.08, 0.16, 0.03))
	soorten.append([st.commit(), 14000, 0.16, 11.0])
	st = _nieuw()        # weegbree
	_rozet(st, 7, 0.004, 0.050, 0.011, 0.012, Color(0.062, 0.125, 0.016), 0.010)
	soorten.append([st.commit(), 240, 0.1, 30.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var idx := 0
	for s in soorten:
		idx += 1
		var tr := []
		var pog := 0
		while tr.size() < s[1] and pog < s[1] * 30:
			pog += 1
			var x := rng.randf_range(GEBIED.x, GEBIED.x + GEBIED.z)
			var z := rng.randf_range(GEBIED.y, GEBIED.y + GEBIED.w)
			var mk := mask.get_pixel(int((x - GEBIED.x) / GEBIED.z * 511), int((z - GEBIED.y) / GEBIED.w * 511)).r
			if mk < 0.6 or ruis.get_noise_2d(x * 16.0 + idx * 300.0, z * 16.0) < s[2]:
				continue
			var ba := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.25))
			ba = Basis(Vector3.RIGHT, rng.randfn(0, 0.2)) * Basis(Vector3.BACK, rng.randfn(0, 0.2)) * ba
			tr.append(Transform3D(ba, Vector3(x, 0.01, z)))
		veel_dichtbij(ouder, s[0], m, tr, s[3])

# ---------------------------------------------------------------- bomen
static func _blad_mesh() -> ArrayMesh:
	var st := _nieuw()
	for j in 3:
		for i in 2:
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var u: float = q[0] / 2.0
				var t: float = q[1] / 3.0
				st.set_uv(Vector2(u, 1.0 - t))
				st.set_normal(Vector3((0.5 - u) * 0.9, 1, 0.3 * t).normalized())
				st.add_vertex(Vector3((u - 0.5) * 0.46, absf(u - 0.5) * 0.16 - t * t * 0.16, t))
	return st.commit()

## plat blad (2 driehoeken) voor ver weg
static func _blad_vlak() -> ArrayMesh:
	var st := _nieuw()
	for q in [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 0.0], [1.0, 1.0], [0.0, 1.0]]:
		st.set_uv(Vector2(q[0], 1.0 - q[1]))
		st.set_normal(Vector3((0.5 - q[0]) * 0.8, 1, 0.1).normalized())
		st.add_vertex(Vector3((q[0] - 0.5) * 0.5, 0.1, q[1]))
	return st.commit()

## eenvoudig blad (1 vouw) voor bomen op afstand
static func _blad_simpel() -> ArrayMesh:
	var st := _nieuw()
	for q in [[0.0, 0.0], [0.5, 0.0], [0.5, 1.0], [0.0, 0.0], [0.5, 1.0], [0.0, 1.0], [0.5, 0.0], [1.0, 0.0], [1.0, 1.0], [0.5, 0.0], [1.0, 1.0], [0.5, 1.0]]:
		st.set_uv(Vector2(q[0], 1.0 - q[1]))
		st.set_normal(Vector3((0.5 - q[0]) * 0.8, 1, 0.1).normalized())
		st.add_vertex(Vector3((q[0] - 0.5) * 0.5, absf(q[0] - 0.5) * 0.2, q[1]))
	return st.commit()

static func _tak(st: SurfaceTool, bl: Array, p: Vector3, d: Vector3, l: float, r: float, niveau: int, o: Dictionary) -> void:
	var n := maxi(3, int(l / o.stap))
	var zij: int = maxi(5, 12 - (o.niv - niveau) * 3)
	var a := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	var vorig_v: Array = []
	var vorig_n: Array = []
	var lengte := 0.0
	var kids: int = o.kids[niveau]
	var kid_i := 0
	var uvx := maxf(1.0, roundf(r * 12.0))
	for i in n + 1:
		var t := float(i) / n
		var rr := r * (1.0 - 0.62 * t)
		if niveau == o.niv:
			rr *= 1.0 + 0.45 * exp(-t * 9.0)
		a = (a - d * a.dot(d)).normalized()
		var b := d.cross(a)
		var rv := []
		var rn := []
		for k in zij + 1:
			var u := TAU * k / zij
			var nn := a * cos(u) + b * sin(u)
			var bult := 1.0 + (0.10 * sin(u * 3.0 + t * 5.0) if niveau >= 2 else 0.0)
			rv.append(p + nn * rr * bult)
			rn.append(nn)
		if i > 0 and niveau >= o.get("kaal", 0):     # kaal: dunste takken weglaten (vorm blijft gelijk)
			for k in zij:
				for q in [[0, k], [0, k + 1], [1, k + 1], [0, k], [1, k + 1], [1, k]]:
					var oud: bool = q[0] == 0
					st.set_uv(Vector2(float(q[1]) / zij * uvx, (lengte - (l / n if oud else 0.0)) * 1.4))
					st.set_normal(vorig_n[q[1]] if oud else rn[q[1]])
					st.add_vertex(vorig_v[q[1]] if oud else rv[q[1]])
		vorig_v = rv
		vorig_n = rn
		while niveau > 0 and kid_i < kids and t >= o.vanaf + (1.0 - o.vanaf) * (kid_i + 0.5) / kids:
			var hoek := kid_i * 2.399 + _rng.randf() * 0.8
			var zd := a * cos(hoek) + b * sin(hoek)
			var sp: float = o.spreid * _rng.randf_range(0.8, 1.25)
			_tak(st, bl, p, (d * cos(sp) + zd * sin(sp)).normalized(), l * o.kort * _rng.randf_range(0.7, 1.2) * (1.1 - 0.35 * t), rr * 0.62, niveau - 1, o)
			kid_i += 1
		if niveau == 0 or (niveau == 1 and t > 0.5):
			for q in o.blad:
				if o.has("kaal"):      # alleen takken: wel evenveel toevalsgetallen, anders verandert de vorm
					_rng.randf()
					_rng.randf_range(0.65, 1.2)
					_rng.randfn(0, 0.5)
					_rng.randf()
					continue
				var h := _rng.randf() * TAU
				var ud := a * cos(h) + b * sin(h)
				var ld: Vector3 = (d * 0.55 + ud * 0.85 + Vector3(0, o.blad_op, 0)).normalized()
				var lx := Vector3.RIGHT
				if absf(ld.y) < 0.98:
					lx = Vector3.UP.cross(ld).normalized()
				var ly := ld.cross(lx).normalized()
				var sc: float = o.blad_m * _rng.randf_range(0.65, 1.2)
				bl.append(Transform3D(Basis(lx * sc, ly * sc, ld * sc).rotated(ld, _rng.randfn(0, 0.5)), p + d * l / n * _rng.randf()))
		var kr: float = o.krom
		var omhoog: float = o.licht * (0.5 if niveau > 0 else 1.0) / n
		d = (d + Vector3(_rng.randfn(0, kr), _rng.randfn(0, kr) + omhoog, _rng.randfn(0, kr))).normalized()
		p += d * l / n
		lengte += l / n

## deel: deel van de bladeren. Standaard de beeldinstelling; het bos geeft 1, zodat de vorm gelijk blijft aan de foto's.
static func boom(ouder: Node3D, pos: Vector3, o: Dictionary, wereld: Transform3D, schors: Material, bladmat: ShaderMaterial, deel := -1.0) -> Dictionary:
	if deel < 0.0:
		deel = Grafisch.wil("bladeren")
	var v := boom_vorm(o, deel)
	var n := Node3D.new()
	n.position = pos
	ouder.add_child(n)
	var mi := MeshInstance3D.new()
	var takken := ArrayMesh.new()
	takken.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, v["takken"])
	mi.mesh = MeshLod.maak(takken)
	mi.material_override = schors
	n.add_child(mi)
	var bm: ShaderMaterial = bladmat.duplicate()
	bm.set_shader_parameter("kroon", wereld * (pos + Vector3(0, o.hoog * 0.75, 0)))
	bm.set_shader_parameter("tint", o.kleur)
	veel(n, _blad_mesh() if o.niv_blad else _blad_simpel(), bm, v["bladeren"], v["extra"])
	return {"n": v["bladeren"].size(), "knoop": n, "hoog": o.hoog,
		"bladeren": v["bladeren"], "extra": v["extra"]}


## Alleen de vorm van een boom: takken als arrays (Mesh.ARRAY_*), bladeren als [Transform3D] met extra [Color].
## Zet niets in de wereld en vraagt niets aan de videokaart, dus mag in een achtergrondtaak (BosDichtbij).
## Let op: gebruikt _rng, dus niet tegelijk met boom() laten lopen.
static func boom_vorm(o: Dictionary, deel: float) -> Dictionary:
	_rng.seed = o.zaad
	o = o.duplicate()
	o.blad = maxi(1, roundi(o.blad * deel))
	o.blad_m = o.blad_m / sqrt(maxf(deel, 0.3)) * (1.0 if deel >= 0.75 else 0.9)
	var st := _nieuw()
	var bl := []
	for s in o.stammen:
		var h: float = TAU * s / o.stammen + 0.4
		var d := Vector3(cos(h) * o.schuin, 1, sin(h) * o.schuin).normalized()
		_tak(st, bl, Vector3(cos(h), 0, sin(h)) * o.voet - Vector3(0, 0.05, 0), d, o.hoog * _rng.randf_range(0.8, 1.1), o.dik, o.niv, o)
	st.index()
	st.generate_tangents()
	# door elkaar husselen: bomen ver weg tonen dan simpelweg het eerste deel van de bladeren
	for i in range(bl.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var w: Transform3D = bl[i]
		bl[i] = bl[j]
		bl[j] = w
	var cu := []
	for i in bl.size():
		cu.append(Color(_rng.randf(), _rng.randf(), 0, 0))
	return {"takken": st.commit_to_arrays(), "bladeren": bl, "extra": cu}


## Graspolletjes langs gevels en in voegen. plekken = Array[Vector3]
static func onkruid(ouder: Node3D, plekken: Array, rng: RandomNumberGenerator) -> void:
	var sp := _nieuw()
	for i in 16:
		var a := rng.randf() * TAU
		var ho := rng.randf_range(0.02, 0.075)
		var le := rng.randf_range(0.2, 0.9)
		var r := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-r.z, 0, r.x) * 0.0019
		var p0 := r * 0.004
		var p1 := r * ho * le * 0.45 + Vector3(0, ho * 0.65, 0)
		var p2 := r * ho * le * 1.3 + Vector3(0, ho * 0.95, 0)
		var kl := Color(0.10, 0.19, 0.03).lerp(Color(0.24, 0.27, 0.07), rng.randf())
		for q in [[p0 + s, 0.4], [p0 - s, 0.4], [p1 + s, 1.0], [p1 + s, 1.0], [p0 - s, 0.4], [p1 - s, 1.0], [p1 + s, 1.0], [p1 - s, 1.0], [p2, 1.25]]:
			sp.set_color(kl * q[1])
			sp.set_normal((Vector3.UP + r * 0.4).normalized())
			sp.add_vertex(q[0])
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.roughness = 0.85
	gm.metallic_specular = 0.1
	var tr := []
	for p in plekken:
		tr.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.5)), p))
	veel_dichtbij(ouder, sp.commit(), gm, tr, 25.0)


static func bladmat(ruis: Texture2D) -> ShaderMaterial:
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/terrein/blad.gdshader")
	bm.set_shader_parameter("t_blad", TerreinMaterialen.tex("blad.png"))
	bm.set_shader_parameter("t_ruis", ruis)
	return bm


## De magnolia bij de ingang en de bomen op en om het terrein. grond = Callable(x, z) -> hoogte t.o.v. de tegels.
static func bomen(ouder: Node3D, wereld: Transform3D, ruis: Texture2D, grond: Callable) -> void:
	var sch := StandardMaterial3D.new()
	sch.albedo_texture = TerreinMaterialen.tex("schors_kleur.jpg")
	sch.albedo_color = Color(1.5, 1.5, 1.42)
	sch.roughness = 0.9
	sch.cull_mode = BaseMaterial3D.CULL_DISABLED
	if Grafisch.wil("detail"):
		sch.normal_enabled = true
		sch.normal_texture = TerreinMaterialen.tex("schors_normaal.jpg")
	var bm := bladmat(ruis)
	var mag := {"zaad": 4, "stammen": 5, "schuin": 0.62, "voet": 0.13, "niv_blad": true, "hoog": 3.4, "dik": 0.07, "niv": 3, "kids": [0, 5, 6, 6], "vanaf": 0.28, "spreid": 0.85, "kort": 0.50, "krom": 0.10, "licht": 0.22, "stap": 0.13, "blad": 4, "blad_m": 0.145, "blad_op": 0.35, "kleur": Vector3(1.0, 1.08, 0.72)}
	var magnolia := boom(ouder, Vector3(-22.9, 0, 2.5), mag, wereld, sch, bm)
	var kronen := [[(magnolia.knoop as Node3D).get_child(1), magnolia]]      # voor de lichtere versies op afstand
	heg(ouder, Vector3(-47, 0, 17.45), Vector3(-1, 0, 17.45), 1.35, 0.6, wereld, bm, TerreinMaterialen.std(Color(0.17, 0.25, 0.10), 1.0))
	var gr := {"zaad": 21, "stammen": 1, "schuin": 0.03, "voet": 0.0, "niv_blad": false, "hoog": 8.5, "dik": 0.24, "niv": 3, "kids": [0, 6, 7, 13], "vanaf": 0.22, "spreid": 1.0, "kort": 0.42, "krom": 0.07, "licht": 0.25, "stap": 0.4, "blad": 11, "blad_m": 0.25, "blad_op": 0.2, "kleur": Vector3(0.66, 0.74, 0.36)}
	var soort := []
	var eerste := [[Vector3(-37, 0, -13), 21, 7.5], [Vector3(-32, 0, -15.5), 22, 7.0], [Vector3(-54, 0, -20), 23, 9.5], [Vector3(-7, 0, 14.4), 24, 4.6],
		[Vector3(MaasgroepSite.WELPENBOOM.x, 0, MaasgroepSite.WELPENBOOM.y), 25, 5.6]]
	for q in eerste:
		var o := gr.duplicate()
		o.zaad = q[1]
		o.hoog = q[2]
		if q[2] < 6.0:
			o.dik = 0.11
			o.blad = 7
		var p: Vector3 = q[0]
		p.y = grond.call(p.x, p.z)
		soort.append(boom(ouder, p, o, wereld, sch, bm))
		kronen.append([(soort[-1].knoop as Node3D).get_child(1), soort[-1]])
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var plek := [[Vector3(-38.6, 0, 18.9), 3, 1.35], [Vector3(-8, 0, -13.2), 3, 0.75]]
	for k in 18:
		var z := -32.0 + k * 4.0
		plek.append([Vector3(-53.0 - rng.randf() * (4.0 if absf(z - 8.0) > 5.0 else 0.5) - (7.0 if absf(z - 8.0) < 3.5 else 0.0), 0, z), rng.randi() % 3, rng.randf_range(0.8, 1.25)])
	for q in plek:
		var br: Dictionary = soort[q[1]]
		var kn: Node3D = br.knoop.duplicate()
		var p: Vector3 = q[0]
		p.y = grond.call(p.x, p.z)
		if p.y < -0.5:      # te dicht bij het water
			kn.free()
			continue
		ouder.add_child(kn)
		kn.position = p
		kn.rotation.y = rng.randf() * TAU
		kn.scale = Vector3.ONE * float(q[2])
		var lv: MultiMeshInstance3D = kn.get_child(1)
		lv.material_override = lv.material_override.duplicate()
		lv.material_override.set_shader_parameter("kroon", wereld * (p + Vector3(0, float(br.hoog) * 0.75 * float(q[2]), 0)))
		if p.x < -50.0:      # langs het pad: minder en grotere bladeren, geen schaduw over het hele terrein bij lage zon
			lv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(kn.get_child(0) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lv.material_override.set_shader_parameter("door", 0.8)
			lv.material_override.set_shader_parameter("tint", Vector3(0.55, 0.64, 0.32))
			# Gebruik per soort één kleine buffer van de al geschudde bladeren.
			# Zo hoeft Godot geen volledige MultiMesh van de GPU terug te lezen.
			if not br.has("padblad"):
				br["padblad"] = _instanties(lv.multimesh.mesh, br.bladeren, br.extra, int(br.n * 0.4))
			lv.multimesh = br["padblad"]
			lv.material_override.set_shader_parameter("groot", 1.5)
		kronen.append([lv, br])
	var bewaard := {}
	for k in kronen:
		blad_lod(k[0], k[1].bladeren, k[1].extra, bewaard)
