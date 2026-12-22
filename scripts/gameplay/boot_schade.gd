class_name BootSchade
extends Node
## Schade aan je vlet: vaar je te hard tegen een steiger, een boot of de wal, dan zit er op die plek een schram in de
## verf. Elke vlet van de vloot houdt zijn eigen schade, ook na afsluiten (user://bootschade.json), tot je hem
## repareert (KlusMode). Alleen uiterlijk: de fysica verandert er niet door.

const PAD := "user://bootschade.json"
const V_MIN := 0.55               # m/s loodrecht: zachter aanleggen geeft geen schade
const V_HARD := 2.2
const MAX_PLEKKEN := 6
const BIJ_ELKAAR := 0.30          # m: hierbinnen is het dezelfde plek
const VAK := 0.25                 # m, breedte van de vakken waarin de romp is opgedeeld
const VAKKEN := 24
const VERS := 5.0                 # s dat nieuwe verf nog nat glanst
const TIL := 0.003                # m dat het vel van de romp af ligt
const ZELF_R := 0.17              # m, halve zijde van een plek die je zelf opschuurt
const HOUT_R := 0.15
## kleur, x, kant en klap (m/s) van de oude schrammen op de reservevlet; de meeste aan de kant waar je ruimte hebt
const OUD := [["rood", 0.9, -1.0, 2.0], ["geel", -0.5, -1.0, 1.4], ["beige", -1.5, -1.0, 1.3], ["rood", 0.0, 1.0, 1.4]]
## onderdeel van het 3D-model -> kleur
const ZONES := {"vhull": "rood", "Berghout": "geel", "Dolboord": "beige"}

var main: Node
var hout: LoodsHout                    # giek en riem in de loods: tellen mee als "boot" vanaf LoodsHout.EERSTE
var plekken: Array[KlusPlek] = []      # van de boot die je nu hebt
var klust := false                     # plekken hoort bij de vlet waar je aan klust
var pad := PAD
var bewaren := DisplayServer.get_name() != "headless"     # tests laten je eigen boot met rust
var _per_boot := {}                    # index in Vloot.BOTEN -> Array[KlusPlek]
var _boot := -1                        # de boot van plekken: je eigen vlet, of de vlet in de loods waar je aan klust
var _ververs := false
var _beeld := {}                       # KlusPlek -> {node, mat, a, b}; ook van de andere vletten
var _romp := {}                        # zone -> Array (per vak) van [PackedVector3Array punten, PackedVector3Array normalen]
var _soort := ""                       # BootType van _romp en _net
var _rompen := {}                      # BootType -> wat hierboven en hieronder over de andere romp staat
var _ouder: Node3D
var _lagen := 1
var _net: TriangleMesh                 # alle buitenkant bij elkaar, om op te mikken
var _net_zone: Array = []              # [[eerste driehoek, zone], ...]
var _net_n := PackedVector3Array()
var _rng := RandomNumberGenerator.new()


func setup(m: Node) -> void:
	main = m
	_ouder = main.player_boat["group"]
	_vel(_ouder)
	_neem_romp(main.haven.mijn if main.haven != null else Vloot.gekozen())
	_laad()
	_oude_vlet()
	_oud_hout()
	_wissel(main.haven.mijn if main.haven != null else Vloot.gekozen())
	main.phys.impact.connect(_klap)


## De reservevlet in de loods heeft bij het begin altijd een paar kapotte plekken, zodat je meteen kunt klussen.
func _oude_vlet() -> void:
	if main.haven == null or not main.haven.liggers.any(func(l: Dictionary) -> bool: return int(l["i"]) == Vloot.IN_LOODS and VlootHaven.in_loods(l)):
		return
	_wissel(Vloot.IN_LOODS)
	if open_plekken() > 0:      # daar was je de vorige keer nog mee bezig
		return
	for q: Array in OUD:
		maak_schade(float(q[1]) + _rng.randf_range(-0.2, 0.2), q[2], q[3], q[0])


## Ook aan de giek en de riem is bij het begin altijd iets te doen.
func _oud_hout() -> void:
	for j in LoodsHout.NAMEN.size():
		_wissel(LoodsHout.EERSTE + j)
		if open_plekken() > 0:
			continue
		for x: float in LoodsHout.OUD[j]:
			var van := Vector3(x + _rng.randf_range(-0.04, 0.04), 0.6, 0.4)
			var h := op_romp(van, Vector3(0, -0.6, -0.4).normalized(), 2.0)
			var k := KlusPlek.maak("lak", h["punt"], h["normaal"], HOUT_R, _rng.randi() % 100000)
			if _toon(k):
				plekken.append(k)


# ------------------------------------------------------------------ de romp
## Reken verder met de romp van boot i: alle vletten hebben dezelfde, de schouwen een andere.
func _neem_romp(i: int) -> void:
	var soort := LoodsHout.naam(i) if LoodsHout.is_hout(i) else Vloot.soort(i)
	if soort == _soort:
		return
	if _soort != "":
		_rompen[_soort] = {"romp": _romp, "net": _net, "zone": _net_zone, "n": _net_n}
	_soort = soort
	if _rompen.has(soort):
		var r: Dictionary = _rompen[soort]
		_romp = r["romp"]; _net = r["net"]; _net_zone = r["zone"]; _net_n = r["n"]
		return
	_romp = {}
	_net = null
	_net_zone = []
	_net_n = PackedVector3Array()
	if LoodsHout.is_hout(i):
		_romp = hout.romp(i)
		return
	var g: Node3D = main.haven.groep(i) if main.haven != null else _ouder
	for naam: String in ZONES:
		var mi := g.find_child(naam, true, false) as MeshInstance3D
		if mi != null:
			_lees_romp(g, mi, ZONES[naam])
			_lagen = mi.layers


## Buitenkant van een onderdeel, per vak van 25 cm langs de boot, zodat zoeken bij een klap snel gaat.
func _lees_romp(g: Node3D, mi: MeshInstance3D, zone: String) -> void:
	var naar := g.global_transform.affine_inverse() * mi.global_transform
	var a := mi.mesh.surface_get_arrays(0)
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
		var k := _vak(p0.x)
		for j in 3:
			vp[k].append(v[ix[i + j]])
			vn[k].append(nn[ix[i + j]])
	var uit := []
	for k in VAKKEN:
		uit.append([vp[k], vn[k]])
	_romp[zone] = uit


static func _vak(x: float) -> int:
	return clampi(floori(x / VAK) + VAKKEN / 2, 0, VAKKEN - 1)


## Een punt op de buitenkant van de romp bij x, aan kant z_kant (+1 = stuurboord). -> [punt, normaal] of [].
func plek_op_romp(zone: String, x: float, z_kant: float) -> Array:
	if not _romp.has(zone):
		return []
	var best := []
	for zoek in 6:      # voorbij de boeg of spiegel: steeds iets verder naar het midden
		var kan := []
		var k := _vak(x)
		var pts: PackedVector3Array = _romp[zone][k][0]
		var nrm: PackedVector3Array = _romp[zone][k][1]
		for i in range(0, pts.size(), 3):
			var c := (pts[i] + pts[i + 1] + pts[i + 2]) / 3.0
			var m := (nrm[i] + nrm[i + 1] + nrm[i + 2]).normalized()
			if c.z * z_kant < 0.02 or m.z * z_kant < 0.45 or zone == "rood" and (c.y < 0.08 or m.y > 0.5):
				continue
			kan.append([c, m])
		if not kan.is_empty():
			# grote platen en kleine randjes tellen even zwaar: kies eerst een hoogte
			var hoog: Array = kan[_rng.randi() % kan.size()]
			best = hoog
			break
		x -= signf(x) * VAK
	return best


func _driehoeken(k: KlusPlek) -> Array:      # [punten, normalen] van de romp onder de plek
	var vp := PackedVector3Array()
	var vn := PackedVector3Array()
	var ver := k.r * 1.45
	for i in range(maxi(0, _vak(k.p.x - ver) - 1), mini(VAKKEN, _vak(k.p.x + ver) + 2)):
		var pts: PackedVector3Array = _romp[k.zone][i][0]
		var nrm: PackedVector3Array = _romp[k.zone][i][1]
		for j in range(0, pts.size(), 3):
			if nrm[j].dot(k.n) < 0.4:
				continue
			var d := Geometry3D.get_closest_point_to_segment(k.p, pts[j], pts[j + 1])
			var c := (pts[j] + pts[j + 1] + pts[j + 2]) / 3.0
			var groot := maxf(c.distance_to(pts[j]), maxf(c.distance_to(pts[j + 1]), c.distance_to(pts[j + 2])))
			if d.distance_to(k.p) > ver and c.distance_to(k.p) > ver + groot:
				continue
			for q in 3:
				vp.append(pts[j + q])
				vn.append(nrm[j + q])
	return [vp, vn]


# ------------------------------------------------------------------ schade krijgen
func _klap(snelheid: float, soort: String, waar: Vector2) -> void:
	if snelheid < V_MIN or not main.in_vlet() or main.course_mode != null and main.course_mode.is_active():
		return
	_wissel(main.haven.mijn if main.haven != null else _boot)
	var l: Vector3 = main.player_boat["group"].global_transform.affine_inverse() * Vector3(waar.x, main.phys.pos.y, waar.y)
	if soort == "wal":      # dan is alleen de plek van de boot bekend: de kant die voorop gaat raakt de grond
		l = Vector3(2.2 if main.phys.u >= 0.0 else -2.2, 0.0, _rng.randf_range(-1.0, 1.0))
	var k := maak_schade(l.x, l.z, snelheid)
	if k != null:
		main.hud.flash_tip("Bonk! Een %s schram in de %s verf. Trek je vlet uit het water en repareer hem in de verfhoek." % [
			"diepe" if snelheid > 1.3 else "lelijke", KlusSpullen.kort(k.zone).to_lower() + "e" if k.zone != "beige" else "beige"], 6.0)


## Maak een schram bij x aan de kant van z (boot-lokaal). Geeft null als daar al iets zit of de boot al vol schrammen zit.
func maak_schade(x: float, z: float, snelheid: float, zone := "") -> KlusPlek:
	if plekken.size() >= MAX_PLEKKEN:
		return null
	if zone == "":      # het berghout steekt het verst uit en vangt de meeste klappen
		var w := _rng.randf()
		zone = "geel" if w < 0.4 else ("rood" if w < 0.8 else "beige")
		if not _romp.has(zone):      # een schouw heeft geen berghout
			zone = "rood"
	var hard := clampf((snelheid - V_MIN) / (V_HARD - V_MIN), 0.0, 1.0)
	for poging in 10:      # vlak bij een rand of stevenplaat past er soms geen schram: dan een ander stukje
		var q := plek_op_romp(zone, clampf(x, -2.4, 2.45), 1.0 if z >= 0.0 else -1.0)
		if q.is_empty():
			return null
		if plekken.any(func(k: KlusPlek) -> bool: return k.p.distance_to(q[0]) < BIJ_ELKAAR):
			continue
		var nieuw := KlusPlek.maak(zone, q[0], q[1], lerpf(0.15, 0.24, hard), _rng.randi() % 100000)
		if _toon(nieuw):
			plekken.append(nieuw)
			_schrijf()
			return nieuw
	return null


# ------------------------------------------------------------------ beeld
func groep(i: int) -> Node3D:
	if LoodsHout.is_hout(i):
		return hout.stuk(i)
	return main.haven.groep(i) if main.haven != null else (_ouder if i == _boot else null)


## Alles waar schade op kan zitten: de hele vloot en het houtwerk.
func _alles() -> Array:
	return range(Vloot.BOTEN.size() if main.haven != null else 0) + range(LoodsHout.EERSTE, LoodsHout.EERSTE + LoodsHout.NAMEN.size())


## Hier hangen de schrammen van een vlet aan. De naam hoort bij de romp: zo blijven ze ook in de loods te zien
## (VlootHaven.kaal).
func _vel(g: Node3D) -> Node3D:
	var c := g.get_node_or_null("vhull_schade") as Node3D
	if c == null:
		c = Node3D.new()
		c.name = "vhull_schade"
		g.add_child(c)
	return c


## Hang alle schrammen aan de goede vlet. Bij overstappen wisselen de 3D-modellen van boot (VlootHaven.wissel).
func _hang() -> void:
	for i: int in _alles():
		var g := groep(i)
		if g == null or not _per_boot.has(i) and not g.has_node("vhull_schade"):
			continue
		var c := _vel(g)
		if not _ververs and int(c.get_meta("boot", -1)) == i:
			continue
		c.set_meta("boot", i)
		_neem_romp(i)
		for n in c.get_children():
			n.queue_free()
		var lijst: Array = _per_boot.get(i, [])
		for k: KlusPlek in lijst.duplicate():
			_weg(k)
			if not _toon(k, c):
				lijst.erase(k)
	_ververs = false
	_neem_romp(_boot)


func _toon(k: KlusPlek, vel: Node3D = null) -> bool:
	var d := _driehoeken(k)
	var vp: PackedVector3Array = d[0]
	var vn: PackedVector3Array = d[1]
	var uv := PackedVector2Array()
	var romp := PackedByteArray()
	romp.resize(KlusPlek.N * KlusPlek.N)
	for q in vp:
		uv.append(k.uv(q))
	for i in range(0, uv.size(), 3):
		_vul_driehoek(romp, uv[i] * KlusPlek.N, uv[i + 1] * KlusPlek.N, uv[i + 2] * KlusPlek.N)
	if k.grootte() == 0:
		k.vul(romp)
	if k.grootte() < 40:
		return false
	for i in vp.size():
		vp[i] += vn[i] * TIL
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vp
	a[Mesh.ARRAY_NORMAL] = vn
	a[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/schade_plek.gdshader")
	mat.set_shader_parameter("u_kleur", LoodsHout.kleur(LoodsHout.EERSTE + LoodsHout.NAMEN.find(_soort)) if k.hout() else KlusSpullen.kleur(k.zone))
	mat.set_shader_parameter("u_hout", 1.0 if k.hout() else 0.0)
	mat.set_shader_parameter("u_zaad", float(k.zaad % 97))
	mat.set_shader_parameter("u_maat", k.r * 2.0)
	var mi := MeshInstance3D.new()
	mi.name = "Schade"
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = 1 if k.hout() else _lagen
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(vel if vel != null else _vel(groep(_boot))).add_child(mi)
	var e := {"node": mi, "mat": mat, "a": null, "b": null}
	_beeld[k] = e
	k.veranderd = true
	_teken(k)
	return true


static func _vul_driehoek(r: PackedByteArray, a: Vector2, b: Vector2, c: Vector2) -> void:
	var n := KlusPlek.N
	for y in range(clampi(floori(minf(a.y, minf(b.y, c.y)) - 0.5), 0, n), clampi(ceili(maxf(a.y, maxf(b.y, c.y)) + 0.5), 0, n)):
		for x in range(clampi(floori(minf(a.x, minf(b.x, c.x)) - 0.5), 0, n), clampi(ceili(maxf(a.x, maxf(b.x, c.x)) + 0.5), 0, n)):
			var i := y * n + x
			if r[i] == 0 and Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), a, b, c):
				r[i] = 1


func _teken(k: KlusPlek) -> void:
	var e: Dictionary = _beeld[k]
	var mat: ShaderMaterial = e["mat"]
	mat.set_shader_parameter("u_droog", 1.0 - k.droog_t / KlusPlek.DROOG_T if k.stap == KlusPlek.Stap.DROGEN else 0.0)
	mat.set_shader_parameter("u_gaaf", smoothstep(VERS * 0.4, VERS, k.klaar_t))
	if not k.veranderd:
		return
	k.veranderd = false
	var n := KlusPlek.N
	var a := PackedByteArray()
	var b := PackedByteArray()
	a.resize(n * n * 4)
	b.resize(n * n * 3)
	for i in n * n:
		if k.vorm[i] <= 0.0:
			continue
		a[i * 4] = 0 if k.gaaf else int(k.schade[i] * 255.0)
		a[i * 4 + 1] = int(k.fijn[i] * 255.0)
		a[i * 4 + 2] = int(k.vuil[i] * 255.0)
		a[i * 4 + 3] = int(k.sop[i] * 255.0)
		b[i * 3] = int(k.nat[i] * 255.0)
		b[i * 3 + 1] = int(k.verf[i] * 255.0)
		b[i * 3 + 2] = int(k.zichtbaar(i) * 255.0)
	var ia := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, a)
	var ib := Image.create_from_data(n, n, false, Image.FORMAT_RGB8, b)
	if e["a"] == null:
		e["a"] = ImageTexture.create_from_image(ia)
		e["b"] = ImageTexture.create_from_image(ib)
		mat.set_shader_parameter("u_a", e["a"])
		mat.set_shader_parameter("u_b", e["b"])
	else:
		(e["a"] as ImageTexture).update(ia)
		(e["b"] as ImageTexture).update(ib)


## Laat de rand van deze plek oplichten (null = geen enkele).
func wijs_aan(k: KlusPlek) -> void:
	for q: KlusPlek in _beeld:
		(_beeld[q]["mat"] as ShaderMaterial).set_shader_parameter("u_wijs", 1.0 if q == k else 0.0)


# ------------------------------------------------------------------ elk beeldje
func update(dt: float) -> void:
	if not klust:
		_wissel(main.haven.mijn if main.haven != null else _boot)
	_hang()
	for k: KlusPlek in _beeld.keys():
		if k.wacht(dt):
			_schrijf()
		_teken(k)
		if k.klaar_t >= VERS:
			_weg(k)
			for i: int in _per_boot:
				(_per_boot[i] as Array).erase(k)


func _weg(k: KlusPlek) -> void:
	if _beeld.has(k):
		if is_instance_valid(_beeld[k]["node"]):
			(_beeld[k]["node"] as Node).queue_free()
		_beeld.erase(k)


func _wissel(i: int) -> void:
	_boot = i
	_neem_romp(i)
	if not _per_boot.has(i):
		_per_boot[i] = [] as Array[KlusPlek]
	plekken = _per_boot[i]


## Klus aan boot i (-1 = klaar: terug naar je eigen vlet).
func kies(i: int) -> void:
	if klust and i == _boot:
		return
	if klust:
		ruim_op()
	klust = i >= 0
	_wissel(i if klust else (main.haven.mijn if main.haven != null else _boot))


## Plekken waar nog iets aan te doen is.
func open_plekken() -> int:
	return plekken.filter(func(k: KlusPlek) -> bool: return k.stap != KlusPlek.Stap.KLAAR).size()


## Welke plek raakt een kijklijn (boot-lokaal) binnen ver meter? -> {plek, uv, punt} of {}. Liggen er twee over elkaar,
## dan telt de plek met de kleur van het onderdeel dat je echt aankijkt (geel berghout met een rode schram erlangs).
## houd = de plek waar je al mee bezig bent: die houd je zolang je er niet vanaf gaat.
func raak(van: Vector3, richting: Vector3, ver: float, houd: KlusPlek = null) -> Dictionary:
	var best := {}
	var bd := INF
	var h := op_romp(van, richting, ver) if plekken.size() > 1 else {}
	for k in plekken:
		var m := richting.dot(k.n)
		if m > -0.05:      # van achteren of precies langs de romp
			continue
		var d := (k.p - van).dot(k.n) / m
		if d < 0.0 or d > ver:
			continue
		var q := van + richting * d
		var w := k.uv(q)
		if not Rect2(0, 0, 1, 1).grow(0.04).has_point(w):
			continue
		if k == houd:
			d -= 1000.0
		if not h.is_empty() and k.zone != h["zone"]:
			d += 100.0
		if k.vorm_op(w) <= 0.05:      # ernaast
			d += 10.0
		if d < bd:
			bd = d
			best = {"plek": k, "uv": w, "punt": q}
	return best


# ------------------------------------------------------------------ zelf een stuk opschuren
## Waar raakt een kijklijn (boot-lokaal) de buitenkant van de romp? -> {zone, punt, normaal} of {}.
func op_romp(van: Vector3, richting: Vector3, ver: float) -> Dictionary:
	if _net == null:
		_maak_net()
	var h := _net.intersect_ray(van, richting)
	if h.is_empty() or van.distance_to(h["position"]) > ver:
		return {}
	var f: int = h["face_index"]
	var zone := ""
	for z: Array in _net_zone:
		if f >= int(z[0]):
			zone = z[1]
	var n := (_net_n[f * 3] + _net_n[f * 3 + 1] + _net_n[f * 3 + 2]).normalized()
	if n.dot(richting) > 0.0:
		n = -n
	return {"zone": zone, "punt": h["position"], "normaal": n}


func _maak_net() -> void:
	var v := PackedVector3Array()
	_net_n.clear()
	_net_zone.clear()
	for zone: String in _romp:
		_net_zone.append([v.size() / 3, zone])
		for vak: Array in _romp[zone]:
			v.append_array(vak[0])
			_net_n.append_array(vak[1])
	_net = TriangleMesh.new()
	_net.create_from_faces(v)


## Begin een plek op goede verf (h = uitkomst van op_romp). Geeft "" of waarom het hier niet kan.
func begin_plek(h: Dictionary) -> String:
	if open_plekken() >= MAX_PLEKKEN:
		return "Er liggen al %d plekken open. Maak die eerst af." % MAX_PLEKKEN
	var op: Vector3 = h["punt"]
	for k in plekken:
		if k.p.distance_to(op) < BIJ_ELKAAR:
			return "Net ernaast: werk op de plek die al open ligt."
	var k := KlusPlek.maak(h["zone"], op, h["normaal"], ZELF_R, _rng.randi() % 100000)
	k.gaaf = true
	if not _toon(k):
		return "Hier kun je niet goed bij. Probeer het iets verderop."
	plekken.append(k)
	return ""


## Plekken waar je alleen even overheen hebt geveegd, weer vergeten.
func ruim_op() -> void:
	for k: KlusPlek in plekken.duplicate():
		if k.onaangeraakt():
			_weg(k)
			plekken.erase(k)


# ------------------------------------------------------------------ bewaren
func bewaar() -> void:
	_schrijf()


func _schrijf() -> void:
	if not bewaren:
		return
	var uit := {}
	for i: int in _per_boot:
		var lijst := []
		for k: KlusPlek in _per_boot[i]:
			if k.stap != KlusPlek.Stap.KLAAR and not (k.gaaf and k.stap == KlusPlek.Stap.SCHUREN):
				lijst.append(k.bewaar())
		if not lijst.is_empty():
			uit[str(i)] = lijst
	var f := FileAccess.open(pad, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(uit))


func _laad() -> void:
	_per_boot.clear()
	_ververs = true
	if not bewaren or not FileAccess.file_exists(pad):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(pad))
	if not d is Dictionary:
		return
	for i: int in range(Vloot.BOTEN.size()) + range(LoodsHout.EERSTE, LoodsHout.EERSTE + LoodsHout.NAMEN.size()):
		var lijst: Array[KlusPlek] = []
		var ruw: Variant = d.get(str(i), [])
		if ruw is Array:
			for e: Variant in ruw.slice(0, MAX_PLEKKEN):
				var k := KlusPlek.laad(e) if e is Dictionary else null
				if k != null:
					lijst.append(k)
		_per_boot[i] = lijst
