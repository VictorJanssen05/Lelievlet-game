extends RefCounted
# De Avontuur (het wachtschip van Maasgroep 18) in losse delen voor motorboten.gd: de stuurhut die omlaag kan, de deuren, het stuurwiel,
# de handel, de meters met hun naalden, de loopplank en de stootkussens. Wat elke waarde betekent: Beeldwaarde in zeilkern/spel/vlet_binnen.h.

const NAALDEN := {"olie": [-60.0, 120.0 / 5.0], "toeren": [-132.0, 252.0 / 3000.0], "amp": [0.0, 100.0 / 60.0], "temp": [-55.0 - 40.0 * 110.0 / 90.0, 110.0 / 90.0]}      # graden bij nul, en per eenheid
const WAARDE := {"olie": "olie", "toeren": "toeren", "amp": "ampere", "temp": "temperatuur"}

## m: de Motorboten van motorboten.gd.
static func leg(m, lig: Array, pal) -> void:
	var bouwer := AvontuurBuilder.new()
	var boot := bouwer.build(TerreinMaterialen.new())
	m.v.add_child(boot)
	var hut := bouwer.hut
	for naam: String in hut.naalden: hut.naalden[naam]["node"].rotation.z = -deg_to_rad(NAALDEN[naam][0])
	var man: Sailor = m._man(boot)
	for q in 4:      # een skelet neemt zijn houding pas een beeld later over
		man.pose({"mode": "stand", "t": 100.0 + q})
		man.position = Vector3(AvontuurStuurhut.OOG.x, AvontuurStuurhut.VLOER, 0.0)
		for kant in 2:
			var a := 0.9 - 1.8 * kant
			man.reach(kant, boot.global_transform * (AvontuurStuurhut.WIEL + Vector3(0.0, cos(a), sin(a)) * 0.42))
		await m.v.get_tree().process_frame
	for l: Label3D in boot.find_children("*", "Label3D", true, false): _letters(l)
	var los := WachtschipMode.new()      # alleen om de loopplank te laten bouwen
	los.node = boot
	var plank: Node3D = AvontuurLopen.new(los).plank
	var kussens := _kussens(boot)
	var om := Vector3.UP
	var delen := [
		["roer", bouwer.roer, "romp", [[om, "roer", 1.0]]],
		["schroef", bouwer.schroef, "romp", [[Vector3.RIGHT, "schroef", 1.0]]],
		["wiel", hut.wiel, "romp", [[Vector3.RIGHT, "roer", WachtschipMode.WIEL_OMW * TAU / WachtschipPhysics.RUDDER_MAX]]],
		["handel", hut.handel, "romp", [[Vector3.BACK, "hendel", -0.55]]],
		["dak", hut.dak, "romp", [], [[Vector3(-AvontuurStuurhut.DAK_ACHTER, 0, 0), "dak"], [om, "dak_op"]]],
		["voorraam", hut.voor, "romp", [[Vector3.BACK, "raam", -AvontuurStuurhut.VOOR_MAX]]],
		["achterraam", hut.achter, "romp", [[Vector3.BACK, "raam", AvontuurStuurhut.ACHTER_MAX]]]]
	for i in 2:
		var zij := i * 2.0 - 1.0
		var k: String = ["bb", "sb"][i]
		var draai := [[om, ["deur", "deur_sb"][i], zij * AvontuurStuurhut.DEUR_OPEN]]
		delen.append(["zijwand_" + k, hut.zijen[i], "romp", [], [[Vector3(0, -AvontuurStuurhut.ZAK, 0), "zak"], [Vector3(0, 0, -0.06 * zij), "zak_in"]], "zak"])
		delen.append(["deur_" + k, hut.deuren[i][0], "romp", draai])
		delen.append(["bovendeur_" + k, hut.deuren[i][1], "zijwand_" + k, draai, [], "zak"])
	for naam: String in hut.naalden:
		var n: Node3D = hut.naalden[naam]["node"]
		delen.append(["naald_" + naam, n, "romp", [[n.global_basis.z.normalized(), WAARDE[naam], -deg_to_rad(NAALDEN[naam][1])]]])
	delen.append(["plank", plank, "romp", [], [], "plank_weg"])
	delen.append(["kussens", kussens, "romp", [], [], "vertrokken"])
	delen.append(["man", man, "romp", []])
	var c := WachtschipPhysics.new()
	c.reset_state(0.0, 0.0, 0.0)
	var vorm := c.capsule()
	m._leg_vast("avontuur", "Avontuur", boot, lig, pal, delen, {"oog": m.arr3(AvontuurStuurhut.OOG), "kijk": 26.0, "vorm": [vorm["a"].x, vorm["b"].x, vorm["r"]]})
	los.free()
	# de landvasten: een rechte lijn van 1 m met straal 1 m, die VletAvontuur.cpp uitrekt
	var touw = m.Bak.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 1.0; cil.bottom_radius = 1.0; cil.height = 1.0; cil.radial_segments = 8; cil.rings = 0
	m.erbij(touw, m.vlak("lijn_avontuur", Color(0.86, 0.80, 0.62), 0.9), cil.get_mesh_arrays(), Transform3D.IDENTITY, PackedVector2Array())
	m.bewaar(touw, "avontuur_touw")

## In het model uit Blender zitten de ruiten bij de wand: die gaan naar glas. En verf die er hetzelfde uitziet, wordt een materiaal.
static func ruim_op(bak, glas) -> void:
	var al := {}
	for verf: StandardMaterial3D in bak.delen.keys():
		if verf.albedo_texture != null: continue
		if verf.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			glas.delen[verf] = bak.delen[verf]
			bak.delen.erase(verf)
			continue
		var soort := [verf.albedo_color.to_html(), snappedf(verf.roughness, 0.02), snappedf(verf.metallic, 0.05), verf.cull_mode, verf.transparency]
		if not al.has(soort):
			al[soort] = verf
			continue
		var van: Array = bak.delen[verf]
		var naar: Array = bak.delen[al[soort]]
		var begin: int = naar[0].size()
		for i in 3: naar[i].append_array(van[i])
		for i: int in van[3]: naar[3].append(i + begin)
		bak.delen.erase(verf)

## Tekst wordt een vlak met de vorm van de letters.
static func _letters(l: Label3D) -> void:
	var t := TextMesh.new()
	t.text = l.text
	t.font_size = l.font_size
	t.pixel_size = l.pixel_size
	t.depth = 0.0
	t.curve_step = 6.0
	var stof := StandardMaterial3D.new()
	stof.albedo_color = l.modulate
	stof.roughness = 0.6
	var n := MeshInstance3D.new()
	n.mesh = t
	n.material_override = stof
	n.transform = l.transform
	l.get_parent().add_child(n)
	l.free()

## De blauwe stootkussens aan de kant van de steiger, met hun lijntje over de reling (scripts/world/harbour_details.gd, _wacht_fenders).
static func _kussens(boot: Node3D) -> Node3D:
	var uit := Node3D.new()
	boot.add_child(uit)
	var blauw := StandardMaterial3D.new()
	blauw.albedo_color = Color(0.12, 0.22, 0.55)
	blauw.roughness = 0.4
	var touw := StandardMaterial3D.new()
	touw.albedo_color = Color(0.86, 0.80, 0.62)
	touw.roughness = 0.9
	var x := MaasgroepSite.WACHT_LEN * 0.5 - 2.5
	while x > 1.5 - MaasgroepSite.WACHT_LEN * 0.5:
		var s := AvontuurBuilder.s_van(x)
		var z := AvontuurBuilder.breed(s)
		var rel := AvontuurBuilder.reling(s)
		_buis(uit, Vector3(x, 0.275, z + 0.13), Vector3(x, 0.825, z + 0.13), 0.13, blauw, 16)
		_buis(uit, Vector3(x, 0.82, z + 0.13), Vector3(x, rel + 0.03, z + 0.01), 0.014, touw, 6)
		_buis(uit, Vector3(x, rel + 0.03, z + 0.01), Vector3(x, rel - 0.10, z - 0.16), 0.014, touw, 6)
		x -= 3.5
	return uit

static func _buis(bij: Node3D, a: Vector3, b: Vector3, r: float, stof: Material, hoeken: int) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r; c.bottom_radius = r; c.height = a.distance_to(b); c.radial_segments = hoeken; c.rings = 0
	var n := MeshInstance3D.new()
	n.mesh = c
	n.material_override = stof
	n.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
	bij.add_child(n)

## De vier zwarte bolders op de steiger; de landvasten zelf tekent het spel (scripts/gameplay/avontuur_lijnen.gd, setup).
static func bolders(naar: Node3D, lig: Transform3D) -> void:
	var zwart := StandardMaterial3D.new()
	zwart.albedo_color = Color(0.08, 0.08, 0.08)
	zwart.roughness = 0.6
	for l: Dictionary in AvontuurLijnen.LIJNEN:
		var q := lig * Vector3(l["wal"].x, 0.0, l["wal"].y)
		q.y = MaasgroepSite.JETTY_H
		_buis(naar, q, q + Vector3(0, 0.36, 0), 0.12, zwart, 16)
		_buis(naar, q + Vector3(0, 0.36, 0), q + Vector3(0, 0.40, 0), 0.15, zwart, 16)
