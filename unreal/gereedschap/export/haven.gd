extends "onderdeel.gd"
# Maasgroep 18 en de jachthavens.

const Avontuur = preload("avontuur.gd")

## Kade, steigers, gebouwen en afgemeerde boten. De scouts aan wal, losse grassprieten en bloemen gaan niet mee.
func haven(klein) -> void:
	# deze bestanden krijgen jpg-plaatjes: grotere vakjes, anders lopen de kleuren van het palet in elkaar over
	var groot := palet_img.duplicate() as Image
	groot.resize(1024, 1024, Image.INTERPOLATE_NEAREST)
	var pal := beeldmat("palet", ImageTexture.create_from_image(groot), klein.roughness)
	pal.cull_mode = BaseMaterial3D.CULL_DISABLED      # de boten op de kant zijn van losse vlakken, zie havenboot.gdshader
	await v._shore._build_marina()
	var bouw = v._shore.site_builder
	var site = v._shore.site
	# touwen alleen bij boxen waar een boot ligt, anders hangen ze los in de lucht
	if bouw.details.has_method("zet_box_touwen"): bouw.details.zet_box_touwen(bouw.moored.map(func(b): return Vector2(b.position.x, b.position.z)))
	var vast := Bak.new()
	var boten := Bak.new()
	var blad := Bak.new()
	var jacht := Bak.new()
	var vletten := {}      # soort -> Bak in de assen van de boot
	var plekken := []
	var zelf := {bouw.thor.g: true} if bouw.thor != null else {}      # hier vaar je zelf mee: zie motorboten.gd
	for b in bouw.motorboten.values(): zelf[b.g] = true
	if bouw.avontuur != null:
		zelf[bouw.avontuur.g] = true
		if bouw.details.wacht_lijnen: bouw.details.wacht_lijnen.visible = false      # de stootkussens gaan met hem mee
		var bolders := Node3D.new()
		bouw.add_child(bolders)
		Avontuur.bolders(bolders, bouw.avontuur.g.transform)
	var los_ := []      # de botenkar en de schuifdeuren bewegen: zie loods.gd
	if bouw.get("kar") != null: los_.append(bouw.kar)
	if bouw.get("loods") != null: los_.append_array(bouw.loods._deuren)
	for top in bouw.get_children():
		if not top is Node3D or top.name in ["ScoutsAanWal", "Pontons"] or zelf.has(top): continue
		var doel := vast
		var naar := Transform3D.IDENTITY
		if top in bouw.moored:      # de vletten van de groep: een model, op meer plekken
			var romp: MeshInstance3D = top.find_child("vhull_lo", true, false)
			var soort := "haven_vlet_" + _casco_kleur(romp)
			plekken.append([soort, top.position.x, top.position.y, top.position.z, rad_to_deg(top.rotation.y)])
			if vletten.has(soort): continue
			vletten[soort] = Bak.new()
			doel = vletten[soort]
			naar = top.global_transform.affine_inverse()
		elif str(top.name) in ["Sleper", "Baldur"] or top.name.begins_with("@"): doel = boten
		var lijst: Array = top.find_children("*", "GeometryInstance3D", true, false)
		if top is GeometryInstance3D: lijst.append(top)
		for n: GeometryInstance3D in lijst:
			if not n.is_visible_in_tree() or n.visibility_range_begin > 0.0 or los_.any(func(q): return q.is_ancestor_of(n)): continue
			if n is MeshInstance3D: haven_deel(doel, blad, n, null, naar, pal)
			elif n is MultiMeshInstance3D and _is_jacht(n): _jachtboten(jacht, vast, blad, n, pal)
			elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh: haven_deel(doel, blad, n, n.multimesh, naar, pal)
	bewaar(vast, "haven")
	bewaar(boten, "haven_boten")
	bewaar(blad, "haven_blad")
	bewaar(jacht, "jachtboten")
	for soort in vletten: bewaar(vletten[soort], soort)
	if site.havens.pontons != null: _pontons(bouw.pontons, pal)
	var bootjes: Array = site.berths.filter(func(q): return q["kind"] == "vlet" and q.has("boot")) if site is HarderhavenSite else []
	for q: Dictionary in bootjes:      # het model van de plas, met de kleur van Bootje q["boot"] (plas/neerzetten.py)
		var w: Vector2 = site.to_world(q["a"], q["d"])
		plekken.append(["haven_vlet_blauw", w.x, 0.1, w.y, rad_to_deg(site.yaw_of(q["dir"])), q["boot"]])
	data["haven_vletten"] = plekken
	# de sleper van Stella Maris is een Thor in andere kleuren: ook daar hoort geen water in
	data["haven_schepen"] = site.berths.filter(func(q): return q["kind"] == "sleper").map(func(q):
		var w: Vector2 = site.to_world(q["a"], q["d"])
		return ["thor", w.x, 0.0, w.y, rad_to_deg(site.yaw_of(q["dir"]))])
	# waar de vlet tegenaan kan varen: begin, eind en straal
	var vormen: Array = site.obstacles(not bootjes.is_empty())
	for q: Dictionary in site.berths:      # de schouwen liggen er in beeld niet
		if q["kind"] == "schouw": vormen = vormen.filter(func(c): return not c.has("boot") or ((c["a"] + c["b"]) * 0.5).distance_to(site.to_world(q["a"], q["d"])) > 0.5)
	var al := {}
	for vak in site.havens._botsing.values():
		for c in vak:
			if not al.has(c): al[c] = true; vormen.append(c)
	data["obstakels"] = vormen.map(func(c): return [c["a"].x, c["a"].y, c["b"].x, c["b"].y, c["r"]].map(func(w): return snappedf(w, 0.001)))
	print("obstakels ", vormen.size(), " vletten ", plekken)

## De oefenpontons van de zeilschool, elk in zijn eigen assen: ze draaien met de wind mee en de C++-code zet ze neer (VletPonton.cpp).
## Waar ze liggen en waar je ertegen botst staat in zeilkern/lessen/pontons.cpp, dus dat hoort niet bij de obstakels.
func _pontons(beeld: Node3D, pal) -> void:
	v._shore.site.havens.pontons.zet_wind(v.env.wind_base_from)
	beeld.werk_bij(0.0, v.env.wind_vec())      # de vlag waait van de wind af, en blijft dat doen als het ponton meedraait
	for g: Node3D in beeld.get_children():
		var b := Bak.new()
		var naar := g.global_transform.affine_inverse()
		for n: GeometryInstance3D in g.find_children("*", "GeometryInstance3D", true, false):
			if not n.is_visible_in_tree(): continue
			if n is MultiMeshInstance3D: haven_deel(b, b, n, n.multimesh, naar, pal)
			elif n is MeshInstance3D: haven_deel(b, b, n, null, naar, pal)
		bewaar(b, str(g.name).to_lower())

func _is_jacht(n: MultiMeshInstance3D) -> bool:
	return n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("/havenboot.gdshader") and n.multimesh.use_custom_data

## De boten van de jachthavens deinen in hun materiaal (Python/plas/haven.py, shaders/terrein/havenboot.gdshader). Elk punt weet waar het
## heen gaat als zijn boot rolt (m per rad, x y z) en waar in de golf die boot begint (0 tot 1). Wie op de kant staat, gaat bij de rest.
func _jachtboten(jacht: Bak, vast: Bak, blad: Bak, n: MultiMeshInstance3D, pal) -> void:
	var mm := n.multimesh
	var a := mm.mesh.surface_get_arrays(0)
	for i in mm.instance_count:
		var fase := mm.get_instance_custom_data(i).a
		var xf := n.global_transform * mm.get_instance_transform(i)
		_haven_vlak(jacht if fase >= 0.0 else vast, blad, n.material_override, "havenboot.gdshader", a, xf, mm, i, pal)
		if fase < 0.0: continue
		if not jacht.deint.has(pal): jacht.deint[pal] = [PackedVector2Array(), PackedFloat32Array()]
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			var weg := xf.basis * Vector3(0.0, p.z, -p.y)
			jacht.deint[pal][0].append(Vector2(weg.x, weg.y))
			jacht.deint[pal][1].append_array([weg.z, fase])

func _casco_kleur(romp: MeshInstance3D) -> String:
	for s in romp.mesh.get_surface_count():
		var mt = romp.get_active_material(s)
		if mt is ShaderMaterial and mt.shader.resource_path.get_file() == "casco.gdshader":
			var k: Color = _p(mt, "u_kleur", Color(.36, .045, .075))
			return "blauw" if k.b > k.r else "rood"
	return "rood"

func haven_deel(b: Bak, blad: Bak, n: GeometryInstance3D, mm: MultiMesh, naar: Transform3D, pal) -> void:
	var me: Mesh = mm.mesh if mm else n.mesh
	if me == null: return
	if me is PlaneMesh and n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("/vlag.gdshader"):
		me = me.duplicate()
		me.subdivide_depth = 5      # zes rijen: dan loopt elke kleur precies tot een rand
	for s in me.get_surface_count():
		var mt = n.material_override
		if mt == null: mt = n.get_active_material(s) if mm == null else me.surface_get_material(s)
		if mt == null: continue
		var naam: String = mt.shader.resource_path.get_file() if mt is ShaderMaterial else "std"
		if naam == "gras.gdshader" or (mm and naam == "std" and mt.vertex_color_use_as_albedo): continue
		var pt: int = me.surface_get_primitive_type(s) if me is ArrayMesh else int(RenderingServer.mesh_get_surface(me.get_rid(), s)["primitive"])
		if pt < 3: continue
		if mm == null and naam in ["std", "casco.gdshader", "lijn.gdshader", "romp_naam.gdshader"]:
			if s == 0: _haven_std(b, n, naar, pal)
			continue
		var a := me.surface_get_arrays(s)
		if pt == Mesh.PRIMITIVE_TRIANGLE_STRIP: a[Mesh.ARRAY_INDEX] = _strook(a[Mesh.ARRAY_VERTEX].size())
		for i in (mm.instance_count if mm else 1):
			var xf := naar * n.global_transform * (mm.get_instance_transform(i) if mm else Transform3D.IDENTITY)
			if absf(xf.basis.determinant()) < 1e-9: continue
			_haven_vlak(b, blad, mt, naam, a, xf, mm, i, pal)

## Gewone materialen: erin() kan die al, zolang er geen andere soort tussen zit.
func _haven_std(b: Bak, n: MeshInstance3D, naar: Transform3D, pal) -> void:
	for s in n.mesh.get_surface_count():
		var mt = n.material_override if n.material_override else n.get_active_material(s)
		if mt is StandardMaterial3D and mt.transparency != 0 and not mat_cache.has(mt):
			if mt.albedo_texture == null: mat_cache[mt] = vlak("glas", Color(.05, .07, .08), 0.08)      # ruit: donker en glad
			else: std(mt).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	erin(b, n, naar, pal)

func _strook(n: int) -> PackedInt32Array:
	var J := PackedInt32Array()
	for t in n - 2: J.append_array([t, t + 1, t + 2] if t % 2 == 0 else [t + 1, t, t + 2])
	return J

func _haven_vlak(b: Bak, blad: Bak, mt, naam: String, a: Array, xf: Transform3D, mm: MultiMesh, i: int, pal) -> void:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var U0 = a[Mesh.ARRAY_TEX_UV]
	var U := PackedVector2Array(); U.resize(V.size())
	var site: Transform3D = v._shore.site.site_xform().affine_inverse() * xf      # de vlakken tegelen in de assen van het terrein
	match naam:
		"wand.gdshader":
			var maat: float = _p(mt, "maat", 2.0)
			var nb := site.basis.inverse().transposed()
			for k in V.size():
				var w := site * V[k]
				var q := (nb * N[k]).normalized()
				U[k] = Vector2(w.x, w.z) if absf(q.y) > 0.75 else Vector2(w.z, -w.y) if absf(q.x) > absf(q.z) else Vector2(w.x, -w.y)
				U[k] = U[k] / maat + (Vector2(i * 0.37, i * 0.61) if _p(mt, "per_stuk", false) else Vector2.ZERO)
			if not mat_cache.has(mt):
				var t = _klein(los(_p(mt, "t_col", null)), 1024) if _p(mt, "met_tex", true) else null
				var m := beeldmat("wand_%d" % mat_cache.size(), t, clampf(0.85 * _p(mt, "ruw", 1.0), 0.05, 1.0))
				m.albedo_color = _p(mt, "tint", Color.WHITE)
				mat_cache[mt] = m
			erbij(b, mat_cache[mt], a, xf, U)
		"hout.gdshader":
			for k in V.size(): U[k] = Vector2(U0[k].x * 0.16, U0[k].y * 1.6 + i * 0.37) if U0 != null else Vector2.ZERO
			if not mat_cache.has(mt):
				var m := beeldmat("hout_%d" % mat_cache.size(), _nerf(), _p(mt, "ruw", 0.72))
				m.albedo_color = _p(mt, "tint", Color(.6, .1, .1))
				mat_cache[mt] = m
			erbij(b, mat_cache[mt], a, xf, U)
		"havenboot.gdshader":
			var romp := mm.get_instance_color(i) if mm and mm.use_colors else Color.WHITE
			var doek := mm.get_instance_custom_data(i) if mm and mm.use_custom_data else Color(.05, .1, .2)
			if not mm and a[Mesh.ARRAY_COLOR] != null: romp = a[Mesh.ARRAY_COLOR][0]
			var kl := [romp, Color(.8, .8, .76), doek, Color(.018, .024, .028), Color(.26, .15, .07), Color(.025, .025, .025), Color(.62, .63, .64), Color(.05, .13, .42), Color(.12, .09, .07)]
			for k in V.size(): U[k] = palet_uv((kl[clampi(int(U0[k].x + 0.5), 0, 8)] as Color).linear_to_srgb())
			erbij(b, pal, a, xf, U)
		"vlag.gdshader":
			var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for baan in 3:
				var deel := a.duplicate()
				var J := PackedInt32Array()
				for t in range(0, I.size(), 3):
					if clampi(int((U0[I[t]].y + U0[I[t + 1]].y + U0[I[t + 2]].y)), 0, 2) == baan: J.append_array(I.slice(t, t + 3))
				deel[Mesh.ARRAY_INDEX] = J
				var m := vlak("vlag", _p(mt, "k%d" % baan, Color.WHITE), 0.85)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				if not J.is_empty(): erbij(b, m, deel, xf, U)
		"drijver.gdshader":      # ponton: verf met roest
			erbij(b, vlak("ponton", _p(mt, "verf", Color(.12, .13, .13)).lerp(Color(.27, .13, .07), 0.7 * _p(mt, "roestig", 0.0)), maxf(0.5, _p(mt, "ruw", 0.5)), 0.5 * _p(mt, "metaal", 0.0)), a, xf, U)
		"rooster.gdshader": erbij(b, vlak("rooster", _p(mt, "kleur", Color(.45, .44, .41)).darkened(0.35), 0.85), a, xf, U)
		"band.gdshader":         # geverfde autoband
			erbij(b, vlak("band", (mm.get_instance_color(i) if mm and mm.use_colors else Color(.05, .05, .05)).lerp(Color(.03, .03, .03), 0.35), 0.75), a, xf, U)
		"glas.gdshader": erbij(b, vlak("glas", Color(.05, .07, .08), 0.08), a, xf, U)
		"antislip.gdshader": erbij(b, vlak("antislip", _p(mt, "u_kleur", Color(.45, .45, .43)), 0.9), a, xf, U)
		"grond.gdshader":
			var g: Vector4 = _p(mt, "gebied", Vector4(0, 0, 1, 1))
			for k in V.size():
				var w := site * V[k]
				U[k] = Vector2((w.x - g.x) / g.z, (w.z - g.y) / g.w)
			if not mat_cache.has(mt): mat_cache[mt] = beeldmat("erf_%d" % mat_cache.size(), _erf(mt, g), 0.92)
			erbij(b, mat_cache[mt], a, xf, U)
		"blad.gdshader":
			var c := mm.get_instance_custom_data(i) if mm and mm.use_custom_data else Color(0, 0.5, 0)
			var R: Rect2 = [Rect2(.4, .03, .2, .437), Rect2(.728, .045, .19, .41), Rect2(.706, .515, .205, .443), Rect2(.406, .53, .192, .436), Rect2(.4, .03, .2, .437)][clampi(int(c.r * 4.99), 0, 4)]
			for k in V.size(): U[k] = R.position + U0[k] * R.size
			if not mat_cache.has(mt):
				var m := beeldmat("blad_%d" % mat_cache.size(), los(mt.get_shader_parameter("t_blad")), 0.6)
				var tint: Vector3 = mt.get_shader_parameter("tint") if mt.get_shader_parameter("tint") is Vector3 else Vector3.ONE
				m.albedo_color = Color(tint.x * 0.9, tint.y * 0.9, tint.z * 0.6)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.4
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat_cache[mt] = m
			erbij(blad, mat_cache[mt], a, xf, U)
		"std":
			if U0 != null: U = U0
			erbij(b, std(mt), a, xf, U)
		_: print("haven, onbekend: ", naam)

func _klein(t: ImageTexture, maat: int) -> ImageTexture:
	if t == null or t.get_width() <= maat: return t
	var im := t.get_image()
	im.resize(maat, maat * im.get_height() / im.get_width())
	return ImageTexture.create_from_image(im)

var nerf_: ImageTexture
## Nerf van geverfd hout: lichte en donkere strepen, de kleur komt van het materiaal.
func _nerf() -> ImageTexture:
	if nerf_: return nerf_
	var r := FastNoiseLite.new()
	r.frequency = 0.02
	var im := Image.create(256, 512, false, Image.FORMAT_RGB8)
	for y in 512:
		for x in 256:
			var w := 0.9 + 0.22 * r.get_noise_2d(x * 0.35, y * 4.0) + 0.10 * r.get_noise_2d(x * 0.8 + 900.0, y * 14.0)
			im.set_pixel(x, y, Color(w, w, w))
	nerf_ = ImageTexture.create_from_image(im)
	return nerf_

## Tegels en gras van het erf in een plaatje, naar shaders/terrein/grond.gdshader.
func _erf(mt: ShaderMaterial, g: Vector4) -> ImageTexture:
	var mask := los(mt.get_shader_parameter("t_mask")).get_image()
	var tegel := _klein(los(mt.get_shader_parameter("t_tegel")), 512).get_image()
	var b := 1024
	var h := 1024
	var im := Image.create(b, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in b:
			var p := Vector2(g.x + g.z * (x + 0.5) / b, g.y + g.w * (y + 0.5) / h)
			var gras := smoothstep(0.35, 0.6, mask.get_pixel(clampi(x * mask.get_width() / b, 0, mask.get_width() - 1), clampi(y * mask.get_height() / h, 0, mask.get_height() - 1)).r)
			var rij := floorf(p.y / 0.4)
			var k := absf(fposmod(sin(floorf((p.x + 0.3 * fposmod(rij, 2.0)) / 0.6) * 12.99 + rij * 78.23) * 43758.5, 1.0))
			var t := tegel.get_pixel(int(fposmod(p.x / 2.6 + k * 7.3, 1.0) * tegel.get_width()) % tegel.get_width(), int(fposmod(p.y / 2.6, 1.0) * tegel.get_height()) % tegel.get_height()) * Color(.93, .92, .91) * lerpf(0.9, 1.06, k)
			var groen := Color(.33, .41, .18).lerp(Color(.40, .46, .23), k)
			im.set_pixel(x, y, t.lerp(groen, gras))
	return ImageTexture.create_from_image(im)
