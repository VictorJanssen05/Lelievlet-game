class_name BijbootBuilder
extends BaldurBuilder
## De Whaly en de Animal van de zeilschool, uit data/whaly.bin en data/animal.bin (tools/build_bijboten.py, naar foto's).
## Whaly: oranjerood polyetheen, zwart touw door de nokken, nummerbord 4-YG-956 en een Mercury met helmstok.
## Animal: kaal aluminium met klinknagels, donkere onderkant, YE 90 86 op de zijden en een grijze Yamaha met helmstok.
## Assen: +X = boeg, +Y = omhoog, +Z = stuurboord; 0 = zwaartepunt op de waterlijn.

const ORANJE := Color8(226, 58, 24)
const NUMMER := {Bijboot.WHALY: "4-YG-956", Bijboot.ANIMAL: "YE 90 86"}
const SLIJTAGE := preload("res://assets/terrein/boothuid.jpg")
const HELMSTOK := 0.34             # rad, zo ver wijst de helmstok naar de stuurman (bakboord)

var soort := Bijboot.WHALY
var _maat: Dictionary


func _init(soort_ := Bijboot.WHALY) -> void:
	soort = soort_
	_maat = Bijboot.MATEN[soort]


func build() -> Node3D:
	g.name = _maat["naam"]
	g.add_to_group(BoatBuilder.GROEP)     # de watershader houdt het meer buiten de romp
	g.set_meta("bijboot", soort)
	_mats = _whaly() if soort == Bijboot.WHALY else _animal()
	var bron := Bijboot.mesh(soort)
	var dicht := ArrayMesh.new()
	var letters := ArrayMesh.new()
	for i in bron.get_surface_count():
		var mat := bron.surface_get_name(i)
		var doel := letters if mat in ["logo", "letters"] else dicht
		doel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bron.surface_get_arrays(i))
		doel.surface_set_material(doel.get_surface_count() - 1, _mats[mat])
	_mi("Romp", MeshLod.maak(dicht))
	var n := _mi("Naam", letters)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 120.0
	motor.schaal = _maat["motor_schaal"]
	motor.langer = _maat["motor_langer"]
	motor.build(g, Bijboot.plek(soort, _maat["klem"]))
	(motor.tilt.find_child("Helmstok", true, false) as Node3D).basis = Basis(Vector3.UP, HELMSTOK) * Basis(Vector3.BACK, -1.22)
	greep = motor.tiller_grip
	if soort == Bijboot.ANIMAL:
		_yamaha()
	return g


## Kap van de Yamaha viertakt: blauwgrijs, met de naam, de blauwe streep en het getal 25 van de foto.
func _yamaha() -> void:
	var m := Bijboot.mesh(soort, "kap")
	var mats := {
		"kap": _lak(Color8(74, 88, 108), 0.34),
		"motor_zwart": _effen(Color8(28, 31, 36), 0.55),
		"streep": _effen(Color8(46, 108, 196), 0.4),
		"yamaha": _tekst("YAMAHA", Color8(226, 228, 230)),
		"pk": _tekst("25", Color8(205, 214, 226)),
	}
	for i in m.get_surface_count():
		m.surface_set_material(i, mats[m.surface_get_name(i)])
	var mi := MeshInstance3D.new()
	mi.name = "Kap"
	mi.mesh = MeshLod.maak(m)
	motor.andere_kap(mi)


func _whaly() -> Dictionary:
	var wl := 0.0
	var buiten := _kunststof(ORANJE, true, 0.44, wl)
	var binnen := _kunststof(Color(ORANJE.r * 1.02, ORANJE.g * 1.05, ORANJE.b), false, 0.52, wl)
	var bord := _effen(Color8(232, 231, 224), 0.5)
	bord.next_pass = _tekst(NUMMER[soort], Color8(22, 22, 26))
	var logo := ShaderMaterial.new()
	logo.shader = preload("res://shaders/whaly_logo.gdshader")
	logo.render_priority = 1
	logo.set_shader_parameter("u_letters", NaamPlaat.letters("whaly"))
	return {"romp": buiten, "binnen": binnen, "vloer": binnen, "zwart": _effen(Color8(20, 20, 22), 0.6), "staal": BoatMaterials.haal("beslag"),
		"tank": _lak(Color8(170, 22, 18), 0.45), "bord": bord, "bord_kant": _effen(Color8(205, 203, 194), 0.7), "logo": logo,
		"touw": BoatMaterials.haal("val"), "touw_zwart": _touw(Color8(24, 24, 27), 0.03), "touw_rood": _touw(Color8(190, 38, 24), 0.012)}


func _animal() -> Dictionary:
	return {"romp": _alu({"u_kleur": Color8(96, 101, 108)}), "bodem": _alu({"u_donker": 1.0, "u_kleur": Color8(70, 76, 84)}),
		"strip": _alu({"u_verf": 0.92, "u_verf_kleur": Color8(222, 223, 220), "u_deuk": 0.0006, "u_buiten": false}),
		"binnen": _alu({"u_verf": 0.80, "u_verf_kleur": Color8(196, 200, 198), "u_deuk": 0.0022, "u_buiten": false}),
		"dekje": _alu({"u_verf": 1.0, "u_verf_kleur": Color8(214, 213, 206), "u_deuk": 0.0010, "u_buiten": false}),
		"vloer": _alu({"u_verf": 0.70, "u_verf_kleur": Color8(150, 154, 152), "u_deuk": 0.0014, "u_buiten": false}),
		"hout": BoatMaterials.haal("vlonder"), "roest": _effen(Color8(108, 58, 40), 0.85), "kussen": _effen(Color8(74, 186, 206), 0.8),
		"tank": _lak(Color8(170, 22, 18), 0.45), "zwart": _effen(Color8(20, 20, 22), 0.6), "letters": _tekst(NUMMER[soort], Color8(12, 12, 14)),
		"touw": _touw(Color8(38, 66, 96), 0.02), "touw_licht": BoatMaterials.haal("val")}


static func _kunststof(kleur: Color, buiten: bool, ruw: float, wl: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/kunststof.gdshader")
	m.set_shader_parameter("u_kleur", kleur)
	m.set_shader_parameter("u_buiten", buiten)
	m.set_shader_parameter("u_ruwheid", ruw)
	m.set_shader_parameter("u_water", wl)
	m.set_shader_parameter("u_slijtage", SLIJTAGE)
	return m


static func _alu(p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/aluminium.gdshader")
	m.set_shader_parameter("u_slijtage", SLIJTAGE)
	for k: String in p:
		m.set_shader_parameter(k, p[k])
	return m


static func _effen(kleur: Color, ruw: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = kleur
	m.roughness = ruw
	return m


static func _lak(kleur: Color, ruw: float) -> StandardMaterial3D:
	var m := _effen(kleur, ruw)
	m.clearcoat_enabled = true
	m.clearcoat = 0.5
	m.clearcoat_roughness = 0.2
	return m


static func _touw(kleur: Color, slag: float) -> ShaderMaterial:
	var m := BoatMaterials.haal("val").duplicate() as ShaderMaterial
	m.set_shader_parameter("u_kleur", kleur)
	m.set_shader_parameter("u_slag", slag)
	return m


static func _tekst(t: String, kleur: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/romp_naam.gdshader")
	m.render_priority = 1
	m.set_shader_parameter("u_letters", NaamPlaat.letters(t))
	m.set_shader_parameter("u_kleur", kleur)
	return m


## Stand van dit beeld: de motor staat naar het roer, de helmstok zit eraan vast.
func toon(roer: float, _lever: float, rpm: float, dt: float) -> void:
	motor.pivot.rotation.y = roer
	motor.prop.rotation.x += rpm / 60.0 * TAU * dt * 0.25      # langzamer dan echt, anders is het een waas


func spiegel_hoek(kant: float) -> Vector3:
	return Bijboot.plek(soort, Vector3(0.10, 0.44, 0.60 * kant))


func oog() -> Vector3:
	return Bijboot.plek(soort, _maat["zit"]) + Vector3(0.10, 0.80, 0.0)


## De stuurman zit aan bakboord achterin, rechterhand aan de helmstok. hang = m die zijn zwaartepunt de bocht in gaat.
func zet_stuurman(d: Sailor, roer: float, hang: float, t: float) -> void:
	var opzij := hang / 0.45
	var zit := Bijboot.plek(soort, _maat["zit"])
	if d.mens == null:
		d.pose({"mode": "stand", "t": t})
		d.position = zit + Vector3(0.0, 0.06 - Sailor.HIP_H, 0.0)
		d.rotation = Vector3(opzij, -float(_maat["kijk"]), 0.0)
		for l in d.legs:
			(l["thigh"] as Node3D).rotation.z = 1.35
			(l["knee"] as Node3D).rotation.z = -1.2
		d.reach(1, greep.global_position)
		return
	d.basis = Basis(Vector3.RIGHT, opzij) * Basis(Vector3.UP, -float(_maat["kijk"]))
	d.position = zit + Vector3(0.0, MensZit.ZIT_HOOGTE - 0.012, 0.0) - d.basis * Vector3(0.0, Sailor.HIP_H, 0.0)
	var naar := d.transform.affine_inverse()
	var p := d.mens
	p.begin(Vector3(0.0, Sailor.HIP_H, 0.0), Basis(Vector3.RIGHT, -0.04))
	p.romp(0.14 + 0.012 * sin(t * 1.6), Basis.IDENTITY, float(_maat["kijk"]) * 0.7 - roer * 0.2 + 0.10 * sin(t * 0.42), 0.02)
	for i in 2:
		p.voet(i, naar * (Bijboot.plek(soort, _maat["voeten"][i]) + Vector3(0.0, Mens.ENKEL, 0.0)), Vector3(1.0, 0.0, 0.18 if i == 1 else -0.18))
	if d.is_inside_tree():
		p.hand(1, d.to_local(greep.global_position), 1.0)
	p.hand(0, p.knie(0).lerp(p.heupgewricht(0), 0.28) + Vector3(0.0, 0.075, 0.0), 0.0)
