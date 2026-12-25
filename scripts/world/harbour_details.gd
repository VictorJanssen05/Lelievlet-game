class_name HarbourDetails
extends MaasgroepParts
## Kleine haven-details bij de terreinen van MaasgroepSite: meertouwen en meerpalen bij de
## afgemeerde boten, stootkussens langs het wachtschip, eenden die
## rustig rondpeddelen en waterlelies in de hoeken. De botsing van de boxpalen staat in MaasgroepSite.obstacles().
## Aangemaakt door MaasgroepBuilder.build(); update() elk frame vanuit MaasgroepBuilder.update().

var ducks: Array = []        # [{node, c: Vector2 (a, d), r, w, ph}]
## Stootkussens en trossen van het wachtschip: verdwijnen als de Avontuur vertrekt (WachtschipMode).
var wacht_lijnen: Node3D
var _lijnen: Array[Node3D] = []      # meertouwen en meerpalen
## Lijnen van de boxen van de vloot: alleen zichtbaar als daar echt een boot ligt (zet_box_touwen). [{node, w: Vector2}]
var box_touwen: Array = []
var _vast_root: Node3D


func build_details(site_in: MaasgroepSite, lake_in: LakeData) -> void:
	site = site_in
	lake = lake_in
	name = "HavenDetails"
	root = Node3D.new()
	root.transform = site.site_xform()
	add_child(root)
	_build_mooring()
	_build_losse_palen()
	_build_fenders()
	_build_lilies()
	_build_ducks()


## Touw van p0 naar p1 (site-lokaal: x = d, y, z = a) dat iets doorhangt.
func _rope(p0: Vector3, p1: Vector3, sag: float = 0.12) -> void:
	var mat := _mat("rope", Color(0.86, 0.80, 0.62), 0.9)
	var mid := (p0 + p1) * 0.5 - Vector3(0.0, sag, 0.0)
	for seg: Array in [[p0, mid], [mid, p1]]:
		var a: Vector3 = seg[0]; var b: Vector3 = seg[1]
		var l := a.distance_to(b)
		if l < 0.02:
			continue
		var mi := _cyl(0.014, l, 0.0, 0.0, 0.0, mat)
		_lijnen.append(mi)
		mi.position = (a + b) * 0.5
		var dir := (b - a) / l
		var axis := Vector3.UP.cross(dir)
		if axis.length() > 1e-4:
			mi.basis = Basis(axis.normalized(), acos(clampf(Vector3.UP.dot(dir), -1.0, 1.0)))


func _pile(d: float, a: float) -> void:
	_lijnen.append(_cyl(MaasgroepSite.PAAL_R, 3.0, d, 0.2, a, _m_wood_dark()))
	_lijnen.append(_cyl(MaasgroepSite.PAAL_R + 0.01, 0.06, d, 1.72, a, _mat("pile_cap", Color(0.9, 0.9, 0.88), 0.7)))


## De palen los in het water (MaasgroepSite.losse_palen): kaal donker hout zonder kap, zoals op Victors foto.
func _build_losse_palen() -> void:
	for p: Vector2 in site.losse_palen:
		var l := site.to_local(p.x, p.y)
		_lijnen.append(_cyl(MaasgroepSite.PAAL_R, 4.0, l.y, -0.35, l.x, _m_wood_dark()))


## Voor het scherm Mijn Vlet: de haven is daar verder leeg, dus geen touwen aan boten die er niet liggen.
func zonder_lijnen() -> void:
	for n in _lijnen:
		n.visible = false


func _build_mooring() -> void:
	var top := MaasgroepSite.JETTY_H
	var hl := MaasgroepSite.VLET_HALF_LEN
	for b: Dictionary in site.berths:
		var kind: String = b["kind"]
		if kind in ["wachtschip", "thor"] or kind in Bijboot.SOORTEN:
			continue
		var a := float(b["a"]); var d := float(b["d"])
		var dir: Vector2 = MaasgroepSite._buiten(b)["dir"]
		var echte_root := root
		_vast_root = root
		if b.has("boot"):      # boot van de vloot: kan weg zijn (jij vaart ermee, hij staat in de loods)
			var n := Node3D.new()
			n.name = "BoxTouwen%d" % int(b["boot"])
			root.add_child(n)
			root = n
			box_touwen.append({"node": n, "w": site.to_world(a, d)})
		_box_lijnen(b, a, d, dir, kind, top, hl)
		root = echte_root


func _box_lijnen(b: Dictionary, a: float, d: float, dir: Vector2, kind: String, top: float, hl: float) -> void:
	var half := hl if kind != "schouw" else MaasgroepSite.SCHOUW_LEN
	if b.has("langszij"):      # de schouw aan de buitenkant van de dwarse tak: lijnen naar het dek van die tak
		for e: float in [-2.2, 2.2]:
			_rope(Vector3(d - 0.8, 0.75, a + e), Vector3(37.5 + 0.75, top + 0.02, a + e * 1.2), 0.05)
		return
	if kind == "sleper":
		for e: float in [-2.4, 2.4]:      # langs de kade: twee lijnen naar de kaderand
			_rope(Vector3(d - 1.2, 1.0, a + e), Vector3(-0.35, MaasgroepSite.QUAY_H + 0.05, a + e * 1.3), 0.1)
		return
	if absf(dir.y) > 0.5:
		# langszij aan de noordkant van een steiger: twee korte lijnen
		var l := MaasgroepSite.KAJUIT.x * 0.33 if kind == "kajuit" else 1.7
		for e: float in [-l, l]:
			_rope(Vector3(d + e, 0.75, a + 0.7), Vector3(d + e * 1.35, top + 0.02, -12.3 - 0.8), 0.05)
		return
	var bow := Vector2(a + dir.x * (half - 0.25), d + dir.y * (half - 0.25))
	var stern := Vector2(a - dir.x * (half - 0.3), d - dir.y * (half - 0.3))
	if absf(dir.x) > 0.5 and absf(d) > 1.0:
		# haaks op een steiger: hek naar de steiger, boeg naar een meerpaal (of andersom: MaasgroepSite._buiten)
		var jetty_a := stern.x - dir.x * 0.45
		_rope(Vector3(stern.y, 0.72, stern.x), Vector3(stern.y, top + 0.02, jetty_a), 0.08)
		var paal: Variant = MaasgroepSite.box_paal(b, site.berths)
		if paal != null:
			var pa := (paal as Vector2).x
			var pd := (paal as Vector2).y
			var lijnen_root := root
			root = _vast_root          # de meerpaal blijft staan, ook als de boot weg is
			_pile(pd, pa)
			root = lijnen_root
			_rope(Vector3(bow.y, 0.75, bow.x), Vector3(pd, 1.5, pa), 0.25)


## Lijnen alleen tonen bij boxen waar nu een boot ligt (wereldplekken van afgemeerde boten).
func zet_box_touwen(bezet: Array) -> void:
	for t: Dictionary in box_touwen:
		var w: Vector2 = t["w"]
		var ja := false
		for p: Vector2 in bezet:
			if p.distance_to(w) < 0.8:
				ja = true
				break
		(t["node"] as Node3D).visible = ja


func _build_fenders() -> void:
	# Het wachtschip ligt met stuurboord tegen de onderste steiger: blauwe stootkussens (de landvasten: AvontuurLijnen)
	var echte_root := root
	wacht_lijnen = Node3D.new()
	wacht_lijnen.name = "WachtschipLijnen"
	root.add_child(wacht_lijnen)
	root = wacht_lijnen
	_wacht_fenders()
	root = echte_root


func _wacht_fenders() -> void:
	for b: Dictionary in site.berths:
		if b["kind"] != "wachtschip":
			continue
		var d0 := float(b["d"]) - MaasgroepSite.WACHT_LEN * 0.5
		var blue := _mat("fender", Color(0.12, 0.22, 0.55), 0.4)
		var k := 0
		while k * 3.5 < MaasgroepSite.WACHT_LEN - 4.0:
			# stootkussen tegen de romp, met zijn lijntje over de reling naar binnen (schip: kop naar kleine d)
			var dd := d0 + 2.5 + float(k) * 3.5
			var sx := AvontuurBuilder.s_van(float(b["d"]) - dd)
			var romp := float(b["a"]) - AvontuurBuilder.breed(sx)
			var rel := AvontuurBuilder.reling(sx)
			_cyl(0.13, 0.55, dd, 0.55, romp - 0.13, blue)
			_rope(Vector3(dd, 0.82, romp - 0.13), Vector3(dd, rel + 0.03, romp - 0.01), 0.0)
			_rope(Vector3(dd, rel + 0.03, romp - 0.01), Vector3(dd, rel - 0.10, romp + 0.16), 0.0)
			k += 1
		# de landvasten zelf zijn losse touwen in de fysica: AvontuurLijnen


func _build_lilies() -> void:
	# Waterlelies in de rustige hoeken: noordkant (Stella Maris) en zuidkant (RWV)
	var pad := _mat("lily_pad", Color(0.18, 0.40, 0.14), 0.7)
	var flower := _mat("lily_flower", Color(0.97, 0.95, 0.92), 0.6)
	var pink := _mat("lily_pink", Color(0.95, 0.62, 0.75), 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1808
	for patch: Array in [[-32.0, 4.0, 2.6], [-27.5, 2.2, 1.8], [42.0, 9.0, 2.4]]:
		for i in 14:
			var ang := rng.randf() * TAU
			var r := sqrt(rng.randf()) * float(patch[2])
			var a := float(patch[0]) + cos(ang) * r
			var d := float(patch[1]) + sin(ang) * r
			var p := _cyl(0.22 + rng.randf() * 0.12, 0.015, d, 0.03, a, pad)
			p.rotation.y = rng.randf() * TAU
			if i % 4 == 0:
				var f := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.07; sm.height = 0.08
				f.mesh = sm
				f.material_override = flower if i % 8 == 0 else pink
				f.position = Vector3(d, 0.07, a)
				root.add_child(f)


func _build_ducks() -> void:
	var body := _mat("duck_body", Color(0.45, 0.36, 0.26), 0.8)
	var head_m := _mat("duck_head", Color(0.10, 0.36, 0.18), 0.5)
	var beak := _mat("duck_beak", Color(0.95, 0.70, 0.12), 0.6)
	var white := _m_white()
	var spots := [[2.0, 6.0, 2.2], [9.0, 14.0, 1.5], [22.0, 10.0, 3.0], [-4.0, 16.0, 2.5], [21.0, -5.0, 0.7], [26.0, 18.0, 2.0], [-24.0, 6.0, 1.8]]
	for i in spots.size():
		var sp: Array = spots[i]
		var n := Node3D.new()
		root.add_child(n)
		var bm := MeshInstance3D.new()
		var s1 := SphereMesh.new()
		s1.radius = 0.12; s1.height = 0.17
		bm.mesh = s1
		bm.material_override = body
		bm.scale = Vector3(1.5, 1.0, 1.0)
		n.add_child(bm)
		var hm := MeshInstance3D.new()
		var s2 := SphereMesh.new()
		s2.radius = 0.065; s2.height = 0.13
		hm.mesh = s2
		hm.material_override = head_m if i % 2 == 0 else body   # woerd en vrouwtje
		hm.position = Vector3(0.15, 0.13, 0.0)
		n.add_child(hm)
		var bk := MeshInstance3D.new()
		var b3 := BoxMesh.new()
		b3.size = Vector3(0.07, 0.02, 0.04)
		bk.mesh = b3
		bk.material_override = beak
		bk.position = Vector3(0.23, 0.12, 0.0)
		n.add_child(bk)
		if i % 2 == 0:
			var ring := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05; cm.bottom_radius = 0.055; cm.height = 0.015
			ring.mesh = cm
			ring.material_override = white
			ring.position = Vector3(0.13, 0.08, 0.0)
			n.add_child(ring)
		ducks.append({"node": n, "c": Vector2(float(sp[0]), float(sp[1])), "r": float(sp[2]), "w": (0.10 + 0.03 * float(i % 3)) * (1.0 if i % 2 == 0 else -1.0), "ph": float(i) * 1.7})


func update(sim_t: float) -> void:
	for dk: Dictionary in ducks:
		var n: Node3D = dk["node"]
		var w: float = dk["w"]
		var ang: float = sim_t * w + float(dk["ph"])
		var c: Vector2 = dk["c"]
		var r: float = dk["r"]
		var a := c.x + cos(ang) * r
		var d := c.y + sin(ang) * r
		n.position = Vector3(d, 0.04 + sin(sim_t * 1.7 + float(dk["ph"])) * 0.015, a)
		# kop in de vaarrichting (raaklijn aan de cirkel)
		var ta := -sin(ang) * signf(w)
		var td := cos(ang) * signf(w)
		n.rotation.y = -atan2(ta, td)
