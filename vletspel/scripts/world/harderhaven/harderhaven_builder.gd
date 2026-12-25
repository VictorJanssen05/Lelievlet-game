class_name HarderhavenBuilder
extends MaasgroepBuilder
## Beeld van het Scoutcentrum in Harderhaven (HarderhavenSite) en alles wat deze kaart verder zelf bouwt: Harderbrug, aquaduct,
## betonning, hoogspanning, woonboten en schepen. De gebouwen zelf komen met hun echte vorm uit de 3DBAG (Omgeving).

var betonning: Betonning
var pontons: PontonBeeld
var _w: Node3D      # wereldassen: alles wat in spelcoördinaten staat


func build(site_in: MaasgroepSite, lake_in: LakeData, boat_builder: BoatBuilder) -> void:
	site = site_in
	lake = lake_in
	name = "Harderhaven"
	root = Node3D.new()
	root.name = "Terrein"
	root.transform = site.site_xform()
	add_child(root)
	_w = Node3D.new()
	_w.name = "Wereld"
	add_child(_w)
	tm = TerreinMaterialen.new()
	_build_jetties()
	_remmingwerk()
	_oever()
	await Laadscherm.adem()
	_schepen()
	pontons = PontonBeeld.new()
	pontons.bouw(site.havens.pontons, tm)
	add_child(pontons)
	await Laadscherm.adem()
	_build_flags()
	await _build_boats(boat_builder)
	_vletten_op_de_kant(boat_builder)
	await Laadscherm.adem()
	havens_beeld = HavensBuilder.new()
	add_child(havens_beeld)
	havens_beeld.build(site.havens, lake, site, tm)
	await Laadscherm.adem("Bruggen en aquaduct bouwen")
	Harderbrug.bouw(_w, tm)
	Aquaduct.bouw(_w, tm, lake)
	await Laadscherm.adem()
	Hoogspanning.bouw(_w, lake)
	Harderwijk.bouw(_w)
	betonning = Betonning.new()
	add_child(betonning)
	betonning.bouw(lake, lake_env)
	await Laadscherm.adem()
	details = HarderhavenDetails.new()
	details.build_details(site, lake)
	add_child(details)


var lake_env: EnvState


func _grond(p: Vector2) -> float:
	return GrondMesh.loop_h(lake, p.x, p.y)


## De steigers naar foto's van de zeilschool: verweerd grijze planken dwars op de looprichting, een zware balk langs de rand en
## een paar dikke palen die ruim boven het dek uitsteken (HarderhavenSite.STEIGER_PALEN).
func _build_jetties() -> void:
	var dek := _mat("dek_grijs", Color(0.66, 0.62, 0.57), 0.92, _stripe_tex(8, true, 0.09, 0.22), 0.9) as StandardMaterial3D
	dek.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var rand := _mat("rand_grijs", Color(0.47, 0.44, 0.40), 0.95, _stripe_tex(4, false, 0.04, 0.3), 0.7)
	var paal := _mat("paal_grijs", Color(0.25, 0.22, 0.19), 0.95, _stripe_tex(8, true, 0.06, 0.35), 0.8)
	var schot := _mat("schot_grijs", Color(0.36, 0.32, 0.27), 0.95, _stripe_tex(8, true, 0.09, 0.35), 0.9)
	var tb := TerreinBouwer.new()
	var top := MaasgroepSite.JETTY_H
	for j: Array in site.jetties:
		var p := Vector2(j[1], j[0])      # (d, a)
		var q := Vector2(j[3], j[2])
		var breed := float(j[4])
		var lang := p.distance_to(q)
		var x := (q - p) / lang
		var z := x.orthogonal()
		var mid := (p + q) * 0.5
		var plank := _box(Vector3(lang, 0.08, breed), mid.x, top - 0.04, mid.y, dek)
		plank.rotation.y = -x.angle()
		for s: float in [-1.0, 1.0]:
			var r := mid + z * s * (breed * 0.5 - 0.07)
			tb.balk_as(Vector3(r.x, top - 0.23, r.y), Vector3(x.x, 0.0, x.y) * lang * 0.5, Vector3.UP * 0.15, Vector3(z.x, 0.0, z.y) * 0.07, rand)
			r = mid + z * s * (breed * 0.5 - 0.11)      # beschot tot in het water
			tb.balk_as(Vector3(r.x, top - 0.78, r.y), Vector3(x.x, 0.0, x.y) * (lang * 0.5 - 0.02), Vector3.UP * 0.42, Vector3(z.x, 0.0, z.y) * 0.03, schot)
		for s: float in [-1.0, 1.0]:      # en aan de koppen
			var k := mid + x * s * (lang * 0.5 - 0.05)
			tb.balk_as(Vector3(k.x, top - 0.68, k.y), Vector3(z.x, 0.0, z.y) * (breed * 0.5 - 0.09), Vector3.UP * 0.52, Vector3(x.x, 0.0, x.y) * 0.03, schot)
	for q: Array in HarderhavenSite.STEIGER_PALEN:
		tb.buis(Vector3(q[1], -2.3, q[0]), Vector3(q[1], top + 1.0, q[0]), 0.15, 0.14, paal, 12)
	var vs := HarderhavenSite.VLAGGENSTOK
	tb.buis(Vector3(vs.y, -1.0, vs.x), Vector3(vs.y, top + 4.6, vs.x), 0.045, 0.035, _m_white(), 10)
	tb.klaar(root)


## Lage palenrij met gordingen tussen het sluiskanaal en de haven.
func _remmingwerk() -> void:
	var tb := TerreinBouwer.new()
	var a: Vector2 = HarderhavenSite.REM[0]
	var b: Vector2 = HarderhavenSite.REM[1]
	var n := 17
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		tb.buis(Vector3(p.x, -4.0, p.y), Vector3(p.x, 1.55, p.y), 0.13, 0.12, tm.m.paal, 8)
	for zij: float in [-0.2, 0.2]:
		var q := (b - a).normalized().orthogonal() * zij
		for y: float in [0.45, 1.15]:
			tb.balk(Vector3(a.x + q.x, y, a.y + q.y), Vector3(b.x + q.x, y, b.y + q.y), 0.12, 0.22, tm.m.beschoeiing)
	tb.klaar(_w)


## Kraan, vuurplaats, hagen, picknicktafels, kano's en de tonnen van het depot van Rijkswaterstaat ernaast.
func _oever() -> void:
	var tb := TerreinBouwer.new()
	var staal: Material = tm.m.zink
	var k: Vector2 = HarderhavenSite.KRAAN
	var y := _grond(k)
	var voet := Vector3(k.x, y, k.y)
	tb.buis(voet, voet + Vector3.UP * 4.2, 0.14, 0.12, staal, 12)
	var arm := Vector3(site.u.x, 0.0, site.u.y) * 5.5 + Vector3(site.v.x, 0.0, site.v.y) * -1.6
	tb.balk(voet + Vector3.UP * 4.0, voet + arm + Vector3.UP * 4.6, 0.14, 0.2, staal)
	tb.balk(voet + Vector3.UP * 2.4, voet + arm * 0.5 + Vector3.UP * 4.25, 0.09, 0.09, staal)
	tb.buis(voet + arm + Vector3.UP * 4.5, voet + arm + Vector3.UP * 2.6, 0.012, 0.012, tm.m.staal, 5)
	# vuurplaats: ring van stenen met boomstammen eromheen
	var v: Vector2 = HarderhavenSite.VUUR
	var vy := _grond(v)
	for i in 10:
		var h := TAU * i / 10.0
		var p := Vector3(v.x + cos(h) * 1.1, vy + 0.1, v.y + sin(h) * 1.1)
		tb.balk_as(p, Vector3(cos(h), 0, sin(h)) * 0.16, Vector3.UP * 0.14, Vector3(-sin(h), 0, cos(h)) * 0.3, tm.m.grijsbeton)
	for i in 6:
		var h := TAU * i / 6.0 + 0.3
		var p := Vector3(v.x + cos(h) * 4.0, vy + 0.2, v.y + sin(h) * 4.0)
		var l := Vector3(-sin(h), 0, cos(h)) * 1.0
		tb.buis(p - l, p + l, 0.19, 0.19, tm.m.rondhout, 9)
	for p: Vector2 in [Vector2(-385.0, -446.5), Vector2(-380.5, -444.0), Vector2(-373.6, -431.4)]:
		_picknicktafel(tb, p)
	# kano's en een kleine open boot op het gras (luchtfoto 2025 en 2026)
	for q: Array in [[-339.6, -450.4, 1.2, Color(0.10, 0.45, 0.45)], [-337.6, -451.4, 1.25, Color(0.55, 0.09, 0.08)], [-342.2, -447.6, 1.0, Color(0.7, 0.7, 0.66)], [-343.4, -446.9, 1.0, Color(0.7, 0.7, 0.66)]]:
		_kano(tb, Vector2(q[0], q[1]), q[2], q[3])
	tb.klaar(_w)
	_hagen()
	_depot()


func _picknicktafel(tb: TerreinBouwer, p: Vector2) -> void:
	var y := _grond(p)
	var x := Vector3(site.v.x, 0.0, site.v.y)
	var z := Vector3(site.u.x, 0.0, site.u.y)
	var c := Vector3(p.x, y, p.y)
	tb.balk_as(c + Vector3.UP * 0.74, x * 0.9, Vector3.UP * 0.03, z * 0.36, tm.m.oud_hout)
	for s: float in [-1.0, 1.0]:
		tb.balk_as(c + Vector3.UP * 0.45 + z * s * 0.7, x * 0.9, Vector3.UP * 0.025, z * 0.13, tm.m.oud_hout)
		for t: float in [-1.0, 1.0]:
			tb.balk(c + x * t * 0.65 + z * s * 0.75, c + x * t * 0.65 + z * s * 0.2 + Vector3.UP * 0.72, 0.05, 0.09, tm.m.oud_hout)


func _kano(tb: TerreinBouwer, p: Vector2, hoek: float, kl: Color) -> void:
	var m := TerreinMaterialen.std(kl, 0.4)
	var y := _grond(p)
	var l := Vector3(cos(hoek), 0.0, -sin(hoek))
	var z := Vector3(sin(hoek), 0.0, cos(hoek))
	var c := Vector3(p.x, y, p.y)
	for i in 8:      # omgekeerd: kiel boven
		var a := lerpf(-1.0, 1.0, i / 8.0)
		var b := lerpf(-1.0, 1.0, (i + 1) / 8.0)
		var ba := 0.4 * sqrt(maxf(0.0, 1.0 - a * a))
		var bb := 0.4 * sqrt(maxf(0.0, 1.0 - b * b))
		for s: float in [-1.0, 1.0]:
			tb.vlak([c + l * a * 2.4 + z * s * ba, c + l * b * 2.4 + z * s * bb, c + l * b * 2.4 + z * s * bb * 0.5 + Vector3.UP * 0.3, c + l * a * 2.4 + z * s * ba * 0.5 + Vector3.UP * 0.3], (z * s + Vector3.UP * 0.6).normalized(), m)
			tb.vlak([c + l * a * 2.4 + z * s * ba * 0.5 + Vector3.UP * 0.3, c + l * b * 2.4 + z * s * bb * 0.5 + Vector3.UP * 0.3, c + l * b * 2.4 + Vector3.UP * 0.38, c + l * a * 2.4 + Vector3.UP * 0.38], (z * s * 0.4 + Vector3.UP).normalized(), m)


func _hagen() -> void:
	var tb := TerreinBouwer.new()
	var groen := tm.wand("", 1, Color(0.085, 0.135, 0.045), {"ruw": 0.95})
	for w: Array in HarderhavenSite.HAGEN:
		var a := Vector2(w[0], w[1])
		var b := Vector2(w[2], w[3])
		var n := maxi(1, int(a.distance_to(b) / 1.2))
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			var h := 1.55 + 0.18 * sin(p.x * 3.1 + p.y * 1.7)
			var l := (b - a).normalized() * 0.68
			var br := 0.42 + 0.07 * sin(p.x * 5.3)
			tb.balk_as(Vector3(p.x, _grond(p) + h * 0.5, p.y), Vector3(l.x, 0, l.y), Vector3.UP * h * 0.5, Vector3(-l.y, 0, l.x).normalized() * br, groen)
	tb.klaar(_w)


## Rijen tonnen op het terrein ernaast: aan de felle kleuren herken je de haven al van ver. [van, tot, kleur, aantal, rijen]
const DEPOT := [
	[Vector2(-440.0, -378.0), Vector2(-433.5, -383.5), "rood", 6, 2], [Vector2(-457.0, -371.5), Vector2(-441.0, -381.5), "groen", 14, 3],
	[Vector2(-452.0, -398.5), Vector2(-443.5, -391.0), "rood", 9, 2], [Vector2(-449.0, -400.0), Vector2(-441.0, -393.5), "groen", 8, 1],
	[Vector2(-459.0, -396.5), Vector2(-453.5, -388.5), "geel", 8, 2], [Vector2(-474.0, -361.5), Vector2(-459.0, -370.5), "geel", 12, 2],
]

func _depot() -> void:
	var per := {}
	for r: Array in DEPOT:
		var dwars := ((r[1] - r[0]) as Vector2).normalized().orthogonal()
		for rij in int(r[4]):
			for i in int(r[3]):
				var p: Vector2 = (r[0] as Vector2).lerp(r[1], (i + 0.5) / float(r[3])) + dwars * rij * 1.7
				if site.blocked(p.x, p.y, 0.3) or lake.land_sdf(p.x, p.y) < 1.0:
					continue
				if not per.has(r[2]):
					per[r[2]] = []
				per[r[2]].append(p)
	for kl: String in per:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Betonning._vorm({"soort": "SK32 630" if kl != "groen" else "SK31 630", "kleur": kl, "top": "", "naam": "", "vast": false})
		mm.instance_count = per[kl].size()
		for i in per[kl].size():
			var p: Vector2 = per[kl][i]
			var kip := Basis(Vector3.UP, p.x * 3.0) * (Basis(Vector3.RIGHT, PI * 0.47) if i % 3 == 0 else Basis.IDENTITY)
			mm.set_instance_transform(i, Transform3D(kip, Vector3(p.x, _grond(p) + (0.33 if i % 3 == 0 else 0.68), p.y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Betonning._lak()
		mi.visibility_range_end = 700.0
		_w.add_child(mi)


func _zet(n: Node3D, a: float, d: float, dir := Vector2(0, 1)) -> void:
	var w := site.to_world(a, d)
	n.position = Vector3(w.x, 0.0, w.y)
	n.rotation.y = site.yaw_of(dir)
	add_child(n)


func _schepen() -> void:
	var s := HarderhavenSite.SCHIP2
	var schip := Schepen.met_dekzeil(s["lengte"], s["breed"])
	_zet(schip, s["a"], s["d"])
	deiners.append([schip, s["lengte"], s["breed"]])
	s = HarderhavenSite.PONTON
	schip = Schepen.ponton(s["lengte"], s["breed"])
	_zet(schip, s["a"], s["d"])
	deiners.append([schip, s["lengte"], s["breed"]])
	for b: Dictionary in site.havens.groot:
		var g := Schepen.woonboot(b["lengte"], b["breed"], b["romp"]) if b["soort"] == "woonboot" else Schepen.binnenvaart(b["lengte"], b["breed"], b["romp"])
		g.position = Vector3(b["p"].x, 0.0, b["p"].y)
		g.rotation.y = b["yaw"]
		add_child(g)


## Lelievletten omgekeerd op het gras langs de oever.
func _vletten_op_de_kant(boat_builder: BoatBuilder) -> void:
	if boat_builder == null:
		return
	var los: Node3D = boat_builder.build_lelievlet({"logo": false, "crew": false, "low_detail": true, "sails": false})["group"]
	var romp: MeshInstance3D = null
	for c in los.get_children():
		if c is MeshInstance3D and (c.name.begins_with("vhull") or c.name.begins_with("hull")):
			romp = c
	if romp != null:
		for b: Array in HarderhavenSite.OP_DE_KANT:
			var mi := MeshInstance3D.new()
			mi.mesh = romp.mesh
			mi.material_override = romp.material_override
			var p := Vector2(b[0], b[1])
			mi.transform = Transform3D(Basis(Vector3.UP, site.yaw_of(Vector2(0, -1))) * Basis(Vector3.RIGHT, PI), Vector3(p.x, _grond(p) + 0.62, p.y))
			_w.add_child(mi)
	los.free()


func _build_flags() -> void:
	var specs := [[Vector2(-388.0, -417.2), [Color.html("#ae1c28"), Color.html("#ffffff"), Color.html("#21468b")]]]
	for s: Array in specs:
		var p: Vector2 = s[0]
		var pivot := Node3D.new()
		pivot.position = Vector3(p.x, _grond(p), p.y)
		_w.add_child(pivot)
		_cyl(0.06, 8.0, 0.0, 4.0, 0.0, _m_white(), pivot)
		var fm := ShaderMaterial.new()
		fm.shader = load("res://shaders/terrein/vlag.gdshader")
		for i in 3:
			fm.set_shader_parameter("k%d" % i, s[1][i])
		fm.set_shader_parameter("breed", 1.8)
		var cloth := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(1.8, 1.12)
		q.orientation = PlaneMesh.FACE_Z
		q.subdivide_width = 14
		q.subdivide_depth = 6
		cloth.mesh = q
		cloth.material_override = fm
		cloth.position = Vector3(0.95, 7.4, 0.0)
		pivot.add_child(cloth)
		flags.append({"pivot": pivot, "cloth": cloth})


func update(sim_t: float, wind_vec: Vector2) -> void:
	details.update(sim_t)
	betonning.werk_bij(sim_t)
	pontons.werk_bij(sim_t, wind_vec)
	Harderwijk.werk_bij()
	for f: Dictionary in flags:
		(f["pivot"] as Node3D).global_rotation.y = -atan2(wind_vec.y, wind_vec.x)
		(f["cloth"] as Node3D).rotation.y = sin(sim_t * 1.3) * 0.10
