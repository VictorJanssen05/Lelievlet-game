class_name ForceCentreOverlay
extends Node3D
## Live 3D markers for the aerodynamic centre of effort (CE), lateral resistance centre (CLR),
## and centre of gravity (CG). Coordinates are in the same boat-local model frame as BoatPhysics.
## Signed centres of horizontal side force. CLR includes hull and board.
## Forces along the boat also contribute to yaw, reported separately in T.

var _rudder: MeshInstance3D
var _rudder_label: Label3D
var _ce: MeshInstance3D
var _clr: MeshInstance3D
var _cg: MeshInstance3D
var _ce_label: Label3D
var _clr_label: Label3D
var _cg_label: Label3D
var _arm_line: MeshInstance3D
var _arm_mesh: ImmediateMesh


func _ready() -> void:
	_rudder = _make_marker(Color(0.3, 1.0, 0.4), 0.10)
	_rudder_label = _make_label(Color(0.5, 1.0, 0.6))
	add_child(_rudder)
	add_child(_rudder_label)
	_ce = _make_marker(Color(1.0, 0.20, 0.72), 0.15)
	_clr = _make_marker(Color(0.10, 0.88, 1.0), 0.15)
	_cg = _make_marker(Color(1.0, 0.82, 0.12), 0.12)
	add_child(_ce)
	add_child(_clr)
	add_child(_cg)
	_ce_label = _make_label(Color(1.0, 0.55, 0.84))
	_clr_label = _make_label(Color(0.50, 0.94, 1.0))
	_cg_label = _make_label(Color(1.0, 0.90, 0.42))
	add_child(_ce_label)
	add_child(_clr_label)
	add_child(_cg_label)
	_arm_mesh = ImmediateMesh.new()
	_arm_line = MeshInstance3D.new()
	_arm_line.mesh = _arm_mesh
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(1.0, 0.92, 0.25, 0.85)
	line_mat.no_depth_test = true
	_arm_line.material_override = line_mat
	add_child(_arm_line)
	visible = false


func _make_marker(col: Color, radius: float) -> MeshInstance3D:
	var marker := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	marker.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = col
	mat.no_depth_test = true
	marker.material_override = mat
	return marker


func _make_label(col: Color) -> Label3D:
	var label := Label3D.new()
	label.font_size = 48
	label.pixel_size = 0.0035
	label.modulate = col
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	return label


func toggle() -> void:
	visible = not visible


func update_from_physics(phys: BoatPhysics) -> void:
	if not visible:
		return
	_ce.visible = bool(phys.telemetry.get("ce_resultant_defined", false))
	_clr.visible = bool(phys.telemetry.get("clr_resultant_defined", false))
	_ce_label.visible = _ce.visible
	_clr_label.visible = _clr.visible
	var boat_xform := phys.get_boat_transform()
	var cp: Vector3 = phys.telemetry.get("roer_cp_local", Vector3.ZERO)
	_rudder.visible = phys.telemetry.has("roer_cp_local")
	_rudder_label.visible = _rudder.visible
	_rudder.global_position = boat_xform * cp
	_rudder_label.global_position = _rudder.global_position + Vector3.DOWN * 0.4
	_rudder_label.text = "Roer  %+.0f Nm" % float(phys.telemetry.get("roer_gier_Nm", 0.0))
	# Transform from body to world only once: heel already moves the
	# sail panels to lee and the immersed centreline to windward.
	var ce_local: Vector3 = phys.telemetry.get("ce_local_m", Vector3.ZERO)
	var clr_local: Vector3 = phys.telemetry.get("clr_local_m", Vector3.ZERO)
	var cg_local := phys.hydro.cg_local
	var ce_world := boat_xform * ce_local
	var clr_world := boat_xform * clr_local
	var cg_world := boat_xform * cg_local
	_ce.global_position = ce_world
	_clr.global_position = clr_world
	_cg.global_position = cg_world
	_ce_label.global_position = ce_world + Vector3(0.0, 0.28, 0.0)
	_clr_label.global_position = clr_world + Vector3(0.0, -0.32, 0.0)
	_cg_label.global_position = cg_world + Vector3(0.0, 0.28, 0.0)
	_ce_label.text = "CE  x=%+.2f m" % phys.ce
	_clr_label.text = "CLR  x=%+.2f m" % phys.clr
	var upwind := float(phys.telemetry.get("luff_rate_deg_s", 0.0))
	_cg_label.text = "CG  ·  %s %.1f°/s" % ["oploeven" if upwind >= 0.0 else "afvallen", absf(upwind)]
	_arm_mesh.clear_surfaces()
	if not (_ce.visible and _clr.visible):
		return
	_arm_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _arm_line.material_override)
	var projected := Vector3(ce_world.x, clr_world.y, ce_world.z)
	_arm_mesh.surface_add_vertex(ce_world)
	_arm_mesh.surface_add_vertex(projected)
	_arm_mesh.surface_add_vertex(projected)
	_arm_mesh.surface_add_vertex(clr_world)
	_arm_mesh.surface_end()
