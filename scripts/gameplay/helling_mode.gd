class_name HellingMode
extends Node
## De botenhelling van Maasgroep 18 (Vrij rondzeilen): vaar je vlet met het zwaard omhoog de helling in, boven de kar.
## Stap uit, pak het touw en trek hem de kant op; roep (spatie) en de scouts in de buurt komen meetrekken.
## Met S laat je hem weer te water.
##
## Toestand: vast = de vlet hoort bij de kar, droog = hij rust op de balken (dan rekent BoatPhysics niet mee en zet deze
## node hem neer). kar_d is de plek van de kar langs de helling (d in terrein-assen, zie MaasgroepSite).

## Hitbox van de kar voor het midden van de vlet, in terrein-assen
const BOX_A := 0.8                 # m naast het hart van de rails
const BOX_D := [-6.5, -0.2]
const BOX_HOEK := 0.52             # rad (30 graden) uit de richting van de rails; boeg of spiegel naar de kant
const BOX_V := 1.4                 # m/s, sneller vaar je de kar voorbij
const TOUW_R := 1.6
const TOUW_LANG := 11.0            # m van de kar tot de voorste trekker
const NAAST := 0.62                # m naast het hart van de rails: daar staat de vlaggenmast
const TUSSEN := 1.1                # m tussen de trekkers

## Kracht en vermogen. Omhoog: gewicht langs de helling + rolweerstand. Een mens levert kort ~250 W; de snelheid is
## vermogen / kracht. In je eentje kruipt de kar dus omhoog, met zijn achten gaat het vlot.
const KAR_KG := 180.0
const ROL := 0.03
const MENS_W := 250.0
const TREK_MAX := 0.7              # m/s
const VIER_V := 0.5                # m/s, rustig laten zakken

const KIEL: float = BootType.GEGEVENS["vlet"]["kiel"]      # onderkant van de scheg van een vlet; zie _boot

var main: Node
var site: MaasgroepSite
var kar: HellingKar
var hulp: HellingHulp
var beeld := HellingBeeld.new()
var loods := LoodsMode.new()       # de kar los van de rails: over het erf duwen en in de botenloods parkeren
var kar_d := HellingKar.D_ONDER
var kar_v := 0.0                   # m/s, + = de kant op
var vast := false
var droog := false
var trekt := false                 # jij hebt het touw vast
var boeg_land := true              # ligt de boeg naar de kant?
var _mag_vast := true              # pas weer vangen als je de hitbox uit bent geweest
var _bel: Label3D
var _bel_t := 0.0
var _roep_t := 0.0
var _fase := 0.0
var _kracht := 0.0
var _mijn_p := Vector3.ZERO
var _cam_was := 5.5


func setup(m: Node) -> void:
	main = m
	site = main.world_builder.site
	var sb: MaasgroepBuilder = main.world_builder.site_builder
	kar = sb.kar
	hulp = HellingHulp.new(site, sb.scouts)
	add_child(beeld)
	beeld.setup()
	_bel = HellingHulp.bel()
	main.walker.sailor.add_child(_bel)
	main.phys.water_override = site.in_slipgeul
	loods.setup(self, sb)


# ------------------------------------------------------------------ vragen
## Maten van de boot die je nu hebt (vlet of schouw): "kiel", "kg" en "drijf".
func _boot(wat: String) -> float:
	return BootType.van(main.phys.soort)[wat]


## Staat er een vlet op de kar, of is iemand ermee bezig?
func in_gebruik() -> bool:
	return vast or trekt


## Samen zeilen: heeft een ander de kar? Zegt het meteen.
func van_ander(stil := false) -> bool:
	var wie := int(main.net.kar.get("wie", 0)) if main.net != null else 0
	if wie == 0 or wie == main.net.mijn_id:
		return false
	if not stil:
		main.hud.flash_tip("%s is bezig met de botenkar." % main.net.spelers.get(wie, {}).get("naam", "Een ander"), 4.0)
	return true


## Samen zeilen: de kar staat waar de ander hem heeft, of waar hij het laatst bleef staan. Was een ander net eerder, dan
## laat jij hem los.
func _kar_van_server() -> void:
	var k: Dictionary = main.net.kar
	if k.is_empty() or int(k["wie"]) == main.net.mijn_id:
		return
	if in_gebruik():
		if int(k["wie"]) == 0:      # de server weet het nog niet
			return
		loods.vrij = false
		loods.laat_los()
		_geef_vrij()
	if bool(k["vrij"]):
		kar.zet_vrij(k["a"], k["d"], k["hoek"], 0.0)
	else:
		kar_d = clampf(k["d"], HellingKar.D_BOVEN, HellingKar.D_ONDER)
		kar.zet(kar_d)


## Heb jij het touw of de kar vast? Dan zet deze node je poppetje neer.
func bezig() -> bool:
	return trekt or loods.duwt


## Staat je eigen vlet geparkeerd op een plek in de botenloods? (Welke plek: loods.mijn_plek.)
func binnen_geparkeerd() -> bool:
	return loods.mijn_plek >= 0


## Plaats i aan het touw (0 = jij), als (a, d); om en om links en rechts van het touw. Jullie lopen naast de vlaggenmast.
func plek(i: int) -> Vector2:
	return Vector2(MaasgroepSite.SLIP_A + NAAST + (0.24 if i % 2 == 0 else -0.24), kar_d - TOUW_LANG - TUSSEN * i)


## Afstand van een wandelaar tot het deel van het touw dat op de kant ligt.
func touw_afstand(p: Vector3) -> float:
	if loods.vrij:
		return INF
	var l := site.to_local(p.x, p.z)
	return l.distance_to(Vector2(MaasgroepSite.SLIP_A + NAAST * 0.5, clampf(l.y, kar_d - TOUW_LANG - 1.5, minf(kar_d - 3.2, float(MaasgroepSite.INLET[2])))))


## Ligt een vlet op (a, d) met deze koers en vaart in de hitbox van de kar?
static func in_hitbox(l: Vector2, cos_hoek: float, vaart: float) -> bool:
	return absf(l.x - MaasgroepSite.SLIP_A) < BOX_A and l.y > float(BOX_D[0]) and l.y < float(BOX_D[1]) \
		and absf(cos_hoek) > cos(BOX_HOEK) and vaart < BOX_V


func _rib_in_de_weg() -> bool:
	return main.tender != null and main.tender.active and site.near_inlet(main.tender.rib.pos.x, main.tender.rib.pos.z, 1.0)


func _boot_l() -> Vector2:
	return site.to_local(main.phys.pos.x, main.phys.pos.z)


func _cos_land() -> float:       # +1 = boeg recht de kant op
	var f: Vector3 = main.phys.get_forward_xz()
	return -Vector2(f.x, f.z).dot(site.u)


## Trekkracht (N) die nodig is om de kar op plek d omhoog te krijgen.
func nodig(d: float) -> float:
	var h := HellingKar.assen(d)
	var steil := (h.x - h.y) / (2.0 * HellingKar.AS)
	var kg := KAR_KG + (_boot("kg") * _gelicht(d) if vast else 0.0)
	return kg * 9.81 * (steil + ROL)


## Deel van het gewicht van de vlet dat op de balken rust (0 = drijft, 1 = helemaal uit het water).
func _gelicht(d: float) -> float:
	var h := HellingKar.assen(d) + Vector2.ONE * (HellingKar.HOOG - _boot("kiel") - _boot("drijf"))
	return 0.5 * (clampf(h.x / 0.3, 0.0, 1.0) + clampf(h.y / 0.3, 0.0, 1.0))


# ------------------------------------------------------------------ invoer
func handle_key(ev: InputEventKey) -> bool:
	if loods.duwt:
		return loods.handle_key(Toetsen.code(ev))
	if not trekt:
		return false
	var code := Toetsen.code(ev)
	if code == KEY_E:
		laat_los()
	elif code == KEY_SPACE:
		roep()
	else:
		return code == KEY_ENTER
	return true


func pak_touw() -> void:
	if van_ander():
		return
	if _rib_in_de_weg():
		main.hud.flash_tip("De RIB ligt op de helling. Vaar hem eerst weg of ruim hem op.", 4.0)
		return
	trekt = true
	_cam_was = main.cam_dist
	main.cam_dist = 8.0
	main.cam_pitch = 0.3
	main.cam_yaw = atan2(-site.u.y, site.u.x) - PI * 0.6       # van opzij, aan de kant van de haag: daar staan geen bomen voor
	if vast:
		main.input_state["main_hoist"] = 0.0
		main.input_state["jib_hoist"] = 0.0
	main.hud.flash_tip("Houd de helling vrij: niemand aan boord, naast of achter de kar." if vast else "De kar is leeg.", 4.0)
	_mijn_plek()


func laat_los(klaar := false) -> void:
	if not trekt:
		return
	trekt = false
	kar_v = 0.0
	main.cam_dist = _cam_was
	hulp.naar_huis(klaar)


func roep() -> void:
	if _roep_t > 0.0:
		return
	_roep_t = 3.0
	var n := hulp.roep(loods.plek(0), loods.plek, LoodsMode.HELPERS) if loods.duwt else hulp.roep(plek(0), plek)
	_bel.text = ("WIE HELPT ER EVEN DUWEN?!" if loods.duwt else "WIE HELPT ER EVEN TREKKEN?!") if hulp.aan_touw() + hulp.onderweg() == n else "WIE NOG MEER?!"
	_bel_t = 2.5
	if n == 0:
		main.hud.flash_tip("Er is niemand meer in de buurt die je hoort." if hulp.aan_touw() + hulp.onderweg() > 0 else "Niemand hoort je.")
	else:
		main.hud.flash_tip("%d %s je helpen!" % [n, "scout komt" if n == 1 else "scouts komen"], 3.0)


# ------------------------------------------------------------------ elke rekenstap (60 Hz)
func physics(dt: float) -> void:
	loods.physics(dt)
	if loods.vrij:
		return
	if vast and _boot_weg():
		_geef_vrij()
	if vast and main.walker.moor == null:
		# losgegooid: de scouts aan de kant geven je een duw het water op
		main.phys.u = -0.9 if boeg_land else 0.9
		_geef_vrij()
		main.hud.flash_tip("Los! Je krijgt een duw: je glijdt %s de helling af." % ("achteruit" if boeg_land else "vooruit"), 4.0)
	elif not vast:
		_probeer_vast()
	_rij(dt)
	if vast:
		_draag(dt)


## Iets anders (terug naar de start, een parkoers) heeft de vlet verplaatst.
func _boot_weg() -> bool:
	return main.course_mode != null and main.course_mode.is_active() \
		or _boot_l().distance_to(Vector2(MaasgroepSite.SLIP_A, kar_d)) > 6.0


func _geef_vrij() -> void:
	vast = false
	_mag_vast = false
	_zet_droog(false)
	kar_d = HellingKar.D_ONDER
	laat_los()


func _probeer_vast() -> void:
	var ph: BoatPhysics = main.phys
	var l := _boot_l()
	var erin := in_hitbox(l, _cos_land(), Vector2(ph.u, ph.v).length())
	if not erin:
		_mag_vast = _mag_vast or l.y > float(BOX_D[1]) + 1.0
		return
	if van_ander(true) or not _mag_vast or kar_d < HellingKar.D_ONDER - 0.01 or not main.in_vlet() or ph.board > 0.3 or _rib_in_de_weg() \
			or main.course_mode != null and main.course_mode.is_active() or main.thor != null and main.thor.aangehaakt():
		return
	vast = true
	boeg_land = _cos_land() > 0.0
	main.walker.moor = {}
	_meer()
	main.hud.flash_tip("Je ligt boven de kar! Stap uit met Enter en pak op de kant het touw. (9 = toch weer los)", 7.0)


## De ligplaats van de vlet loopt met de kar mee (Walker houdt hem daar zolang hij drijft).
func _meer() -> void:
	var w := site.to_world(MaasgroepSite.SLIP_A, kar_d)
	var r := -site.u if boeg_land else site.u
	main.walker.moor.merge({"x": w.x, "z": w.y, "hdg": atan2(r.x, -r.y)}, true)


func _rij(dt: float) -> void:
	var doel := 0.0
	_kracht = move_toward(_kracht, 0.0, dt * 3.0)
	if trekt:
		var op := (1.0 if Toetsen.ingedrukt("loop_voor") else 0.0) - (1.0 if Toetsen.ingedrukt("loop_achter") else 0.0) - Pad.links.y
		if op > 0.2 and kar_d > HellingKar.D_BOVEN:
			var n := 1 + hulp.aan_touw()
			doel = minf(TREK_MAX, n * MENS_W / nodig(kar_d))
			# "hup ... hup": samen in de maat, tussen twee halen door houdt de slag om de vlaggenmast hem vast
			_fase += dt * 4.2
			doel *= 1.0 + 0.8 * sin(_fase)
			_kracht = minf(1.0, _kracht + dt * 6.0) * (0.75 + 0.25 * sin(_fase))
		elif op < -0.2 and kar_d < HellingKar.D_ONDER:
			doel = -VIER_V
			_kracht = 0.45
	kar_v = lerpf(kar_v, doel, minf(1.0, dt * 6.0)) if trekt else 0.0
	var was := kar_d
	kar_d = clampf(kar_d - kar_v * dt, HellingKar.D_BOVEN, HellingKar.D_ONDER)
	if not trekt or was == kar_d:
		return
	if kar_d == HellingKar.D_BOVEN:
		main.hud.flash_tip("De vlet staat op de kant! E bij de kar: naar de loods duwen." if vast else "De lege kar staat op de kant.", 7.0)
		laat_los(true)
	elif kar_d == HellingKar.D_ONDER:
		main.hud.flash_tip("De vlet drijft weer. Stap in met Enter en gooi los met 9." if vast else "De kar staat klaar onder water.", 7.0)
		laat_los()


func _zet_droog(ja: bool) -> void:
	if ja == droog:
		return
	droog = ja
	var ph: BoatPhysics = main.phys
	ph.u = 0.0; ph.v = 0.0; ph.r = 0.0; ph.vy = 0.0; ph.p_roll = 0.0; ph.q_pitch = 0.0
	if ja:
		ph.main_hoist = 0.0
		ph.jib_hoist = 0.0
		main.last_out = main.last_out.duplicate()
		main.last_out["speed"] = 0.0
		main.last_out["vx"] = 0.0


## De vlet op de balken: voor- en achterkant rusten op de kar of drijven nog. De kant aan de wal komt het eerst omhoog.
func _draag(dt: float) -> void:
	_meer()
	var drijf := _boot("drijf") + _boot("kiel")
	var h := HellingKar.assen(kar_d) + Vector2.ONE * HellingKar.HOOG
	_zet_droog(h.x > drijf and trekt or droog and h.x > drijf)
	if not droog:
		return
	var voor := maxf(h.x, drijf)
	var achter := maxf(h.y, drijf)
	var ph: BoatPhysics = main.phys
	var k := minf(1.0, dt * 8.0)
	var m: Dictionary = main.walker.moor
	var op := atan2(voor - achter, 2.0 * HellingKar.AS)
	ph.pos = ph.pos.lerp(Vector3(m["x"], (voor + achter) * 0.5 - _boot("kiel"), m["z"]), k)
	ph.yaw = lerp_angle(ph.yaw, PI * 0.5 - float(m["hdg"]), k)
	ph.pitch = lerpf(ph.pitch, op if boeg_land else -op, k)
	ph.phi = lerpf(ph.phi, 0.0, k)


# ------------------------------------------------------------------ elk beeldje
func _mijn_plek() -> void:
	var w: Walker = main.walker
	var q := plek(0)
	var p := site.to_world(q.x, q.y)
	w.p = Vector3(p.x, MaasgroepSite.QUAY_H, p.y)
	w.hdg = atan2(site.u.x, -site.u.y)      # gezicht naar het water
	w.speed = 0.0
	w.vy = 0.0
	w.air = false
	w.swim = false
	_mijn_p = w.p


func update_visual(dt: float) -> void:
	var w: Walker = main.walker
	if trekt and (not w.on_foot or w.p.distance_to(_mijn_p) > 0.5):      # weggehaald (terug naar de steiger, parkoers)
		laat_los()
	if loods.duwt and not w.on_foot:
		loods.laat_los()
	if not loods.vrij:
		kar.zet(kar_d)
	if main.net != null:
		_kar_van_server()
	if droog:      # niemand aan boord op de helling (BoatBuilder zet ze elk beeldje weer neer)
		for c: Dictionary in main.player_boat["parts"]["crew"]:
			(c["node"] as Node3D).visible = false
	_roep_t -= dt
	_bel_t -= dt
	_bel.visible = _bel_t > 0.0 and w.on_foot
	# Niet door de kar of de vlet heen lopen
	site.losse_blokken = []
	loods.werk_bij(dt)
	if (kar_d < -8.0 or droog and vast) and not loods.vrij:
		var half := _boot("half_len") if vast else 1.4
		site.losse_blokken = [{"name": "kar", "a0": MaasgroepSite.SLIP_A - 1.0, "a1": MaasgroepSite.SLIP_A + 1.0, "d0": kar_d - half, "d1": kar_d + half}]
	var hand := MaasgroepSite.QUAY_H + 0.98
	var bezet := trekt or hulp.aan_touw() > 0
	if loods.vrij:
		beeld.leeg()
	else:
		beeld.lijn(self, bezet, hand)
	if trekt:
		_mijn_plek()
		w.sailor.global_position = w.p
		w.sailor.rotation = Vector3(0.0, PI * 0.5 - w.hdg, 0.0)
		if _roep_t > 1.8:
			w.sailor.pose({"mode": "wave", "t": w.t})
		else:
			w.phase += dt * (2.0 + 6.0 * absf(kar_v))
			w.sailor.pose({"mode": "trek", "phase": w.phase, "speed": minf(1.0, absf(kar_v) * 2.0), "kracht": _kracht, "t": w.t})
			var d0 := plek(0).y
			w.sailor.reach(0, beeld.punt(d0 + 0.62))
			w.sailor.reach(1, beeld.punt(d0 + 0.38))
	if loods.vrij:
		hulp.update(dt, w.t, loods.plek, loods.v, 0.0, beeld.punt, true, HellingKar.voorkant(loods.hoek))
	else:
		hulp.update(dt, w.t, plek, kar_v, _kracht, beeld.punt)
	_bord()


func _bord() -> void:
	beeld.hoogte(0.80 if bezig() else 0.62)
	if loods.duwt:
		beeld.bord(loods.tekst(), loods.knoppen())
		return
	if trekt:
		var n := 1 + hulp.aan_touw()
		var wie := "Je trekt alleen" if n == 1 else "Jullie trekken met z'n %d" % n
		if hulp.onderweg() > 0:
			wie += " (%d onderweg)" % hulp.onderweg()
		beeld.bord("%s. %s = trekken, %s = laten zakken" % [wie, Toetsen.naam("loop_voor"), Toetsen.naam("loop_achter")],
			[["Roep om hulp (%s)" % Toetsen.naam("springen"), roep], ["Touw loslaten (%s)" % Toetsen.naam("gebruiken"), laat_los]])
		return
	beeld.bord(_aanwijzing(), [])


## Tip als je met de vlet voor de helling ligt.
func _aanwijzing() -> String:
	if vast or not main.in_vlet() or not _mag_vast or main.course_mode != null and main.course_mode.is_active():
		return ""
	var l := _boot_l()
	if absf(l.x - MaasgroepSite.SLIP_A) > 4.5 or l.y > 16.0 or l.y < float(BOX_D[0]) - 2.0:
		return ""
	if kar_d < HellingKar.D_ONDER - 0.01:
		return "Helling: de kar staat nog op de kant. Laat hem eerst zakken."
	if _rib_in_de_weg():
		return "Helling: de RIB ligt in de weg."
	if main.phys.board > 0.3 or float(main.input_state["board"]) > 0.5:
		return "Helling: haal eerst je zwaard op (%s)." % Toetsen.naam("zwaard")
	return "Helling: vaar rustig en recht tussen de gele paaltjes van de kar."
