extends "basis.gd"
# Boeien, steiger, drenkeling en de pijl boven het doel, zoals scripts/world/course_props.gd ze maakt. In Unreal zet VletLessen.cpp ze neer.

func _model(naam: String, delen: Array) -> void:
	var b := Bak.new()
	for q in delen:
		var m: PrimitiveMesh = q[0]
		erbij(b, vlak("les_" + q[2].to_html(false), q[2], 0.42), m.get_mesh_arrays(), Transform3D(q[3] if q.size() > 3 else Basis.IDENTITY, q[1]), PackedVector2Array())
	bewaar(b, "les_" + naam)

func _staaf(boven: float, onder: float, hoog: float, hoeken := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = boven; c.bottom_radius = onder; c.height = hoog; c.radial_segments = hoeken; c.rings = 1
	return c

func _bol(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r; s.height = r * 2.0; s.radial_segments = 20; s.rings = 10
	return s

func _doos(x: float, y: float, z: float) -> BoxMesh:
	var d := BoxMesh.new()
	d.size = Vector3(x, y, z)
	return d

func les() -> void:
	for q in [["geel", CourseProps.COL_MARK, 1.25], ["rood", CourseProps.COL_PORT, 1.0], ["groen", CourseProps.COL_STARBOARD, 1.0], ["oranje", CourseProps.COL_START, 1.0], ["wit", CourseProps.COL_FINISH, 1.0]]:
		var k: Color = q[1]
		var s: float = q[2]
		var delen := [[_staaf(0.18 * s, CourseLoader.BUOY_RADIUS * s, 1.3 * s), Vector3(0, 0.55 * s, 0), k], [_bol(0.2 * s), Vector3(0, 1.28 * s, 0), k.lightened(0.15)]]
		if q[0] == "wit": delen.append([_staaf(0.33, 0.39, 0.25), Vector3(0, 0.6, 0), Color(0.08, 0.08, 0.1)])
		_model("boei_" + q[0], delen)
	var vest := CapsuleMesh.new()
	vest.radius = 0.28; vest.height = 0.9; vest.radial_segments = 20
	_model("drenkeling", [[vest, Vector3(0, 0.1, 0), CourseProps.COL_MOB], [_bol(0.14), Vector3(0, 0.66, 0), Color(0.95, 0.78, 0.62)]])
	_model("mikpunt", [[_doos(0.45, 0.28, 0.36), Vector3(0, 0.78, 0), Color(1.0, 0.42, 0.08)]])
	var hout := Color(0.45, 0.36, 0.26)
	_model("dek", [[_doos(1.0, 0.15, 1.8), Vector3(0, 0.62, 0), hout]])      # 1 m lang, het spel rekt hem uit
	_model("paal", [[_staaf(0.1, 0.1, 3.2, 10), Vector3(0, -0.4, 0), hout]])
	# grote pijl omlaag, de punt op 0
	_model("pijl", [[_staaf(0.55, 0.0, 0.9, 20), Vector3(0, 0.45, 0), CourseProps.COL_MARK], [_staaf(0.22, 0.22, 1.1, 16), Vector3(0, 1.45, 0), CourseProps.COL_MARK]])
