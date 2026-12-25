class_name SleepBeeld
extends Node3D
## De sleep in beeld: de sleeplijnen (dik geslagen touw, met hanepoot aan de spiegel van een vlet) en het bordje met de
## knoppen Aanhaken, Losgooien en Zeilen strijken. Rekent niets uit; de krachten komen uit Sleep.

const STRAAL := 0.010             # 20 mm sleeplijn
const DELEN := 12
const ZIJDEN := 8
const POOT := 0.9                 # m: zo ver achter de spiegel komen de twee poten samen
const GEWICHT := 1.8              # N per meter lijn

var _zinkt := false         # ankerlijn: gaat onder water in plaats van te drijven
var _peil := 0.0            # waterstand onder de lijn (LakeData.peil)
var _mesh := ArrayMesh.new()
var _st := SurfaceTool.new()
var _bord: PanelContainer
var _tekst: Label
var _knoppen: Array[Button] = []


func setup() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.extra_cull_margin = 60.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lijn.gdshader")
	mat.set_shader_parameter("u_kleur", Color("#d8c08a"))
	mat.set_shader_parameter("u_soort", 0)
	mat.set_shader_parameter("u_slag", 0.07)
	mi.material_override = mat
	add_child(mi)
	var laag := CanvasLayer.new()
	laag.layer = 6
	add_child(laag)
	_bord = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.18, 0.82)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	_bord.add_theme_stylebox_override("panel", sb)
	_bord.anchor_left = 0.5
	_bord.anchor_right = 0.5
	_bord.anchor_top = 0.56
	_bord.anchor_bottom = 0.56
	_bord.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bord.visible = false
	laag.add_child(_bord)
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 12)
	_bord.add_child(rij)
	_tekst = Label.new()
	_tekst.add_theme_font_size_override("font_size", 17)
	rij.add_child(_tekst)
	for i in 2:
		var k := Button.new()
		k.focus_mode = Control.FOCUS_NONE     # spatie en Enter blijven van het spel
		k.add_theme_font_size_override("font_size", 18)
		k.custom_minimum_size = Vector2(0, 44)
		rij.add_child(k)
		_knoppen.append(k)


## knoppen: [[tekst, Callable], ...], hooguit twee. Lege tekst en geen knoppen = bordje weg.
func bord(tekst: String, knoppen: Array) -> void:
	_bord.visible = tekst != "" or not knoppen.is_empty()
	_tekst.text = tekst
	_tekst.visible = tekst != ""
	for i in _knoppen.size():
		var k := _knoppen[i]
		k.visible = i < knoppen.size()
		if not k.visible:
			continue
		k.text = knoppen[i][0]
		var doe: Callable = knoppen[i][1]
		if k.get_meta("doe", Callable()) != doe:
			for c: Dictionary in k.pressed.get_connections():
				k.pressed.disconnect(c["callable"])
			k.pressed.connect(doe)
			k.set_meta("doe", doe)


## lijnen: [{"van": Transform3D, "thor": bool (de sleper zelf; "beting" = waar op de sleper, standaard de Thor), "naar": Transform3D, "lang": m, "f": N}]
func teken(lijnen: Array, env: EnvState, peil := 0.0) -> void:
	_peil = peil
	_mesh.clear_surfaces()
	if lijnen.is_empty():
		return
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: Dictionary in lijnen:
		_zinkt = bool(l.get("anker", false))
		var van: Transform3D = l["van"]
		var b: Vector3 = (l["naar"] as Transform3D) * Sleep.BOEG
		var a: Vector3 = van * (l.get("beting", Sleep.BETING) if bool(l["thor"]) else Sleep.HEK)
		var lang := float(l["lang"])
		if not bool(l["thor"]):
			var p := a + (b - a).normalized() * minf(POOT, a.distance_to(b) * 0.5)
			for z: float in [-0.5, 0.5]:
				_touw(van * (Sleep.HEK + Vector3(0, 0, z)), p, 0.0, env)
			lang -= a.distance_to(p)
			a = p
		var d := a.distance_to(b)
		# slap: de boog waarin de lijn precies past; strak: alleen nog het eigen gewicht
		var zak := maxf(sqrt(maxf(0.0, 0.375 * d * (lang - d))), GEWICHT * d * d / (8.0 * maxf(float(l["f"]), 60.0)))
		_touw(a, b, minf(zak, 2.5), env)
	_st.generate_tangents()
	_st.commit(_mesh)


func _touw(a: Vector3, b: Vector3, zak: float, env: EnvState) -> void:
	var n := DELEN if zak > 0.005 else 1
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, 4.0 * zak * t * (1.0 - t), 0)
		if not _zinkt:
			p.y = maxf(p.y, _peil + env.water_height(p.x, p.z, env.sim_time) + STRAAL)   # polypropyleen drijft
		pts.append(p)
	_buis(pts)


## Touw door de punten pts.
func _buis(pts: Array[Vector3]) -> void:
	var n := pts.size() - 1
	var s := 0.0
	var ringen: Array = []
	for i in n + 1:
		var r := (pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).normalized()
		var op := r.cross(Vector3.UP).normalized() if absf(r.y) < 0.98 else Vector3.RIGHT
		var zij := op.cross(r)
		if i > 0:
			s += pts[i].distance_to(pts[i - 1])
		var ring: Array = []
		for k in ZIJDEN + 1:
			var h := TAU * k / ZIJDEN
			var nor := op * cos(h) + zij * sin(h)
			ring.append([pts[i] + nor * STRAAL, nor, Vector2(float(k) / ZIJDEN, s)])
		ringen.append(ring)
	for i in n:
		for k in ZIJDEN:
			for v: Array in [ringen[i][k], ringen[i][k + 1], ringen[i + 1][k], ringen[i][k + 1], ringen[i + 1][k + 1], ringen[i + 1][k]]:
				_st.set_normal(v[1])
				_st.set_uv(v[2])
				_st.add_vertex(v[0])
