class_name BaldurBuilder
extends RefCounted
## Motorboot Baldur uit het 3D-model (data/baldur.bin), met dezelfde verf, hetzelfde hout en staal als de vlet (BoatMaterials),
## zwarte antifouling onder de waterlijn, vlonders, de twee vinnen onder de spiegel, de naam op de boeiplaat, de Mercury op
## de motorsteun, een stuurwiel en gashendel op de houder voorin en een sleeplijn om de beting.
## Assen: +X = boeg, +Y = omhoog, +Z = stuurboord; 0 = zwaartepunt op de waterlijn.

const NAAM := "BALDUR"
const ROOD := Color8(184, 13, 9)
const GEEL := Color8(255, 193, 14)
const CREME := Color8(241, 212, 133)
const TOUW := Color("#d8c08a")
const ANTIFOULING := 0.105                 # m boven de waterlijn: achter ligt hij stil 10 cm dieper dan in het midden
const BORD := Vector3(0.0, 2698.0, 975.0)  # midden van de houder in het 3D-model (mm)
const BORD_N := Vector3(-0.655, 0.756, 0.0) # zo kijkt de houder naar de stuurman
const WIEL_R := 0.165
const WIEL_SLAGEN := 1.25                  # omwentelingen van midden tot hard over
const PAAL_X := 0.245                      # de palen van de beting staan zo ver uit het midden
const BETING := Vector3(0.0, 1270.0, 1150.0)    # waar de sleeplijn trekt, net boven de dwarsbuis (mm)
const STUUR := Vector3(0.0, 2310.0, 128.0)    # hier staat de stuurman op de vlonder (mm)

var g := Node3D.new()
var motor := Buitenboordmotor.new()
var wiel := Node3D.new()
var greep := Node3D.new()                  # knop van de gashendel
var _hendel := Node3D.new()
var _mats := {}


static func beting() -> Vector3:
	return BaldurData.plek(BETING.x, BETING.y, BETING.z)


## De sleep achter de Baldur: een rekbare nylon lijn met een paar slagen om de beting. Bij een ruk slippen die slagen, zodat de
## lijn hem niet achterover trekt en het achterdek droog blijft. Samen zeilen rekent de server de vlet uit en de stuurman de
## Baldur, dus ze zien elkaar een tel later: met een stugge lijn gaat dat trillen, en er kunnen hooguit drie vletten aan.
static func sleep(samen: bool) -> Sleep:
	var s := Sleep.new()
	s.beting = beting()
	s.hek_x = BaldurData.plek(BaldurPhysics.KLEM.x, BaldurPhysics.KLEM.y, BaldurPhysics.KLEM.z).x - 0.45      # achterkant van de motor
	s.ea = 2.0e4
	s.slip = 900.0
	if samen:
		s.hoogstens = 3
	return s


static func stuurplek() -> Vector3:
	return BaldurData.plek(STUUR.x, STUUR.y, STUUR.z)


func build() -> Node3D:
	g.name = "Baldur"
	g.add_to_group(BoatBuilder.GROEP)     # de watershader houdt het meer buiten de romp
	g.set_meta("bijboot", Bijboot.BALDUR)
	_mats = {
		"rood": BoatMaterials.in_kleur("casco_rood", ROOD, ANTIFOULING),
		"zwart": BoatMaterials.haal("antifouling"),
		"geel": BoatMaterials.in_kleur("berghout_geel", GEEL),
		"binnen": BoatMaterials.in_kleur("casco_binnen", CREME),
		"bank": BoatMaterials.haal("doft"),
		"plank": BoatMaterials.haal("doft"),
		"vlonder": BoatMaterials.haal("vlonder"),
		"staal": BoatMaterials.haal("beslag"),
		"naam": _naam_mat(),
	}
	var bron := BaldurData.mesh()
	var dicht := ArrayMesh.new()
	var naam := ArrayMesh.new()
	for i in bron.get_surface_count():
		var mat := bron.surface_get_name(i)
		var doel := naam if mat == "naam" else dicht
		doel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bron.surface_get_arrays(i))
		doel.surface_set_material(doel.get_surface_count() - 1, _mats[mat])
	_mi("Romp", MeshLod.maak(dicht))
	var n := _mi("Naam", naam)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 120.0
	var k := BaldurPhysics.KLEM
	motor.build(g, BaldurData.plek(k.x, k.y, k.z))
	motor.tilt.find_child("Helmstok", true, false).visible = false      # hij stuurt met het wiel
	_stuurstand()
	_sleeptros()
	return g


func _mi(naam: String, m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = naam
	mi.mesh = m
	g.add_child(mi)
	return mi


static func _naam_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/romp_naam.gdshader")
	m.render_priority = 1
	m.set_shader_parameter("u_letters", NaamPlaat.letters(NAAM))
	m.set_shader_parameter("u_kleur", GEEL)
	return m


## Stuurwiel midden op de houder, gashendel aan stuurboord ernaast.
func _stuurstand() -> void:
	var zwart := StandardMaterial3D.new()
	zwart.albedo_color = Color(0.03, 0.03, 0.035)
	zwart.roughness = 0.5
	var rood := BoatMaterials.in_kleur("casco_binnen", Color8(190, 20, 16))
	var rvs: Material = _mats["staal"]
	var b := TerreinBouwer.new()
	var v := BouwVormen.new(b, zwart, true)
	var midden := BaldurData.plek(BORD.x, BORD.y, BORD.z)
	var as_ := BORD_N.normalized()
	var op := as_.cross(Vector3.BACK).normalized()
	if op.y < 0.0:
		op = -op
	b.buis(midden, midden + as_ * 0.075, 0.034, 0.026, zwart, 20)
	# het wiel draait om zijn eigen y-as
	wiel.name = "Stuurwiel"
	wiel.transform = Transform3D(Basis(op, as_, op.cross(as_)), midden + as_ * 0.10)
	g.add_child(wiel)
	b.klaar(g)
	v.ring(Vector3.ZERO, Vector3.UP, WIEL_R, 0.013, zwart, 32)
	b.buis(Vector3(0, -0.03, 0), Vector3(0, 0.012, 0), 0.030, 0.034, rvs, 20)
	for i in 3:
		var a := TAU * i / 3.0 + PI
		var d := Vector3(cos(a), 0.0, sin(a))
		b.buis(d * 0.02, d * WIEL_R, 0.008, 0.007, rvs, 10)
	b.klaar(wiel)
	# gashendel: doos met een hendel die in de lengte van de boot kantelt
	var plek := BaldurData.plek(205.0, 2700.0, 985.0)
	b.balk_as(plek + as_ * 0.035, op * 0.055, as_ * 0.045, Vector3.BACK * 0.026, zwart)
	_hendel.name = "Gashendel"
	_hendel.position = plek + as_ * 0.055 + Vector3(0.0, 0.0, 0.033)
	g.add_child(_hendel)
	b.klaar(g)
	b.buis(Vector3(0, 0, -0.012), Vector3(0, 0, 0.010), 0.022, 0.022, rvs, 16)
	b.buis(Vector3.ZERO, Vector3(0, 0.125, 0.004), 0.007, 0.006, rvs, 12)
	b.buis(Vector3(0, 0.115, 0.004), Vector3(0, 0.150, 0.004), 0.017, 0.015, rood, 16)
	b.klaar(_hendel)
	greep.position = Vector3(0, 0.135, 0.004)
	_hendel.add_child(greep)


## Vier slagen touw om elke paal van de beting, boven de dwarsbuis, met een oversteek ertussen.
func _sleeptros() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TOUW
	mat.roughness = 0.85
	var b := TerreinBouwer.new()
	var v := BouwVormen.new(b, mat, true)
	for z: float in [-1.0, 1.0]:
		var c := BaldurData.plek(PAAL_X * 1000.0 * z, 1270.0, 1172.0)
		for i in 4:
			v.ring(c + Vector3(0, 0.021 * i, 0), Vector3.UP, 0.094, 0.0105, mat, 26)
	for kant: float in [-1.0, 1.0]:
		var c := BaldurData.plek(0.0, 1270.0, 1172.0 + 21.0 * (1.0 + kant)) + Vector3(0.094 * kant, 0, 0)
		b.buis(c - Vector3(0, 0, PAAL_X), c + Vector3(0, 0, PAAL_X), 0.0105, 0.0105, mat, 10)
	b.klaar(g)


## Hoek van de spiegel waar de lijn aan vastzit; kant = 1 voor stuurboord.
func spiegel_hoek(kant: float) -> Vector3:
	return BaldurData.plek(560.0 * kant, 60.0, 640.0)


## De stuurman staat aan het wiel, rechterhand aan het gas. hang = m die zijn zwaartepunt opzij gaat.
func zet_stuurman(d: Sailor, _roer: float, hang: float, t: float) -> void:
	d.pose({"mode": "stand", "t": t})
	d.position = stuurplek()
	d.rotation = Vector3(hang / 0.95, 0.0, 0.0)      # leunt vanaf zijn voeten de bocht in; zijn zwaartepunt zit op 0,95 m
	d.reach(0, g.global_transform * rand(-1.0))
	d.reach(1, greep.global_position)


## De ogen van de stuurman.
func oog() -> Vector3:
	return stuurplek() + Vector3(0.08, 1.62, 0.0)


## Stand van dit beeld: roer in rad, gashendel -1..1.
func toon(roer: float, lever: float, rpm: float, dt: float) -> void:
	motor.pivot.rotation.y = roer
	motor.prop.rotation.x += rpm / 60.0 * TAU * dt * 0.25      # langzamer dan echt, anders is het een waas
	var as_ := BORD_N.normalized()
	var op := as_.cross(Vector3.BACK).normalized()
	op = op if op.y > 0.0 else -op
	wiel.basis = Basis(as_, -wiel_hoek(roer)) * Basis(op, as_, op.cross(as_))
	_hendel.rotation.z = 0.30 - lever * 0.85


static func wiel_hoek(roer: float) -> float:
	return roer / BaldurPhysics.ROER_MAX * WIEL_SLAGEN * TAU


## Waar een hand het wiel vasthoudt: kant -1 = links, 1 = rechts (in de boot, draait niet mee).
func rand(kant: float) -> Vector3:
	var as_ := BORD_N.normalized()
	return wiel.position + Vector3(0, 0, kant * WIEL_R * 0.97) + as_.cross(Vector3.BACK).normalized() * 0.02
