class_name Betonning
extends Node3D
## De echte tonnen en bakens van het Veluwemeer en het Wolderwijd: plek, naam, kleur, toptekens en lichtkarakter komen uit de
## open gegevens van Rijkswaterstaat (data/harderhaven/betonning.json). De maten per soort zijn geschat naar de diameter in de naam.
## 's Avonds branden de lichten die er in het echt zijn, in hun eigen ritme.

const BESTAND := "res://data/harderhaven/betonning.json"
const ROOD := Color(0.72, 0.045, 0.035)
const GROEN := Color(0.02, 0.36, 0.13)
const GEEL := Color(0.93, 0.68, 0.02)
const WIT := Color(0.86, 0.86, 0.82)
const ZWART := Color(0.03, 0.03, 0.03)
const HAVENLICHT := {"RODE HL": 6.0, "GROENE HL": 6.0}      # m, bakens op de havenkoppen (hoogte geschat)

static var _lijst: Array = []
var _drijft: Array = []      # [Node3D, x, z, fase]
var _lichten: Array = []     # [MeshInstance3D, soort, periode, fase]
var _lake: LakeData
var _env: EnvState


static func lijst() -> Array:
	if _lijst.is_empty() and FileAccess.file_exists(BESTAND):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BESTAND))
		if d is Array:
			_lijst = d
	return _lijst


static func _straal(t: Dictionary) -> float:
	var s := str(t["soort"])
	if t["vast"]:
		return 0.3
	return 0.6 if s.contains("1200") else 0.45 if s.contains("900") else 0.32 if s.contains("630") else 0.2


static func botsing() -> Array:
	var uit: Array = []
	for t: Dictionary in lijst():
		if maxf(absf(t["x"]), absf(t["z"])) > 1300.0:
			continue
		var p := Vector2(t["x"], t["z"])
		uit.append({"a": p, "b": p, "r": _straal(t), "mat": "staal"})
	return uit


func bouw(lake: LakeData, env: EnvState) -> void:
	name = "Betonning"
	_lake = lake
	_env = env
	var vormen := {}
	for t: Dictionary in lijst():
		var p := Vector2(t["x"], t["z"])
		if p.length() > 2600.0:
			continue
		var sleutel := "%s|%s|%s|%s" % [t["soort"], t["kleur"], t["top"], t["naam"] if t["vast"] else ""]
		if not vormen.has(sleutel):
			vormen[sleutel] = _vorm(t)
		var n := Node3D.new()
		n.name = "Ton_" + str(t["naam"]).replace(" ", "_").replace("/", "_")
		var grond := OmgevingData.hoogte_in(lake._hoogte, p.x, p.y) if t["vast"] and lake.land_sdf(p.x, p.y) > 0.0 and not lake._hoogte.is_empty() else 0.0
		n.position = Vector3(p.x, maxf(grond, 0.0), p.y)
		add_child(n)
		var mi := MeshInstance3D.new()
		mi.mesh = vormen[sleutel]
		mi.material_override = _lak()
		mi.visibility_range_end = 1500.0 if t["vast"] else 900.0
		n.add_child(mi)
		if not t["vast"]:
			_drijft.append([n, p.x, p.y, p.x * 0.7 + p.y * 0.3])
		var top := _top_y(t)
		var naam := Label3D.new()
		naam.text = str(t["naam"])
		naam.font_size = 64
		naam.pixel_size = 0.0035 if not t["vast"] else 0.006
		naam.modulate = Color(0.95, 0.95, 0.92)
		naam.outline_size = 10
		naam.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		naam.position.y = top + 0.35 + (0.5 if t["top"] != "" else 0.0)
		naam.visibility_range_end = 45.0
		n.add_child(naam)
		if t["licht"] != "":
			_licht(n, t, top + 0.1)


static func _top_y(t: Dictionary) -> float:
	if t["vast"]:
		return HAVENLICHT.get(t["naam"], 4.5)
	var r := _straal(t)
	return 3.0 if r >= 0.6 else 2.4 if r >= 0.45 else 1.5 if r >= 0.32 else 1.05


static var _lak_mat: StandardMaterial3D = null

static func _lak() -> StandardMaterial3D:
	if _lak_mat == null:
		_lak_mat = StandardMaterial3D.new()
		_lak_mat.vertex_color_use_as_albedo = true
		_lak_mat.vertex_color_is_srgb = false
		_lak_mat.roughness = 0.42
		_lak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _lak_mat


## Kleur op hoogte y (0..1 van water tot top).
static func _kleur(kleur: String, f: float) -> Color:
	var namen := kleur.replace(" repeterend", "").split("/")
	var kl: Array = Array(namen).map(func(n: String) -> Color: return {"rood": ROOD, "groen": GROEN, "geel": GEEL, "wit": WIT, "zwart": ZWART}.get(n, GEEL))
	if kl.size() == 1:
		return kl[0]
	if kleur.contains("repeterend"):
		return kl[int(clampf(f, 0.0, 0.999) * 5.0) % kl.size()]
	return kl[kl.size() - 1 - int(clampf(f, 0.0, 0.999) * kl.size())]      # de eerste kleur zit boven


## Gedraaid profiel met gekleurde banden: [[straal, y], ...] van onder naar boven.
static func _draai(st: SurfaceTool, profiel: Array, kleur: Callable, n := 14, midden := Vector3.ZERO) -> void:
	for k in profiel.size() - 1:
		var r0: float = profiel[k][0]
		var y0: float = profiel[k][1]
		var r1: float = profiel[k + 1][0]
		var y1: float = profiel[k + 1][1]
		var c: Color = kleur.call((y0 + y1) * 0.5)
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var p := [Vector3(cos(a) * r0, y0, sin(a) * r0), Vector3(cos(b) * r0, y0, sin(b) * r0), Vector3(cos(b) * r1, y1, sin(b) * r1), Vector3(cos(a) * r1, y1, sin(a) * r1)]
			var helling := (r0 - r1) / maxf(absf(y1 - y0), 0.001)
			var na := Vector3(cos(a), helling, sin(a)).normalized()
			var nb := Vector3(cos(b), helling, sin(b)).normalized()
			for q: Array in [[0, na], [2, nb], [1, nb], [0, na], [3, na], [2, nb]]:
				st.set_normal(q[1])
				st.set_color(c)
				st.add_vertex(midden + p[q[0]])


static func _vorm(t: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := _straal(t)
	var h := _top_y(t)
	var kleur := str(t["kleur"])
	var kl := func(y: float) -> Color: return _kleur(kleur, y / h)
	var stomp := kleur.begins_with("rood")      # rood = stomp, groen = spits, de rest rond
	if t["vast"]:
		var pr: Array = [[0.3, -4.0]]
		for i in 11:
			pr.append([0.26 if i < 10 else 0.2, h * i / 10.0])
		_draai(st, pr, kl)
		_draai(st, [[0.0, h], [0.34, h], [0.34, h + 0.06], [0.14, h + 0.06], [0.14, h + 0.34], [0.0, h + 0.4]], func(_y: float) -> Color: return ZWART)
	else:
		var drijver := h * 0.42
		var pr: Array = [[0.0, -0.7], [r, -0.55]]
		if r >= 0.45:      # lichtboei: drijflichaam met een smal opzetstuk
			for i in 5:
				pr.append([r, drijver * i / 4.0])
			for i in 7:
				pr.append([r * lerpf(0.55, 0.4, i / 6.0), lerpf(drijver, h, i / 6.0)])
			pr.append([0.0, h + 0.05])
		elif stomp:
			for i in 7:
				pr.append([r, h * i / 6.0])
			pr.append([0.0, h])
		else:
			for i in 4:
				pr.append([r, drijver * i / 3.0])
			for i in 6:
				pr.append([lerpf(r, r * 0.12, i / 5.0), lerpf(drijver, h, i / 5.0)])
			pr.append([0.0, h])
		_draai(st, pr, kl)
	_topteken(st, str(t["top"]), h, r, kleur)
	return st.commit()


static func _topteken(st: SurfaceTool, top: String, h: float, r: float, kleur: String) -> void:
	if top == "":
		return
	var m := clampf(r, 0.2, 0.4)
	var y := h + 0.08
	var kl := _kleur(kleur, 0.99)
	var vast := func(c: Color) -> Callable: return func(_y: float) -> Color: return c
	_draai(st, [[0.02, h - 0.05], [0.02, y + m * 1.2]], vast.call(ZWART), 6)
	if top.begins_with("2 Kegels"):
		var naar := top.contains("naar elkaar")
		for k in 2:
			var y0 := y + k * m * 1.25
			var op := (k == 0) == naar
			_draai(st, [[m * 0.8 if op else 0.0, y0], [0.0 if op else m * 0.8, y0 + m * 1.1]], vast.call(ZWART))
		return
	if top.contains("bol"):      # splitsing: de bol is van de andere kleur
		_draai(st, [[0.0, y], [m * 0.35, y + m * 0.12], [m * 0.5, y + m * 0.45], [m * 0.35, y + m * 0.8], [0.0, y + m * 0.9]], vast.call(_kleur(kleur, 0.01)))
		y += m * 1.05
	if top.begins_with("Cilinder"):
		_draai(st, [[0.0, y], [m * 0.6, y], [m * 0.6, y + m * 1.1], [0.0, y + m * 1.1]], vast.call(kl))
	else:
		_draai(st, [[0.0, y], [m * 0.7, y], [0.0, y + m * 1.2]], vast.call(kl))


# ------------------------------------------------------------------ licht
func _licht(n: Node3D, t: Dictionary, y: float) -> void:
	var naam := str(t["lichtkleur"])
	if naam == "":
		naam = str(t["kleur"]).split("/")[0]
	var c: Color = {"rood": Color(1.0, 0.10, 0.06), "groen": Color(0.10, 1.0, 0.35), "geel": Color(1.0, 0.8, 0.2)}.get(naam, Color(1.0, 0.96, 0.85))
	var mi := gloed(c)
	mi.position.y = y + 0.15
	mi.visible = false
	n.add_child(mi)
	_lichten.append([mi, str(t["licht"]), maxf(float(t["periode"]), 1.0), fposmod(float(t["x"]) * 0.37, 1.0)])


## Lichtpunt dat ook van ver zichtbaar blijft.
static func gloed(c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.022
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.fixed_size = true      # een lamp blijft van ver een punt, ook als hij kleiner is dan een pixel
	m.albedo_color = c * 2.5
	m.albedo_texture = _gloed()
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _gloed() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.4, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


## Brandt dit licht op dit moment? F = vast, Iso = even lang aan als uit, Q = een flits per seconde.
static func brandt(soort: String, periode: float, fase: float, t: float) -> bool:
	match soort:
		"F":
			return true
		"Iso":
			return fposmod(t / periode + fase, 1.0) < 0.5
		"Q":
			return fposmod(t + fase, 1.0) < 0.35
	return fposmod(t / periode + fase, 1.0) < 0.3


func werk_bij(t: float) -> void:
	var nacht := Omgeving.lamp_mat != null and Omgeving.lamp_mat.emission_energy_multiplier > 0.0
	for l: Array in _lichten:
		(l[0] as Node3D).visible = nacht and brandt(l[1], l[2], l[3], t)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var c := cam.global_position
	for d: Array in _drijft:
		if Vector2(c.x - float(d[1]), c.z - float(d[2])).length_squared() > 90000.0:
			continue
		var n: Node3D = d[0]
		n.position.y = _lake.water_y(_env, d[1], d[2], _env.sim_time)
		var w := t * 1.3 + float(d[3])
		n.rotation = Vector3(sin(w), 0.0, cos(w * 0.83)) * 0.035
