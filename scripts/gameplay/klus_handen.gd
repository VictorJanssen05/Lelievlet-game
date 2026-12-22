class_name KlusHanden
extends Node3D
## Je eigen handen in first person: blauwe wegwerphandschoenen en de mouwen van een overall (zoals op Caspers foto's).
## Rechts houdt het gereedschap vast en gaat naar de plek waar je werkt, links houdt de verfpot of de emmer.
## Hand-assen: -Z = vingers, +Y = rug van de hand, handpalm op y = -0.02.

const RUST := Vector3(0.23, -0.21, -0.50)        # camera-assen
const LINKS := Vector3(-0.25, -0.30, -0.52)
const ELLEBOOG_R := Vector3(0.36, -0.56, 0.05)
const ELLEBOOG_L := Vector3(-0.42, -0.62, 0.05)
const DOOP_T := 0.75                              # s, kwast of spons even in de pot

var rechts := Node3D.new()
var links := Node3D.new()
var doop_t := 0.0                 # > 0 = bezig met dopen
var _arm_r: MeshInstance3D
var _arm_l: MeshInstance3D
var _in_r := Node3D.new()         # wat je rechts vasthebt
var _in_l := Node3D.new()
var _id := ""
var _fase := 0.0
var _t := 0.0
var _pak_t := 0.0
var _vlam: Node3D = null
var _haar: StandardMaterial3D     # haren van de kwast / kleur van de spons
var _stof: CPUParticles3D
var _q := Quaternion.IDENTITY
var _basis_klaar := false


func _init() -> void:
	name = "KlusHanden"
	var blauw := TerreinMaterialen.std(Color(0.10, 0.42, 0.78), 0.38)
	var overall := TerreinMaterialen.std(Color(0.035, 0.055, 0.14), 0.95)
	for h: Node3D in [rechts, links]:
		add_child(h)
		_hand(h, blauw, 1.0 if h == rechts else -1.0)
	rechts.add_child(_in_r)
	links.add_child(_in_l)
	_arm_r = _arm(overall)
	_arm_l = _arm(overall)
	_stof = CPUParticles3D.new()
	_stof.amount = 26
	_stof.lifetime = 0.9
	_stof.emitting = false
	_stof.local_coords = false
	_stof.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_stof.emission_sphere_radius = 0.045
	_stof.direction = Vector3(0, -1, 0)
	_stof.spread = 60.0
	_stof.gravity = Vector3(0, -0.9, 0)
	_stof.initial_velocity_min = 0.03
	_stof.initial_velocity_max = 0.16
	_stof.scale_amount_min = 0.5
	_stof.scale_amount_max = 1.4
	var bol := SphereMesh.new()
	bol.radius = 0.0024
	bol.height = 0.0048
	bol.radial_segments = 6
	bol.rings = 3
	_stof.mesh = bol
	add_child(_stof)


func _bol(ouder: Node3D, p: Vector3, maat: Vector3, m: Material) -> void:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 20
	s.rings = 10
	_mesh(ouder, s, Transform3D(Basis.from_scale(maat), p), m)


func _kootje(ouder: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = a.distance_to(b) + 2.0 * r
	c.radial_segments = 12
	c.rings = 4
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	_mesh(ouder, c, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), m)


func _mesh(ouder: Node3D, mesh: Mesh, xf: Transform3D, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ouder.add_child(mi)
	return mi


## Hand met licht gebogen vingers; kant = +1 rechts, -1 links (de duim zit aan de binnenkant).
func _hand(h: Node3D, m: Material, kant: float) -> void:
	_bol(h, Vector3(0, 0, 0.012), Vector3(0.088, 0.036, 0.105), m)
	_bol(h, Vector3(-0.026 * kant, -0.004, 0.022), Vector3(0.045, 0.040, 0.075), m)
	for i in 4:
		var x := (-0.030 + 0.0205 * i) * kant
		var l: float = [0.92, 1.0, 0.95, 0.78][i]
		var k := Vector3(x, 0.002, -0.034)
		var q := k + Vector3(x * 0.10, 0.004, -0.036 * l)
		var s := q + Vector3(0, -0.013, -0.022 * l)
		_kootje(h, k, q, 0.0098, m)
		_kootje(h, q, s, 0.0090, m)
		_kootje(h, s, s + Vector3(0, -0.012, -0.010 * l), 0.0082, m)
	var d := Vector3(-0.040 * kant, -0.006, 0.012)
	var e := d + Vector3(-0.020 * kant, -0.008, -0.030)
	_kootje(h, d, e, 0.0115, m)
	_kootje(h, e, e + Vector3(0.004 * kant, -0.010, -0.024), 0.0100, m)
	# pols met de rand van de handschoen
	var c := CylinderMesh.new()
	c.top_radius = 0.029
	c.bottom_radius = 0.034
	c.height = 0.07
	_mesh(h, c, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, 0.085)), m)


func _arm(m: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 0.040
	c.bottom_radius = 0.062
	c.height = 1.0
	c.radial_segments = 20
	return _mesh(self, c, Transform3D.IDENTITY, m)


func _leg_arm(arm: MeshInstance3D, pols: Vector3, elleboog: Vector3) -> void:
	var y := pols - elleboog
	var l := y.length()
	y /= maxf(l, 0.001)
	var x := y.cross(global_basis.z).normalized()
	arm.global_transform = Transform3D(Basis(x, y * l, x.cross(y)), (pols + elleboog) * 0.5)


## Neem ander gereedschap ("" = lege handen).
func neem(id: String) -> void:
	if id == _id:
		return
	_id = id
	_pak_t = 0.3
	doop_t = 0.0
	for g: Node3D in [_in_r, _in_l]:
		for c in g.get_children():
			c.queue_free()
	_haar = null
	_vlam = null
	match KlusSpullen.soort(id):
		"schuur":
			var b := TerreinBouwer.new()      # schuurpapier om een kurken blokje
			b.doos(-0.042, 0.042, -0.044, -0.020, -0.062, 0.050, TerreinMaterialen.std(Color(0.58, 0.40, 0.24), 0.95))
			b.doos(-0.044, 0.044, -0.0475, -0.0435, -0.064, 0.052, TerreinMaterialen.std(KlusSpullen.kleur(id), 1.0))
			for z: float in [-0.064, 0.050]:
				b.doos(-0.044, 0.044, -0.0475, -0.024, z, z + 0.002, TerreinMaterialen.std(KlusSpullen.kleur(id) * 1.15, 1.0))
			b.klaar(_in_r, false)
		"sop", "water":
			_haar = TerreinMaterialen.std(Color(0.93, 0.74, 0.18), 0.95)
			var b := TerreinBouwer.new()
			b.facet = {_haar: 0.008}
			b.doos(-0.050, 0.050, -0.062, -0.018, -0.070, 0.045, _haar)
			b.klaar(_in_r, false)
			_links_vast("water")
			if KlusSpullen.soort(id) == "sop":      # schuim op het water
				var wit := TerreinMaterialen.std(Color(0.92, 0.96, 0.95), 0.6)
				for i in 16:
					var h := i * 2.4
					var r := 0.022 * sqrt(float(i))
					_bol(_in_l.get_child(0), Vector3(cos(h) * r, 0.254, sin(h) * r), Vector3.ONE * (0.030 + 0.012 * (i % 3)), wit)
		"brander":
			var b := TerreinBouwer.new()      # handvat, pijpje en de brandermond; de vlam brandt als je werkt
			var staal := TerreinMaterialen.std(Color(0.70, 0.60, 0.36), 0.3, 0.9)
			b.buis(Vector3(0, -0.028, 0.10), Vector3(0, -0.028, -0.05), 0.015, 0.014, TerreinMaterialen.std(Color(0.07, 0.07, 0.08), 0.7), 12)
			b.buis(Vector3(0, -0.028, -0.05), Vector3(0, -0.040, -0.16), 0.006, 0.006, staal, 8)
			b.buis(Vector3(0, -0.040, -0.16), Vector3(0, -0.047, -0.21), 0.017, 0.019, staal, 14)
			b.klaar(_in_r, false)
			_vlam = Node3D.new()
			_vlam.position = Vector3(0, -0.048, -0.212)
			_in_r.add_child(_vlam)
			for v: Array in [[0.018, 0.16, Color(0.15, 0.35, 1.0, 0.35)], [0.010, 0.07, Color(0.75, 0.90, 1.0, 0.85)]]:
				var kegel := CylinderMesh.new()
				kegel.top_radius = 0.0
				kegel.bottom_radius = v[0]
				kegel.height = v[1]
				kegel.cap_bottom = false
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.albedo_color = v[2]
				var mi := MeshInstance3D.new()
				mi.mesh = kegel
				mi.material_override = m
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.rotation.x = -PI * 0.5
				mi.position.z = -float(v[1]) * 0.5
				_vlam.add_child(mi)
			_vlam.visible = false
		"hamer":
			var b := TerreinBouwer.new()      # kop naar beneden, de steel in je hand
			b.buis(Vector3(0, -0.028, 0.10), Vector3(0, -0.028, -0.17), 0.012, 0.011, TerreinMaterialen.std(Color(0.62, 0.40, 0.17), 0.45), 12)
			b.buis(Vector3(0, -0.080, -0.16), Vector3(0, 0.030, -0.16), 0.018, 0.016, TerreinMaterialen.std(Color(0.55, 0.56, 0.58), 0.3, 0.85), 16)
			b.klaar(_in_r, false)
		"verf":
			var b := TerreinBouwer.new()      # platte kwast, schuin in de hand
			var steel := TerreinMaterialen.std(Color(0.62, 0.40, 0.17), 0.4)
			_haar = TerreinMaterialen.std(KlusSpullen.kleur(id), 0.15)
			b.facet = {steel: 0.004}
			b.doos(-0.011, 0.011, -0.038, -0.022, -0.045, 0.115, steel)
			b.doos(-0.026, 0.026, -0.040, -0.020, -0.088, -0.045, TerreinMaterialen.std(Color(0.70, 0.70, 0.70), 0.3, 0.85))
			b.doos(-0.025, 0.025, -0.038, -0.022, -0.112, -0.088, TerreinMaterialen.std(Color(0.16, 0.12, 0.09), 0.9))
			b.doos(-0.024, 0.024, -0.036, -0.024, -0.142, -0.112, _haar)
			b.klaar(_in_r, false)
			_links_vast(id)


func _links_vast(id: String) -> void:
	var s := Verfhoek.maak_spul(id)
	s.position = Vector3(0.0, -0.31 if id == "water" else -0.185, -0.045)
	s.rotation.y = -PI * 0.5
	_in_l.add_child(s)


func doop() -> void:
	if doop_t <= 0.0 and KlusSpullen.soort(_id) in ["sop", "water", "verf"]:
		doop_t = DOOP_T


## Elk beeldje. raakt = de plek in de wereld waar je werkt ({punt, normaal, langs}) of {}; bezig = je houdt de knop vast.
func update(dt: float, cam: Camera3D, raakt: Dictionary, bezig: bool, loopt: float) -> void:
	_t += dt
	_pak_t = maxf(0.0, _pak_t - dt)
	doop_t = maxf(0.0, doop_t - dt)
	global_transform = cam.global_transform
	var soort := KlusSpullen.soort(_id)
	var deining := Vector3(sin(_t * 1.3) * 0.004 + sin(_t * 8.5) * 0.010 * loopt, cos(_t * 1.7) * 0.004 - absf(cos(_t * 8.5)) * 0.014 * loopt, 0.0)
	var weg := Vector3(0, -0.28 * smoothstep(0.0, 0.3, _pak_t), 0)
	var doel := cam.global_transform * (RUST + deining + weg)
	var stand := cam.global_basis * Basis.from_euler(Vector3(0.45, 0.30, -0.15))
	var werkt := bezig and doop_t <= 0.0 and not raakt.is_empty() and soort != ""
	if doop_t > 0.0:      # naar de pot in je linkerhand en weer terug
		var k := sin(PI * (1.0 - doop_t / DOOP_T))
		var diep := 0.17 if soort == "verf" else 0.04
		doel = doel.lerp(links.global_transform * Vector3(0.0, diep - 0.05 + 0.02 * sin(_t * 22.0), 0.02), smoothstep(0.0, 0.8, k))
		stand = Basis(Quaternion(stand.orthonormalized()).slerp(Quaternion((cam.global_basis * Basis.from_euler(Vector3(-1.15, 0.35, 0.0))).orthonormalized()), smoothstep(0.0, 0.8, k)))
	elif werkt or not raakt.is_empty() and soort != "":
		var n: Vector3 = raakt["normaal"]
		var langs: Vector3 = raakt["langs"]
		if langs.dot(cam.global_basis.x) < 0.0:
			langs = -langs
		var dwars := n.cross(langs)
		if dwars.dot(cam.global_basis.y) < 0.0:
			dwars = -dwars
		var slag := Vector3.ZERO
		if werkt:
			_fase += dt * {"schuur": 19.0, "sop": 9.0, "water": 9.0, "verf": 6.5, "hamer": 15.0, "brander": 3.0}[soort]
			match soort:
				"schuur": slag = langs * sin(_fase) * 0.045 + dwars * sin(_fase * 0.31) * 0.012
				"verf": slag = langs * sin(_fase) * 0.055 + dwars * sin(_fase * 0.37) * 0.010
				"brander": slag = langs * sin(_fase) * 0.05 + dwars * cos(_fase * 0.7) * 0.03
				"hamer": slag = n * maxf(0.0, sin(_fase)) * 0.07
				_: slag = (langs * sin(_fase) + dwars * cos(_fase)) * 0.034
		var los := 0.0 if werkt else 0.055      # zweeft er vlak voor als je nog niet drukt
		var vingers := (dwars * 0.86 - langs * 0.50).normalized()
		stand = Basis(vingers.cross(n).normalized(), n, -vingers).orthonormalized()
		if soort == "verf":      # kwast onder 45 graden, met de haren op de romp
			stand = Basis(stand.x, -PI * 0.25) * stand
			doel = raakt["punt"] + n * (0.004 + los) + slag - stand * Vector3(0, -0.030, -0.140)
		elif soort == "brander":      # recht op het staal gericht, 12 cm ervandaan
			stand = Basis.looking_at(-n, dwars)
			doel = raakt["punt"] + n * (0.33 + los) + slag
		elif soort == "hamer":      # de kop zit 16 cm voor je hand
			doel = raakt["punt"] + n * (0.082 + los) + slag - stand * Vector3(0, 0, -0.16)
		else:
			doel = raakt["punt"] + n * ((0.049 if soort == "schuur" else 0.058) + los) + slag
	var glad := 1.0 - exp(-dt * (30.0 if werkt else 12.0))
	if not _basis_klaar:
		glad = 1.0
		_basis_klaar = true
	_q = _q.slerp(Quaternion(stand.orthonormalized()), glad)
	rechts.global_transform = Transform3D(Basis(_q), rechts.global_position.lerp(doel, glad))
	_leg_arm(_arm_r, rechts.global_transform * Vector3(0, 0, 0.10), cam.global_transform * ELLEBOOG_R)
	# links
	var heeft := _in_l.get_child_count() > 0 and soort in ["sop", "water", "verf"]
	links.visible = heeft
	_arm_l.visible = heeft
	if heeft:
		links.global_transform = cam.global_transform * Transform3D(Basis.from_euler(Vector3(0.0, -0.25, 0.10)), LINKS + deining * 0.8 + weg)
		_leg_arm(_arm_l, links.global_transform * Vector3(0, 0, 0.10), cam.global_transform * ELLEBOOG_L)
	_stof.emitting = werkt and not soort in ["verf", "hamer", "brander"]
	if _vlam != null:
		_vlam.visible = werkt
		_vlam.scale = Vector3.ONE * (1.0 + 0.10 * sin(_t * 47.0) + 0.06 * sin(_t * 83.0))
	if werkt:
		_stof.global_position = raakt["punt"] + (raakt["normaal"] as Vector3) * 0.012
		_stof.color = raakt["stof"] if soort == "schuur" else Color(0.75, 0.88, 0.92)


## Is het verschil tussen twee standen klein genoeg? Voor tests: waar is je hand?
func hand_plek() -> Vector3:
	return rechts.global_position
