class_name LoodsMode
extends RefCounted
## De botenkar los van de rails: duw de vlet over het erf (W/S rijden, A/D draaien) door de schuifdeuren de botenloods
## in en zet hem met E op een vrije plek. Daar staat hij op bokken; de kar gaat terug naar de helling, zodat je de
## volgende vlet kunt halen. Hoort bij HellingMode. Plekken zijn (a, d) in terrein-assen.
##
## vrij = de kar staat los van de rails (met de vlet erop); duwt = jij duwt hem. mijn_plek = de plek in de loods waar
## jouw eigen vlet staat (-1 = niet). Andere vletten in de loods zijn liggers van VlootHaven met "loods" = plek.

const HELPERS := 5
const HALF_B := 0.95               # halve breedte van de boot op de kar, voor botsen (de zijzwaarden van de schouw zijn eraf)
const BOOT_Y := MaasgroepSite.QUAY_H + HellingKar.HOOG - HellingMode.KIEL      # van een vlet; zie boot_y
const DRAAI_V := 0.45              # rad/s
const ERIN := 10.9                 # met het midden van de kar voorbij deze a ben je binnen
const BINNEN := {"a": 8.7, "d": -15.7, "hoek": -PI * 0.5}      # hier komt een vlet op de kar als je hem ophaalt
## Duwplekken om de kar: [langs de voorkant, naar rechts] (m); de eerste ben jij
const PLEK := [[-3.35, -0.4], [-3.35, 0.45], [-1.6, 1.4], [-1.6, -1.4], [0.6, 1.4], [0.6, -1.4]]

var h: HellingMode
var main: Node
var site: MaasgroepSite
var beeld: Botenloods
var vrij := false
var duwt := false
var a := MaasgroepSite.SLIP_A
var d := HellingKar.D_BOVEN
var hoek := 0.0
var v := 0.0
var mijn_plek := -1
var _glij := {}                    # {van, naar, t, klaar: Callable}: de laatste meters worden met de hand geschoven
var _kaal := false
var _kaal_van: Node3D
var _zicht := {}                   # wat er zichtbaar was voordat de vlet kaal werd
var _gereden := 0.0


func setup(helling: HellingMode, sb: MaasgroepBuilder) -> void:
	h = helling
	main = h.main
	site = h.site
	beeld = sb.loods


## Hoogte van een vlet of schouw op de kar of op bokken.
static func boot_y(soort: String) -> float:
	return MaasgroepSite.QUAY_H + HellingKar.HOOG - float(BootType.van(soort)["kiel"])


## Halve lengte van de romp op de kar, voor botsen.
static func half_l(soort: String) -> float:
	return float(BootType.van(soort)["half_len"]) + 0.05


# ------------------------------------------------------------------ plekken in de loods
## Welke vlet (index in Vloot.BOTEN) staat op plek i? -1 = vrij.
func bezet(i: int) -> int:
	if i == mijn_plek:
		return main.haven.mijn
	for l: Dictionary in main.haven.liggers:
		if int(l.get("loods", -1)) == i:
			return int(l["i"])
	var ander := van_ander(i)
	return main.net.boot_van(ander) if ander != 0 else -1


## Samen zeilen: id van de speler die zijn eigen boot op plek i heeft staan, 0 = niemand.
func van_ander(i: int) -> int:
	if main.net != null:
		var eigen: Dictionary = main.net.vloot.get("eigen", {})
		for id: int in eigen:
			if id != main.net.mijn_id and int(eigen[id][2]) == i:
				return id
	return 0


## Staat de vlet op plek i met zijn spiegel naar voren?
func _andersom(i: int) -> bool:
	var hdg := 0.0
	if i == mijn_plek:
		hdg = PI * 0.5 - main.phys.yaw
	for l: Dictionary in main.haven.liggers:
		if int(l.get("loods", -1)) == i:
			hdg = float(l["hdg"])
	var f := HellingKar.voorkant(MaasgroepSite.LOODS_PLEKKEN[i]["hoek"])
	return Vector2(sin(hdg), -cos(hdg)).dot(site.v * f.x + site.u * f.y) < 0.0


## De eerste vrije plek: van achter naar voren. -1 = vol.
func vrije_plek() -> int:
	for i in MaasgroepSite.LOODS_PLEKKEN.size():
		if bezet(i) < 0:
			return i
	return -1


## De kiellijn van een vlet op plek i: [a1, d1, a2, d2, straal], voor botsen.
static func lijn(pa: float, pd: float, ph: float, soort := BootType.VLET) -> Array:
	var f := HellingKar.voorkant(ph) * (half_l(soort) - HALF_B)
	return [pa - f.x, pd - f.y, pa + f.x, pd + f.y, HALF_B]


# ------------------------------------------------------------------ te voet: wat kun je hier doen?
func aanwijzing(p: Vector3) -> Dictionary:
	var l := site.to_local(p.x, p.z)
	if h.vast and (vrij or h.kar_d == HellingKar.D_BOVEN):
		var q := lijn(MaasgroepSite.SLIP_A, h.kar_d, 0.0, main.phys.soort) if not vrij else lijn(a, d, hoek, main.phys.soort)
		var af := MaasgroepSite._seg_dist(l, Vector2(q[0], q[1]), Vector2(q[2], q[3]))
		if af < 2.6 and _glij.is_empty():
			return {"key": "E", "text": "De kar duwen", "pos": main.phys.pos + Vector3(0, 1.3, 0), "act": pak_kar, "afstand": af - 1.0}
	for i in MaasgroepSite.LOODS_PLEKKEN.size():
		var s: Dictionary = MaasgroepSite.LOODS_PLEKKEN[i]
		var k := bezet(i)
		var q := lijn(s["a"], s["d"], s["hoek"])
		var af := MaasgroepSite._seg_dist(l, Vector2(q[0], q[1]), Vector2(q[2], q[3]))
		if k >= 0 and af < 1.9 and site.in_loods(p.x, p.z):
			var w := site.to_world(s["a"], s["d"])
			return {"key": "E", "text": "De %s op de kar zetten" % Vloot.naam(k), "pos": Vector3(w.x, boot_y(Vloot.soort(k)) + 1.1, w.y), "act": haal.bind(i), "afstand": af}
	var deur: Array = MaasgroepSite.LOODS["deur"]
	var dd := MaasgroepSite._seg_dist(l, Vector2(MaasgroepSite.LOODS["a1"], deur[0]), Vector2(MaasgroepSite.LOODS["a1"], deur[1]))
	if dd < 1.6:
		var w := site.to_world(MaasgroepSite.LOODS["a1"], (float(deur[0]) + float(deur[1])) * 0.5)
		return {"key": "E", "text": "Schuifdeuren sluiten" if site.loods_open else "Schuifdeuren openen",
			"pos": Vector3(w.x, MaasgroepSite.QUAY_H + 2.0, w.y), "act": _deuren, "afstand": dd}
	return {}


func _deuren() -> void:
	site.loods_open = not site.loods_open


func pak_kar() -> void:
	if not vrij:
		vrij = true
		a = MaasgroepSite.SLIP_A
		d = h.kar_d
		hoek = 0.0
		h.hulp.naar_huis(false)
		main.hud.flash_tip("Mast en roer eraf, dan past hij door de deur. Boeg vooruit de loods in!", 7.0)
	duwt = true
	main.cam_dist = 9.0
	main.cam_pitch = 0.45
	_zet_mij()
	main.cam_yaw = main.walker.follow_yaw() + PI


func laat_los() -> void:
	if not duwt:
		return
	duwt = false
	v = 0.0
	main.cam_dist = 5.5
	h.hulp.naar_huis(false)
	var w: Walker = main.walker      # niet in een muur of hek blijven staan
	for r: float in [0.0, 0.6, 1.2, 1.8, 2.4, 3.0]:
		for k in 12:
			var q := Vector3(w.p.x + cos(TAU * k / 12.0) * r, w.p.y, w.p.z + sin(TAU * k / 12.0) * r)
			if not site.blocked(q.x, q.z) and not is_nan(site.deck_h(q.x, q.z)) and _van_kar(q) > HALF_B + 0.35:
				w.p = q
				return


func _van_kar(p: Vector3) -> float:
	var q := lijn(a, d, hoek, main.phys.soort)
	return MaasgroepSite._seg_dist(site.to_local(p.x, p.z), Vector2(q[0], q[1]), Vector2(q[2], q[3]))


## Een vlet uit de loods op de kar zetten. Is het niet je eigen boot, dan wissel je van boot.
func haal(i: int) -> void:
	var laatste := MaasgroepSite.LOODS_PLEKKEN.size() - 1
	if i != laatste and bezet(laatste) >= 0:
		main.hud.flash_tip("De %s staat ervoor. Haal die eerst naar buiten." % Vloot.naam(bezet(laatste)), 4.0)
		return
	if not Vloot.mag_in(bezet(i)):
		main.hud.flash_tip(Vloot.VAN_ANDER, 4.0)
		return
	if van_ander(i) != 0:
		main.hud.flash_tip("Die boot is van %s." % main.net.spelers.get(van_ander(i), {}).get("naam", "een ander"), 4.0)
		return
	if h.van_ander():
		return
	if h.in_gebruik():
		main.hud.flash_tip("De kar is bezet: er staat al een vlet op.", 4.0)
		return
	if h._rib_in_de_weg():
		main.hud.flash_tip("De RIB ligt op de kar in de helling. Vaar hem eerst weg of ruim hem op.", 4.0)
		return
	var om := _andersom(i)
	if i != mijn_plek:
		if main.walker.moor == null:
			main.hud.flash_tip("Leg eerst je eigen vlet vast.", 4.0)
			return
		var k := -1
		for q in main.haven.liggers.size():
			if int(main.haven.liggers[q].get("loods", -1)) == i:
				k = q
		main.haven.wissel(k, main.walker.moor)
	mijn_plek = -1
	main.walker.moor.erase("loods")
	var s: Dictionary = MaasgroepSite.LOODS_PLEKKEN[i]
	a = s["a"]; d = s["d"]; hoek = s["hoek"]
	h.vast = true
	h.boeg_land = not om
	h._zet_droog(true)
	vrij = true
	site.loods_open = true
	duwt = true
	main.cam_dist = 9.0
	main.cam_pitch = 0.45
	_schuif(BINNEN, Callable())


# ------------------------------------------------------------------ achter de kar
## Wat doet E hier? {"tekst", "doe"} of leeg.
func _kan() -> Dictionary:
	if not _glij.is_empty():
		return {}
	if a < ERIN and d > float(MaasgroepSite.LOODS["d0"]) and d < float(MaasgroepSite.LOODS["d1"]):
		var i := vrije_plek()
		return {"tekst": "Parkeren op plek %d" % (i + 1), "doe": parkeer.bind(i)} if i >= 0 else {}
	if Vector2(a, d).distance_to(Vector2(MaasgroepSite.SLIP_A, HellingKar.D_BOVEN)) < 2.6 and absf(sin(hoek)) < 0.8:
		return {"tekst": "Op de rails zetten", "doe": op_rails}
	return {}


func handle_key(code: int) -> bool:
	if not _glij.is_empty():
		return code in [KEY_E, KEY_SPACE, KEY_ENTER]
	match code:
		KEY_E:
			var k := _kan()
			if k.is_empty():
				laat_los()
			else:
				(k["doe"] as Callable).call()
		KEY_SPACE:
			h.roep()
		KEY_ENTER:
			laat_los()
		_:
			return false
	return true


func tekst() -> String:
	if not _glij.is_empty():
		return "Even schuiven..."
	var t := "%s/%s = rijden, %s/%s = draaien" % [Toetsen.naam("loop_voor"), Toetsen.naam("loop_achter"), Toetsen.naam("loop_links"), Toetsen.naam("loop_rechts")]
	return t + (". De loods is vol." if a < ERIN and vrije_plek() < 0 else "")


func knoppen() -> Array:
	if not _glij.is_empty():
		return []
	var k := _kan()
	if k.is_empty():
		return [["Roep om hulp (%s)" % Toetsen.naam("springen"), h.roep], ["Loslaten (%s)" % Toetsen.naam("gebruiken"), laat_los]]
	return [["%s (%s)" % [k["tekst"], Toetsen.naam("gebruiken")], k["doe"]], ["Loslaten (%s)" % Toetsen.naam("instappen"), laat_los]]


## Schuif de kar in een paar tellen naar een plek; onderweg botst hij niet (tillen en schuiven met de hand).
func _schuif(naar: Dictionary, klaar: Callable) -> void:
	v = 0.0
	_glij = {"a": a, "d": d, "hoek": hoek, "naar": naar, "t": 0.0, "klaar": klaar,
		"duur": clampf(Vector2(a, d).distance_to(Vector2(naar["a"], naar["d"])) / 1.2 + absf(angle_difference(hoek, naar["hoek"])) / 0.8, 1.0, 7.0)}


func parkeer(i: int) -> void:
	h.hulp.naar_huis(true)
	_schuif(MaasgroepSite.LOODS_PLEKKEN[i], _geparkeerd.bind(i))


func _geparkeerd(i: int) -> void:
	mijn_plek = i
	_zet_boot(1.0)
	main.walker.moor["loods"] = i
	vrij = false
	h.vast = false
	h.kar_d = HellingKar.D_ONDER
	laat_los()
	main.hud.flash_tip("De %s staat op plek %d. De kar gaat terug naar de helling." % [Vloot.naam(main.haven.mijn), i + 1], 8.0)


func op_rails() -> void:
	# de kar is aan beide kanten gelijk: staat hij andersom, dan ligt de boeg nu naar het water
	var om := cos(hoek) < 0.0
	_schuif({"a": MaasgroepSite.SLIP_A, "d": HellingKar.D_BOVEN, "hoek": PI if om else 0.0}, _op_rails.bind(om))


func _op_rails(om: bool) -> void:
	if om:
		h.boeg_land = not h.boeg_land
	hoek = 0.0
	vrij = false
	h.kar_d = HellingKar.D_BOVEN
	laat_los()
	main.hud.flash_tip("Op de rails, met mast en roer. Pak het touw en laat hem zakken.", 7.0)


# ------------------------------------------------------------------ rekenen
## Past de vlet op de kar hier? De romp mag nergens tegenaan, de wielen moeten op de tegels staan.
func past(pa: float, pd: float, ph: float) -> bool:
	var f := HellingKar.voorkant(ph)
	var r := Vector2(-f.y, f.x)
	for i in range(-5, 6):
		# de boeg en de spiegel zijn smaller dan het midden
		var x := half_l(main.phys.soort) * i / 5.0
		var b := HALF_B * (1.0 if absi(i) < 4 else 0.8)
		for k: float in [-1.0, 0.0, 1.0]:
			var q := Vector2(pa, pd) + f * x + r * b * k
			var w := site.to_world(q.x, q.y)
			if site.blocked(w.x, w.y, 0.12 if k == 0.0 else 0.0):
				return false
	for x: float in [-HellingKar.AS, HellingKar.AS]:
		for k: float in [-1.0, 1.0]:
			var q := Vector2(pa, pd) + f * x + r * (MaasgroepSite.SLIP_SPOOR + 0.1) * k
			var w := site.to_world(q.x, q.y)
			if is_nan(site.deck_h(w.x, w.y)):
				return false
	return true


func physics(dt: float) -> void:
	var elders: bool = main.course_mode != null and main.course_mode.is_active()
	if mijn_plek >= 0 and (elders or _boot_af(MaasgroepSite.LOODS_PLEKKEN[mijn_plek]) > 3.0):
		mijn_plek = -1            # je hebt een andere vlet genomen, of het spel zette je boot elders neer
		h._zet_droog(false)
	if not vrij:
		return
	if elders or main.walker.moor == null or _boot_af({"a": a, "d": d}) > 6.0:
		vrij = false
		_glij = {}
		laat_los()
		h._geef_vrij()
		return
	if not _glij.is_empty():
		_glijden(dt)
	elif duwt:
		_rijden(dt)
	if vrij:
		_zet_boot(minf(1.0, dt * 10.0))


func _boot_af(q: Dictionary) -> float:
	return site.to_local(main.phys.pos.x, main.phys.pos.z).distance_to(Vector2(q["a"], q["d"]))


func _glijden(dt: float) -> void:
	_glij["t"] = float(_glij["t"]) + dt / float(_glij["duur"])
	var n: Dictionary = _glij["naar"]
	var t := smoothstep(0.0, 1.0, float(_glij["t"]))
	a = lerpf(_glij["a"], n["a"], t)
	d = lerpf(_glij["d"], n["d"], t)
	hoek = lerp_angle(_glij["hoek"], n["hoek"], t)
	if float(_glij["t"]) >= 1.0:
		var klaar: Callable = _glij["klaar"]
		_glij = {}
		if klaar.is_valid():
			klaar.call()


func _rijden(dt: float) -> void:
	var rij := (1.0 if Toetsen.ingedrukt("loop_voor") else 0.0) - (1.0 if Toetsen.ingedrukt("loop_achter") else 0.0) - Pad.links.y
	var stuur := (1.0 if Toetsen.ingedrukt("loop_links") else 0.0) - (1.0 if Toetsen.ingedrukt("loop_rechts") else 0.0) - Pad.links.x
	v = move_toward(v, clampf(rij, -1.0, 1.0) * minf(1.2, 0.7 + 0.1 * h.hulp.aan_touw()), dt * 1.2)
	var nh := hoek + clampf(stuur, -1.0, 1.0) * DRAAI_V * dt
	var f := HellingKar.voorkant(nh) * v * dt
	if a < 19.0 and a + f.x < a and Vector2(a, d).distance_to(Vector2(MaasgroepSite.LOODS["a1"], -15.7)) < 6.0:
		site.loods_open = true      # iemand schuift de deuren voor je open
	if past(a + f.x, d + f.y, nh):
		a += f.x; d += f.y; hoek = nh
		_gereden += v * dt
	elif past(a, d, nh):
		hoek = nh; v = 0.0
	elif past(a + f.x, d + f.y, hoek):
		a += f.x; d += f.y
	else:
		v = 0.0


func _zet_boot(k: float) -> void:
	var w := site.to_world(a, d)
	var f := HellingKar.voorkant(hoek) * (1.0 if h.boeg_land else -1.0)
	var r := site.v * f.x + site.u * f.y
	var ph: BoatPhysics = main.phys
	main.walker.moor.merge({"x": w.x, "z": w.y, "hdg": atan2(r.x, -r.y)}, true)
	ph.pos = Vector3(w.x, lerpf(ph.pos.y, boot_y(ph.soort), k), w.y)
	ph.yaw = PI * 0.5 - atan2(r.x, -r.y)
	ph.pitch = lerpf(ph.pitch, 0.0, k)
	ph.phi = lerpf(ph.phi, 0.0, k)


# ------------------------------------------------------------------ elk beeldje
## Plaats i om de kar (0 = jij, achteraan), als (a, d).
func plek(i: int) -> Vector2:
	var f := HellingKar.voorkant(hoek)
	var q: Array = PLEK[mini(i, PLEK.size() - 1)]
	return Vector2(a, d) + f * float(q[0]) + Vector2(-f.y, f.x) * float(q[1])


func _zet_mij(k := 1.0) -> void:
	var w: Walker = main.walker
	var h2 := hoek if _glij.is_empty() else float(_glij["naar"]["hoek"])
	var f := HellingKar.voorkant(h2)
	var q := plek(0) if _glij.is_empty() else Vector2(_glij["naar"]["a"], _glij["naar"]["d"]) + f * float(PLEK[0][0])
	var p := site.to_world(q.x, q.y)
	var r := site.v * f.x + site.u * f.y
	w.p = w.p.lerp(Vector3(p.x, MaasgroepSite.QUAY_H, p.y), k)
	w.hdg = atan2(r.x, -r.y)
	w.speed = 1.0 if absf(v) > 0.2 else 0.0
	w.vy = 0.0
	w.air = false
	w.swim = false


func werk_bij(dt: float) -> void:
	# botsvakken: de vletten in de loods, en de kar als je hem hebt laten staan
	site.losse_lijnen = []
	for i in MaasgroepSite.LOODS_PLEKKEN.size():
		if bezet(i) >= 0:
			var s: Dictionary = MaasgroepSite.LOODS_PLEKKEN[i]
			site.losse_lijnen.append(lijn(s["a"], s["d"], s["hoek"], Vloot.soort(bezet(i))))
	if vrij:
		if not duwt:
			site.losse_lijnen.append(lijn(a, d, hoek, main.phys.soort))
		h.kar.zet_vrij(a, d, hoek, _gereden)
		_gereden = 0.0
	if duwt:
		if _glij.is_empty():
			_zet_mij()
		elif not (_glij["klaar"] as Callable).is_valid():      # ophalen: loop vast achter de kar
			_zet_mij(minf(1.0, dt * 3.0))
		var w: Walker = main.walker
		w.phase += dt * absf(v) * 5.0
		w.sailor.global_position = w.p
		w.sailor.rotation = Vector3(0.0, PI * 0.5 - w.hdg, 0.0)
		w.sailor.pose({"mode": "duw", "phase": w.phase, "speed": absf(v), "t": w.t})
	beeld.toon_plekken(range(MaasgroepSite.LOODS_PLEKKEN.size()).map(func(i): return 0 if bezet(i) < 0 else (-1 if _andersom(i) else 1)), vrije_plek() if duwt else -1)
	_kleed(vrij or mijn_plek >= 0)


## Mast, zeilen, roer en zwaard van je eigen vlet eraf of er weer op.
func _kleed(ja: bool) -> void:
	var g: Node3D = main.player_boat["group"]
	if _kaal and _kaal_van != g:      # van vlet naar schouw of terug: het vorige model weer compleet
		for c in _zicht:
			(c as Node3D).visible = _zicht[c]
		_zicht = {}
		_kaal = false
	_kaal_van = g
	if ja and not _kaal:
		for c in g.get_children():
			if c is Node3D:
				_zicht[c] = (c as Node3D).visible
	if ja:
		VlootHaven.kaal(g)
	elif _kaal:
		for c in _zicht:
			(c as Node3D).visible = _zicht[c]
		_zicht = {}
	_kaal = ja
