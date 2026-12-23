class_name SchouwBuilder
extends BoatBuilder
## Tekent de lelieschouw uit data/lelieschouw.json (tools/build_schouw_3dm.py, naar het Rhino-model van Casper) met
## dezelfde bouwer als de lelievlet. Anders zijn: twee zijzwaarden, een los onderlijk (geen marllijn op de giek), de
## fok op het eind van de boegspriet, en naam en nummer op het boeisel.

const ZWAARD_OP := 4.0             # graden onder de horizon: opgehaald, langs het boord
const ZWAARD_NEER := 68.0          # graden: neergelaten (zelfde stand als in data/schouw_physics.json)
const RIEM_RUST := Vector3(1.25, 0.405, 0.55)       # de wrikriem ligt op de doften, handvat voor
const LETTER := 0.20               # m, hoogte van naam en nummer op het boeisel

var _tuigmaten := {}
var _fok: Array[Vector3] = []


func _init(model_data: ModelData, sun_dir: Vector3) -> void:
	super(model_data, sun_dir)
	wrikgat = Vector3(-2.970, 0.720, 0.300)
	wrik_dek = 0.380               # de stuurdoft
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BootType.van(BootType.SCHOUW)["config"]))
	_tuigmaten = cfg["tuig"]
	_fok = ModelData.jib_geometry(cfg["zeilen"]["fok"]["hoekpunten_xz"], true)


func _vm() -> ModelData:
	return model


func _tg() -> Dictionary:
	return _tuigmaten


func _fok_hoeken() -> Array[Vector3]:
	return _fok


func _zeil_tekening(mc: Array, uv_f: Dictionary, k: Color, logo: bool, spiegel: bool, nummer: String) -> Array:
	return SailArt.grootzeil(mc, uv_f, k, logo, spiegel, nummer, true)


## Eigen kopie van de rode lak: de waterlijn van de schouw ligt op een andere hoogte dan die van de vletten.
func _romp_verf(_m: Material) -> Material:
	return BoatMaterials.in_kleur("casco_rood", ModelData.COL_HULL, float(model.meta["antifoulY"]))


func _bouw_zwaard(parts: Dictionary, group: Node3D, vm: ModelData) -> void:
	var p: Array = model.meta["pivot"]
	parts["zwaarden"] = []
	for z: Dictionary in model.meta["zwaarden"]:
		var draai := Vector3(float(p[0]), float(p[1]), float(z["z"]))
		var piv := Node3D.new()
		piv.name = "Zijzwaard" + ("SB" if draai.z > 0.0 else "BB")
		piv.position = draai
		piv.add_child(_make_mesh_node(str(z["deel"]), 0.5, draai, vm))
		group.add_child(piv)
		parts["zwaarden"].append(piv)
	parts["board"] = parts["zwaarden"][0]


func _zet_zwaard(parts: Dictionary, standen: Array) -> void:
	for k in (parts["zwaarden"] as Array).size():
		(parts["zwaarden"][k] as Node3D).rotation.z = deg_to_rad(lerpf(ZWAARD_OP, ZWAARD_NEER, float(standen[k])))


## De boegspriet. De hals van de fok zit direct op het beslag aan het eind.
func _bouw_fokhals(group: Node3D, _jib_t: Vector3, vm: ModelData) -> void:
	group.add_child(_make_mesh_node("vspriet", 0.4, Vector3.ZERO, vm))      # los onderdeel: gaat eraf in de loods


## Afgemeerd ligt het roer dwars achter de spiegel, anders steekt het tegen de steiger.
func _doek_op(parts: Dictionary, vm: ModelData) -> void:
	super(parts, vm)
	(parts["rud"] as Node3D).basis = Basis(parts["rud_axis"], deg_to_rad(85.0))


## Rijglijn om de mast en marllijn om de kromme gaffel; het onderlijk is los.
func _build_lacing(parts: Dictionary, boom_node: Node3D, gaff_mi: MeshInstance3D, tg: Dictionary, throat_y: float, g_ang: float) -> void:
	var lo := float(tg["voorlijk_achter_mast"])
	var fdy := float(tg["onderlijk_boven_giek"])
	var hdy := float(tg["bovenlijk_onder_gaffel"])
	var gl := float(tg["gaffel_lengte"])
	var oog := SailArt.TAPE_M * 0.5
	var mat := BoatMaterials.haal("marl")
	if gaff_mi != null:
		var y0 := lo / cos(g_ang) - hdy * tan(g_ang)
		var ys := []
		for f in SailArt.oog_t(gl):
			ys.append(y0 + f * gl)
		var krom := SailCloth.new()
		krom.kop_kromming = tg["bovenlijk_kromming"]
		var in_gaffel := []
		for p: Vector3 in SailArt.marlsteek(ys, hdy + oog, 0.024)[0]:
			in_gaffel.append(Vector3(krom.kop_uitwijking((p.x - y0) / gl) - p.y, p.x, p.z))
		var gm := MeshInstance3D.new()
		gm.name = "MarlGaffel"
		gm.mesh = SailArt.buizen([in_gaffel])
		gm.material_override = mat
		gaff_mi.add_child(gm)
		parts["marl_gaff"] = gm
		parts["marl_origin"] = y0
	var ty := throat_y + lo * tan(g_ang) - hdy / cos(g_ang)
	var ls := []
	for f in SailArt.oog_t(ty - fdy):
		ls.append(fdy + f * (ty - fdy))
	var mast := func(y: float) -> Vector2:
		return Vector2(0.0, lerpf(0.058, 0.048, clampf(y / 5.0, 0.0, 1.0)))
	var rl := MeshInstance3D.new()
	rl.name = "Rijglijn"
	rl.mesh = SailArt.buizen(SailArt.rijglijn(ls, -lo - oog, mast))
	rl.material_override = mat
	boom_node.add_child(rl)
	parts["rijglijn"] = rl
	parts["rijg_top"] = ty


## Het model van de schouw heeft geen wrikriem; er gaat dezelfde riem mee als op de vlet.
func _bouw_wrikriem(group: Node3D, _model: ModelData, parts: Dictionary) -> void:
	var bron := BoatBuilder.vis_model()
	var mi := _make_vis_node("vriem", Vector3.ZERO, bron) if bron != null else null
	if mi == null:
		return
	var piv := Node3D.new()
	piv.name = "Wrikriem"
	piv.position = RIEM_RUST
	piv.add_child(mi)
	group.add_child(piv)
	parts["riem"] = {"node": piv, "rust": piv.transform, "fase": 0.0, "mix": 0.0, "slag": 0.0}


## Naam voor en nummer achter, aan beide kanten in de gele vakken op het boeisel (zoals op de foto's).
func _versier(group: Node3D, parts: Dictionary, opts: Dictionary) -> void:
	var rand := _make_mesh_node("vrand", 0.4, Vector3.ZERO, _vm())      # los onderdeel, voor schrammen (BootSchade)
	rand.name = "Dolboord"
	group.get_node("vhull").add_child(rand)
	parts["naamplaten"] = {}
	var t: Dictionary = model.meta["teksten"]
	for vak: String in t:
		var p := Vector3(t[vak]["p"][0], t[vak]["p"][1], t[vak]["p"][2])
		var n := Vector3(t[vak]["n"][0], t[vak]["n"][1], t[vak]["n"][2])
		var labels := []
		for s: float in [1.0, -1.0]:
			var lab := Label3D.new()
			lab.name = "Naam_%s_%s" % [vak, "bb" if s > 0.0 else "sb"]
			lab.font_size = 96
			lab.pixel_size = LETTER / 96.0
			lab.outline_size = 0
			lab.offset = Vector2(0.0, 10.0)      # de letters midden in het vak, niet op de onderste bies
			lab.modulate = ModelData.COL_STRIPE
			lab.shaded = true
			lab.double_sided = false
			lab.alpha_cut = Label3D.ALPHA_CUT_DISCARD
			lab.visibility_range_end = 90.0
			var nn := Vector3(n.x, n.y, n.z * s).normalized()
			var rechts := Vector3.UP.cross(nn).normalized()
			lab.transform = Transform3D(Basis(rechts, nn.cross(rechts), nn), Vector3(p.x, p.y, p.z * s))
			group.add_child(lab)
			labels.append(lab)
		parts["naamplaten"][vak] = labels
	_schrijf(parts, opts)


func _schrijf(parts: Dictionary, opts: Dictionary) -> void:
	for lab: Label3D in parts["naamplaten"]["voor"]:
		lab.text = str(opts.get("romp_naam", ""))
	for lab: Label3D in parts["naamplaten"]["achter"]:
		lab.text = str(opts.get("nummer", ""))


func restyle(boat: Dictionary, opts: Dictionary) -> void:
	super(boat, opts)
	_schrijf(boat["parts"], opts)
