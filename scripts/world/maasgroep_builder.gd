class_name MaasgroepBuilder
extends MaasgroepParts
## 3D-terreinen aan de haven volgens MaasgroepSite (satellietfoto + foto's): Stella Maris
## (noord, eigen steiger en erf), hek + haag, Maasgroep 18 (A-framehal met glasgevel,
## holle groene loods met de Mariner op een motorbok, insteekhaventje, onderste steiger
## met lelievletten en MS Bink), hek, Rotterdamse Watersportvereniging met witte tent.
## Alles in site-lokale assen (X = d, Z = a); bouwstenen en materialen in MaasgroepParts.

var moored: Array[Node3D] = []
var flags: Array = []          # [{pivot: Node3D, cloth: MeshInstance3D}]
var details: HarbourDetails    # meertouwen, stootkussens, eenden, waterlelies, clubhuisbord
var scouts: ShoreScouts        # scouts aan wal (zitten, kletsen, lopen)


func build(site_in: MaasgroepSite, lake_in: LakeData, boat_builder: BoatBuilder) -> void:
	site = site_in
	lake = lake_in
	name = "Maasgroep18"
	root = Node3D.new()
	root.name = "Terrein"
	root.transform = site.site_xform()
	add_child(root)
	_build_ground()
	_build_quay()
	_build_jetties()
	_build_aframe_hall()
	_build_green_shed()
	_build_rwv()
	_build_stella_maris()
	_build_tent()
	_build_flags()
	_build_mast_crane()
	_build_fences_and_entrance()
	_build_trees_and_props()
	_build_boats(boat_builder)
	details = HarbourDetails.new()
	details.build_details(site, lake)
	add_child(details)
	scouts = ShoreScouts.new()
	scouts.build_scouts(site)
	add_child(scouts)


# ================================================================ grond & kade
# ================================================================ grond & kade
func _build_ground() -> void:
	var A0 := MaasgroepSite.A0; var A1 := MaasgroepSite.A1; var D0 := MaasgroepSite.D0
	var w := MaasgroepSite.WALL_T
	var ia0: float = MaasgroepSite.INLET[0]; var ia1: float = MaasgroepSite.INLET[1]; var id0: float = MaasgroepSite.INLET[2]
	var pav := _m_paving()
	# Massieve terreinplaat (betontegels), met het insteekhaventje uitgespaard
	_slab(A0, ia0 - w, D0, -w, H - 1.5, H, pav)
	_slab(ia1 + w, A1, D0, -w, H - 1.5, H, pav)
	_slab(ia0 - w, ia1 + w, D0, id0 - w, H - 1.5, H, pav)
	# Grasvelden: Stella Maris (bij hun gebouw en achterin), Maasgroep (zuid van de hal, achterin)
	var grass := _m_grass()
	for g in [[-15.5, -2.2, -26.0, -9.0], [-33.0, -2.2, -50.0, -31.0], [15.8, 23.2, -36.0, -10.5], [11.0, 23.2, -50.5, -39.0], [24.8, 37.0, -50.5, -40.0]]:
		_slab(g[0], g[1], g[2], g[3], H, H + 0.06, grass)
	# Lichter tegelpad van de poort naar het erf
	_slab(7.0, 10.0, D0, -24.5, H, H + 0.04, _mat("path", Color(0.74, 0.72, 0.68), 0.9, _stripe_tex(4, false, 0.05, 0.1, 8), 0.5))
	# Betonnen erf van Stella Maris aan het water (iets donkerder)
	_slab(-15.5, -2.2, -9.0, -0.4, H, H + 0.03, _mat("sm_yard", Color(0.58, 0.57, 0.55), 0.92, _stripe_tex(2, false, 0.03, 0.15, 2), 0.25))


func _build_quay() -> void:
	var A0 := MaasgroepSite.A0; var A1 := MaasgroepSite.A1; var D0 := MaasgroepSite.D0
	var w := MaasgroepSite.WALL_T
	var ia0: float = MaasgroepSite.INLET[0]; var ia1: float = MaasgroepSite.INLET[1]; var id0: float = MaasgroepSite.INLET[2]
	# Langs het water, onderbroken door het haventje
	_quay_wall(A0, -w * 0.5, ia0 - w * 0.5, -w * 0.5)
	_quay_wall(ia1 + w * 0.5, -w * 0.5, A1, -w * 0.5)
	# Wanden van het haventje
	_quay_wall(ia0 - w * 0.5, -w * 0.5, ia0 - w * 0.5, id0)
	_quay_wall(ia1 + w * 0.5, -w * 0.5, ia1 + w * 0.5, id0)
	_quay_wall(ia0 - w * 0.5, id0 - w * 0.5, ia1 + w * 0.5, id0 - w * 0.5, false)
	# Zijkanten van het terrein
	_quay_wall(A0 + w * 0.5, -w * 0.5, A0 + w * 0.5, D0, false)
	_quay_wall(A1 - w * 0.5, -w * 0.5, A1 - w * 0.5, D0, false)
	# Bolders op de kade
	for ab: float in [-20.0, -9.0, -4.0, 3.0, 8.5, 14.5, 21.0, 30.0]:
		_cyl(0.13, 0.45, -0.5, H + 0.22, ab, _m_black())


func _build_jetties() -> void:
	var deck := _m_deck()
	var wood := _m_wood_dark()
	var top := MaasgroepSite.JETTY_H
	for j: Array in site.jetties:
		var a1 := float(j[0]); var d1 := float(j[1]); var a2 := float(j[2]); var d2 := float(j[3]); var wdt := float(j[4])
		var jl := Vector2(a2 - a1, d2 - d1).length()
		var ang := atan2(a2 - a1, d2 - d1)   # in het (d, a)-vlak; lokaal X = d
		var mi := _box(Vector3(jl, 0.14, wdt), (d1 + d2) * 0.5, top - 0.07, (a1 + a2) * 0.5, deck)
		mi.rotation.y = -ang
		var n := maxi(1, int(jl / 3.0))
		for k in n + 1:
			var t := float(k) / float(n)
			var ca := lerpf(a1, a2, t); var cd := lerpf(d1, d2, t)
			var side := Vector2(cos(ang), -sin(ang)) * (wdt * 0.5 + 0.08)   # loodrecht in (a, d)
			for s: float in [-1.0, 1.0]:
				_cyl(0.09, 2.6, cd + side.y * s, top + 0.35 - 1.3, ca + side.x * s, wood)


# ================================================================ gebouwen
func _build_aframe_hall() -> void:
	# Hoge A-framehal (Maasgroep 18): nok haaks op de kade, glazen kopgevel met rode
	# kozijnen en een rood balkon naar het water, zonnepanelen op het noordvlak.
	_under(0.0, 7.0, func() -> void:
		var d_w := -22.0; var d_e := -5.0; var half := 5.0; var ridge := 9.0
		var hl := d_e - d_w
		var dc := (d_w + d_e) * 0.5
		var base := H
		_prism(hl, half * 2.0, ridge, dc, base, 0.0, _m_clad())
		var eave := 0.6
		_roof_slab(hl + 0.8, dc, -half - eave * 0.6, base, 0.05, base + ridge + 0.15, _m_roof())
		_roof_slab(hl + 0.8, dc, half + eave * 0.6, base, -0.05, base + ridge + 0.15, _m_roof())
		var sp := _roof_slab(hl - 2.0, dc, -half + 0.6, base + 0.95, -0.7, base + ridge - 1.0, _m_solar(), 0.06)
		sp.position += Vector3(0.0, 0.12, 0.0)
		for seg: Array in [[d_w + 1.2, dc - 2.0], [dc + 4.0, d_e - 1.0]]:
			var sl: float = seg[1] - seg[0]
			var sp2 := _roof_slab(sl, (seg[0] + seg[1]) * 0.5, half - 0.6, base + 0.95, 0.7, base + ridge - 1.0, _m_solar(), 0.06)
			sp2.position += Vector3(0.0, 0.12, 0.0)
		var gl := _prism(0.08, half * 2.0 - 0.6, ridge - 0.5, d_e + 0.05, base + 0.1, 0.0, _m_glass())
		gl.name = "Glasgevel"
		var red := _m_red()
		for k in 7:
			var aa := -half + 0.3 + float(k) * (half * 2.0 - 0.6) / 6.0
			var hh := (ridge - 0.5) * (1.0 - absf(aa) / (half - 0.3))
			if hh > 0.3:
				_box(Vector3(0.14, hh, 0.12), d_e + 0.1, base + 0.1 + hh * 0.5, aa, red)
		for yy: float in [2.6, 5.4]:
			var wdt: float = (half * 2.0 - 0.6) * (1.0 - yy / (ridge - 0.5))
			_box(Vector3(0.14, 0.12, wdt), d_e + 0.1, base + yy, 0.0, red)
		_box(Vector3(1.6, 0.14, 6.0), d_e + 0.8, base + 2.6, 0.0, red)
		_box(Vector3(0.06, 1.0, 6.0), d_e + 1.55, base + 3.15, 0.0, red)
		for s: float in [-2.9, 2.9]:
			_box(Vector3(0.12, 2.6, 0.12), d_e + 1.5, base + 1.3, s, red)
		# Dakkapel op het zuidvlak
		_box(Vector3(5.0, 2.0, 2.2), dc + 1.0, base + 4.6, 3.0, _m_clad())
		_box(Vector3(5.6, 0.16, 2.6), dc + 1.0, base + 5.68, 3.2, _m_roof())
		_box(Vector3(4.4, 1.3, 0.06), dc + 1.0, base + 4.6, 4.12, _m_glass())
		for k in 4:
			_box(Vector3(0.12, 1.5, 0.1), dc + 1.0 - 2.2 + float(k) * 1.47, base + 4.6, 4.16, red)
		# Lage aanbouw aan de zuidkant: bruine delen, rode boeidelen, grote open deur
		var a_in := half - 0.6; var a_out := half + 3.2; var hb := 3.3
		_box(Vector3(hl, hb, a_out - a_in), dc, base + hb * 0.5, (a_in + a_out) * 0.5, _m_clad())
		_roof_slab(hl + 0.6, dc, a_out + 0.4, base + hb - 0.1, a_in, base + hb + 0.6, _m_roof(), 0.14)
		_box(Vector3(hl + 0.6, 0.28, 0.08), dc, base + hb - 0.05, a_out + 0.42, red)
		_box(Vector3(3.2, 2.6, 0.05), dc + 2.5, base + 1.3, a_out + 0.03, _mat("dark_in", Color(0.05, 0.05, 0.05), 1.0))
		for dd: float in [dc + 0.85, dc + 4.15]:
			_box(Vector3(0.18, 2.8, 0.12), dd, base + 1.4, a_out + 0.06, red)
		_box(Vector3(3.5, 0.18, 0.12), dc + 2.5, base + 2.75, a_out + 0.06, red)
		_box(Vector3(0.05, 1.1, 2.4), d_e + 0.03, base + 1.8, (a_in + a_out) * 0.5, _m_glass())
		# Laag tussenlid naar de groene loods (achterkant)
		_box(Vector3(2.2, 2.8, 4.3), d_w - 1.0, base + 1.4, -3.65, _m_clad())
		_box(Vector3(2.5, 0.16, 4.6), d_w - 1.0, base + 2.88, -3.65, _m_roof())
	)


## Groene loods (Maasgroep 18): lang en laag, hol, met een schuifdeur aan de zuidkant.
## Binnen: betonvloer, lamp, werkbank, rekken met zwemvesten en de Mariner op een motorbok.
var shed_door: Node3D
var motor_stand: Node3D
var _door_open_t := 0.0

func _build_green_shed() -> void:
	var s := MaasgroepSite.SHED
	var a0: float = s["a0"]; var a1: float = s["a1"]; var d0: float = s["d0"]; var d1: float = s["d1"]; var hw: float = s["h"]
	var door_d: float = s["door_d"]; var door_w: float = s["door_w"]
	var ac := (a0 + a1) * 0.5; var dc := (d0 + d1) * 0.5
	var g := _m_green(); var t := 0.2
	var trim := _mat("green_trim", Color(0.10, 0.32, 0.16), 0.7)
	# Muren (met de deuropening in de zuidmuur)
	_box(Vector3(d1 - d0, hw, t), dc, H + hw * 0.5, a0 + t * 0.5, g)
	_box(Vector3(t, hw, a1 - a0), d0 + t * 0.5, H + hw * 0.5, ac, g)
	_box(Vector3(t, hw, a1 - a0), d1 - t * 0.5, H + hw * 0.5, ac, g)
	var dd0 := door_d - door_w * 0.5; var dd1 := door_d + door_w * 0.5
	_box(Vector3(dd0 - d0, hw, t), (d0 + dd0) * 0.5, H + hw * 0.5, a1 - t * 0.5, g)
	_box(Vector3(d1 - dd1, hw, t), (dd1 + d1) * 0.5, H + hw * 0.5, a1 - t * 0.5, g)
	_box(Vector3(door_w, hw - 2.5, t), door_d, H + 2.5 + (hw - 2.5) * 0.5, a1 - t * 0.5, g)
	# Puntgevels en zadeldak (nok langs de lengte, d)
	var roof := _prism(d1 - d0 + 0.6, a1 - a0 + 0.8, 1.3, dc, H + hw, ac, _m_roof())
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var ceil := _slab(a0, a1, d0, d1, H + hw - 0.02, H + hw, _mat("ceiling", Color(0.55, 0.52, 0.46), 0.9, _stripe_tex(8, false, 0.06, 0.15), 0.8))
	ceil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	for dd: float in [d0 + 0.1, d1 - 0.1]:
		_prism(0.2, a1 - a0, 1.2, dd, H + hw, ac, g)
	_box(Vector3(d1 - d0 + 0.6, 0.25, 0.1), dc, H + hw - 0.05, a1 + 0.42, trim)
	_box(Vector3(d1 - d0 + 0.6, 0.25, 0.1), dc, H + hw - 0.05, a0 - 0.42, trim)
	# Ramen met witte kozijnen in de zuidmuur
	for dd: float in [d0 + 2.5, d0 + 6.0, d1 - 2.0]:
		_box(Vector3(1.6, 1.0, 0.06), dd, H + 1.8, a1 + 0.02, _m_glass())
		_box(Vector3(1.8, 1.2, 0.04), dd, H + 1.8, a1 + 0.0, _m_white())
	# Kozijn + schuifdeur (rail boven de opening)
	_box(Vector3(door_w + 3.0, 0.1, 0.12), door_d - 1.4, H + 2.62, a1 + 0.08, _m_black())
	shed_door = Node3D.new()
	shed_door.name = "LoodsDeur"
	shed_door.position = Vector3(door_d, 0.0, a1 + 0.12)
	root.add_child(shed_door)
	var dm := _mat("door_g", Color(0.16, 0.36, 0.22), 0.8, _stripe_tex(8, true, 0.08, 0.1), 0.8)
	_box(Vector3(door_w + 0.1, 2.5, 0.06), 0.0, H + 1.25, 0.0, dm, 0.0, shed_door)
	_box(Vector3(0.05, 0.3, 0.06), door_w * 0.5 - 0.25, H + 1.1, 0.06, _m_black(), 0.0, shed_door)
	# Binnen: vloer, lamp, werkbank, rek met zwemvesten, peddels
	_slab(a0 + t, a1 - t, d0 + t, d1 - t, H, H + 0.02, _mat("concrete", Color(0.52, 0.52, 0.50), 0.95))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(dc, H + hw - 0.4, ac)
	lamp.omni_range = 11.0
	lamp.light_energy = 1.3
	lamp.light_color = Color(1.0, 0.93, 0.8)
	root.add_child(lamp)
	var wood := _mat("table", Color(0.55, 0.38, 0.22), 0.85)
	_box(Vector3(2.6, 0.08, 0.8), d1 - 2.2, H + 0.9, a0 + 0.62, wood)
	for dd: float in [d1 - 3.4, d1 - 1.0]:
		_box(Vector3(0.08, 0.9, 0.7), dd, H + 0.45, a0 + 0.62, wood)
	# Kapstokrek met zwemvesten tegen de noordmuur
	_box(Vector3(3.2, 0.08, 0.3), dc + 2.5, H + 1.75, a0 + 0.35, wood)
	var vest := _mat("vest", Color(0.95, 0.42, 0.05), 0.7)
	for k in 6:
		_box(Vector3(0.42, 0.55, 0.14), dc + 1.2 + float(k) * 0.52, H + 1.4, a0 + 0.36, vest)
	for k in 4:
		var p := _box(Vector3(0.06, 2.2, 0.16), d0 + 0.5, H + 1.15, a0 + 1.2 + float(k) * 0.35, wood)
		p.rotation.x = 0.12
	# Motorbok met de Mariner
	var mp := site.shed_motor_local()
	motor_stand = Node3D.new()
	motor_stand.name = "Motorbok"
	motor_stand.position = Vector3(mp.y, H, mp.x)
	root.add_child(motor_stand)
	# Bok: twee A-poten (langs a), een dwarsbalk met een houten plank als spiegel
	var steel := _mat("stand_steel", Color(0.25, 0.27, 0.30), 0.5, null, 0.0, 0.6)
	for s2: float in [-0.32, 0.32]:
		for k: float in [-1.0, 1.0]:
			var leg := _box(Vector3(0.05, 1.28, 0.05), k * 0.2, 0.6, s2, steel, 0.0, motor_stand)
			leg.rotation.z = k * 0.32
	_box(Vector3(0.06, 0.06, 0.8), 0.0, 1.2, 0.0, steel, 0.0, motor_stand)
	_box(Vector3(0.05, 0.32, 0.42), 0.0, 1.1, 0.0, _mat("stand_wood", Color(0.62, 0.48, 0.30), 0.85), 0.0, motor_stand)
	for k in 2:
		_cyl(0.06, 0.08, 0.25, 0.04, -0.32 + float(k) * 0.64, _m_black(), motor_stand).rotation.x = PI * 0.5
	# De motor hangt met zijn spiegelklem over de plank (klem in het model op x = -1.0, y = 0.28)
	var motor := RibBuilder.new().build_motor_only()
	motor.position = Vector3(1.0 - 0.03, 1.1 - 0.28, 0.0)
	motor.name = "MarinerMotor"
	motor_stand.add_child(motor)
	var tank := _box(Vector3(0.45, 0.28, 0.32), 0.7, 0.14, 0.55, _mat("rib_tank", Color(0.78, 0.08, 0.06), 0.5), 0.0, motor_stand)
	tank.name = "Tank"


## Schuifdeur van de loods open/dicht laten glijden (MaasgroepSite.shed_door_open).
func _update_shed(dt: float) -> void:
	if shed_door == null:
		return
	var want := 1.0 if site.shed_door_open else 0.0
	_door_open_t = move_toward(_door_open_t, want, dt * 1.2)
	var s := MaasgroepSite.SHED
	shed_door.position.x = float(s["door_d"]) - smoothstep(0.0, 1.0, _door_open_t) * (float(s["door_w"]) + 0.1)


func _build_rwv() -> void:
	# Rotterdamse Watersportvereniging: wit met rode band, donker zadeldak met zonnepanelen.
	var a0 := 26.0; var a1 := 37.0; var d0 := -38.0; var d1 := -15.0; var hw := 3.4
	var ac := (a0 + a1) * 0.5; var dc := (d0 + d1) * 0.5
	_box(Vector3(d1 - d0, hw, a1 - a0), dc, H + hw * 0.5, ac, _m_white())
	_box(Vector3(d1 - d0 + 0.1, 0.35, a1 - a0 + 0.1), dc, H + hw - 0.2, ac, _m_red())
	_prism(d1 - d0 + 0.8, a1 - a0 + 0.8, 2.6, dc, H + hw, ac, _m_roof())
	_roof_slab(d1 - d0 - 2.0, dc, a0 + 0.9, H + hw + 0.3, ac - 0.8, H + hw + 2.0, _m_solar(), 0.05)
	_roof_slab(d1 - d0 - 2.0, dc, a1 - 0.9, H + hw + 0.3, ac + 0.8, H + hw + 2.0, _m_solar(), 0.05)
	for k in 5:
		var dd := d0 + 2.5 + float(k) * 4.4
		_box(Vector3(2.2, 1.3, 0.06), dd, H + 1.8, a0 - 0.03, _m_glass())
		_box(Vector3(2.4, 1.5, 0.04), dd, H + 1.8, a0 - 0.01, _m_red())
	_box(Vector3(0.06, 2.2, 6.0), d1 + 0.03, H + 1.6, ac, _m_glass())
	var lbl := Label3D.new()
	lbl.text = "R.W.V."
	lbl.font_size = 96
	lbl.pixel_size = 0.01
	lbl.modulate = Color(0.75, 0.08, 0.08)
	lbl.position = Vector3(d1 + 0.05, H + 2.9, ac)
	lbl.rotation.y = PI * 0.5
	root.add_child(lbl)


func _build_stella_maris() -> void:
	# Scoutinggroep Stella Maris: bruin houten gebouw (twee lagen), plat dak, vuurplaats op het erf.
	var a0 := -31.0; var a1 := -16.0; var d0 := -29.0; var d1 := -8.0; var hw := 5.6
	var ac := (a0 + a1) * 0.5; var dc := (d0 + d1) * 0.5
	_box(Vector3(d1 - d0, hw, a1 - a0), dc, H + hw * 0.5, ac, _mat("sm_clad", Color(0.42, 0.29, 0.18), 0.88, _stripe_tex(10, false, 0.07, 0.2), 0.7))
	_box(Vector3(d1 - d0 + 0.6, 0.3, a1 - a0 + 0.6), dc, H + hw + 0.15, ac, _m_roof())
	for k in 4:
		for yy: float in [1.6, 4.2]:
			var dd := d0 + 3.0 + float(k) * 4.8
			_box(Vector3(1.8, 1.2, 0.06), dd, H + yy, a1 + 0.03, _m_glass())
			_box(Vector3(2.0, 1.4, 0.04), dd, H + yy, a1 + 0.01, _m_white())
	for k in 3:
		_box(Vector3(0.06, 1.4, 2.4), d1 + 0.03, H + 4.2, a0 + 3.0 + float(k) * 4.5, _m_glass())
	_box(Vector3(0.06, 2.3, 1.6), d1 + 0.03, H + 1.15, a1 - 3.0, _mat("door_sm", Color(0.2, 0.3, 0.55), 0.7))
	# Vuurplaats (stenen kring) op het betonnen erf
	var stone := _mat("stone", Color(0.45, 0.44, 0.42), 0.95)
	for k in 10:
		var ang := float(k) / 10.0 * TAU
		_box(Vector3(0.35, 0.25, 0.35), -4.3 + cos(ang) * 1.1, H + 0.12, -7.8 + sin(ang) * 1.1, stone, ang)
	_cyl(0.85, 0.04, -4.3, H + 0.04, -7.8, _mat("ash", Color(0.12, 0.11, 0.1), 1.0))


func _build_tent() -> void:
	var ac := 29.75; var dc := -9.0
	_box(Vector3(8.0, 2.4, 3.5), dc, H + 1.2, ac, _m_white())
	_prism(8.2, 3.7, 1.1, dc, H + 2.4, ac, _m_white())


# ================================================================ vlaggen, kraan, hekken, ingang, bomen
func _build_flags() -> void:
	var specs := [
		[-2.6, 1.0, [Color.html("#ae1c28"), Color.html("#ffffff"), Color.html("#21468b")]],
		[-2.6, 2.8, [Color.html("#5a2d82"), Color.html("#f2c500"), Color.html("#5a2d82")]],
		[-3.5, -13.0, [Color.html("#1d4f91"), Color.html("#ffffff"), Color.html("#1d4f91")]],
	]
	for s in specs:
		var pivot := Node3D.new()
		pivot.position = Vector3(float(s[0]), H, float(s[1]))
		root.add_child(pivot)
		_cyl(0.07, 9.0, 0.0, 4.5, 0.0, _m_white(), pivot)
		_cyl(0.12, 0.25, 0.0, 9.1, 0.0, _mat("gold", Color(0.85, 0.7, 0.25), 0.4, null, 0.0, 0.6), pivot)
		var cols: Array = s[2]
		var img := Image.create_empty(6, 3, false, Image.FORMAT_RGBA8)
		for fy in 3:
			for fx in 6:
				img.set_pixel(fx, fy, cols[fy])
		var fm := StandardMaterial3D.new()
		fm.albedo_texture = ImageTexture.create_from_image(img)
		fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var cloth := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.8, 1.2)
		cloth.mesh = q
		cloth.material_override = fm
		cloth.position = Vector3(0.9, 8.3, 0.0)
		pivot.add_child(cloth)
		flags.append({"pivot": pivot, "cloth": cloth})


func _build_mast_crane() -> void:
	# Witte mastenkraan op de kade tussen het haventje en de RWV
	var w := _m_white()
	_box(Vector3(0.9, 0.3, 0.9), -1.2, H + 0.15, 22.0, _m_paving())
	_cyl(0.11, 6.5, -1.2, H + 3.3, 22.0, w)
	var boom := _cyl(0.07, 4.5, -0.2, H + 5.6, 22.0, w)
	boom.rotation.z = -1.05
	var stay := _cyl(0.02, 2.6, -0.6, H + 5.0, 22.0, _m_black())
	stay.rotation.z = 0.6


func _build_fences_and_entrance() -> void:
	# Hekken uit MaasgroepSite.walls (behalve de loodsmuren): grenzen tussen de terreinen + westrand
	for w: Array in site.walls.slice(5):
		_fence(float(w[0]), float(w[1]), float(w[2]), float(w[3]))
	# Haag langs de grens met Stella Maris (aan hun kant)
	var bush := _mat("bush", Color(0.20, 0.36, 0.14), 0.95)
	var dd := MaasgroepSite.D0 + 2.0
	while dd < -2.0:
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.9; sm.height = 1.6
		b.mesh = sm
		b.material_override = bush
		b.position = Vector3(dd, H + 0.6, MaasgroepSite.B_SM - 0.9)
		root.add_child(b)
		dd += 1.6
	# Zwart stalen poorthek bij de ingang (a 7..10), met lantaarnpaal
	var D0 := MaasgroepSite.D0
	var blk := _m_black()
	for s: float in [7.75, 9.25]:
		_box(Vector3(0.06, 0.06, 1.45), D0, H + 1.9, s, blk)
		_box(Vector3(0.06, 0.06, 1.45), D0, H + 0.15, s, blk)
		for k in 8:
			_box(Vector3(0.03, 1.8, 0.03), D0, H + 1.0, s - 0.63 + float(k) * 0.18, blk)
	for s: float in [7.0, 10.0]:
		_box(Vector3(0.12, 2.2, 0.12), D0, H + 1.1, s, blk)
	var grey := _mat("lamp", Color(0.6, 0.62, 0.64), 0.5, null, 0.0, 0.5)
	_cyl(0.07, 6.0, D0 + 1.5, H + 3.0, 11.5, grey)
	_box(Vector3(0.6, 0.18, 0.3), D0 + 1.75, H + 6.0, 11.5, grey)
	var sign := Label3D.new()
	sign.text = "Scouting Maasgroep 18"
	sign.font_size = 72
	sign.pixel_size = 0.006
	sign.modulate = Color(0.95, 0.95, 0.9)
	sign.outline_modulate = Color(0.1, 0.2, 0.1)
	sign.position = Vector3(D0 - 0.08, H + 2.5, 8.5)
	sign.rotation.y = PI * 0.5
	root.add_child(sign)


func _build_trees_and_props() -> void:
	var leaf := Color(0.25, 0.42, 0.16)
	for t in [[-46.0, -26.0, 13.0, 3.4], [-40.0, -12.0, 12.0, 3.0], [-47.0, 16.0, 13.0, 3.6], [-33.0, 21.0, 10.0, 2.8], [-45.0, 31.0, 12.0, 3.2], [-48.0, 2.0, 11.0, 3.0], [-21.0, 20.5, 9.0, 2.6]]:
		_tree(float(t[0]), float(t[1]), float(t[2]), float(t[3]), leaf, "leaf")
	_tree(-12.0, 21.5, 6.0, 2.0, Color(0.93, 0.70, 0.80), "blossom")   # bloesemboom bij het haventje
	var wood := _mat("table", Color(0.55, 0.38, 0.22), 0.85)
	for p in [[-28.0, 18.0], [-24.0, 20.5], [-20.0, -9.0], [-14.0, -6.0]]:
		var d := float(p[0]); var a := float(p[1])
		_box(Vector3(0.8, 0.06, 2.0), d, H + 0.75, a, wood)
		for s: float in [-0.7, 0.7]:
			_box(Vector3(0.3, 0.05, 2.0), d + s, H + 0.45, a, wood)
		for s: float in [-0.8, 0.8]:
			_box(Vector3(1.6, 0.72, 0.08), d, H + 0.38, a + s, wood)
	# Blauwe bootje op een trailer op het grasveld (satellietfoto)
	var tr := Node3D.new()
	tr.position = Vector3(-16.6, H, 19.8)
	tr.rotation.y = 0.3
	root.add_child(tr)
	_box(Vector3(3.6, 0.08, 0.1), 0.0, 0.45, -0.6, _m_black(), 0.0, tr)
	_box(Vector3(3.6, 0.08, 0.1), 0.0, 0.45, 0.6, _m_black(), 0.0, tr)
	for s: float in [-0.75, 0.75]:
		_cyl(0.28, 0.18, -0.3, 0.28, s, _m_black(), tr).rotation.x = PI * 0.5
	_box(Vector3(3.4, 0.55, 1.4), 0.0, 0.8, 0.0, _mat("blue_boat", Color(0.12, 0.30, 0.62), 0.5), 0.0, tr)
	_box(Vector3(3.3, 0.06, 1.3), 0.0, 1.08, 0.0, _m_white(), 0.0, tr)


# ================================================================ boten
func _build_boats(boat_builder: BoatBuilder) -> void:
	for b: Dictionary in site.berths:
		var wp := site.to_world(float(b["a"]), float(b["d"]))
		var yaw := site.yaw_of(b["dir"])
		var kind: String = b["kind"]
		var g: Node3D = null
		var y := 0.0
		if kind == "bink":
			g = _build_ms_bink()
		elif kind == "wit" or kind == "motor":
			g = _small_boat(kind == "motor")
		elif boat_builder != null:
			var vb := boat_builder.build_lelievlet({"logo": false, "crew": false, "low_detail": true, "sails": false})
			g = vb["group"]
			y = 0.1
			moored.append(g)
		if g == null:
			continue
		g.position = Vector3(wp.x, y, wp.y)
		g.rotation.y = yaw
		add_child(g)


## Witte sloep / motorboot van Stella Maris (eenvoudig): romp, spitse boeg, blauwe streep, dek.
func _small_boat(motor: bool) -> Node3D:
	var g := Node3D.new()
	var L := 6.4 if motor else 4.8
	var B := 2.2 if motor else 1.7
	var wh := _mat("boat_white", Color(0.93, 0.93, 0.92), 0.45)
	var hl := L - B * 0.7
	_box(Vector3(hl, 0.75, B), -B * 0.35, 0.15, 0.0, wh, 0.0, g)
	var bs := B / sqrt(2.0)
	_box(Vector3(bs, 0.75, bs), hl * 0.5 - B * 0.35, 0.15, 0.0, wh, PI * 0.25, g)
	_box(Vector3(hl + 0.02, 0.08, B + 0.02), -B * 0.35, 0.3, 0.0, _mat("boat_stripe", Color(0.10, 0.25, 0.55), 0.5), 0.0, g)
	_box(Vector3(hl - 0.3, 0.04, B - 0.2), -B * 0.35, 0.5, 0.0, _mat("boat_deck", Color(0.80, 0.78, 0.72), 0.8), 0.0, g)
	if motor:
		_box(Vector3(2.0, 1.0, B - 0.5), 0.4, 1.0, 0.0, wh, 0.0, g)
		_box(Vector3(0.05, 0.5, B - 0.7), 1.42, 1.15, 0.0, _m_glass(), 0.0, g)
		_box(Vector3(0.35, 0.8, 0.35), -L * 0.5 + 0.25, 0.7, 0.0, _m_black(), 0.0, g)
	else:
		_box(Vector3(0.25, 0.1, B - 0.2), -0.3, 0.6, 0.0, _m_white(), 0.0, g)
		_box(Vector3(0.25, 0.1, B - 0.2), -1.4, 0.6, 0.0, _m_white(), 0.0, g)
	return g


## MS Bink: lang woonschip, donkerrode romp met zwarte onderkant, crème opbouw met
## patrijspoorten, stuurhut achter, zonnepaneel en gele berghoutstreep. Lokaal +X = boeg.
func _build_ms_bink() -> Node3D:
	var g := Node3D.new()
	g.name = "MSBink"
	var L := MaasgroepSite.BINK_LEN; var B := MaasgroepSite.BINK_BEAM
	var hull_red := _mat("bink_red", Color(0.42, 0.08, 0.08), 0.6)
	var cream := _mat("bink_cream", Color(0.88, 0.80, 0.62), 0.7)
	_box(Vector3(L - 3.0, 1.1, B), -1.5, -0.25, 0.0, _m_black(), 0.0, g)
	_box(Vector3(L - 3.0, 1.0, B), -1.5, 0.75, 0.0, hull_red, 0.0, g)
	# Spitse boeg: ruit (45° gedraaide doos) waarvan de voorste helft uit de romp steekt
	var bs := B / sqrt(2.0)
	_box(Vector3(bs, 1.1, bs), L * 0.5 - 3.0, -0.25, 0.0, _m_black(), PI * 0.25, g)
	_box(Vector3(bs, 1.0, bs), L * 0.5 - 3.0, 0.75, 0.0, hull_red, PI * 0.25, g)
	_box(Vector3(bs - 0.07, 0.08, bs - 0.07), L * 0.5 - 3.0, 1.28, 0.0, _m_deck(), PI * 0.25, g)
	_box(Vector3(L - 2.8, 0.12, B + 0.04), -1.5, 1.1, 0.0, _mat("bink_yellow", Color(0.95, 0.72, 0.10), 0.5), 0.0, g)
	_box(Vector3(L - 3.4, 0.08, B - 0.1), -1.5, 1.28, 0.0, _m_deck(), 0.0, g)
	_box(Vector3(14.0, 1.4, B - 1.2), -1.0, 1.95, 0.0, cream, 0.0, g)
	_box(Vector3(14.4, 0.12, B - 0.9), -1.0, 2.7, 0.0, _mat("bink_roof", Color(0.45, 0.30, 0.18), 0.7), 0.0, g)
	_box(Vector3(2.2, 0.05, 1.6), 1.5, 2.8, 0.0, _m_solar(), 0.0, g)
	for k in 8:
		for s: float in [-1.0, 1.0]:
			var p := _cyl(0.17, 0.06, -7.0 + float(k) * 1.8, 2.0, s * (B - 1.2) * 0.5, _m_black(), g)
			p.rotation.x = PI * 0.5
	# Stuurhut achter
	_box(Vector3(2.8, 2.2, B - 1.2), -10.0, 2.35, 0.0, cream, 0.0, g)
	_box(Vector3(3.0, 0.14, B - 0.9), -10.0, 3.5, 0.0, _mat("bink_roof", Color(0.45, 0.30, 0.18), 0.7), 0.0, g)
	_box(Vector3(0.05, 0.8, B - 1.6), -8.58, 2.9, 0.0, _m_glass(), 0.0, g)
	# Naambord
	var lbl := Label3D.new()
	lbl.text = "MS BINK"
	lbl.font_size = 64
	lbl.pixel_size = 0.006
	lbl.modulate = Color(0.95, 0.95, 0.95)
	lbl.outline_modulate = Color(0.1, 0.1, 0.1)
	lbl.position = Vector3(L * 0.5 - 4.5, 0.75, B * 0.5 + 0.03)
	g.add_child(lbl)
	return g


# ================================================================ elk frame
func update(sim_t: float, wind_vec: Vector2) -> void:
	_update_shed(1.0 / 60.0)
	if details != null:
		details.update(sim_t)
	if scouts != null:
		scouts.update(sim_t)
	for f: Dictionary in flags:
		var pivot: Node3D = f["pivot"]
		pivot.global_rotation.y = -atan2(wind_vec.y, wind_vec.x)
		(f["cloth"] as Node3D).rotation.y = sin(sim_t * 6.0 + pivot.position.z) * 0.14
