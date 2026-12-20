class_name HarbourDetails
extends MaasgroepParts
## Kleine haven-details bij de terreinen van MaasgroepSite: meertouwen en meerpalen bij de
## afgemeerde boten, stootkussens langs MS Bink, een clubhuisbord op de A-framehal, eenden die
## rustig rondpeddelen en waterlelies in de hoeken. Puur beeld (geen botsing).
## Aangemaakt door MaasgroepBuilder.build(); update() elk frame vanuit MaasgroepBuilder.update().

var ducks: Array = []        # [{node, c: Vector2 (a, d), r, w, ph}]


func build_details(site_in: MaasgroepSite, lake_in: LakeData) -> void:
	site = site_in
	lake = lake_in
	name = "HavenDetails"
	root = Node3D.new()
	root.transform = site.site_xform()
	add_child(root)
	_build_mooring()
	_build_fenders()
	_build_sign()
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
		mi.position = (a + b) * 0.5
		var dir := (b - a) / l
		var axis := Vector3.UP.cross(dir)
		if axis.length() > 1e-4:
			mi.basis = Basis(axis.normalized(), acos(clampf(Vector3.UP.dot(dir), -1.0, 1.0)))


func _pile(d: float, a: float) -> void:
	_cyl(0.11, 3.0, d, 0.2, a, _m_wood_dark())
	_cyl(0.12, 0.06, d, 1.72, a, _mat("pile_cap", Color(0.9, 0.9, 0.88), 0.7))


func _build_mooring() -> void:
	var top := MaasgroepSite.JETTY_H
	var hl := MaasgroepSite.VLET_HALF_LEN
	for b: Dictionary in site.berths:
		var kind: String = b["kind"]
		if kind == "bink" or kind == "motor":
			continue
		var a := float(b["a"]); var d := float(b["d"])
		var dir: Vector2 = b["dir"]
		var half := hl if kind == "vlet" else 2.4
		var bow := Vector2(a + dir.x * (half - 0.25), d + dir.y * (half - 0.25))
		var stern := Vector2(a - dir.x * (half - 0.3), d - dir.y * (half - 0.3))
		if absf(dir.x) > 0.5 and absf(d) > 1.0 and absf(a - 5.8) > 0.1:
			# haaks op een steiger: hek naar de steiger, boeg naar een meerpaal
			var jetty_a := stern.x - dir.x * 0.45
			_rope(Vector3(stern.y, 0.72, stern.x), Vector3(stern.y, top + 0.02, jetty_a), 0.08)
			var pa := bow.x + dir.x * 0.75
			var pd := d + 1.3
			_pile(pd, pa)
			_rope(Vector3(bow.y, 0.75, bow.x), Vector3(pd, 1.5, pa), 0.25)
		elif absf(dir.x) > 0.5:
			# sloepen langs de kade (gerafeld): alleen de binnenste heeft twee lijnen naar de kaderand
			if d > 4.0:
				continue
			for e: Vector2 in [bow, stern]:
				_rope(Vector3(d - 0.8, 0.72, e.x), Vector3(-0.35, MaasgroepSite.QUAY_H + 0.05, e.x), 0.15)
		else:
			# kop naar de kade (RWV-boten): twee lijnen van de boeg naar de kaderand
			for s: float in [-0.5, 0.5]:
				_rope(Vector3(bow.y, 0.65, a + s), Vector3(-0.35, MaasgroepSite.QUAY_H + 0.05, a + s * 2.2), 0.12)


func _build_fenders() -> void:
	# MS Bink ligt met bakboord tegen de onderste steiger: blauwe stootkussens + twee lijnen
	for b: Dictionary in site.berths:
		if b["kind"] != "bink":
			continue
		var a_side := float(b["a"]) - MaasgroepSite.BINK_BEAM * 0.5 - 0.12
		var d0 := float(b["d"]) - MaasgroepSite.BINK_LEN * 0.5
		var blue := _mat("fender", Color(0.12, 0.22, 0.55), 0.4)
		var k := 0
		while k * 3.5 < MaasgroepSite.BINK_LEN - 4.0:
			_cyl(0.13, 0.55, d0 + 2.5 + float(k) * 3.5, 0.55, a_side, blue)
			_rope(Vector3(d0 + 2.5 + float(k) * 3.5, 0.82, a_side), Vector3(d0 + 2.5 + float(k) * 3.5, 1.25, a_side + 0.1), 0.0)
			k += 1
		for dd: float in [d0 + 1.5, d0 + MaasgroepSite.BINK_LEN - 2.0]:
			_rope(Vector3(dd, 1.2, a_side + 0.1), Vector3(dd + (1.5 if dd < float(b["d"]) else -1.5), MaasgroepSite.JETTY_H + 0.02, 12.6), 0.2)


func _build_sign() -> void:
	# Clubhuisbord op het balkon van de A-framehal (naar het water)
	var board := _box(Vector3(0.08, 0.7, 3.6), -3.42, MaasgroepSite.QUAY_H + 3.05, 7.0, _mat("sign_board", Color(0.08, 0.20, 0.42), 0.6))
	board.name = "Clubhuisbord"
	var lbl := Label3D.new()
	lbl.text = "SCOUTING MAASGROEP 18"
	lbl.font_size = 64
	lbl.pixel_size = 0.0042
	lbl.modulate = Color(1.0, 0.86, 0.2)
	lbl.outline_size = 6
	lbl.outline_modulate = Color(0.02, 0.05, 0.12)
	lbl.position = Vector3(-3.37, MaasgroepSite.QUAY_H + 3.05, 7.0)
	lbl.rotation.y = PI * 0.5
	root.add_child(lbl)


func _build_lilies() -> void:
	# Waterlelies in de rustige hoeken: noordkant (Stella Maris) en zuidkant (RWV)
	var pad := _mat("lily_pad", Color(0.18, 0.40, 0.14), 0.7)
	var flower := _mat("lily_flower", Color(0.97, 0.95, 0.92), 0.6)
	var pink := _mat("lily_pink", Color(0.95, 0.62, 0.75), 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1808
	for patch: Array in [[-32.0, 4.0, 2.6], [-27.5, 2.2, 1.8], [36.0, 9.0, 2.4]]:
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
	var spots := [[2.0, 6.0, 2.2], [9.0, 14.0, 1.5], [22.0, 10.0, 3.0], [-4.0, 16.0, 2.5], [17.8, -6.0, 0.6], [26.0, 18.0, 2.0], [-24.0, 6.0, 1.8]]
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
