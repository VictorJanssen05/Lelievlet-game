extends "onderdeel.gd"
# Een zeilboot: losse delen, bemanning, lijnen, zeildoek en vlet.json. De stuurman staat apart in stuurman.gd, wat anders is
# aan de lelieschouw in schouw.gd.
const Stuurman = preload("stuurman.gd")
const MENSEN := ["mensen", "mens3", "mens4"]      # fokkenmaat, derde en vierde aan boord

var soort := "vlet"      # zo beginnen de modellen
var voor := ""           # en zo de plaatjes en stuurman.bin
var zit := [0.35, -0.75, -0.25]      # x waar de fokkenmaat, de derde en de vierde willen zitten; MensZit kiest de doft
var fok_oog := Vector3(0.95, 0.72, 0.72)      # leioog van de fokkenschoot aan stuurboord

## De mast met het stokje van het vaantje: die gaat plat onder een lage brug, om een scharnier dat het spel kent.
func mast(P: Dictionary, grp: Node3D) -> Array:
	return P["mast_delen"].map(func(n): return ["mast", n, grp])

## Welk model bij welk deel hoort: naam, tak, en in wiens assen (anders in die van de tak zelf). De volgorde telt: het eerste deel waar een model onder hangt, krijgt het.
func scharnieren(P: Dictionary, grp: Node3D) -> Array:
	return [["vaan", P["vane"]["vane"]]] + mast(P, grp) + [["gaffel", P["gaff_mi"]], ["rijglijn", P["rijglijn"]], ["giek", P["boom"]], ["roer", P["rud"]],
		["hendel", P["loperpen"]], ["loper", P["zwaardstang"]], ["zwaard", P["board"]], ["romp", grp]]

## De naam op de boeg, per boot; zelfde volgorde als unreal/zeilkern/boten/vloot.h.
func namen(grp: Node3D, pal) -> void:
	for i in Vloot.KEUS:
		NaamPlaat.zet(grp, Vloot.BOTEN[i]["naam"])
		var nb := Bak.new()
		erin(nb, grp.get_node("vhull_naam"), grp.global_transform.affine_inverse(), pal)
		bewaar(nb, "vlet_naam_%d" % i)

## Stagen en vallen van de vlet zitten in Godot aan de romp vast. Hier een los deel, zodat het spel ze weg kan laten als de mast ligt.
func stagen(bakken: Dictionary) -> void:
	var romp: Bak = bakken["romp"]
	for m: Material in romp.delen.keys():
		var hoog: float = Array(romp.delen[m][0]).reduce(func(h, p): return maxf(h, p.y), 0.0)
		if hoog < 3.0: continue
		if not bakken.has("stagen"): bakken["stagen"] = Bak.new()
		bakken["stagen"].delen[m] = romp.delen[m]
		romp.delen.erase(m)

## De boot in losse delen, elk in de assen van zijn eigen scharnier. Hoe ze bewegen staat in vlet.json en in unreal/zeilkern/spel.
func boot(pal) -> void:
	var P: Dictionary = v.boat.parts
	var grp: Node3D = v.boat.group
	P["rud"].basis = Basis.IDENTITY
	var pen: CylinderMesh = P["vane"]["root"].get_child(0).mesh      # het stokje van het vaantje: in Unreal anders niet te zien
	pen.top_radius = 0.009; pen.bottom_radius = 0.009
	var frames := scharnieren(P, grp)
	var overslaan: Array = [P["main"]["node"], P["jib"]["node"], P["main_roll_node"], P["jib_roll_node"]]
	if grp.has_node("vhull_naam"): overslaan.append(grp.get_node("vhull_naam"))      # die komt per boot, hieronder
	for c in P["crew"]: overslaan.append(c["node"])
	for rp in P["ropes"]: overslaan.append(rp["mi"])
	var bakken := {}
	for n: MeshInstance3D in grp.find_children("*", "MeshInstance3D", true, false):
		if overslaan.any(func(q): return q == n or q.is_ancestor_of(n)) or str(n.name).begins_with("SchootInHand"): continue
		for fr in frames:
			if fr[1] == n or fr[1].is_ancestor_of(n):
				if not bakken.has(fr[0]): bakken[fr[0]] = Bak.new()
				erin(bakken[fr[0]], n, fr[-1].global_transform.affine_inverse(), pal)
				break
	std(BoatMaterials.in_kleur("beslag_rondhout", P["stijl"]["bak"])).resource_name = "bootkleur"      # die verft het spel per boot (VletVloot.cpp)
	stagen(bakken)
	for k in bakken: bewaar(bakken[k], soort + "_" + k)
	namen(grp, pal)
	if soort == "vlet": lijn()

	# de bemanning zittend aan bakboord en aan stuurboord, elk een eigen model: je vaart met twee, drie of vier.
	# de derde zit op de andere doft dan de fokkenmaat en de vierde naast een van hen, zodat niemand verschuift als er een bij komt
	for c in P["crew"]: (c["node"] as Sailor).visible = true
	var handen := {}
	var stuurman := Stuurman.new()
	stuurman.naam = soort + "_stuurman"
	stuurman.bestand = voor + "stuurman.bin"
	v.camera.global_position = Vector3(0, 2, 6)      # ver van de camera bewegen de mensen niet
	for kant in [-1.0, 1.0]:
		var xs := [v.phys.hydro.crew_positions[0].x] + zit
		var kanten := []
		for q in xs: kanten.append(kant * 0.85)
		grp.global_transform = Transform3D(Basis(Vector3.RIGHT, -kant * 0.16), Vector3.ZERO)
		P["boom"].rotation.y = -kant * 0.35
		P["loef"] = kant
		P["fok_oog"] = fok_oog * Vector3(1.0, 1.0, -kant)
		P["fok_lengte"] = 0.8
		v.builder.update_ropes(P)
		for i in 500: v.builder._zet_mensen(P, xs, kanten, 1000.0 * (2.0 + kant) + i / 30.0, true)
		await Engine.get_main_loop().process_frame
		await Engine.get_main_loop().process_frame
		var nm := "bb" if kant < 0.0 else "sb"
		var hand := []
		for i in xs.size():
			var c: Dictionary = P["crew"][i]
			if i > 0:
				var b := Bak.new()
				for n: MeshInstance3D in c["node"].find_children("*", "MeshInstance3D", true, false): erin(b, n, grp.global_transform.affine_inverse(), pal)
				bewaar(b, soort + "_%s_" % MENSEN[i - 1] + nm)
			var ln: MeshInstance3D = c.get("lijn")
			if i < 2: hand.append(arr3(ln.transform * Vector3(0, 0.5, 0)) if ln != null and ln.visible else [])
		handen[nm] = hand
		var t: float = 1000.0 * (2.0 + kant) + 499.0 / 30.0
		var zet := func(r: float) -> void:
			P["rud"].basis = Basis(P["rud_axis"], r * v.phys.rudder_max_angle_rad)
			for q in [t + 100.0, t]: v.builder._zet_mensen(P, xs, kanten, q, true)      # een sprong in de tijd: meteen in de eindhouding
		await stuurman.kant(P["crew"][0]["zit"], P["crew"][0]["node"], grp, zet, pal)
		P["rud"].basis = Basis.IDENTITY

	var lijnen := []
	for i in P["ropes"].size():
		var rp: Dictionary = P["ropes"][i]
		lijnen.append({"fa": rp["fa"], "a": arr3(rp["a"]), "fb": rp["fb"], "b": arr3(rp["b"]), "r": (rp["mi"].mesh as CylinderMesh).top_radius})
	var bv: ModelData = v.builder.model
	var vol = v.phys.hydro.vol
	var B := 1.2
	var im := Image.create(HullVolume.NX, HullVolume.NY, false, Image.FORMAT_L8)
	for y in HullVolume.NY:
		for x in HullVolume.NX: im.set_pixel(x, y, Color.from_hsv(0, 0, clampf(vol.width[y * HullVolume.NX + x] / B, 0, 1)))
	im.save_png(UIT + voor + "rompbreedte.png")
	var uit := {"lijnen": lijnen, "handen": handen, "stuurman": stuurman.klaar(), "giek": arr3(P["boom"].position), "gaffel_y": P["gaff_throat_y"], "gaffel_hoek": P["gaff_base_ang"],
		"roer": arr3(P["rud"].position), "roer_as": arr3(P["rud_axis"]), "zwaard": arr3(P["board"].position), "zwaard_bb": arr3(P["zwaarden"][1].position) if P.has("zwaarden") else [],
		"vaan": arr3(P["vane"]["root"].position + P["vane"]["vane"].position), "nu": BoatBuilder.SAIL_NU, "nv": BoatBuilder.SAIL_NV,
		"romp": {"x0": vol.x0, "y0": vol.y0, "dx": vol.dxg, "dy": vol.dyg, "nx": HullVolume.NX, "ny": HullVolume.NY, "breedte": B}}
	for k in ["main", "jib"]:
		var sd: Dictionary = P[k]
		var q := {}
		for kant in ["front", "back"]:
			var tx := los(sd[kant].material_override.get_shader_parameter("u_albedo"))
			var na := voor + "zeil_%s_%s" % [{"main": "groot", "jib": "fok"}[k], {"front": "bb", "back": "sb"}[kant]]
			tx.get_image().save_png(UIT + na + ".png")
			var uv := []
			for w: Vector2 in sd["uvs_" + kant]: uv.append_array([snappedf(w.x, 1e-5), snappedf(w.y, 1e-5)])
			q["uv_" + kant] = uv
		uit[k] = q
	var f := FileAccess.open(UIT + soort + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(uit))
	f.close()

## Een lijn: 1 m lang, straal 1 m; het spel maakt hem op maat.
func lijn() -> void:
	var lb := Bak.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0; cyl.bottom_radius = 1.0; cyl.height = 1.0; cyl.radial_segments = 6; cyl.rings = 1; cyl.cap_top = false; cyl.cap_bottom = false
	erbij(lb, vlak("lijn", Color(.95, .94, .91), 0.7), cyl.get_mesh_arrays(), Transform3D.IDENTITY, PackedVector2Array())
	bewaar(lb, "vlet_lijn")
