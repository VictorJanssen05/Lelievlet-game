class_name Mens
extends Node3D
## Een echt mens (Joe, assets/personen/) met skelet. Hangt onder een Sailor en vervangt diens figuur van simpele vormen.
##   Mens.maak(sailor)             # of null als het model er niet is; dan blijft de oude figuur staan
## Twee manieren om te bewegen:
##   volg()                        # neemt de houding van de gewrichten van de Sailor over (staan, lopen, wrikken...)
##   begin(basis) + romp() + voet() + hand()   # eigen houding, zie MensZit (zitten in de vlet)
## Ruimtes: "skelet" = Joe in rust (+Z voor, +X zijn linkerkant, voeten op 0, 1,72 m); "sailor" = de Sailor-node
## (+X voor, +Z rechts). Elke draaiing q hieronder is ten opzichte van de rusthouding, in skelet-assen.

const PAD := "res://assets/personen/joe/joe.gltf"
const SCHAAL := 0.97
const NAAR_SAILOR := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
const ENKEL := 0.085               # m: hoogte van de enkel boven de zool
const LAAG_VANAF := 9.0            # m: verder weg het lichte model (5.000 in plaats van 28.000 driehoeken)
const VER := 170.0
const RUSTIG := 25.0               # m: verder weg beweegt hij niet meer elk beeldje
const HAAR := Color(0.16, 0.14, 0.12)      # gemiddelde kleur van de haartextuur
const OVERGANG := 0.22             # s: van de ene soort beweging naar de andere
const CRAWL_VANAF := 0.35          # m/s: langzamer is watertrappelen
const BIL := 0.113                 # m: heupgewricht boven het hout waar je op zit
const KANT := ["L", "R"]           # 0 = links, 1 = rechts, net als bij Sailor

static var _scene: PackedScene
static var _stof := {}             # materialen delen: iedereen met hetzelfde shirt gebruikt hetzelfde materiaal

var sk: Skeleton3D
var sailor: Sailor
var vuil := false                  # de Sailor kreeg een nieuwe houding die nog niet is overgenomen
var vast_op_heup := false         # bij volg(): heupen niet verschuiven om de voeten op de grond te krijgen (knielen)
var _bot := {}                     # naam -> index
var _rust: Array[Transform3D] = []
var _rust_inv: Array[Transform3D] = []
var _nu: Array[Transform3D] = []   # stand van elk bot, skeletruimte
var _q: Array[Basis] = []
var _ouder: PackedInt32Array = []
var _palm: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _heup_rust := Vector3.ZERO     # midden tussen de heupgewrichten
var _delen: Array[Node] = []       # de meshes van het model
var _t := -1.0                     # klok van de laatste houding
var _fase := 0.0                   # waar in de pas (0..1)
var _soort := ""                   # welk soort beweging er nu loopt; bij een andere vloeit hij in OVERGANG s over
var _over := 1.0
var _van_q: Array[Quaternion] = []
var _van_plek := Vector3.ZERO
var _knik := {}                    # bovenarm of bovenbeen -> kant waar elleboog of knie nu heen wijst (skeletruimte)
var _in_hand := []                 # [[node, kant]] gereedschap dat met een hand meegaat


static func maak(s: Sailor) -> Mens:
	MensBeweging.laad()
	if _scene == null:
		if not ResourceLoader.exists(PAD):
			return null
		_scene = load(PAD)
	var m := Mens.new()
	m.name = "Mens"
	m.sailor = s
	m._bouw()
	s.add_child(m)
	return m


func _bouw() -> void:
	var model := _scene.instantiate()
	add_child(model)
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		_bot[sk.get_bone_name(i)] = i
		var r := sk.get_bone_global_rest(i)
		_rust.append(r)
		_rust_inv.append(r.affine_inverse())
		_nu.append(r)
		_q.append(Basis.IDENTITY)
		_ouder.append(sk.get_bone_parent(i))
	_heup_rust = (_plek("LUpperLeg") + _plek("RUpperLeg")) * 0.5
	var zicht := float(Grafisch.wil("zicht"))
	# nooit binnen 6 m: zo dicht bij zie je jezelf bij het lopen en in "Jouw zeiler"
	var laag := maxf(6.0, LAAG_VANAF * zicht * (0.5 if Grafisch.niveau() <= Grafisch.Niveau.LAAG else 1.0))
	_delen = model.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in _delen:
		mi.layers = Sailor.LAYER
		mi.custom_aabb = AABB(Vector3(-1.2, -0.4, -1.2), Vector3(2.4, 2.8, 2.4))
		if String(mi.name).begins_with("Laag"):
			mi.visibility_range_begin = laag
			mi.visibility_range_end = VER * zicht
		else:
			mi.visibility_range_end = laag
			mi.lod_bias = 1.5


## Kleuren uit "Jouw zeiler": jas = shirt, broek = korte broek, huidskleur. Eén kapsel, wel elke haarkleur.
## Geen hoed of das: zelfgemaakte vormen passen niet bij dit model (Victor), alleen een echt 3D-model dat erbij past.
func kleed(look: Dictionary) -> void:
	var haar := Color.html(Sailor.LOOK_HAIRCOL[look["hairCol"]])
	haar = haar.lerp(Color.WHITE * haar.get_luminance(), 0.3)
	var shirt := Color.html(Sailor.LOOK_COL[look["jacket"]])
	var broek := Color.html(Sailor.LOOK_COL[look["pants"]]).lerp(Color("b9a27c"), 0.15)
	var licht := Color.html(Sailor.LOOK_SKIN[1])
	var h := Color.html(Sailor.LOOK_SKIN[look["skin"]])
	var huid := Color(minf(1.0, pow(h.r / licht.r, 0.75)), minf(1.0, pow(h.g / licht.g, 0.75)), minf(1.0, pow(h.b / licht.b, 0.75)))
	for mi: MeshInstance3D in _delen:
		for i in mi.mesh.get_surface_count():
			var bron := mi.mesh.surface_get_material(i) as StandardMaterial3D
			var n := bron.resource_name
			var tint := Color.WHITE
			if n.begins_with("T-shirt") or n == "LaagShirt":
				tint = shirt
			elif n.begins_with("Shorts") or n == "LaagBroek":
				tint = broek
			elif n in ["Hand", "Torso", "Face", "Legs", "Feet", "LaagHuid"]:
				tint = huid
			elif n == "LaagSchoen":
				tint = Color(0.82, 0.82, 0.80)
			elif n == "Hair" or n == "LaagHaar":      # het haar van het model is bijna zwart: optillen naar de gekozen kleur
				tint = Color(haar.r / HAAR.r, haar.g / HAAR.g, haar.b / HAAR.b)
			mi.set_surface_override_material(i, _materiaal(bron, tint))


static func _materiaal(bron: StandardMaterial3D, tint: Color) -> StandardMaterial3D:
	var sleutel := bron.resource_name + tint.to_html()
	if _stof.has(sleutel):
		return _stof[sleutel]
	var m: StandardMaterial3D = bron.duplicate()
	var n := bron.resource_name
	m.albedo_color = tint
	m.metallic = 0.0
	m.roughness = 0.88
	if n.begins_with("Laag"):
		m.vertex_color_use_as_albedo = true
	elif n == "Hair":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR      # sorteert goed en is licht om te tekenen
		m.alpha_scissor_threshold = 0.42
		m.roughness = 0.7
	elif n == "Eyes":
		m.roughness = 0.15
	elif n in ["Hand", "Torso", "Face", "Legs", "Feet"]:
		m.roughness = 0.62
	_stof[sleutel] = m
	return m


func _process(_dt: float) -> void:
	if not vuil or not is_visible_in_tree():
		return
	# ver weg minder vaak: het overnemen van een houding kost per mens ongeveer 0,06 ms
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var ver := cam.global_position.distance_to(global_position)
		if ver > VER * 1.1 or (ver > RUSTIG and (Engine.get_process_frames() + get_instance_id()) % (2 if ver < 60.0 else 4) != 0):
			return
	volg()


# ---------------------------------------------------------------- botten

func _plek(b: String) -> Vector3:
	return _rust[_bot[b]].origin


func _kind(b: String) -> Vector3:      # van dit gewricht naar het volgende, in rust
	const VOLGENDE := {"UpperArm": "LowerArm", "LowerArm": "Hand", "UpperLeg": "LowerLeg", "LowerLeg": "Foot"}
	return _plek(b[0] + VOLGENDE[b.substr(1)]) - _plek(b)


## Zet een bot op een draaiing ten opzichte van de rusthouding; de ouder moet al goed staan.
func zet(b: String, q: Basis) -> void:
	var i: int = _bot[b]
	var o := _ouder[i]
	var plek := _rust[i].origin if o < 0 else _nu[o] * (_rust_inv[o] * _rust[i].origin)
	_nu[i] = Transform3D(q * _rust[i].basis, plek)
	_q[i] = q
	var l := _nu[i] if o < 0 else _nu[o].affine_inverse() * _nu[i]
	sk.set_bone_pose_position(i, l.origin)
	sk.set_bone_pose_rotation(i, l.basis.get_rotation_quaternion())


func _richt(b: String, richting: Vector3, basis_q: Basis) -> void:
	var van := (basis_q * _kind(b)).normalized()
	zet(b, Basis(Quaternion(van, richting)) * basis_q)


## Twee botten (arm of been) zo buigen dat het eind op doel komt; pool = kant waar elleboog of knie heen wijst.
func _buig(a: String, b: String, doel: Vector3, pool: Vector3, basis_q: Basis, glad := 1.0) -> void:
	zet(a, basis_q)
	var o := _nu[_bot[a]].origin
	var l1 := _kind(a).length()
	var l2 := _kind(b).length()
	var naar := doel - o
	var d := clampf(naar.length(), absf(l1 - l2) + 0.06, l1 + l2 - 0.004)
	naar = naar.normalized() if naar.length() > 0.001 else Vector3.DOWN
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var zij := pool - naar * pool.dot(naar)
	zij = zij.normalized() if zij.length() > 0.01 else Vector3.BACK
	# Ligt het doel bijna in de richting van de pool, dan zou de elleboog in één beeldje omklappen: laat hem meedraaien
	var was: Vector3 = _knik.get(a, Vector3.ZERO)
	if glad < 1.0 and was != Vector3.ZERO:
		was -= naar * was.dot(naar)
		if was.length() > 0.05:
			zij = Basis(naar, was.signed_angle_to(zij, naar) * glad) * was.normalized()
	_knik[a] = zij
	var knik := o + naar * x + zij * sqrt(maxf(0.0, l1 * l1 - x * x))
	_richt(a, (knik - o).normalized(), basis_q)
	_richt(b, (o + naar * d - knik).normalized(), _q[_bot[a]])


## Punt in de ruimte van de Sailor -> skeletruimte.
func naar_skelet(p: Vector3) -> Vector3:
	return transform.affine_inverse() * p


func _richting(v: Vector3) -> Vector3:
	return (NAAR_SAILOR.inverse() * v).normalized()


# ---------------------------------------------------------------- eigen houding

## Heupen op hun plek (ruimte van de Sailor) met een draaiing; begin hier elke houding mee.
func begin(heup: Vector3, q: Basis) -> void:
	vuil = false
	# de romp draait om de heupgewrichten, niet om het bekkenbot
	transform = Transform3D(NAAR_SAILOR.scaled(Vector3.ONE * SCHAAL), Vector3.ZERO)
	var bekken := _plek("Hips")
	var arm := q * (_heup_rust - bekken)
	transform.origin = heup - transform.basis * (bekken + arm)
	zet("Hips", q)


## rug = voorover (+) in rad, verdeeld over rug en borst; over = extra draaiing van het bovenlijf (skelet-assen);
## kijk = hoofd opzij (+ = naar links), knik = hoofd voorover (+).
func romp(rug: float, over: Basis, kijk: float, knik: float) -> void:
	var half := Basis(Quaternion.IDENTITY.slerp(over.get_rotation_quaternion(), 0.5))
	zet("Spine", half * Basis(Vector3.RIGHT, rug * 0.5))
	zet("Chest", over * Basis(Vector3.RIGHT, rug))
	var half_kijk := Basis(Vector3.UP, kijk * 0.4)
	zet("Neck", over * half_kijk * Basis(Vector3.RIGHT, rug * 0.45 + knik * 0.5))
	zet("Head", Basis(Vector3.UP, kijk) * Basis(Vector3.RIGHT, knik))
	for k: String in KANT:
		zet(k + "Shoulder", _q[_bot["Chest"]])


## Waar de schouder nu is (ruimte van de Sailor). Uit het schouderbot, dat romp() zet: de bovenarm staat tot hand()
## nog in de houding van het vorige beeldje.
func schouder(i: int) -> Vector3:
	var b: int = _bot[KANT[i] + "Shoulder"]
	return transform * (_nu[b] * (_rust_inv[b] * _plek(KANT[i] + "UpperArm")))


func arm_lengte() -> float:
	return (_kind("LUpperArm").length() + _kind("LLowerArm").length() + 0.05) * SCHAAL


## Voet i met de enkel op p (ruimte van de Sailor); neus = kant waar de schoen heen wijst, op = normaal van de vloer.
func voet(i: int, p: Vector3, neus: Vector3, op: Vector3 = Vector3.UP) -> void:
	var k: String = KANT[i]
	var sg := 1.0 if i == 0 else -1.0
	_buig(k + "UpperLeg", k + "LowerLeg", naar_skelet(p), Vector3(sg * 0.12, 0.6, 1.0), Basis.IDENTITY)
	var u := _richting(op)
	var f := _richting(neus)
	f = (f - u * f.dot(u)).normalized()
	zet(k + "Foot", Basis(u.cross(f), u, f))


## Midden van het hoofd (ruimte van de Sailor); de schedel is een bol van ongeveer 0,12 m.
func hoofd() -> Vector3:
	return transform * (_nu[_bot["Head"]] * (_rust_inv[_bot["Head"]] * (_plek("Head") + Vector3(0.0, 0.075, 0.035))))


func enkel(i: int) -> Vector3:
	return transform * _nu[_bot[KANT[i] + "Foot"]].origin


func knie(i: int) -> Vector3:
	return transform * _nu[_bot[KANT[i] + "LowerLeg"]].origin


func heupgewricht(i: int) -> Vector3:
	return transform * _nu[_bot[KANT[i] + "UpperLeg"]].origin


## Hand i met de palm op p (ruimte van de Sailor). greep 0 = open op je been, 1 = dicht om een stok of lijn.
## glad < 1: de elleboog draait dit beeldje maar voor dat deel mee naar zijn nieuwe kant.
func hand(i: int, p: Vector3, greep: float, glad := 1.0) -> void:
	var k: String = KANT[i]
	var sg := 1.0 if i == 0 else -1.0
	var r_hand := _rust[_bot[k + "Hand"]].origin
	var langs := _rust[_bot[k + "Fingers1"]].origin - r_hand      # pols naar knokkels, in rust
	var l := langs.normalized()
	var palm := Vector3(-sg * 0.80, -0.55, 0.15)
	palm = (palm - l * palm.dot(l)).normalized()
	var doel := naar_skelet(p)
	var van := _nu[_bot[k + "Shoulder"]] * (_rust_inv[_bot[k + "Shoulder"]] * _rust[_bot[k + "UpperArm"]].origin)
	var v := doel - van
	v.y = 0.0
	v = v.normalized() if v.length() > 0.03 else Vector3.BACK
	v = (v + Vector3.UP * lerpf(-0.25, 0.35, greep)).normalized()
	var n := (Vector3.DOWN - v * Vector3.DOWN.dot(v)).normalized()
	var q := Basis(v, n, v.cross(n)) * Basis(l, palm, l.cross(palm)).inverse()
	var pols := doel - v * langs.length() * 0.85 - n * 0.030
	var pool := Vector3(sg * 0.7, -0.8, -0.5).lerp(Vector3(sg * 0.35, -1.0, 0.1), greep)
	_buig(k + "UpperArm", k + "LowerArm", pols, pool, _q[_bot["Chest"]], glad)
	zet(k + "Hand", q)
	var as_ := v.cross(n).normalized()
	zet(k + "Thumb1", Basis(as_, 0.25 * greep) * q)
	zet(k + "Thumb2", Basis(as_, 0.55 * greep) * q)
	zet(k + "Fingers1", Basis(as_, lerpf(0.35, 0.95, greep)) * q)
	zet(k + "Fingers2", Basis(as_, lerpf(0.75, 1.9, greep)) * q)
	_draag()


## Midden van de handpalm (ruimte van de Sailor), het omgekeerde van hand().
func palm_plek(i: int) -> Vector3:
	var k: String = KANT[i]
	var b: int = _bot[k + "Hand"]
	var sg := 1.0 if i == 0 else -1.0
	var langs := _rust[_bot[k + "Fingers1"]].origin - _rust[b].origin
	var l := langs.normalized()
	var palm := Vector3(-sg * 0.80, -0.55, 0.15)
	palm = (palm - l * palm.dot(l)).normalized()
	return transform * (_nu[b].origin + _q[b] * (langs * 0.85 + palm * 0.030))


# ---------------------------------------------------------------- houding van de Sailor overnemen

func _q_van(n: Node3D) -> Basis:      # draaiing van een gewricht van de Sailor -> skelet-assen
	var b := Basis.IDENTITY
	var p: Node = n
	while p != sailor and p is Node3D:
		b = (p as Node3D).basis.orthonormalized() * b
		p = p.get_parent()
	return NAAR_SAILOR.inverse() * b * NAAR_SAILOR


func volg() -> void:
	vuil = false
	var st := sailor.houding
	var mode := String(st.get("mode", "stand"))
	var v := absf(float(st.get("speed", 0.0)))
	var t := float(st.get("t", 0.0))
	var dt := clampf(t - _t, 0.0, 0.1) if _t >= 0.0 else 0.0
	_t = t
	var soort := mode
	if mode in ["stand", "walk", "run"]:
		soort = "gang"
	elif mode == "swim":
		soort = "crawl" if v > CRAWL_VANAF else "trappel"
	if soort != _soort:
		if _soort != "":
			_over = 0.0
			_van_plek = position
			_van_q.clear()
			for q in _q:
				_van_q.append(q.get_rotation_quaternion())
		_soort = soort
	match soort:
		"gang":
			if mode == "stand":
				v = 0.0
			_fase = fposmod(_fase + v * dt * MensBeweging.fase_per_m(v), 1.0)
			_klem(MensBeweging.gang(v, _fase, t + sailor.blink_seed * 3.0), 0.45 + 0.6 * MensBeweging.los(v))
			_op_de_grond(MensBeweging.los(v))
		"wave" when not bool(st.get("seated", false)):
			_klem(MensBeweging.stand("staan", (t + sailor.blink_seed * 3.0) / MensBeweging.duur("staan")), 0.45)
			_zwaai()
			_op_de_grond(0.0)
		"crawl":
			_fase = fposmod(_fase + dt / MensBeweging.duur("crawl") * clampf(v, 0.8, 2.0), 1.0)
			_klem(MensBeweging.stand("crawl", _fase), 0.1)
			position.y += 0.26            # net onder het wateroppervlak (de Sailor staat 0,3 m eronder)
		_:
			_van_gewrichten()
	if _over < 1.0:
		_over = minf(1.0, _over + dt / OVERGANG)
		_vloei(smoothstep(0.0, 1.0, _over))
	_draag()


## Een opgenomen stand overnemen. krom = hoe ver de vingers gebogen zijn.
func _klem(s: Array, krom: float) -> void:
	var q: Array[Quaternion] = s[0]
	var h: Vector3 = s[1]
	begin(Vector3(h.z, h.y, -h.x) * SCHAAL, Basis(q[0]))
	for i in range(1, q.size()):
		zet(MensBeweging.botten[i], Basis(q[i]))
	for i in 2:
		_vingers(i, krom)


## Laagste punt van de schoenen op de grond; los = 1: de hoogte uit de opname (rennen), dan zweeft hij even tussen twee passen.
func _op_de_grond(los: float) -> void:
	var laagst := zolen()
	position.y -= lerpf(laagst, minf(laagst, 0.0), los)


## Hoogte van het laagste punt van de schoenen, hak of teen (ruimte van de Sailor).
func zolen() -> float:
	var laagst := INF
	for k: String in KANT:
		var b: int = _bot[k + "Foot"]
		for zool: Vector3 in [Vector3(0.0, -ENKEL, -0.05), Vector3(0.0, -ENKEL, 0.15)]:
			laagst = minf(laagst, (transform * (_nu[b].origin + _q[b] * zool)).y)
	return laagst


func _zwaai() -> void:
	var c := _q[_bot["Chest"]]
	var zwaai := sin(_t * 8.0) * 0.32
	_richt("RUpperArm", c * Vector3(-0.82, 0.50, 0.28).normalized(), c)
	_richt("RLowerArm", c * Vector3(-0.12 + zwaai, 1.0, 0.18).normalized(), _q[_bot["RUpperArm"]])
	_losse_hand(1, c)


## Overvloeien van de vorige beweging naar deze.
func _vloei(w: float) -> void:
	var plek := position
	var nu: Array[Quaternion] = []
	for q in _q:
		nu.append(q.get_rotation_quaternion())
	for i in _q.size():
		zet(sk.get_bone_name(i), Basis(_van_q[i].slerp(nu[i], w)))
	position = _van_plek.lerp(plek, w)


## De houding van de gewrichten van de Sailor (alles waar geen opname van is).
func _van_gewrichten() -> void:
	var hq := _q_van(sailor.hips)
	var heup := sailor.body.transform * sailor.hips.position
	begin(heup, hq)
	var cq := _q_van(sailor.chest)
	zet("Spine", Basis(hq.get_rotation_quaternion().slerp(cq.get_rotation_quaternion(), 0.5)))
	zet("Chest", cq)
	zet("Neck", _q_van(sailor.neck))
	zet("Head", _q_van(sailor.head))
	var laagst := INF
	for i in 2:
		var k: String = KANT[i]
		var dij := _q_van(sailor.legs[i]["thigh"])
		var scheen := _q_van(sailor.legs[i]["knee"])
		_richt(k + "UpperLeg", (dij * Vector3.DOWN), dij)
		_richt(k + "LowerLeg", (scheen * Vector3.DOWN), scheen)
		zet(k + "Foot", scheen)
		laagst = minf(laagst, (transform * _nu[_bot[k + "Foot"]].origin).y - ENKEL * SCHAAL)
		zet(k + "Shoulder", cq)
		var bov := _q_van(sailor.arms[i]["sh"])
		var ond := _q_van(sailor.arms[i]["el"])
		_richt(k + "UpperArm", bov * Vector3.DOWN, bov)
		_richt(k + "LowerArm", ond * Vector3.DOWN, ond)
		for v: String in ["Hand", "Thumb1", "Thumb2", "Fingers1", "Fingers2"]:
			zet(k + v, _q[_bot[k + "LowerArm"]])
	var knielt := vast_op_heup
	_neer(laagst)
	var op_schoot := String(sailor.houding.get("mode", "")) in ["sit", "hike"] and not knielt
	for i in 2:
		if op_schoot:      # handen op de bovenbenen
			hand(i, heupgewricht(i).lerp(knie(i), 0.72) + Vector3(0.0, 0.085, 0.0), 0.0)
		else:
			_losse_hand(i, cq)


## Joe heeft andere benen dan de Sailor: zet hem op de grond, op zijn billen, of laat hem op zijn heupen drijven.
func _neer(laagst: float) -> void:
	var mode := String(sailor.houding.get("mode", "stand"))
	if vast_op_heup:
		vast_op_heup = false
		return
	if mode in ["sit", "helm", "hike", "duck"] or bool(sailor.houding.get("seated", false)):
		position.y += BIL
		if sailor.houding.has("vloer"):      # zo diep ligt de vloer onder de zitting: schoenen erop
			var y := Sailor.HIP_H - float(sailor.houding["vloer"]) + ENKEL * SCHAAL
			for i in 2:
				var k := knie(i)
				var ver := 0.05 if float(sailor.houding["vloer"]) > 0.3 else 0.22
				voet(i, Vector3(k.x + ver, y, k.z), Vector3.RIGHT)
		return
	if mode == "swim":
		return
	if mode == "jump":
		var grond := INF
		for i in 2:
			var p := (sailor.legs[i]["knee"] as Node3D).transform * Vector3(0.0, -0.42, 0.0)
			p = sailor.body.transform * sailor.hips.transform * (sailor.legs[i]["thigh"] as Node3D).transform * p
			grond = minf(grond, p.y)
		position.y += maxf(0.0, grond - 0.05) - laagst
	else:
		position.y -= laagst
	# de voet waar hij op staat plat op de grond, de andere half mee met het scheenbeen
	for i in 2:
		var b: String = KANT[i] + "Foot"
		var hoog := enkel(i).y - ENKEL * SCHAAL
		var plat := NAAR_SAILOR.inverse() * Basis(Vector3.UP, sailor.hips.rotation.y) * NAAR_SAILOR
		var mee := lerpf(1.0, 0.45, smoothstep(0.01, 0.14, hoog))
		zet(b, Basis(_q[_bot[b]].get_rotation_quaternion().slerp(plat.get_rotation_quaternion(), mee)))


## Hand die niets vasthoudt: ontspannen, met de palm naar het lichaam (of waar de houding om vraagt).
func _losse_hand(i: int, borst: Basis) -> void:
	var k: String = KANT[i]
	var sg := 1.0 if i == 0 else -1.0
	var mode := String(sailor.houding.get("mode", "stand"))
	var krom := 0.45
	var naar := borst * Vector3(-sg, 0.0, -0.15)
	if mode == "wave" and i == 1:
		naar = borst * Vector3.BACK
		krom = 0.05
	elif mode == "duw":
		naar = borst * Vector3.DOWN
		krom = 0.8
	elif mode == "swim":
		naar = borst * Vector3.BACK
		krom = 0.1
	elif mode == "trek":
		krom = 1.4
	var onder: Basis = _q[_bot[k + "LowerArm"]]
	var v := (onder * _kind(k + "LowerArm")).normalized()
	var palm := onder * Vector3(-sg * 0.80, -0.55, 0.15)
	palm = (palm - v * palm.dot(v)).normalized()
	naar -= v * naar.dot(v)
	if naar.length() < 0.05:
		naar = palm
	var hoek := palm.signed_angle_to(naar.normalized(), v)
	zet(k + "LowerArm", Basis(v, hoek * 0.5) * onder)      # de onderarm draait voor de helft mee
	var q := Basis(v, hoek) * onder
	zet(k + "Hand", q)
	_vingers(i, krom)


func _vingers(i: int, krom: float) -> void:
	var k: String = KANT[i]
	var sg := 1.0 if i == 0 else -1.0
	var q: Basis = _q[_bot[k + "Hand"]]
	var l := (_rust[_bot[k + "Fingers1"]].origin - _rust[_bot[k + "Hand"]].origin).normalized()
	var palm := Vector3(-sg * 0.80, -0.55, 0.15)
	var as_ := (q * l).cross(q * (palm - l * palm.dot(l))).normalized()
	zet(k + "Thumb1", Basis(as_, 0.15 * krom) * q)
	zet(k + "Thumb2", Basis(as_, 0.4 * krom) * q)
	zet(k + "Fingers1", Basis(as_, 0.6 * krom) * q)
	zet(k + "Fingers2", Basis(as_, 1.4 * krom) * q)


## Iets dat hand i vasthoudt: de node hoort onder de Sailor te hangen en gaat voortaan met de palm mee.
func houd(n: Node3D, i: int) -> void:
	_in_hand.append([n, i])
	_draag()


func _draag() -> void:
	for h: Array in _in_hand:
		var b := (NAAR_SAILOR * _q[_bot[KANT[h[1]] + "Hand"]] * NAAR_SAILOR.inverse()).orthonormalized()
		(h[0] as Node3D).transform = Transform3D(b, palm_plek(h[1]))
