class_name BootSchade
extends Node
## Schade aan je vlet: vaar je te hard tegen een steiger, een boot of de wal, dan zit er op die plek een schram in de
## verf, en na een harde klap een deuk in het staal. Je eigen vlet onthoudt alles in het spelersprofiel (SpelerProfiel) tot je
## hem repareert (KlusMode); de gedeelde boten van de club houden niets over. De oefenvlet in de loods bewaart zijn plekken in
## user://bootschade.json. Alleen uiterlijk: de fysica verandert er niet door.
##
## Wat een botsing aanricht, staat in SchadeSysteem. Een boot waar je aan kunt klussen (in de loods) krijgt losse plekken met
## een raster; alle andere boten één vel (SchadeVel).

const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const PAD := "user://bootschade.json"
const V_MIN := 0.55               # m/s loodrecht: zachter aanleggen geeft geen schade
const V_HARD := 2.2
const MAX_PLEKKEN := SchadeSysteem.MAX_PLEKKEN
const PER_BEELD := 6              # zoveel plekken tegelijk opbouwen, de rest een beeldje later
const BIJ_ELKAAR := 0.30          # m: hierbinnen is het dezelfde plek
const VAK := SchadeVel.VAK
const VAKKEN := SchadeVel.VAKKEN
const VERS := 5.0                 # s dat nieuwe verf nog nat glanst
const TIL := 0.003                # m dat het vel van de romp af ligt
const ZELF_R := 0.17              # m, halve zijde van een plek die je zelf opschuurt
const HOUT_R := 0.15
const STOOK_T := 4.0              # s stoken tot het staal gloeit
const KOEL_T := 16.0              # s tot het weer koud is
const HEET := 0.35                # vanaf hier geeft het staal mee onder de hamer
## kleur, x, kant en klap (m/s) van de oude schrammen op de reservevlet; de meeste aan de kant waar je ruimte hebt
const OUD := [["rood", 0.9, -1.0, 2.0], ["geel", -0.5, -1.0, 1.4], ["beige", -1.5, -1.0, 1.3], ["rood", 0.0, 1.0, 1.4]]
const ZONES := SchadeVel.ZONES    # onderdeel van het 3D-model -> kleur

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
var _deuk_t := 0.0
var _hitte := {}                       # nummer van de deuk -> 0..1, alleen tijdens het klussen
var _gloed := {}                       # nummer van de deuk -> plek


func setup(m: Node) -> void:
	main = m
	_ouder = main.player_boat["group"]
	_vel(_ouder)
	_neem_romp(main.haven.mijn if main.haven != null else Vloot.gekozen())
	await Laadscherm.adem()
	if Vloot.bij_zeilschool():      # de Bootjes hebben nooit schade; laat het bestand met schrammen van de Maasgroep-vletten met rust
		bewaren = false
	_laad()
	_oude_vlet()
	await Laadscherm.adem()
	_oud_hout()
	_wissel(main.haven.mijn if main.haven != null else Vloot.gekozen())
	main.phys.impact.connect(_klap)
	if SpelerProfiel.heeft_vlet():
		main.phys.meter = SchadeMeter.new()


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
			_romp[ZONES[naam]] = SchadeVel.lees_romp(g, mi)
			_lagen = mi.layers


static func _vak(x: float) -> int:
	return SchadeVel.vak(x)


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
	return SchadeVel.driehoeken(_romp[k.zone], k.p, k.n, k.r)


# ------------------------------------------------------------------ schade krijgen
func _klap(snelheid: float, soort: String, waar: Vector2) -> void:
	if SpelerProfiel.heeft_vlet():      # dan meet SchadeMeter de echte krachten
		return
	if snelheid < V_MIN or not main.in_vlet() or main.course_mode != null and main.course_mode.is_active():
		return
	_wissel(main.haven.mijn if main.haven != null else _boot)
	if Vloot.zonder_schade(_boot):
		return
	var l: Vector3 = main.player_boat["group"].global_transform.affine_inverse() * Vector3(waar.x, main.phys.pos.y, waar.y)
	if soort == "wal":      # dan is alleen de plek van de boot bekend: de kant die voorop gaat raakt de grond
		l = Vector3(2.2 if main.phys.u >= 0.0 else -2.2, 0.0, _rng.randf_range(-1.0, 1.0))
	var k := maak_schade(l.x, l.z, snelheid)
	if k != null:
		main.hud.flash_tip("Bonk! Een %s schram in de %s verf. Trek je vlet uit het water en repareer hem in de verfhoek." % [
			"diepe" if snelheid > 1.3 else "lelijke", KlusSpullen.kort(k.zone).to_lower() + "e" if k.zone != "beige" else "beige"], 6.0)


func _eigen_boot() -> bool:
	return main.haven != null and Vloot.is_eigen(main.haven.mijn)


## Botsingen van je eigen vlet, zoals de fysica ze gemeten heeft. Ook als hij losgeslagen ronddrijft.
func _botsingen() -> void:
	var meter: SchadeMeter = main.phys.meter
	if meter == null:
		return
	var mijn: int = main.haven.mijn if main.haven != null else -1
	if not Vloot.is_eigen(mijn) or main.helling != null and main.helling.vast:
		meter.wis()
		return
	var vast: bool = main.walker != null and main.walker.moor != null
	for k in meter.haal():
		if vast and not NetVletten.aangevaren(k):      # aan de lijnen schommelt hij de hele dag tegen de steiger
			continue
		if main.net_spel == null:
			botsing(k)
		elif k["soort"] == "klap" and float(k["v"]) > 0.25:      # samen zeilen: de server bepaalt de schade (NetVletten)
			SpelerProfiel.tel("botsingen", 1.0)


## Verwerk één gebeurtenis (SchadeMeter) op je eigen vlet en vertel wat er gebeurde. Geeft het niveau 0..5.
func botsing(k: Dictionary) -> int:
	var niveau := SpelerProfiel.botsing(k)
	if niveau > 0:
		neem_over()
		if k["soort"] == "klap":
			main.hud.flash_tip(uitleg(k, niveau), 7.0)
	return niveau


## Wat ging er mis en hoe voorkom je het? Leren, geen straf.
static func uitleg(k: Dictionary, niveau: int) -> String:
	var wat: String = ["", "Een krasje in de lak.", "Au, dat is lakschade.", "Bonk! Een kleine deuk en lakschade.", "BONK! Een flinke deuk in de romp.", "KRAK! Zware schade aan je romp."][niveau]
	var tip := "Laat de zeilen eerder killen, dan heb je minder vaart."
	if k.get("wal", false):
		tip = "Hier is het te ondiep: houd meer afstand van de kant."
	elif float(k["v"]) > 1.2:
		tip = "Je kwam aan met %.1f km/u. Vier op tijd de schoten en laat de vlet uitlopen." % (float(k["v"]) * 3.6)
	elif not k.get("stoot", false) and absf(float(k["z"])) > 0.6:
		tip = "Hang je stootwillen buiten (%s) voordat je aanlegt." % Toetsen.naam("stootwillen")
	elif float(k["x"]) > 1.8:
		tip = "Stuur eerder weg en leg langszij aan, dan raakt je boeg niets."
	return wat + " " + tip


## Schrammen die je gekozen boot al had voordat er eigen vletten waren: die gaan mee naar je vlet.
static func oude_schade(i: int) -> Array:
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(PAD):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAD))
	var ruw: Variant = d.get(str(i), []) if d is Dictionary else []
	if not ruw is Array:
		return []
	var uit := []
	for e: Variant in ruw.slice(0, MAX_PLEKKEN):
		var k := KlusPlek.laad(e) if e is Dictionary else null
		if k != null:
			k.id = uit.size() + 1
			uit.append(k.bewaar())
	return uit


## De schade van je eigen vlet staat in het profiel: neem over wat daar veranderd is.
func neem_over() -> void:
	var i := Vloot.eigen_plek()
	if i < 0:
		return
	var oud: Array = _per_boot.get(i, [])
	var lijst: Array[KlusPlek] = []
	for d: Dictionary in SpelerProfiel.vlet()["plekken"]:
		var zelfde := oud.filter(func(k: KlusPlek) -> bool: return k.id == int(d["id"]) and is_equal_approx(k.ernst, d["ernst"]) and int(k.stap) == int(d["stap"]))
		var k: KlusPlek = zelfde[0] if not zelfde.is_empty() else KlusPlek.laad(d)
		if k != null:
			lijst.append(k)
	for k: KlusPlek in oud:
		if not k in lijst:
			_weg(k)
	_per_boot[i] = lijst
	if _boot == i:
		plekken = lijst
	_ververs = true


## Maak een schram bij x aan de kant van z (boot-lokaal). Geeft null als daar al iets zit of de boot al vol schrammen zit.
func maak_schade(x: float, z: float, snelheid: float, zone := "") -> KlusPlek:
	if plekken.size() >= MAX_PLEKKEN or Vloot.zonder_schade(_boot):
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


## Kun je (bijna) aan deze boot werken? Dan losse plekken met een raster, anders één licht vel.
func _dichtbij(i: int) -> bool:
	if not SpelerProfiel.heeft_vlet() or klust and i == _boot:
		return true
	if main.haven == null or not Vloot.mag_in(i):
		return false
	if i == main.haven.mijn:
		return main.helling != null and main.helling.droog
	return main.haven.liggers.any(func(l: Dictionary) -> bool: return int(l["i"]) == i and VlootHaven.in_loods(l))


func _staat(i: int) -> Dictionary:
	return Vloot.staat(i)


## Hang alle schrammen aan de goede vlet. Bij overstappen wisselen de 3D-modellen van boot (VlootHaven.wissel).
func _hang() -> void:
	var ruimte := PER_BEELD
	for i: int in _alles():
		var g := groep(i)
		if g == null or not _per_boot.has(i) and not g.has_node("vhull_schade") and not Vloot.passen.has(i):
			continue
		var c := _vel(g)
		var los := _dichtbij(i)
		var stand := [i, los, int(_staat(i).get("versie", 0)), Vloot.eigenschappen(i)["boot_id"]]
		if _ververs or c.get_meta("stand", []) != stand:
			var zelfde: bool = not _ververs and c.has_meta("stand") and c.get_meta("stand")[0] == i and c.get_meta("stand")[1] == los and los
			c.set_meta("stand", stand)
			var st := _staat(i)
			SchadeVel.vuil(g, float(st.get("vuil", 0.0)))
			SchadeVel.zet(g, {"plekken": [] if los else st["plekken"], "deuken": st["deuken"]})
			if not zelfde:
				for n in c.get_children():
					n.queue_free()
				for k: KlusPlek in _per_boot.get(i, []):
					_weg(k)
		if not los:
			continue
		_neem_romp(i)
		var lijst: Array = _per_boot.get(i, [])
		for k: KlusPlek in lijst.duplicate():
			if _beeld.has(k) or ruimte <= 0:
				continue
			ruimte -= 1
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
	if vel == null:
		vel = _vel(groep(_boot))
	var kuil: Array = vel.get_parent().get_meta("kuilen", [])
	if kuil.is_empty():
		for i in vp.size():
			vp[i] += vn[i] * TIL
	else:      # over een deuk: buig mee
		var h := RompVorm.op_huid(vp, vn, kuil, TIL)
		vp = h[0]
		vn = h[1]
		uv = PackedVector2Array()
		for q: Vector3 in h[2]:
			uv.append(k.uv(q))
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
	mat.set_shader_parameter("u_ernst", k.ernst)
	mat.render_priority = 2      # over de naam heen
	var mi := MeshInstance3D.new()
	mi.name = "Schade"
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = 1 if k.hout() else _lagen
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vel.add_child(mi)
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
	mat.set_shader_parameter("u_gronden", 1.0 if k.stap == KlusPlek.Stap.GRONDEN else 0.0)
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
	if main.in_vlet() and main.walker != null and main.walker.moor == null and _eigen_boot():
		EigenVlet.gevaren(Vector2(main.phys.u, main.phys.v).length(), dt)
	_botsingen()
	_koel(dt)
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
				if (_per_boot[i] as Array).has(k):
					(_per_boot[i] as Array).erase(k)
					if Vloot.is_eigen(i) and not k.gaaf:
						SpelerProfiel.tel("reparaties", 1.0)
						_schrijf()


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
	if SpelerProfiel.heeft_vlet() and _per_boot.has(Vloot.eigen_plek()):
		_naar_profiel(_per_boot[Vloot.eigen_plek()])
	if not bewaren:
		return
	var uit := {}
	for i: int in _per_boot:
		if SpelerProfiel.heeft_vlet() and i != Vloot.IN_LOODS:
			continue
		var lijst := []
		for k: KlusPlek in _per_boot[i]:
			if k.stap != KlusPlek.Stap.KLAAR and not (k.gaaf and k.stap == KlusPlek.Stap.SCHUREN):
				lijst.append(k.bewaar())
		if not lijst.is_empty():
			uit[str(i)] = lijst
	var f := FileAccess.open(pad, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(uit))


func _naar_profiel(lijst: Array) -> void:
	var v := SpelerProfiel.vlet()
	var uit := []
	for k: KlusPlek in lijst:
		if k.stap == KlusPlek.Stap.KLAAR or k.gaaf and k.stap == KlusPlek.Stap.SCHUREN:
			continue
		if k.id == 0:
			k.id = SchadeSysteem._id(v)
		uit.append(k.bewaar())
	if JSON.stringify(uit) != JSON.stringify(v["plekken"]):
		v["plekken"] = uit
		SpelerProfiel.nieuwe_versie()


## De deuk van je eigen vlet onder punt q (boot-lokaal), of {}.
func deuk_bij(q: Vector3) -> Dictionary:
	if Vloot.is_eigen(_boot):
		for d: Dictionary in SpelerProfiel.vlet()["deuken"]:
			if RompVorm.vec(d["p"]).distance_to(q) < float(d["r"]) * 0.8 + 0.05:
				return d
	return {}


## Hoe heet is het staal hier? 0 = koud, 1 = roodgloeiend.
func warm(d: Dictionary) -> float:
	return float(_hitte.get(int(d["id"]), 0.0))


## Stook de deuk warm met de gasbrander. De verf verbrandt, dus daarna moet je weer schuren, gronden en verven.
func stook(q: Vector3, dt: float) -> String:
	var d := deuk_bij(q)
	if d.is_empty():
		return ""
	var was := warm(d)
	_hitte[int(d["id"])] = minf(1.0, was + dt / STOOK_T)
	if was < 0.3 and warm(d) >= 0.3:
		_schrijf()
		if SchadeSysteem.verbrand(SpelerProfiel.vlet(), d, int(Time.get_unix_time_from_system())):
			SpelerProfiel.nieuwe_versie()
			neem_over()
	return "heet" if was < 1.0 and warm(d) >= 1.0 else "bezig"


## Sla de deuk eruit; dat lukt alleen zolang het staal heet is. "" = hier zit niets, "koud", "bezig" of "klaar".
func deuk_uit(q: Vector3, dt: float) -> String:
	var d := deuk_bij(q)
	if d.is_empty():
		return ""
	if warm(d) < HEET:
		return "koud"
	d["diep"] = float(d["diep"]) - dt * 0.007 * (0.4 + 0.6 * warm(d))
	_deuk_t += dt
	if float(d["diep"]) < 0.0015:
		(SpelerProfiel.vlet()["deuken"] as Array).erase(d)
		SpelerProfiel.tel("reparaties", 1.0)
		SpelerProfiel.nieuwe_versie()
		_ververs = true
		return "klaar"
	if _deuk_t > 0.35:      # de romp opnieuw uitrekenen hoeft niet elk beeldje
		_deuk_t = 0.0
		SpelerProfiel.nieuwe_versie()
		_ververs = true
	return "bezig"


## Heet staal koelt af en gloeit: de verbrande plek eroverheen licht op.
func _koel(dt: float) -> void:
	for id: int in _hitte.keys():
		_hitte[id] = float(_hitte[id]) - dt / KOEL_T
		for d: Dictionary in SpelerProfiel.vlet().get("deuken", []):
			if int(d["id"]) == id:
				_gloed[id] = RompVorm.vec(d["p"])
		if _gloed.has(id):
			for k: KlusPlek in _beeld:
				if k.zone == "rood" and k.p.distance_to(_gloed[id]) < 0.25:
					(_beeld[k]["mat"] as ShaderMaterial).set_shader_parameter("u_hitte", clampf(_hitte[id], 0.0, 1.0))
		if _hitte[id] <= 0.0:
			_hitte.erase(id)
			_gloed.erase(id)


## Alle schade in één keer hersteld, voor wie niet wil klussen.
func alles_nieuw() -> void:
	var v := SpelerProfiel.vlet()
	SpelerProfiel.tel("reparaties", float(v["plekken"].size() + v["deuken"].size()))
	v["plekken"] = []
	v["deuken"] = []
	v["vuil"] = 0.0
	SpelerProfiel.nieuwe_versie()
	neem_over()


func _laad() -> void:
	_per_boot.clear()
	_ververs = true
	if SpelerProfiel.heeft_vlet():
		neem_over()
	if not bewaren or not FileAccess.file_exists(pad):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(pad))
	if not d is Dictionary:
		return
	for i: int in range(Vloot.BOTEN.size()) + range(LoodsHout.EERSTE, LoodsHout.EERSTE + LoodsHout.NAMEN.size()):
		if SpelerProfiel.heeft_vlet() and i != Vloot.IN_LOODS and not LoodsHout.is_hout(i):
			continue
		var lijst: Array[KlusPlek] = []
		var ruw: Variant = d.get(str(i), [])
		if ruw is Array:
			for e: Variant in ruw.slice(0, MAX_PLEKKEN):
				var k := KlusPlek.laad(e) if e is Dictionary else null
				if k != null:
					lijst.append(k)
		_per_boot[i] = lijst
