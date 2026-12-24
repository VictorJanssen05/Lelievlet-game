class_name HavensBuilder
extends Node3D
## Beeld van de jachthavens (Havens): steigers, meerpalen, beschoeiing, de woonboot van Aeolus en ruim 260 boten.
## De boten zijn MultiMeshes per soort en per vak van 60 m, zodat alleen getekend wordt wat in beeld is.
## Alles staat in de assen van MaasgroepSite, want daar rekenen de houtmaterialen in (en de steigers liggen bijna gelijk).

const VAK := 60.0
const BOK_H := 0.35

var havens: Havens
var lake: LakeData
var tm: TerreinMaterialen
var _naar_site: Transform3D      # wereld -> site-assen
var _boot_mat: ShaderMaterial
var _drijft: Array = []           # [MultiMesh, nummer, stand in de wereld, lengte, breedte] van elke boot in het water


func build(havens_in: Havens, lake_in: LakeData, site: MaasgroepSite, tm_in: TerreinMaterialen) -> void:
	name = "Havens"
	havens = havens_in
	lake = lake_in
	tm = tm_in
	transform = site.site_xform()
	_naar_site = transform.affine_inverse()
	_steigers()
	_kades()
	_woonboot()
	_boten()


func _p(w: Vector2, y: float) -> Vector3:
	return _naar_site * Vector3(w.x, y, w.y)


static func _vak(w: Vector2) -> Vector2i:
	return Vector2i(floori(w.x / VAK), floori(w.y / VAK))


# ------------------------------------------------------------------ hout
func _steigers() -> void:
	var per := {}
	var palen: Array = havens.palen.duplicate()
	var top := Havens.DEK_H
	for s: Dictionary in havens.steigers:
		var a: Vector2 = s["a"]
		var b: Vector2 = s["b"]
		var k := _vak((a + b) * 0.5)
		if not per.has(k):
			per[k] = TerreinBouwer.new()
		var tb: TerreinBouwer = per[k]
		var r: float = s["r"]
		# het dek loopt een halve breedte door: zo ver reikt de botsing ook, en hoeken sluiten
		var e := (b - a).normalized()
		var kop := minf(r, 0.6)
		tb.balk(_p(a - e * kop, top - 0.05), _p(b + e * kop, top - 0.05), r * 2.0, 0.10, tm.m.dek)
		var q := Vector2(-e.y, e.x)
		for z: float in [-1.0, 1.0]:
			tb.balk(_p(a + q * z * r * 0.8, top - 0.19), _p(b + q * z * r * 0.8, top - 0.19), 0.09, 0.18, tm.m.beschoeiing)
		if r > 0.4:
			var n := maxi(1, int(a.distance_to(b) / 5.0))
			for i in n + 1:
				for z: float in [-1.0, 1.0]:
					palen.append(a.lerp(b, float(i) / n) + q * z * (r + 0.10))
	for k: Vector2i in per:
		var g := Node3D.new()
		add_child(g)
		per[k].klaar(g)
	_palen(palen)


func _palen(palen: Array) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.10
	cm.bottom_radius = 0.11
	cm.height = 3.4
	cm.radial_segments = 8
	cm.rings = 1
	cm.material = tm.m.paal
	var per := {}
	for w: Vector2 in palen:
		var k := _vak(w)
		if not per.has(k):
			per[k] = []
		per[k].append(w)
	for k: Vector2i in per:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cm
		mm.instance_count = per[k].size()
		for i in per[k].size():
			var w: Vector2 = per[k][i]
			var hoog := 1.05 + 0.35 * fposmod(sin(w.x * 12.9 + w.y * 78.2) * 43758.5, 1.0)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, _p(w, hoog - 1.7)))
		_multi(mm)


func _multi(mm: MultiMesh, mat: Material = null) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)


## Houten beschoeiing langs de kade, met een deksloof.
func _kades() -> void:
	var tb := TerreinBouwer.new()
	for k: Array in havens.kades:
		var a: Vector2 = k[0]
		var b: Vector2 = k[1]
		tb.balk(_p(a, -0.35), _p(b, -0.35), 0.22, 1.7, tm.m.beschoeiing)
		tb.balk(_p(a, 0.53), _p(b, 0.53), 0.38, 0.10, tm.m.beschoeiing)
	tb.klaar(self)


# ------------------------------------------------------------------ woonboot
## Witte woonboot met twee verdiepingen, groene randen en een balkon, zoals op Caspers foto.
func _woonboot() -> void:
	var w := havens.woonboot
	if w.is_empty():
		return
	var g := Node3D.new()
	g.name = "Woonboot"
	g.transform = _naar_site * Transform3D(Basis(Vector3.UP, float(w["yaw"])), Vector3(w["p"].x, 0.0, w["p"].y))
	add_child(g)
	var hl := float(w["lengte"]) * 0.5
	var hb := float(w["breed"]) * 0.5
	var groen := TerreinMaterialen.std(Color(0.07, 0.33, 0.27), 0.6)
	var tb := TerreinBouwer.new()
	tb.doos(-hl, hl, -0.5, 0.55, -hb, hb, tm.m.beton)
	tb.doos(-hl + 0.3, hl - 0.6, 0.55, 2.85, -hb + 0.25, hb - 0.25, tm.m.wit)
	tb.doos(-hl + 0.1, hl - 0.1, 2.85, 3.05, -hb + 0.02, hb - 0.02, groen)
	tb.doos(-hl + 0.3, hl - 2.4, 3.05, 5.25, -hb + 0.35, hb - 0.35, tm.m.wit)
	tb.doos(-hl + 0.05, hl - 2.1, 5.25, 5.50, -hb + 0.05, hb - 0.05, groen)
	tb.doos(-hl + 0.2, hl - 2.25, 5.50, 5.54, -hb + 0.2, hb - 0.2, tm.m.dakonder)
	for s: float in [-1.0, 1.0]:
		for x: float in [-3.4, -1.4, 0.6, 2.6]:
			tb.doos(x - 0.5, x + 0.5, 1.35, 2.35, s * (hb - 0.25), s * (hb - 0.21), tm.m.glasdicht)
			if x < 2.0:
				tb.doos(x - 0.5, x + 0.5, 3.85, 4.85, s * (hb - 0.35), s * (hb - 0.31), tm.m.glasdicht)
		# leuning van het balkon
		tb.balk(Vector3(hl - 2.4, 4.0, s * (hb - 0.1)), Vector3(hl - 0.15, 4.0, s * (hb - 0.1)), 0.05, 0.05, tm.m.tonblauw)
		for i in 4:
			var x := lerpf(hl - 2.4, hl - 0.15, i / 3.0)
			tb.balk(Vector3(x, 3.05, s * (hb - 0.1)), Vector3(x, 4.0, s * (hb - 0.1)), 0.04, 0.04, tm.m.tonblauw)
	tb.balk(Vector3(hl - 0.15, 4.0, -hb + 0.1), Vector3(hl - 0.15, 4.0, hb - 0.1), 0.05, 0.05, tm.m.tonblauw)
	tb.doos(hl - 2.42, hl - 2.38, 3.1, 5.0, -0.5, 0.5, tm.m.glasdicht)
	tb.klaar(g)


# ------------------------------------------------------------------ boten
static func _lak() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrein/havenboot.gdshader")
	return m


## doek.a = fase van het deinen, kleiner dan 0 = ligt stil (op de kant).
static func _kleuren(mm: MultiMesh, i: int, romp: Color, doek: Color) -> void:
	mm.set_instance_color(i, romp.srgb_to_linear())
	var lin := doek.srgb_to_linear()
	mm.set_instance_custom_data(i, Color(lin.r, lin.g, lin.b, doek.a))


## Eén boot uit HavenBoten als los model (kajuitzeilboot van Stella Maris), lengte in m.
static func losse_boot(soort: String, lengte: float, romp: Color, doek: Color) -> Node3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = HavenBoten.mesh(soort)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * lengte / float(HavenBoten.LENGTE[soort])), Vector3.ZERO))
	_kleuren(mm, 0, romp, Color(doek, 0.3))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _lak()
	return mi


## De boten in de jachthavens schommelen mee met langsvarende boten.
func meld_deining(d: BootDeining) -> void:
	for i in _drijft.size():
		var mm: MultiMesh = _drijft[i][0]
		var nr: int = _drijft[i][1]
		var xf: Transform3D = _drijft[i][2]
		d.meld_vast("haven%d" % i, xf, _drijft[i][3], _drijft[i][4], func(hoog: float, kantel: Basis) -> void:
			mm.set_instance_transform(nr, _naar_site * Transform3D(xf.basis * kantel, xf.origin + Vector3(0.0, hoog, 0.0))))


func _boten() -> void:
	_boot_mat = _lak()
	var per := {}
	var bokken: Array = []
	for i in havens.boten.size():
		var b: Dictionary = havens.boten[i]
		var p: Vector2 = b["p"]
		var maat := float(b["lengte"]) / float(HavenBoten.LENGTE[b["soort"]])
		var y := 0.0
		if b["wal"] == 1:
			var grond := GrondMesh.loop_h(lake, p.x, p.y)
			y = grond + (HavenBoten.KIEL + BOK_H) * maat
			bokken.append(Transform3D(Basis(Vector3.UP, float(b["yaw"])).scaled(Vector3.ONE * maat), Vector3(p.x, grond, p.y)))
		elif b["wal"] == 2:
			y = Havens.DEK_H + (HavenBoten.KIEL + 0.12) * maat
		var fase := -1.0 if b["wal"] != 0 else fposmod(i * 0.618034, 1.0)
		var k := [b["soort"], _vak(p)]
		if not per.has(k):
			per[k] = []
		per[k].append([Transform3D(Basis(Vector3.UP, float(b["yaw"])).scaled(Vector3.ONE * maat), Vector3(p.x, y, p.y)), b["romp"], Color(b["doek"], fase), b])
	var meshes := {}
	for k: Array in per:
		if not meshes.has(k[0]):
			meshes[k[0]] = HavenBoten.mesh(k[0])
		var lijst: Array = per[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = meshes[k[0]]
		mm.instance_count = lijst.size()
		for i in lijst.size():
			mm.set_instance_transform(i, _naar_site * (lijst[i][0] as Transform3D))
			_kleuren(mm, i, lijst[i][1], lijst[i][2])
			var b: Dictionary = lijst[i][3]
			if b["wal"] == 0:
				_drijft.append([mm, i, lijst[i][0], float(b["lengte"]), float(b["breed"])])
		_multi(mm, _boot_mat)
	var bm := MultiMesh.new()
	bm.transform_format = MultiMesh.TRANSFORM_3D
	bm.mesh = HavenBoten.bok(BOK_H)
	bm.instance_count = bokken.size()
	for i in bokken.size():
		bm.set_instance_transform(i, _naar_site * (bokken[i] as Transform3D))
	_multi(bm, _boot_mat)
