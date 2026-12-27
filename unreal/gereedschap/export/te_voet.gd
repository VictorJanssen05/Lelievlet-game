extends "onderdeel.gd"
# De schipper als hij loopt, rent, springt, bukt en zwemt. vlet_te_voet.glb is er voor de materialen. te_voet.bin heeft
# de punten met hun botten en per beeldje de stand van elk bot, te_voet.json zegt hoe dat in elkaar zit: zeilkern/wal/lijf.cpp.

const DT := 1.0 / 60.0

var _s: Sailor
var _botten: Array = []            # [skin-bot, bindstand]
var _delen := {}                   # materiaal -> {punten, normalen, uv, bot, gewicht, hoeken}
var _standen := StreamPeerBuffer.new()
var _klemmen := []
var _palm := {}

func te_voet(pal) -> void:
	_s = Sailor.new(v.boat["parts"]["crew"][0]["node"].look)
	_s.blink_seed = 0.0
	v.add_child(_s)
	_huid(pal)
	for naam in ["staan", "wandel", "stap", "jog", "ren", "crawl"]:
		var k: Dictionary = MensBeweging._klem[naam]
		_begin(naam, k["n"], k["duur"], k["pas"])
		for i in int(k["n"]):
			var f := float(i) / float(k["n"])
			var mode: String = "stand" if naam == "staan" else ("swim" if naam == "crawl" else "walk")
			_houding({"mode": mode, "speed": k["pas"] / k["duur"] if k["pas"] > 0.0 else 0.0, "t": f * k["duur"] if naam == "staan" else 0.0}, 0.0 if naam == "staan" else f)
	var slag := TAU / 3.3              # in Godot lopen armen (3,0) en benen (3,6) uit elkaar; hier samen, zodat het een lus is
	_begin("trappel", 24, slag, 0.0)
	for i in 24:
		_houding({"mode": "swim", "speed": 0.0, "t": 0.0}, 0.0, TAU * i / 24.0)
	_begin("sprong", 1, 1.0, 0.0)
	_houding({"mode": "jump"}, 0.0)
	_begin("landen", 1, 1.0, 0.0)
	_houding({"mode": "land"}, 0.0)
	_begin("buk", 1, 1.0, 0.0)
	_houding({"mode": "buk", "diep": 1.0}, 0.0)
	_begin("sluip", 16, 1.0, 1.7)
	for i in 16: _houding({"mode": "buk", "diep": 1.0, "speed": 1.2, "phase": TAU * i / 16.0}, 0.0)
	for q in [["hang", {"mode": "trek", "kracht": 0.0}], ["trek", {"mode": "trek", "kracht": 1.0, "speed": 0.7}], ["steun", {"mode": "duw"}], ["duw", {"mode": "duw", "speed": 1.0}]]:      # de botenkar
		var n := 16 if q[1].has("speed") else 1
		_begin(q[0], n, 1.0, 0.0)
		for i in n: _houding((q[1] as Dictionary).merged({"phase": TAU * i / n}), 0.0)
	# klussen in de loods: schuren of verven, voorover aan de werkbank of rechtop tegen een romp (scripts/gameplay/loods_klussers.gd)
	for q in [["schuur_bank", 0.37, 0.94, true], ["schuur_boot", 0.43, 1.12, true], ["kwast_bank", 0.37, 0.94, false], ["kwast_boot", 0.43, 1.12, false]]:
		_begin(q[0], 16, 1.0, 0.0)
		for i in 16: _klus(q[1], q[2], q[3], TAU * i / 16.0)
	# scouts aan wal (scripts/world/shore_scouts.gd): op een bank zitten en rondkijken, en zwaaien. De voeten staan op 0. Zitten gaat heen en weer
	# terug door dezelfde beelden, dan is het een lus
	_begin("zit", 32, 22.0, 0.0)
	for i in 32: _houding({"mode": "sit", "t": 5.5 * (1.0 - cos(TAU * i / 32.0)), "vloer": 0.47}, 0.0, -1.0, 0.47 - Sailor.HIP_H)
	_begin("zwaai", 16, TAU / 8.0, 0.0)
	for i in 16: _houding({"mode": "wave", "t": TAU / 8.0 * i / 16.0}, 0.0)
	_hand()
	_schrijf()
	_s.free()

func _begin(naam: String, beelden: int, duur: float, pas: float) -> void:
	_klemmen.append({"naam": naam, "beelden": beelden, "duur": duur, "meter": pas})

func _houding(st: Dictionary, fase: float, slag := -1.0, hoger := 0.0) -> void:
	var m := _s.mens
	m._t = -1.0
	m._soort = ""
	m._over = 1.0
	m._fase = fase
	_s.pose(st)
	if slag >= 0.0:      # watertrappelen
		_s.body.position.y = -0.86 + sin(slag) * 0.02
		for i in 2:
			var kant := 1.0 if i == 0 else -1.0
			var b := slag + (0.0 if i == 0 else PI)
			_s.legs[i]["thigh"].rotation.z = 0.62 + sin(b) * 0.38
			_s.legs[i]["knee"].rotation.z = -0.95 - cos(b) * 0.45
			_s.arms[i]["sh"].rotation.z = 0.95 + sin(slag) * 0.08
			_s.arms[i]["sh"].rotation.x = kant * (0.42 + sin(slag) * 0.38)
	m.volg()
	m.position.y += hoger
	_bewaar_stand()

func _klus(ver: float, hoog: float, schuur: bool, slag: float) -> void:
	var m := _s.mens
	m._t = -1.0
	m._soort = ""
	m._over = 1.0
	_s.pose({"mode": "klus", "phase": slag, "t": 0.0, "diep": 1.0 if hoog < 1.05 else 0.0})
	m.volg()
	_s.reach(0, _s.to_global(Vector3(ver, hoog, -0.09 * 1.8)))
	_s.reach(1, _s.to_global(Vector3(ver, hoog + (0.03 if schuur else 0.08), sin(slag) * (0.07 if schuur else 0.11) + 0.09)))
	_bewaar_stand()

## Welk bot de rechterhand is, en waar zijn palm in rust zit: daar houdt hij zijn gereedschap vast.
func _hand() -> void:
	var m := _s.mens
	var bot: int = m._bot[m.KANT[1] + "Hand"]
	var nr := _botten.find_custom(func(q): return q[0] == bot)
	var x: Transform3D = m.transform * m.sk.transform * m._nu[bot] * _botten[nr][1]
	var p: Vector3 = x.affine_inverse() * m.palm_plek(1)
	_palm = {"bot": nr, "plek": [p.x, p.y, p.z]}

func _bewaar_stand() -> void:
	var m := _s.mens
	for q in _botten:
		var x: Transform3D = m.transform * m.sk.transform * m._nu[q[0]] * q[1]
		for r in [x.basis.x, x.basis.y, x.basis.z, x.origin]:
			for i in 3: _standen.put_float(r[i])

## De punten in rust, met hooguit vier botten per punt.
func _huid(pal) -> void:
	var rust := Bak.new()
	for mi: MeshInstance3D in _s.mens._delen:
		if String(mi.name).begins_with("Laag"): continue
		var nr := []
		for j in mi.skin.get_bind_count():
			var b := mi.skin.get_bind_bone(j)
			if b < 0: b = _s.mens.sk.find_bone(mi.skin.get_bind_name(j))
			var plek := _botten.find_custom(func(q): return q[0] == b and q[1].is_equal_approx(mi.skin.get_bind_pose(j)))
			if plek < 0:
				plek = _botten.size()
				_botten.append([b, mi.skin.get_bind_pose(j)])
			nr.append(plek)
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var mat := std(mi.get_active_material(s))
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			erbij(rust, mat, a, Transform3D.IDENTITY, a[Mesh.ARRAY_TEX_UV])
			if not _delen.has(mat): _delen[mat] = {"bot": PackedInt32Array(), "gewicht": PackedFloat32Array()}
			var per: int = a[Mesh.ARRAY_BONES].size() / V.size()
			for i in V.size():
				var beste := []
				for q in per: beste.append([a[Mesh.ARRAY_WEIGHTS][i * per + q], nr[a[Mesh.ARRAY_BONES][i * per + q]]])
				beste.sort_custom(func(x, y): return x[0] > y[0])
				var som: float = beste[0][0] + beste[1][0] + beste[2][0] + beste[3][0]
				for q in 4:
					_delen[mat]["bot"].append(beste[q][1])
					_delen[mat]["gewicht"].append(beste[q][0] / som)
	for mat in rust.delen:
		var d: Array = rust.delen[mat]
		_delen[mat].merge({"punten": d[0], "normalen": d[1], "uv": d[2], "hoeken": d[3]})
	bewaar(rust, "vlet_te_voet")

## Alles achter elkaar: plekken, normalen, uv, botten en gewichten, hoeken, en dan de standen.
func _schrijf() -> void:
	var bin := StreamPeerBuffer.new()
	var kop := {"delen": [], "botten": _botten.size(), "klemmen": _klemmen, "hand": _palm}
	for wat in ["punten", "normalen", "uv", "bot", "gewicht", "hoeken"]:
		for mat in _delen:
			for q in _delen[mat][wat]:
				if wat == "bot": bin.put_u8(q)
				elif wat == "gewicht": bin.put_u8(roundi(q * 255.0))
				elif wat == "hoeken": bin.put_32(q)
				else:
					for i in (2 if wat == "uv" else 3): bin.put_float(q[i])
	for mat in _delen: kop["delen"].append({"materiaal": mat.resource_name, "punten": _delen[mat]["punten"].size(), "hoeken": _delen[mat]["hoeken"].size()})
	bin.put_data(_standen.data_array)
	var f := FileAccess.open(UIT + "te_voet.bin", FileAccess.WRITE)
	f.store_buffer(bin.data_array)
	f.close()
	f = FileAccess.open(UIT + "te_voet.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(kop))
	f.close()
	print("te voet: ", kop["delen"], " botten ", _botten.size(), " bytes ", bin.data_array.size())
