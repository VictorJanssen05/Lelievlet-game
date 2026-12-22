class_name MaasgroepBuilder
extends MaasgroepParts
## 3D-terreinen aan de haven volgens MaasgroepSite. De gebouwen, grond, het gras en de bomen maakt
## Terrein (scripts/world/terrein/, naar de goedgekeurde 3D-schets); hier staan de kade, steigers, de binnenkant
## en schuifdeur van de loods, vlaggen, mastenkraan, hekken en alle afgemeerde boten met het wachtschip Avontuur, en MS Bink op de kant.
## Alles in site-lokale assen (X = d, Z = a); bouwstenen en materialen in MaasgroepParts.

var terrein: Terrein
var moored: Array[Node3D] = []
var flags: Array = []          # [{pivot: Node3D, cloth: MeshInstance3D}]
var details: HarbourDetails    # meertouwen, stootkussens, eenden, waterlelies
var scouts: ShoreScouts        # scouts aan wal (zitten, kletsen, lopen)
var loods: Botenloods             # binnenkant en schuifdeuren van de botenloods
var kar: HellingKar                # botenkar op de rails; HellingMode laat hem rijden
var thor: ThorBuilder              # sleepboot; ThorMode laat hem varen
var avontuur: AvontuurBuilder     # wachtschip; de Avontuur-node is avontuur.g (WachtschipMode laat hem varen)


func build(site_in: MaasgroepSite, lake_in: LakeData, boat_builder: BoatBuilder) -> void:
	site = site_in
	lake = lake_in
	name = "Maasgroep18"
	root = Node3D.new()
	root.name = "Terrein"
	root.transform = site.site_xform()
	add_child(root)
	tm = TerreinMaterialen.new()
	terrein = Terrein.new()
	root.add_child(terrein)
	terrein.bouw(site, lake, tm)
	_build_quay()
	_build_jetties()
	_build_green_shed()
	_build_flags()
	_build_mast_crane()
	_build_fences_and_entrance()
	_build_boats(boat_builder)
	# MS Bink staat op bokken voor het balkon, met de boeg naar het haventje
	var bink := BinkBuilder.new().build(tm)
	bink.position = Vector3(MaasgroepSite.BINK.y, H + BinkBuilder.OP_DE_KANT, MaasgroepSite.BINK.x)
	bink.rotation.y = -PI * 0.5
	root.add_child(bink)
	loods = Botenloods.new()
	terrein.add_child(loods)
	loods.bouw(tm)
	kar = HellingKar.new()
	root.add_child(kar)
	kar.bouw(tm)
	kar.zet(HellingKar.D_ONDER)
	details = HarbourDetails.new()
	details.build_details(site, lake)
	add_child(details)
	scouts = ShoreScouts.new()
	scouts.build_scouts(site)
	add_child(scouts)


# ================================================================ grond & kade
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
	# (de kop is open: daar loopt de botenhelling het terrein op, zie Terrein)
	# Zijkanten van het terrein
	_quay_wall(A0 + w * 0.5, -w * 0.5, A0 + w * 0.5, D0, false)
	_quay_wall(A1 - w * 0.5, -w * 0.5, A1 - w * 0.5, D0, false)
	# Bolders op de kade
	for ab: float in [-20.0, -9.0, -4.0, 3.0, 8.5, 14.5, 25.5, 34.0]:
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
## Groene loods (Maasgroep 18): lang en laag, hol, met een schuifdeur aan de noordkant.
## Binnen: betonvloer, lamp, werkbank, rekken met zwemvesten en de Mariner op een motorbok.
var shed_door: Node3D
var motor_stand: Node3D
var _door_open_t := 0.0

func _build_green_shed() -> void:
	var s := MaasgroepSite.SHED
	var a0: float = s["a0"]; var a1: float = s["a1"]; var d0: float = s["d0"]; var d1: float = s["d1"]; var hw: float = s["h"]
	var door_d: float = s["door_d"]; var door_w: float = s["door_w"]
	var ac := (a0 + a1) * 0.5; var dc := (d0 + d1) * 0.5
	var t := 0.2
	# De muren en het dak staan in Bijgebouwen; hier de schuifdeur (rail boven de opening) en de binnenkant
	shed_door = Node3D.new()
	shed_door.name = "LoodsDeur"
	shed_door.position = Vector3(door_d, H, a0 - 0.08)
	root.add_child(shed_door)
	var db := TerreinBouwer.new()
	var hd := door_w * 0.5 + 0.05
	db.doos(-hd, hd, 0.03, 2.4, -0.025, 0.025, tm.m.loodsgroen)
	db.nerf = Vector3.UP
	db.vlak([Vector3(-hd, 0.03, -0.027), Vector3(hd, 0.03, -0.027), Vector3(hd, 2.4, -0.027), Vector3(-hd, 2.4, -0.027)], Vector3(0, 0, -1), tm.m.loodsgroen)
	for y: float in [0.3, 2.1]:
		db.doos(-hd, hd, y - 0.06, y + 0.06, -0.05, -0.025, tm.m.loodsgroen)
	db.doos(-hd + 0.12, -hd + 0.16, 0.95, 1.25, -0.08, -0.045, tm.m.staal)
	db.klaar(shed_door)
	# Binnen: vloer, lamp, werkbank, rek met zwemvesten, peddels
	_slab(a0 + 0.12, a1 - 0.12, d0 + 0.12, d1 - 0.12, H, H + 0.02, tm.m.plint)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(dc, H + hw - 0.4, ac)
	lamp.omni_range = 8.0
	lamp.light_energy = 4.5
	lamp.light_color = Color(1.0, 0.93, 0.8)
	root.add_child(lamp)
	var wood := _mat("table", Color(0.55, 0.38, 0.22), 0.85)
	_box(Vector3(2.6, 0.08, 0.8), d1 - 2.2, H + 0.9, a1 - 0.62, wood)
	for dd: float in [d1 - 3.4, d1 - 1.0]:
		_box(Vector3(0.08, 0.9, 0.7), dd, H + 0.45, a1 - 0.62, wood)
	# Kapstokrek met zwemvesten tegen de achtermuur
	_box(Vector3(3.2, 0.08, 0.3), dc - 1.4, H + 1.75, a1 - 0.35, wood)
	var vest := _mat("vest", Color(0.95, 0.42, 0.05), 0.7)
	for k in 6:
		_box(Vector3(0.42, 0.55, 0.14), dc - 2.7 + float(k) * 0.52, H + 1.4, a1 - 0.36, vest)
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
	shed_door.position.x = float(s["door_d"]) + smoothstep(0.0, 1.0, _door_open_t) * (float(s["door_w"]) + 0.1)


# ================================================================ vlaggen, kraan, hekken, ingang, bomen
func _build_flags() -> void:
	# [d, y boven de tegels, a, breedte, kleuren, eigen mast]. De mast van Maasgroep 18 (gaffel naar het land, zonder
	# stagen) staat in Bijgebouwen.
	# Aan de mast van Maasgroep 18: de Nederlandse vlag aan de gaffel en de blauwe scoutingvlag van de groep aan de ra.
	var blauw := Color.html("#1f2f7a")
	var specs := [
		[MaasgroepSite.VLAGGENMAST_D - 1.65, 9.75, MaasgroepSite.SLIP_A, 1.7, [Color.html("#ae1c28"), Color.html("#ffffff"), Color.html("#21468b")], false],
		[MaasgroepSite.VLAGGENMAST_D, 8.45, MaasgroepSite.SLIP_A + 1.0, 1.5, [blauw, blauw, blauw], false, true],
		[-3.5, 8.3, -13.0, 1.8, [Color.html("#1d4f91"), Color.html("#ffffff"), Color.html("#1d4f91")], true],
	]
	for s in specs:
		var pivot := Node3D.new()
		pivot.position = Vector3(s[0], H, s[2])
		root.add_child(pivot)
		if s[5]:
			_cyl(0.07, 9.0, 0.0, 4.5, 0.0, _m_white(), pivot)
			_cyl(0.12, 0.25, 0.0, 9.1, 0.0, _mat("gold", Color(0.85, 0.7, 0.25), 0.4, null, 0.0, 0.6), pivot)
		var fm := ShaderMaterial.new()
		fm.shader = load("res://shaders/terrein/vlag.gdshader")
		var cols: Array = s[4]
		for i in 3:
			fm.set_shader_parameter("k%d" % i, cols[i])
		fm.set_shader_parameter("breed", s[3])
		fm.set_shader_parameter("lelie", 1.0 if s.size() > 6 else 0.0)
		var cloth := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(s[3], float(s[3]) * 0.62)
		q.orientation = PlaneMesh.FACE_Z
		q.subdivide_width = 14
		q.subdivide_depth = 6
		cloth.mesh = q
		cloth.material_override = fm
		cloth.position = Vector3(float(s[3]) * 0.5 + 0.05, s[1], 0.0)
		pivot.add_child(cloth)
		flags.append({"pivot": pivot, "cloth": cloth})


func _build_mast_crane() -> void:
	# Witte mastenkraan op de kade tussen het haventje en de RWV
	var w := _m_white()
	_box(Vector3(0.9, 0.3, 0.9), -1.2, H + 0.15, 25.9, tm.m.beton)
	_cyl(0.11, 6.5, -1.2, H + 3.3, 25.9, w)
	var boom := _cyl(0.07, 4.5, -0.2, H + 5.6, 25.9, w)
	boom.rotation.z = -1.05
	var stay := _cyl(0.02, 2.6, -0.6, H + 5.0, 25.9, _m_black())
	stay.rotation.z = 0.6


func _build_fences_and_entrance() -> void:
	# De poort, het pad en de haag staan in Terrein / TerreinGroen
	for w: Array in site.fences:
		_fence(float(w[0]), float(w[1]), float(w[2]), float(w[3]))


# ================================================================ boten
func _build_boats(boat_builder: BoatBuilder) -> void:
	for b: Dictionary in site.berths:
		if b.has("boot"):
			continue   # de zes vletten van de vloot bouwt VlootHaven (scripts/gameplay/vloot_haven.gd)
		var wp := site.to_world(float(b["a"]), float(b["d"]))
		var yaw := site.yaw_of(b["dir"])
		var kind: String = b["kind"]
		var g: Node3D = null
		var y := 0.0
		if kind == "wachtschip":
			avontuur = AvontuurBuilder.new()
			g = avontuur.build(tm)
		elif kind == "thor":
			thor = ThorBuilder.new()
			g = thor.build()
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


# ================================================================ elk frame
func update(sim_t: float, wind_vec: Vector2) -> void:
	_update_shed(1.0 / 60.0)
	loods.werk_bij(site.loods_open, 1.0 / 60.0)
	if details != null:
		details.update(sim_t)
	if scouts != null:
		scouts.update(sim_t)
	for f: Dictionary in flags:
		var pivot: Node3D = f["pivot"]
		pivot.global_rotation.y = -atan2(wind_vec.y, wind_vec.x)
		(f["cloth"] as Node3D).rotation.y = sin(sim_t * 1.3 + pivot.position.z) * 0.10
