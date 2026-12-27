extends "onderdeel.gd"
# De RIB van Maasgroep 18 in losse delen (romp, motor, schroef) met de stuurman erin, rib.json met de scharnieren en zijn ligplaats.
# Gelezen door zeilkern/spel/vlet_rib.cpp, getekend door VletRib.cpp. Heeft een scherm nodig (xvfb-run), anders staat de stuurman niet goed.

const LANG := 3.0                      # m tube per plaatje
const ROND := TAU * RibBuilder.TUBE_R  # m, een keer om de tube heen

var _doek := {}

func rib(pal) -> void:
	var bouwer := RibBuilder.new()
	var boot := bouwer.build()
	v.add_child(boot)
	bouwer.pose(0.0, 0.0, 0.0, 0.0)
	var bakken := {"rib_romp": Bak.new(), "rib_motor": Bak.new(), "rib_schroef": Bak.new(), "rib_man": Bak.new()}
	var man := Sailor.new(v.boat["parts"]["crew"][0]["node"].look)
	boot.add_child(man)
	for q in 4:      # een skelet neemt zijn houding pas een beeld later over
		TenderMode.zet_bestuurder(man, bouwer, 0.0, 100.0 + q)
		await v.get_tree().process_frame
	for n: MeshInstance3D in boot.find_children("*", "MeshInstance3D", true, false):
		var bij := "rib_romp"
		var van: Node3D = boot
		if man.is_ancestor_of(n): bij = "rib_man"
		elif bouwer.prop == n or bouwer.prop.is_ancestor_of(n): bij = "rib_schroef"; van = bouwer.prop
		elif bouwer.motor_pivot.is_ancestor_of(n): bij = "rib_motor"; van = bouwer.motor_pivot
		_neem(bakken[bij], n, van.global_transform.affine_inverse(), pal)
	for k in bakken: bewaar(bakken[k], k)
	var los: Transform3D = bouwer.motor_pivot.global_transform.affine_inverse() * bouwer.prop.global_transform
	var site: MaasgroepSite = v._shore.site
	var l := site.rib_launch()
	var i: Array = MaasgroepSite.INLET
	var f := FileAccess.open(UIT + "rib.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"motor": arr3(bouwer.motor_pivot.position), "schroef": arr3(los.origin), "schroef_maat": los.basis.x.length(),
		"plek": [l["p"].x, l["p"].y], "koers": l["hdg"],
		"haventje": {"nul": [site.origin.x, site.origin.y], "langs": [site.v.x, site.v.y], "uit": [site.u.x, site.u.y], "van": [i[0], i[2]], "tot": [i[1], 0.0]}}, "\t"))
	f.close()
	boot.free()

func _neem(b: Bak, n: MeshInstance3D, naar: Transform3D, pal) -> void:
	var mt = n.material_override if n.material_override else (n.get_active_material(0) if n.mesh != null else null)
	if not (mt is ShaderMaterial and mt.shader.resource_path.ends_with("/rib.gdshader")):
		erin(b, n, naar, pal)
		return
	if not n.is_visible_in_tree(): return
	for s in n.mesh.get_surface_count():
		var m: ShaderMaterial = n.material_override if n.material_override else n.get_active_material(s)
		var a := n.mesh.surface_get_arrays(s)
		var uv := PackedVector2Array()
		var verf
		if int(m.get_shader_parameter("finish")) == RibBuilder.Afwerking.DOEK:
			verf = _tube(m)
			for q in a[Mesh.ARRAY_TEX_UV]: uv.append(Vector2(q.x / LANG, q.y / ROND))
		else: verf = vlak("rib", m.get_shader_parameter("tint"), m.get_shader_parameter("dry_roughness"))
		erbij(b, verf, a, naar * n.global_transform, uv)

## Het doek met de schuine banen en de lichte boeg, zoals shaders/rib.gdshader ze tekent.
func _tube(m: ShaderMaterial) -> StandardMaterial3D:
	if _doek.has(m): return _doek[m]
	var im := Image.create(2048, 256, false, Image.FORMAT_RGB8)
	var kleur: Color = m.get_shader_parameter("tint")
	var boeg: Color = m.get_shader_parameter("bow_color")
	for y in 256:
		for x in 2048:
			var s := (x + 0.5) / 2048.0 * LANG + 0.2 * sin((y + 0.5) / 256.0 * TAU)
			var rand := minf(maxf(0.62 - s, s - 0.92), 1.42 - s)
			var c := boeg.lerp(kleur, smoothstep(-0.001, 0.001, rand))
			im.set_pixel(x, y, c.darkened(0.08) if absf(rand) < 0.005 else c)
	_doek[m] = beeldmat("rib_doek", ImageTexture.create_from_image(im), 0.48)
	return _doek[m]
