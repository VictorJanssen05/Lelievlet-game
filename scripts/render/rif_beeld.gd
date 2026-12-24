class_name RifBeeld
extends RefCounted
## Hoe een gereefd grootzeil (rolrif) en de stormfok eruitzien. Werkt op de onderdelen van BoatBuilder, voor je eigen boot
## (pose_boat_fsi) en die van anderen (pose_boat). De maten komen uit data/vlet_physics.json ("reven", "zeilen.stormfok"),
## net als in BoatPhysics.

const ROL_LANGS := 26
const ROL_ROND := 18
const STAP := 0.02                 # m: zo vaak wordt de rol opnieuw gemaakt tijdens het rollen

static var _maten := {}


static func maten() -> Dictionary:
	if _maten.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vlet_physics.json"))
		_maten = {"reven": d["reven"], "stormfok": d["zeilen"]["stormfok"]}
	return _maten


## Zet het tuig op dit rif (slagen om de giek) en deze fok. Doet niets als er niets veranderde. Geeft terug hoeveel m doek
## er om de giek zit: zoveel lager hangt de gaffel.
static func werk_bij(parts: Dictionary, slagen: float, stormfok: bool) -> float:
	var rif_m := BoatPhysics.rif_lengte(slagen, maten()["reven"])
	if not parts.has("stijl"):
		return rif_m
	_vallen(parts, slagen > float(maten()["reven"]["vallen_om_vanaf"]) - 0.5)
	if stormfok != bool(parts.get("stormfok", false)):
		parts["stormfok"] = stormfok
		_fok(parts, stormfok)
	var was := float(parts.get("rif_m", 0.0))
	var staat_stil := rif_m == float(parts.get("rif_vraag", 0.0))      # nog aan het rollen: af en toe bijwerken is genoeg
	parts["rif_vraag"] = rif_m
	if rif_m == was or (absf(rif_m - was) < STAP and not staat_stil):
		return rif_m
	parts["rif_m"] = rif_m
	_grootzeil(parts, rif_m)
	_rol(parts, rif_m)
	_rijglijn(parts, rif_m)
	if parts.has("marl_boom"):      # het onderlijk zit in de rol
		(parts["marl_boom"] as Node3D).visible = rif_m < 0.01
	return rif_m


## Diep gereefd hangt de gaffel zo laag dat de vallen schuin gaan trekken. Dan wisselen ze: de piekenval gaat door het
## onderste blok van de mast en de klauwval door het bovenste.
static func _vallen(parts: Dictionary, om: bool) -> void:
	if om == bool(parts.get("vallen_om", false)) or not parts.has("ropes"):
		return
	var vallen: Array = parts["ropes"].filter(func(r: Dictionary) -> bool: return r["fa"] == "hull" and r["fb"] == "gaff")
	if vallen.size() != 2:
		return
	parts["vallen_om"] = om
	var a: Vector3 = vallen[0]["a"]
	vallen[0]["a"] = vallen[1]["a"]
	vallen[1]["a"] = a


static func _fok(parts: Dictionary, stormfok: bool) -> void:
	var j: Dictionary = parts["jib"]["jib"]
	if not j.has("gewoon"):
		j["gewoon"] = [j["T"], j["H"], j["C0"], 1.0]
	var f: Array = BoatPhysics.stormfok_vorm(j["gewoon"], maten()["stormfok"]) if stormfok else j["gewoon"]
	j["T"] = f[0]
	j["H"] = f[1]
	j["C0"] = f[2]


## Het doek dat nog staat: hoeken (voor pose_boat) en het stuk van de zeiltekening dat erbij hoort.
static func _grootzeil(parts: Dictionary, m: float) -> void:
	var st: Dictionary = parts["stijl"]
	var mc: Array = st["mc"]
	var sd: Dictionary = parts["main"]
	var hals: Array = mc[0]
	var schoot: Array = mc[1]
	var piek: Array = mc[2]
	var klauw: Array = mc[3]
	var onder := lerpf(float(schoot[0]), float(piek[0]), m / (float(piek[1]) - float(schoot[1])))
	sd["corners"] = [hals, [onder, schoot[1]], [piek[0], float(piek[1]) - m], [klauw[0], float(klauw[1]) - m]]
	var fr: Dictionary = st["uv_f"]
	var uvs := PackedVector2Array()
	var terug := PackedVector2Array()
	for j in range(BoatBuilder.SAIL_NV + 1):
		var v := float(j) / float(BoatBuilder.SAIL_NV)
		for i in range(BoatBuilder.SAIL_NU + 1):
			var u := float(i) / float(BoatBuilder.SAIL_NU)
			var a := Vector2(lerpf(float(hals[0]), onder, u), float(hals[1]) + m)
			var b := Vector2(lerpf(float(klauw[0]), float(piek[0]), u), lerpf(float(klauw[1]), float(piek[1]), u))
			var p := a.lerp(b, v)
			var uv := Vector2((p.x - float(fr["x0"])) / float(fr["s"]), 1.0 - (p.y - float(fr["y0"])) / float(fr["s"]))
			uvs.append(uv)
			terug.append(Vector2(1.0 - uv.x, uv.y))
	sd["uvs_front"] = uvs
	sd["uvs_back"] = terug


## Het opgerolde doek om de giek: een spiraal met een zichtbare rand, naar de schoothoek toe dunner.
static func _rol(parts: Dictionary, m: float) -> void:
	var mi: MeshInstance3D = parts.get("rif_rol")
	if m < 0.01:
		if mi != null:
			mi.visible = false
		return
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "RifRol"
		var mat := StandardMaterial3D.new()
		mat.albedo_color = parts["stijl"]["sail_k"]
		mat.roughness = 0.85
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		(parts["boom"] as Node3D).add_child(mi)
		parts["rif_rol"] = mi
	mi.visible = true
	var mc: Array = parts["stijl"]["mc"]
	var x0 := float(mc[0][0]) + 0.01
	var x1 := float(mc[1][0]) + 0.02
	var reven: Dictionary = maten()["reven"]
	var giek_r := 0.5 * float(reven["giek_dikte_m"])
	var laag := float(reven["doek_dikte_m"]) / PI
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(ROL_LANGS + 1):
		var f := float(i) / float(ROL_LANGS)
		# het achterlijk loopt naar voren: elke volgende slag begint iets verder van de nok van de giek
		var dikte := m * smoothstep(0.0, 0.16, 1.0 - f) * smoothstep(-0.05, 0.03, f)
		var r := sqrt(giek_r * giek_r + laag * dikte)
		for k in range(ROL_ROND + 1):
			var hoek := TAU * float(k) / float(ROL_ROND)
			var slag := fposmod(float(k) / float(ROL_ROND) + f * 0.35, 1.0)
			var bult := 0.0035 * sin(hoek * 3.0 + f * 19.0) * sin(f * 31.0 + hoek) + 0.007 * (slag - 0.5)
			var rr := r + bult * clampf(dikte * 4.0, 0.0, 1.0)
			st.set_smooth_group(0)
			st.add_vertex(Vector3(lerpf(x0, x1, f), sin(hoek) * rr, cos(hoek) * rr))
	for i in range(ROL_LANGS):
		for k in range(ROL_ROND):
			var a := i * (ROL_ROND + 1) + k
			var b := a + ROL_ROND + 1
			for q: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(q)
	st.generate_normals()
	mi.mesh = st.commit()


## De rijglijn om de mast: de onderste ogen zitten in de rol, de rest zakt mee met de gaffel.
static func _rijglijn(parts: Dictionary, m: float) -> void:
	if not parts.has("rijg_gegevens"):
		return
	var g: Dictionary = parts["rijg_gegevens"]
	var ys := []
	for y: float in g["ys"]:
		if y - m >= float(g["ys"][0]) - 0.001:
			ys.append(y - m)
	if ys.size() >= 2:
		(parts["rijglijn"] as MeshInstance3D).mesh = SailArt.buizen(SailArt.rijglijn(ys, g["x"], g["mast"]))
