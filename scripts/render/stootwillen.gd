class_name Stootwillen
extends RefCounted
## De stootwillen van de vlet: vier bordeauxrode, met een witte lijn aan het dolboord (zoals op de foto's van Maasgroep 18).
## Buitenboord vangen ze klappen op (SchadeSysteem.stootwil); binnenboord hangen ze aan de binnenkant.

const LANG := 0.40
const R := 0.068
static var _wil: ArrayMesh
static var _mat: Array[Material] = []


static func zet(g: Node3D, buiten: bool) -> void:
	if str(g.get_meta("soort", BootType.VLET)) != BootType.VLET:
		return
	var c := g.get_node_or_null("vhull_stootwillen") as Node3D
	if c == null:
		c = Node3D.new()
		c.name = "vhull_stootwillen"
		g.add_child(c)
		for x: float in SchadeSysteem.STOOT_X:
			for kant: float in [-1.0, 1.0]:
				c.add_child(_maak(x, kant))
	if c.get_meta("buiten", null) == buiten:
		return
	c.set_meta("buiten", buiten)
	for n: Node3D in c.get_children():
		var rand: Vector3 = n.get_meta("rand")
		var kant := signf(rand.z)
		n.position = rand + Vector3(0.0, 0.012, kant * (R + 0.012) if buiten else -kant * (R + 0.105))
		(n.get_node("lijn") as Node3D).position.z = 0.0


static func _maak(x: float, kant: float) -> Node3D:
	var q := SchadeSysteem.op_huid("beige", x, kant)
	var n := Node3D.new()
	n.set_meta("rand", q[0] if not q.is_empty() else Vector3(x, 0.55, 0.85 * kant))
	if _wil == null:
		_mat = [StandardMaterial3D.new(), StandardMaterial3D.new()]
		(_mat[0] as StandardMaterial3D).albedo_color = Color(0.30, 0.035, 0.085)
		(_mat[0] as StandardMaterial3D).roughness = 0.42
		(_mat[1] as StandardMaterial3D).albedo_color = Color(0.86, 0.85, 0.80)
		(_mat[1] as StandardMaterial3D).roughness = 0.9
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rij := []      # [hoogte, straal]: bolle kop, romp met ribbels, bolle voet
		for i in 7:
			rij.append([-LANG * 0.5 + R * (1.0 - cos(PI * 0.5 * i / 6.0)), maxf(0.012, R * sin(PI * 0.5 * i / 6.0))])
		for i in range(6, -1, -1):
			rij.append([LANG * 0.5 - R * (1.0 - cos(PI * 0.5 * i / 6.0)), maxf(0.012, R * sin(PI * 0.5 * i / 6.0))])
		rij.append([LANG * 0.5 + 0.025, 0.014])
		for i in rij.size():
			for j in 17:
				var a := TAU * j / 16.0
				st.add_vertex(Vector3(cos(a) * float(rij[i][1]), float(rij[i][0]), sin(a) * float(rij[i][1])))
		for i in rij.size() - 1:
			for j in 16:
				var a := i * 17 + j
				for k: int in [a, a + 1, a + 17, a + 1, a + 18, a + 17]:
					st.add_index(k)
		st.generate_normals()
		_wil = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _wil
	mi.material_override = _mat[0]
	mi.position.y = -0.10 - LANG * 0.5
	n.add_child(mi)
	var l := MeshInstance3D.new()
	l.name = "lijn"
	var m := CylinderMesh.new()
	m.top_radius = 0.005
	m.bottom_radius = 0.005
	m.height = 0.14
	m.radial_segments = 6
	l.mesh = m
	l.material_override = _mat[1]
	l.position.y = -0.03
	n.add_child(l)
	for x_mi: MeshInstance3D in [mi, l]:
		x_mi.visibility_range_end = 60.0
	return n
