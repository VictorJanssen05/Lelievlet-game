class_name CourseProps
extends Node3D
## WP-3.1 — 3D-props van een parkoers: dobberende boeien (rood = bakboord/links, groen = stuurboord/rechts,
## oranje = start, wit = finish, geel = rondingsboei), een zachte lichtkolom + pijl op het water bij het
## volgende doel en een zwevend naambordje. Puur visueel: de spelregels zitten in CourseRunner.

const COL_PORT := Color(0.86, 0.13, 0.12)
const COL_STARBOARD := Color(0.10, 0.62, 0.24)
const COL_START := Color(1.0, 0.52, 0.10)
const COL_FINISH := Color(0.96, 0.96, 0.96)
const COL_MARK := Color(1.0, 0.80, 0.08)
const COL_BEAM := Color(1.0, 0.86, 0.45)

var _course: Dictionary = {}
var _buoys: Array = []            # [{node: Node3D, pos: Vector2, gate: int}]
var _beam: MeshInstance3D
var _arrow: MeshInstance3D
var _tag: Label3D
var _next: int = -1
var _mat_cache: Dictionary = {}


func build(course: Dictionary) -> void:
	clear()
	_course = course
	var gates: Array = course["gates"]
	for i in range(gates.size()):
		var g: Dictionary = gates[i]
		match g["type"]:
			"mark":
				_add_buoy(g["center"], COL_MARK, i, 1.25)
			"start":
				_add_buoy(g["left"], COL_START, i)
				_add_buoy(g["right"], COL_START, i)
			"finish":
				_add_buoy(g["left"], COL_FINISH, i, 1.0, true)
				_add_buoy(g["right"], COL_FINISH, i, 1.0, true)
			_:
				_add_buoy(g["left"], COL_PORT, i)
				_add_buoy(g["right"], COL_STARBOARD, i)

	_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 0.9
	cyl.height = 36.0
	cyl.radial_segments = 20
	cyl.cap_top = false
	cyl.cap_bottom = false
	_beam.mesh = cyl
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.albedo_color = Color(COL_BEAM.r, COL_BEAM.g, COL_BEAM.b, 0.20)
	bm.emission_enabled = true
	bm.emission = COL_BEAM
	bm.emission_energy_multiplier = 1.6
	bm.disable_receive_shadows = true
	_beam.material_override = bm
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)

	_arrow = MeshInstance3D.new()
	_arrow.mesh = _arrow_mesh()
	var am := bm.duplicate() as StandardMaterial3D
	am.albedo_color = Color(1.0, 0.95, 0.75, 0.55)
	_arrow.material_override = am
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arrow)

	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 96
	_tag.pixel_size = 0.02
	_tag.outline_size = 18
	_tag.modulate = Color(1, 1, 1)
	_tag.no_depth_test = true
	_tag.fixed_size = false
	add_child(_tag)
	set_next(0)


func clear() -> void:
	for ch in get_children():
		ch.queue_free()
	_buoys.clear()
	_beam = null
	_arrow = null
	_tag = null
	_next = -1


## Markeert doel `idx` als het volgende (lichtkolom, pijl en naambordje); -1 of voorbij het einde = verbergen.
func set_next(idx: int) -> void:
	_next = idx
	if _beam == null:
		return
	var gates: Array = _course.get("gates", [])
	var show := idx >= 0 and idx < gates.size()
	_beam.visible = show
	_arrow.visible = show and gates[idx]["type"] != "mark"
	_tag.visible = show
	if show:
		var g: Dictionary = gates[idx]
		_tag.text = str(g["label"])
		if g["type"] == "mark":
			_tag.text += "\n%s ronden" % ("over bakboord ⟲" if g["rounding"] == "port" else "over stuurboord ⟳")
	for b in _buoys:
		var near := int(b["gate"]) == idx
		(b["node"] as Node3D).scale = Vector3.ONE * (1.25 if near else 1.0)


func update_props(env: EnvState, t: float) -> void:
	for b in _buoys:
		var p: Vector2 = b["pos"]
		var n: Node3D = b["node"]
		var h := env.water_height(p.x, p.y, t)
		n.position = Vector3(p.x, h - 0.15, p.y)
		n.rotation = Vector3(sin(t * 1.3 + p.x) * 0.08, 0.0, cos(t * 1.1 + p.y) * 0.08)
	var gates: Array = _course.get("gates", [])
	if _next >= 0 and _next < gates.size() and _beam != null:
		var g: Dictionary = gates[_next]
		var c: Vector2 = g["center"]
		var h := env.water_height(c.x, c.y, t)
		_beam.position = Vector3(c.x, h + 18.0, c.y)
		var pulse := 0.16 + 0.07 * sin(t * 2.6)
		(_beam.material_override as StandardMaterial3D).albedo_color.a = pulse
		_tag.position = Vector3(c.x, h + 7.5, c.y)
		if _arrow.visible:
			var d: Vector2 = g["dir"]
			var slide := fposmod(t * 3.0, 6.0) - 6.0
			_arrow.position = Vector3(c.x + d.x * slide, h + 0.12, c.y + d.y * slide)
			_arrow.rotation = Vector3(0.0, atan2(-d.y, d.x), 0.0)


## Tekent het parkoers op de minikaart (aangeroepen vanuit MinimapView._draw via overlay_cb).
func draw_minimap(canvas: CanvasItem, origin: float, scale_px: float) -> void:
	var gates: Array = _course.get("gates", [])
	if gates.is_empty():
		return
	var to_map := func(p: Vector2) -> Vector2: return Vector2(origin + p.x * scale_px, origin + p.y * scale_px)
	var prev: Vector2 = to_map.call(_course["start"]["pos"])
	for i in range(gates.size()):
		var g: Dictionary = gates[i]
		var c: Vector2 = to_map.call(g["center"])
		var done := _next >= 0 and i < _next
		var line_col := Color(1, 1, 1, 0.25 if done else 0.55)
		canvas.draw_dashed_line(prev, c, line_col, 1.0, 3.0)
		prev = c
		var is_next := i == _next
		if g["type"] == "mark":
			canvas.draw_circle(c, 4.0 if is_next else 3.0, COL_MARK)
		else:
			var col := COL_START if g["type"] == "start" else (COL_FINISH if g["type"] == "finish" else COL_STARBOARD)
			canvas.draw_line(to_map.call(g["left"]), to_map.call(g["right"]), col, 3.0 if is_next else 2.0, true)
		if is_next:
			canvas.draw_arc(c, 7.0, 0.0, TAU, 20, COL_BEAM, 1.5, true)


func _add_buoy(p: Vector2, col: Color, gate_idx: int, size: float = 1.0, banded: bool = false) -> void:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.18 * size
	cyl.bottom_radius = CourseLoader.BUOY_RADIUS * size
	cyl.height = 1.3 * size
	cyl.radial_segments = 16
	body.mesh = cyl
	body.position.y = 0.55 * size
	body.material_override = _mat(col)
	root.add_child(body)
	var top := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.2 * size
	sph.height = 0.4 * size
	top.mesh = sph
	top.position.y = 1.28 * size
	top.material_override = _mat(col.lightened(0.15), true)
	root.add_child(top)
	if banded:
		var band := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.33 * size
		bc.bottom_radius = 0.39 * size
		bc.height = 0.25 * size
		band.mesh = bc
		band.position.y = 0.6 * size
		band.material_override = _mat(Color(0.08, 0.08, 0.1))
		root.add_child(band)
	root.position = Vector3(p.x, 0.0, p.y)
	add_child(root)
	_buoys.append({"node": root, "pos": p, "gate": gate_idx})


func _mat(col: Color, glow: bool = false) -> StandardMaterial3D:
	var key := "%s_%s" % [col.to_html(), glow]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.42
	m.metallic = 0.0
	m.clearcoat_enabled = true
	m.clearcoat = 0.6
	if glow:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.9
	_mat_cache[key] = m
	return m


## Platte pijl (5 m lang) op het water, wijzend naar lokale +X.
static func _arrow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var pts := [
		Vector3(-2.5, 0, -0.55), Vector3(0.6, 0, -0.55), Vector3(0.6, 0, 0.55),
		Vector3(-2.5, 0, -0.55), Vector3(0.6, 0, 0.55), Vector3(-2.5, 0, 0.55),
		Vector3(0.6, 0, -1.4), Vector3(2.5, 0, 0.0), Vector3(0.6, 0, 1.4),
	]
	for p in pts:
		st.add_vertex(p)
	return st.commit()
