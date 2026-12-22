class_name SchadeVel
extends Node3D
## Tekent de blijvende schade van één boot: deuken in de romp zelf (RompVorm) en alle krassen en kapotte lak als één dun vel
## (één tekenopdracht, hoe veel schade er ook is). Het rekenwerk loopt op een andere kern en alleen als er iets verandert.

const VAK := 0.25                 # m, breedte van de vakken waarin de romp is opgedeeld
const VAKKEN := 24
const TIL := 0.003                # m dat het vel van de romp af ligt
const N := KlusPlek.N
const ZONES := {"vhull": "rood", "Berghout": "geel", "Dolboord": "beige"}
const VER := [40.0, 60.0, 100.0, 140.0, 180.0]      # m waarop krassen verdwijnen, per Grafisch.Niveau; deuken blijven

static var _rompen := {}          # BootType -> {zone: per vak [punten, normalen]}
static var _huid := {}

static var _beeld := -1             # in dit beeld is al een boot bijgewerkt
static var _bezig: SchadeVel        # er rekent één boot tegelijk, de andere wachten op hun beurt
static var _ingelopen := false

var groep: Node3D
var _mi: MeshInstance3D
var _taak := -1
var _werk := {}                   # wat er nu berekend wordt
var _straks := {}                 # wat daarna moet
var _had_deuk := false


## Zet de schade van deze boot. staat = {"plekken": [...], "deuken": [...]} (SchadeSysteem).
static func zet(g: Node3D, staat: Dictionary) -> void:
	var v := g.get_node_or_null("vhull_vel") as SchadeVel
	if v == null:
		if (staat["plekken"] as Array).is_empty() and (staat["deuken"] as Array).is_empty():
			return
		v = SchadeVel.new()
		v.name = "vhull_vel"      # hoort bij de romp: blijft ook in de loods staan (VlootHaven.kaal)
		v.groep = g
		g.add_child(v)
	v._straks = {"plekken": (staat["plekken"] as Array).duplicate(true), "deuken": (staat["deuken"] as Array).duplicate(true)}
	g.set_meta("kuilen", RompVorm.kuilen(v._straks["deuken"]))
	v.set_process(true)


## Lees de romp van je eigen vlet alvast in tijdens het laden: anders hapert het beeld bij je allereerste deuk.
static func lees_vast(g: Node3D) -> void:
	loop_in()
	romp(g)
	for w: Dictionary in RompVorm.werk(g):
		for s in (w["vlak"] as Array).size():
			RompVorm.lods(w["mesh"], s)
			RompVorm._vakken("%d_%d" % [(w["mesh"] as Mesh).get_instance_id(), s], w["vlak"][s])


## Aanslag en groene rand op de romp: 0 = schoon, 1 = al lang niet gewassen.
static func vuil(g: Node3D, hoeveel: float) -> void:
	for naam: String in ["vhull", "vhull_lo"]:
		var mi := g.get_node_or_null(naam) as GeometryInstance3D
		if mi != null:
			mi.set_instance_shader_parameter("vuil", snappedf(hoeveel, 0.02))


## Buitenkant van een onderdeel, per vak van 25 cm langs de boot, zodat zoeken bij een klap snel gaat.
static func lees_romp(g: Node3D, mi: MeshInstance3D) -> Array:
	var naar := Transform3D.IDENTITY
	var x: Node = mi
	while x != g and x is Node3D:
		naar = (x as Node3D).transform * naar
		x = x.get_parent()
	var a := RompVorm.lees(mi.get_meta("gaaf", mi.mesh), 0)
	var v: PackedVector3Array = naar * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var vp: Array[PackedVector3Array] = []
	var vn: Array[PackedVector3Array] = []
	vp.resize(VAKKEN)
	vn.resize(VAKKEN)
	for i in range(0, ix.size(), 3):
		var n0 := nn[ix[i]]
		var p0 := v[ix[i]]
		var spiegel := n0.x < -0.6 and p0.x < -2.2
		if n0.z * p0.z <= 0.0 and n0.x < 0.35 and not spiegel or maxf(p0.y, maxf(v[ix[i + 1]].y, v[ix[i + 2]].y)) < 0.0:      # naar binnen gekeerd of onder water
			continue
		var k := vak(p0.x)
		for j in 3:
			vp[k].append(v[ix[i + j]])
			vn[k].append(nn[ix[i + j]])
	var uit := []
	for k in VAKKEN:
		uit.append([vp[k], vn[k]])
	return uit


static func vak(x: float) -> int:
	return clampi(floori(x / VAK) + VAKKEN / 2, 0, VAKKEN - 1)


## De romp van dit type boot, één keer ingelezen (hoofdlijn).
static func romp(g: Node3D) -> Dictionary:
	var soort := str(g.get_meta("soort", BootType.VLET))
	if not _rompen.has(soort):
		var uit := {}
		for naam: String in ZONES:
			var mi := g.find_child(naam, true, false) as MeshInstance3D
			if mi != null:
				uit[ZONES[naam]] = lees_romp(g, mi)
		_rompen[soort] = uit
	return _rompen[soort]


## [punten, normalen] van de gave romp onder een plek.
static func driehoeken(vakken: Array, p: Vector3, n: Vector3, r: float) -> Array:
	var vp := PackedVector3Array()
	var vn := PackedVector3Array()
	var ver := r * 1.45
	for i in range(maxi(0, vak(p.x - ver) - 1), mini(VAKKEN, vak(p.x + ver) + 2)):
		var pts: PackedVector3Array = vakken[i][0]
		var nrm: PackedVector3Array = vakken[i][1]
		for j in range(0, pts.size(), 3):
			if nrm[j].dot(n) < 0.4:
				continue
			var d := Geometry3D.get_closest_point_to_segment(p, pts[j], pts[j + 1])
			var c := (pts[j] + pts[j + 1] + pts[j + 2]) / 3.0
			var groot := maxf(c.distance_to(pts[j]), maxf(c.distance_to(pts[j + 1]), c.distance_to(pts[j + 2])))
			if d.distance_to(p) > ver and c.distance_to(p) > ver + groot:
				continue
			for q in 3:
				vp.append(pts[j + q])
				vn.append(nrm[j + q])
	return [vp, vn]


# ------------------------------------------------------------------ rekenen
func _process(_dt: float) -> void:
	if _taak >= 0:
		if not WorkerThreadPool.is_task_completed(_taak):
			return
		if _beeld == Engine.get_process_frames() and DisplayServer.get_name() != "headless":
			return      # hoogstens één boot per beeld op de videokaart zetten, anders hapert een volle haven
		_beeld = Engine.get_process_frames()
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1
		_bezig = null
		_klaar(_werk)
		_werk = {}
	if _straks.is_empty():
		set_process(false)
		return
	if not is_instance_valid(_bezig):
		_begin()


func _begin() -> void:
	_werk = _straks
	_straks = {}
	var deuk: bool = not (_werk["deuken"] as Array).is_empty()
	_werk["romp"] = romp(groep)
	_werk["klus"] = RompVorm.werk(groep) if deuk or _had_deuk else []
	_had_deuk = deuk
	loop_in()
	_bezig = self
	_taak = WorkerThreadPool.add_task(_reken.bind(_werk), false, "schade")


## Godot vult een bewerking op een waarde zonder vast type pas in bij het eerste gebruik. Doen twee kernen dat tegelijk, dan
## crasht het spel (zie AISkipper.loop_in). Daarom één keer alles op de hoofdlijn, met een klein verzonnen stukje romp.
static func loop_in() -> void:
	if _ingelopen:
		return
	_ingelopen = true
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array([Vector3(-0.1, 0.0, 0.8), Vector3(0.1, 0.0, 0.8), Vector3(0.1, 0.2, 0.8), Vector3(-0.1, 0.2, 0.8)])
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	var vakken := []
	for i in VAKKEN:
		vakken.append([PackedVector3Array(), PackedVector3Array()])
	vakken[vak(0.0)] = [PackedVector3Array([v[0], v[1], v[2], v[0], v[2], v[3]]), PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])]
	var plekken := []
	for s: String in ["schram", "kras", "schuur"]:
		plekken.append({"id": 1, "zone": "rood" if s != "kras" else "geel", "p": [0.0, 0.1, 0.8], "n": [0.0, 0.0, 1.0], "r": 0.08, "zaad": 7, "stap": 0, "soort": s, "ernst": 0.8, "hoek": 0.2, "tijd": 0})
	for deuken: Array in [[{"id": 2, "p": [0.04, 0.06, 0.8], "n": [0.0, 0.0, 1.0], "r": 0.03, "diep": 0.004, "zaad": 5, "tijd": 0},
			{"id": 3, "p": Vector3(-0.08, 0.15, 0.8), "n": Vector3(0.7, 0.0, 0.7), "r": 0.03, "diep": 0.01, "zaad": 9, "tijd": 0}], []]:
		_reken({"plekken": plekken, "deuken": deuken, "romp": {"rood": vakken, "geel": vakken}, "klus": [{"mi": null, "mesh": mesh, "vlak": [a, a], "fijn": [true, false]}]})
	RompVorm.op_huid(vakken[vak(0.0)][0], vakken[vak(0.0)][1], RompVorm.kuilen([{"p": [0.04, 0.06, 0.8], "n": [0.0, 0.0, 1.0], "r": 0.05, "diep": 0.01, "zaad": 5}]), TIL, 0.06)


## Meteen klaar, zonder te wachten op een andere kern (tests, foto's).
func nu() -> void:
	if is_instance_valid(_bezig) and _bezig != self and _bezig._taak >= 0:
		_bezig.nu()
	while _taak >= 0 or not _straks.is_empty():
		if _taak >= 0:
			WorkerThreadPool.wait_for_task_completion(_taak)
			_taak = -1
			_bezig = null
			_klaar(_werk)
			_werk = {}
		if not _straks.is_empty():
			_begin()


func _exit_tree() -> void:
	if _taak >= 0:
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1
		_bezig = null


static func _reken(w: Dictionary) -> void:
	var kuil := RompVorm.kuilen(w["deuken"])
	if not (w["klus"] as Array).is_empty():
		RompVorm.reken(w["klus"], w["deuken"])
	var plekken: Array = w["plekken"]
	if plekken.is_empty():
		return
	var kol := ceili(sqrt(float(plekken.size())))
	var rijen := ceili(float(plekken.size()) / kol)
	var px := PackedByteArray()
	px.resize(kol * N * rijen * N)
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var kleur := PackedColorArray()
	var lak := PackedFloat32Array()
	for i in plekken.size():
		var d: Dictionary = plekken[i]
		if not (w["romp"] as Dictionary).has(d["zone"]):
			continue
		var k := KlusPlek.maak(d["zone"], RompVorm.vec(d["p"]), RompVorm.vec(d["n"]), d["r"], int(d["zaad"]), false)
		var t := driehoeken(w["romp"][d["zone"]], k.p, k.n, k.r)
		var h := RompVorm.op_huid(t[0], t[1], kuil, TIL)
		var hoek := Vector2(i % kol, i / kol)
		var c := Color(float(d.get("ernst", 0.5)), k.r / 0.3, float(k.zaad % 97) / 97.0, float(d.get("stap", 0)) / 7.0)
		var verf := KlusSpullen.kleur(d["zone"]).srgb_to_linear()
		var vlak: PackedVector3Array = h[2]
		for j in range(0, vlak.size(), 3):
			var u := [k.uv(vlak[j]), k.uv(vlak[j + 1]), k.uv(vlak[j + 2])]
			var lo: Vector2 = u[0].min(u[1]).min(u[2])
			var hi: Vector2 = u[0].max(u[1]).max(u[2])
			if lo.x > 1.0 or lo.y > 1.0 or hi.x < 0.0 or hi.y < 0.0:
				continue
			for stuk: Array in _knip([[u[0], h[0][j], h[1][j]], [u[1], h[0][j + 1], h[1][j + 1]], [u[2], h[0][j + 2], h[1][j + 2]]]):
				p.append(stuk[1])
				n.append(stuk[2])
				uv.append(stuk[0])
				uv2.append((hoek + (stuk[0] as Vector2)) / Vector2(kol, rijen))
				kleur.append(c)
				lak.append_array([verf.r, verf.g, verf.b, 1.0])
		var vorm := KlusPlek.vorm_van(str(d.get("soort", "schram")), float(d.get("hoek", 0.0)), int(d["zaad"]))
		for y in N:
			var naar := (int(hoek.y) * N + y) * kol * N + int(hoek.x) * N
			for x in N:
				px[naar + x] = int(vorm[y * N + x] * 255.0) if x > 0 and y > 0 and x < N - 1 and y < N - 1 else 0
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = kleur
	a[Mesh.ARRAY_CUSTOM0] = lak
	w["vel"] = a if not p.is_empty() else []
	w["atlas"] = Image.create_from_data(kol * N, rijen * N, false, Image.FORMAT_L8, px)


## Knip een driehoek af op de rand van zijn tegel in de atlas (anders lekt de buurman erin). -> losse hoekpunten [uv, p, n]
static func _knip(hoeken: Array) -> Array:
	var v := hoeken
	for rand: Array in [[0, 0.0, 1.0], [0, 1.0, -1.0], [1, 0.0, 1.0], [1, 1.0, -1.0]]:
		var uit := []
		for i in v.size():
			var a: Array = v[i]
			var b: Array = v[(i + 1) % v.size()]
			var da: float = (a[0][rand[0]] - rand[1]) * rand[2]
			var db: float = (b[0][rand[0]] - rand[1]) * rand[2]
			if da >= 0.0:
				uit.append(a)
			if da * db < 0.0:
				var t := da / (da - db)
				uit.append([(a[0] as Vector2).lerp(b[0], t), (a[1] as Vector3).lerp(b[1], t), (a[2] as Vector3).lerp(b[2], t)])
		v = uit
		if v.size() < 3:
			return []
	var los := []
	for i in range(1, v.size() - 1):
		los.append_array([v[0], v[i], v[i + 1]])
	return los


func _klaar(w: Dictionary) -> void:
	if not (w["klus"] as Array).is_empty():
		RompVorm.zet(w["klus"])
		NaamPlaat.ververs(groep, groep.get_meta("kuilen", []))
	var vel: Array = w.get("vel", [])
	if vel.is_empty():
		if _mi != null:
			_mi.mesh = null
		return
	if _mi == null:
		_mi = MeshInstance3D.new()
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hull := groep.get_node_or_null("vhull") as MeshInstance3D
		if hull != null:
			_mi.layers = hull.layers
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/schade_vel.gdshader")
		mat.render_priority = 2      # over de naam heen
		_mi.material_override = mat
		add_child(_mi)
	_mi.visibility_range_end = VER[Grafisch.niveau()]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, vel, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_mi.mesh = m
	var atlas: Image = w["atlas"]
	atlas.generate_mipmaps()
	(_mi.material_override as ShaderMaterial).set_shader_parameter("u_vorm", ImageTexture.create_from_image(atlas))
