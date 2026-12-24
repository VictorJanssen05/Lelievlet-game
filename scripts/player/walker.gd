class_name Walker
extends Node3D
## On foot: walking, swimming, jumping, getting in and out of the boat — ported from the web version (walker.js).
## Only active in "Vrij rondzeilen", alone or together (samen zeilen: scripts/net/net_voet.gd) (the other modes start aboard as before). main.gd asks:
##   on_foot            -> true while walking (main skips the sailing keys and follows the walker with the camera)
##   focus_point()      -> camera target, follow_yaw() -> camera "behind" angle
##   toggle_board()     -> Enter: board when next to your boat, step off when (almost) still next to a jetty or the shore
##   update(dt)         -> after the physics step: move the sailor, keep the moored boat at its spot
## The walking sailor has the helmsman's look; while you walk, the helmsman in the boat is hidden.

const WALK_V := 2.4             # m/s, stevig doorstappen; sneller ziet er bij een mens niet meer uit als lopen (Victor, 2026-12-23)
const RUN_V := 6.4              # rennen, voor de grote afstanden op het terrein
const SWIM_V := 1.8             # borstcrawl
const DRAAI_V := 6.0            # rad/s: zo snel draai je hoogstens om
const DRAAI_A := 40.0           # rad/s2: en zo snel komt dat draaien op gang
const BOARD_R := 3.0
const ZWEM_R := 4.5              # zwemmend mag je je eigen boot van iets verder pakken: hij drijft, en jij gaat langzaam
const BUK_V := 0.5              # zoveel langzamer loop je gebukt
const BUK_Z := 0.82             # m die je ogen zakken als je bukt
const LIJF_R := 0.25       # m, je lijf in het water: zover blijf je van een romp
const PIER_DECK := MaasgroepSite.JETTY_H

var main: Node = null
var enabled := false
var on_foot := false
var sailor: Sailor
var site: MaasgroepSite = null # kade + steigers van Maasgroep 18 (zelfde maten als de 3D en de botsing)
var jetty := {}                # plek op de steiger naast je ligplaats + richtingen (u = het water op, v = naar je boot)
var p := Vector3.ZERO          # position (feet)
var hdg := 0.0                 # compass heading the sailor faces (0 = north, + = clockwise)
var vy := 0.0
var speed := 0.0
var phase := 0.0
var swim := false
var air := false
var land_t := 0.0
var near := false               # sta je naast een vlet waar je in kunt stappen (zie instap)?
var wave_t := 0.0
var moor = null                # {x, z, hdg} while nobody is aboard
## De lijn van de neus naar een paal (NeusLijn), of null. De boot ligt dan niet stil zoals bij moor: hij zwaait in de wind.
var neuslijn = null:
	set(l):
		neuslijn = l
		if main != null:
			main.input_state["neuslijn"] = l
var paal_lijn: PaalLijn
var away := false              # in de RIB-tender: niet te voet en niet aan het roer van de vlet
var haven: VlootHaven = null   # de andere vletten van de vloot (instappen = van boot wisselen)
var thor: ThorMode = null       # sleepboot Thor: over het dek en door de kajuit lopen
## Schepen waar je op kunt lopen (Thor, Avontuur, ...): elk met dek_op, mag, schuif, draag, onthoud en aan_boord.
var schepen: Array = []
var vletten: VletDek = null      # op de afgemeerde vletten staan en lopen
var helling: HellingMode = null # botenhelling: aan het touw staat HellingMode je neer
var _draai := 0.0              # rad/s
var tempo := 1.0               # < 1 = rustiger lopen (KlusMode)
var buk := 0.0                  # 0 = rechtop, 1 = diep gebukt (Ctrl vasthouden)
var t := 0.0
var stappen := Stappen.new()
var houding := "stand"        # wat je poppetje doet; samen zeilen zien de anderen dat ook


func setup(m: Node, look: Dictionary, active: bool) -> void:
	main = m
	enabled = active
	sailor = Sailor.new(look)
	sailor.visible = false
	add_child(sailor)
	add_child(stappen)
	var wb = main.get("world_builder")
	site = wb.site if wb != null and wb.site != null else MaasgroepSite.new(main.lake)
	var pb: Dictionary = site.player_berth
	paal_lijn = PaalLijn.new()
	add_child(paal_lijn)
	paal_lijn.setup(main, site)
	jetty = {"end": site.to_world(12.0, float(pb["d"]) + 2.0), "u": site.u, "v": site.v}


# ---------------------------------------------------------------- the world under your feet
func on_pier(x: float, z: float) -> bool:
	return site.on_jetty(x, z)


## height of the ground mesh (same grid as WorldBuilder._build_terrain / GrondMesh, bilinear) so the feet stand on what you see
func ground_mesh_h(x: float, z: float) -> float:
	return GrondMesh.loop_h(main.lake, x, z)


## what is under your feet: {h, water} (water = too deep to stand: swim)
func surface_at(x: float, z: float) -> Dictionary:
	var vh := vletten.dek_op(x, z, p.y, swim) if vletten != null else NAN
	return _aan_wal(x, z) if is_nan(vh) else {"h": vh, "water": false}


## zonder de vletten: hier kun je een boot vastmaken of uitstappen
func _aan_wal(x: float, z: float) -> Dictionary:
	var th := NAN
	for sc in schepen:
		th = sc.dek_op(x, z, p.y, swim)
		if not is_nan(th):
			break
	return wal_op(x, z) if is_nan(th) else {"h": th, "water": false}


## Het schip waar je nu op loopt (uit schepen), of null.
func aan_boord_schip() -> Object:
	for sc in schepen:
		if sc.aan_boord:
			return sc
	return null


## hetzelfde, maar alleen de vaste wal en de steigers (zonder het dek van de Thor)
func wal_op(x: float, z: float) -> Dictionary:
	var dh := site.deck_h(x, z)
	if not is_nan(dh):
		return {"h": dh, "water": false}
	if site.near_inlet(x, z, 0.0):
		var hh := MaasgroepSite.slip_h(site.to_local(x, z).y)   # de botenhelling: je loopt het water in
		return {"h": hh, "water": hh < -0.45}
	if site.voor_kade(x, z):
		return {"h": -1.4, "water": true}
	var w: float = main.lake.peil(x, z, main.env.sim_time)      # voorbij de sluis staat het water hoger
	var g := ground_mesh_h(x, z) - w
	if g < -0.05 and g > -0.45 and not _bij_strand(x, z):      # alleen bij een strandje kun je pootjebaden
		return {"h": g + w, "water": true}
	return {"h": maxf(g, -0.45) + w, "water": false} if g > -0.45 else {"h": g + w, "water": true}


## Is dit (uit surface_at of wal_op) een droge plek om op te stappen? p = waar de boot ligt.
func droog(s: Dictionary, bij: Vector3) -> bool:
	return not bool(s["water"]) and float(s["h"]) > 0.02 + main.lake.peil(bij.x, bij.z, main.env.sim_time)


func _bij_strand(x: float, z: float) -> bool:
	for i in 8:
		var q := Vector2(x, z) + Vector2.from_angle(TAU * i / 8.0) * 8.0
		if main.lake.lu_at(q.x, q.y) == 5:
			return true
	return false


## Rompen waar je in het water niet doorheen kunt: jouw vlet, alles wat afgemeerd ligt, de RIB en de varende AI-vletten.
## (De Thor en de Avontuur doen dat zelf: ThorMode.mag en AvontuurLopen.mag, via schepen.)
func _rompen(x: float, z: float) -> Array:
	var ph = main.phys
	var uit: Array = [MaasgroepSite.vlet_cap(ph.pos.x, ph.pos.z, ph.get_compass_heading(), ph.soort)]
	uit.append_array((ph.static_obstacles + (ph.obstacles if main.net != null else []) + site.havens.bij(x, z)).filter(func(o: Dictionary) -> bool: return o.has("boot")))
	if main.tender != null and main.tender.active:
		var rib: RibPhysics = main.tender.rib
		var f := Vector2(rib.forward().x, rib.forward().z) * 0.55
		var c := Vector2(rib.pos.x, rib.pos.z)
		uit.append({"a": c - f, "b": c + f, "r": 0.7})
	for ai: Dictionary in main.world_builder.ai_boats:
		var g: Node3D = ai["b"]["group"]
		if g.visible and absf(g.position.x - x) < 6.0 and absf(g.position.z - z) < 6.0:
			uit.append(MaasgroepSite.vlet_cap(g.position.x, g.position.z, PI * 0.5 - g.rotation.y))
	return uit


## Schuif (x, z) uit elke romp; ligt er een boot tegen je aan of vaart er een op je af, dan duwt hij je opzij.
func _uit_rompen(x: float, z: float) -> Vector2:
	var q := Vector2(x, z)
	var rompen := _rompen(x, z)
	for n in 4:
		var vrij := true
		for c: Dictionary in rompen:
			var op := Geometry2D.get_closest_point_to_segment(q, c["a"], c["b"])
			var weg := q - op
			var r := float(c["r"]) + LIJF_R
			if weg.length_squared() >= r * r - 1e-6:
				continue
			vrij = false
			var ri := weg.normalized() if weg.length() > 0.01 else ((c["b"] - c["a"]) as Vector2).orthogonal().normalized()
			q = op + ri * r
		if vrij:
			break
	return q


func _boat_dist() -> float:   # distance to the hull centreline of your boat
	var ph = main.phys
	var f: Vector3 = ph.get_forward_xz()
	var rel := Vector2(p.x - ph.pos.x, p.z - ph.pos.z)
	var tt := clampf(rel.dot(Vector2(f.x, f.z)), -2.3, 2.3)
	return rel.distance_to(Vector2(f.x, f.z) * tt)


# ---------------------------------------------------------------- start, board, leave
func start_on_jetty() -> void:
	if main.net != null:      # de server kiest een box en legt je boot erin; dan volgt op_steiger
		if not on_foot:
			_to_foot(Vector3(site.to_world(site.player_spawn.x, 21.0).x, PIER_DECK, site.to_world(site.player_spawn.x, 21.0).y), hdg)
		main.net.vraag_steiger()
		return
	var pb: Dictionary = haven.vrije_box() if haven != null else site.player_berth
	var dir: Vector2 = pb["dir"]
	var b := site.to_world(float(pb["a"]), float(pb["d"]))
	var wd := site.v * dir.x + site.u * dir.y
	var bh := atan2(wd.x, -wd.y)
	main.phys.reset_state(b.x, b.y, bh)
	main.phys.strijk_meteen()
	neuslijn = null
	moor = {"x": b.x, "z": b.y, "hdg": bh}
	op_steiger(VlootHaven.wal_bij(site, pb))


## Jij op de steiger, op plek w (wereld), je boot ligt ernaast.
func op_steiger(w: Vector2) -> void:
	main.input_state["main_hoist"] = 0.0   # afgemeerd liggen de zeilen gestreken
	main.input_state["jib_hoist"] = 0.0
	for sc in schepen:                     # anders trekt het schip waar je op liep je meteen weer aan boord
		sc.aan_boord = false
	var langs := -site.u   # gezicht langs de steiger naar de kade, de vloot links of rechts van je
	_to_foot(Vector3(w.x, PIER_DECK, w.y), atan2(langs.x, -langs.y))
	if main.hud != null and main.hud.has_method("flash_tip"):
		main.hud.flash_tip("Je staat op de steiger bij de vloot. Je kunt in elke vlet en schouw stappen: loop erheen (WASD, Shift = rennen, spatie = springen, Ctrl = bukken) en druk op Enter.")


func _to_foot(pos: Vector3, heading: float) -> void:
	on_foot = true
	p = pos
	hdg = heading
	vy = 0.0; speed = 0.0; air = false
	var s := surface_at(p.x, p.z)
	swim = bool(s["water"])
	p.y = main.lake.water_y(main.env, p.x, p.z, main.env.sim_time) - 0.3 if swim else float(s["h"])
	sailor.visible = true
	main.cam_dist = 5.5
	main.cam_yaw = atan2(cos(heading), sin(heading)) + PI   # camera behind the sailor


## De dichtstbijzijnde vlet waar je in kunt stappen: {"k": -1 = je eigen boot, anders de plek in haven.liggers, "naam",
## "pos", "romp": m tot de romp}, of leeg.
func instap() -> Dictionary:
	if aan_boord_schip() != null:
		return {}
	var ph = main.phys
	var af := _boat_dist() if absf(p.y - ph.pos.y) < (1.6 if ph.pos.x > Vaarroute.BRUG_OOST else 2.6) and not (helling != null and helling.droog) else INF
	var k := haven.naast(p) if haven != null and moor != null else -1
	var bereik := ZWEM_R if swim else BOARD_R
	if k >= 0 and af < bereik and not Vloot.mag_in(int(haven.liggers[k]["i"])):
		k = -1      # de vlet van een ander houdt je niet uit je eigen boot ernaast
	if k >= 0 and haven.afstand(k, p) < af:
		var l: Dictionary = haven.liggers[k]
		return {"k": k, "naam": Vloot.naam(int(l["i"])), "pos": (l["group"] as Node3D).position,
			"romp": _tot_romp(MaasgroepSite.vlet_cap(float(l["x"]), float(l["z"]), float(l["hdg"]), l["soort"]))}
	if af < bereik:
		return {"k": -1, "naam": Vloot.naam(haven.mijn) if haven != null else "boot", "pos": ph.pos,
			"romp": _tot_romp(MaasgroepSite.vlet_cap(ph.pos.x, ph.pos.z, ph.get_compass_heading(), ph.soort))}
	return {}


func _tot_romp(c: Dictionary) -> float:
	var q := Vector2(p.x, p.z)
	return maxf(0.0, Geometry2D.get_closest_point_to_segment(q, c["a"], c["b"]).distance_to(q) - float(c["r"]))


func toggle_board() -> void:
	if not enabled:
		return
	if not on_foot:
		_leave_boat()
		return
	if helling != null and helling.vast and (helling.droog or _boat_dist() > BOARD_R):
		main.hud.flash_tip("Je vlet staat op de kar. " + ("Laat hem eerst te water of zet hem in de loods." if helling.droog else "Haal hem daar eerst af, dan kun je een andere vlet nemen."), 4.0)
		return
	var s := instap()
	if s.is_empty() and main.get("net_spel") != null and main.net_spel.naast(p):
		main.hud.flash_tip(Vloot.VAN_ANDER, 4.0)
		return
	if s.is_empty() and moor == null and haven != null and haven.naast(p) >= 0:
		main.hud.flash_tip("Je eigen boot ligt nog los. Leg hem eerst vast (%s), dan kun je een andere nemen." % Toetsen.naam("losgooien"), 5.0)
		return
	if s.is_empty():
		main.hud.flash_tip("Loop eerst naar een vlet of schouw (Enter = instappen).")
		return
	if int(s["k"]) >= 0:
		if not Vloot.mag_in(int(haven.liggers[int(s["k"])]["i"])):
			main.hud.flash_tip(Vloot.VAN_ANDER, 4.0)
			return
		if main.get("phys4") != null and Vloot.soort(int(haven.liggers[int(s["k"])]["i"])) != main.phys.soort:
			main.hud.flash_tip("Met de 4-DOF-testfysica kun je alleen in een vlet stappen.", 4.0)
			return
		haven.wissel(int(s["k"]), moor)
	_board()


func _board() -> void:
	on_foot = false
	buk = 0.0
	sailor.visible = false
	main.input_state["sheet"] = 0.55
	main.input_state["jib_sheet"] = 0.5
	main.cam_dist = 12.0
	if moor != null:
		var naam: String = Vloot.naam(haven.mijn) if haven != null else "je boot"
		main.hud.flash_tip("Aan boord van de %s. 9 = losgooien, dan wrikken met W (A/D sturen). Hijs de zeilen met 7 (grootzeil) en 8 (fok)." % naam, 8.0)
	else:
		main.hud.flash_tip("Aan boord! Enter: uitstappen bij de steiger of de kant.")


## 9: losgooien (de lijnen los, je drijft vrij) of weer vastmaken als je stil naast een steiger of de kant ligt.
func losgooien() -> void:
	if not enabled:
		return
	var ph = main.phys
	if on_foot:
		if moor == null and _boat_dist() > BOARD_R + 1.0:
			main.hud.flash_tip("Je boot is afgedreven. Zwem erheen of haal hem op met de RIB. In het menu brengt Terug naar de steiger hem ook terug.", 6.0)
			return
		if moor != null:
			return
	elif neuslijn != null:
		paal_lijn.los()
		return
	elif moor != null:
		moor = null
		if _neus_aan_wal():
			main.hud.flash_tip("Los! Houd S ingedrukt: je duwt de boot achteruit de box uit. Bij de paal: %s = lijn om de paal." % PaalLijn.knop("losgooien"), 9.0)
			return
		var gestreken := float(main.input_state["main_hoist"]) < 0.5 and float(main.input_state["jib_hoist"]) < 0.5
		main.hud.flash_tip("Los! Wrik weg met W en stuur met A/D, S = achteruit of afduwen. Op open water: 7 = grootzeil hijsen, 8 = fok hijsen." if gestreken \
			else "Los! Je vaart vrij.", 7.0)
		return
	if paal_lijn.vast():
		return
	if Vector2(ph.u, ph.v).length() > 0.5:
		main.hud.flash_tip("Eerst bijna stil liggen om vast te maken.")
		return
	if naast_wal():
		neuslijn = null
		moor = {"x": ph.pos.x, "z": ph.pos.z, "hdg": ph.get_compass_heading()}
		main.hud.flash_tip("Vastgemaakt.")
		return
	main.hud.flash_tip("Hier kun je niet vastmaken: leg eerst aan bij een steiger, een paal of de kant.")


## Ligt je boot dicht genoeg bij een steiger of de kant om hem daar vast te maken?
func naast_wal() -> bool:
	var ph = main.phys
	for a in 16:
		var ang := float(a) / 16.0 * TAU
		for r: float in [1.4, 2.2, _reik()]:      # verste: met de spiegel of de neus naar de steiger, zoals in de boxen
			if droog(_aan_wal(ph.pos.x + cos(ang) * r, ph.pos.z + sin(ang) * r), ph.pos):
				return true
	return false


func _neus_aan_wal() -> bool:
	var ph = main.phys
	var q: Vector3 = ph.pos + ph.get_forward_xz() * _reik()
	return droog(_aan_wal(q.x, q.z), ph.pos)


## m van het midden van je boot tot waar je nog op de steiger kunt stappen
func _reik() -> float:
	return BootType.van(main.phys.soort)["reik"]


func _leave_boat() -> void:
	var ph = main.phys
	if Vector2(ph.u, ph.v).length() > 0.8:
		main.hud.flash_tip("Eerst bijna stil liggen: vier de schoten of draai in de wind.")
		return
	var best = null
	var bd := 1e9
	for a in 24:
		for r: float in [1.6, 2.4, _reik()]:
			var ang := float(a) / 24.0 * TAU
			var x: float = ph.pos.x + cos(ang) * r
			var z: float = ph.pos.z + sin(ang) * r
			var s := _aan_wal(x, z)
			if not droog(s, ph.pos):
				continue
			if r < bd:
				bd = r
				best = Vector2(x, z)
	if best == null:
		main.hud.flash_tip("Te ver van de steiger of de kant. Vaar tot ongeveer 2 m ervan en ga stil liggen.")
		return
	var bv: Vector2 = best
	_to_foot(Vector3(bv.x, 0.0, bv.y), atan2(bv.x - ph.pos.x, -(bv.y - ph.pos.z)))
	if moor != null:
		main.hud.flash_tip("Je staat aan wal. Je boot ligt vast.")
	elif neuslijn != null:
		main.hud.flash_tip("Je staat aan wal. Je boot hangt met een lijn aan de paal.")
	else:
		main.hud.flash_tip("Let op, je boot ligt nog los en kan wegdrijven! Leg hem vast met %s." % Toetsen.naam("losgooien"), 8.0)


func jump() -> void:
	if on_foot and not air and not swim:
		vy = 4.0
		air = true


## Zoveel lager zitten je ogen doordat je bukt (m).
func zak() -> float:
	return BUK_Z * smoothstep(0.0, 1.0, buk)


func focus_point() -> Vector3:
	return p + Vector3(0.0, 1.15 - 0.6 * zak(), 0.0)


func follow_yaw() -> float:
	return atan2(cos(hdg), sin(hdg))


# ---------------------------------------------------------------- every frame
## input for the unmanned boat: sheets let go, rudder straight
func unmanned_input(inp: Dictionary) -> void:
	inp["rudder"] = 0.0
	inp["player"] = 0.0
	inp["sheet"] = 1.0
	inp["jib_sheet"] = 1.0
	inp["wrik"] = 0.0
	inp["wrikstand"] = false
	roer_opzij(inp)


## Zolang de schouw vastligt, ligt zijn lange roer dwars achter de spiegel; anders steekt het onder de steiger.
func roer_opzij(inp: Dictionary) -> void:
	if moor != null and main.phys.soort == BootType.SCHOUW:
		inp["rudder"] = 1.0


func _hold_mooring(dt: float) -> void:
	if moor == null or main.net != null:      # samen zeilen: NetWereld.houd_vast, op dezelfde stappen als de server
		return
	var ph = main.phys
	var k := minf(1.0, dt * 1.5)
	ph.pos.x = lerpf(ph.pos.x, float(moor["x"]), k)
	ph.pos.z = lerpf(ph.pos.z, float(moor["z"]), k)
	ph.u *= 1.0 - k; ph.v *= 1.0 - k; ph.r *= 1.0 - k
	var want_yaw := PI * 0.5 - float(moor["hdg"])
	ph.yaw += atan2(sin(want_yaw - ph.yaw), cos(want_yaw - ph.yaw)) * k


func update(dt: float) -> void:
	if not enabled:
		return
	t += dt
	# a course (parkoers) takes over the boat: you are aboard, no mooring line
	var cm = main.get("course_mode")
	if cm != null and cm.has_method("is_active") and cm.is_active():
		if on_foot or moor != null or neuslijn != null:
			on_foot = false
			moor = null
			neuslijn = null
			sailor.visible = false
		return
	_hold_mooring(dt)
	paal_lijn.update(dt)
	var crew: Array = main.player_boat["parts"]["crew"]
	if crew.size() > 0:
		(crew[0]["node"] as Node3D).visible = not on_foot and not away   # you are the helmsman
	if away:   # je zit in de RIB-tender (scripts/gameplay/tender_mode.gd)
		near = false
		return
	if not on_foot:
		near = false
		return
	if helling != null and helling.bezig():   # aan het touw of achter de kar
		buk = 0.0
		near = false
		return
	for sc in schepen:
		sc.draag(self)
	if vletten != null:
		vletten.draag(self)
	# direction from the keys, relative to the camera (W = away from the camera)
	var mv := Vector2.ZERO
	if Toetsen.ingedrukt("loop_voor"): mv.y += 1.0
	if Toetsen.ingedrukt("loop_achter"): mv.y -= 1.0
	if Toetsen.ingedrukt("loop_rechts"): mv.x += 1.0
	if Toetsen.ingedrukt("loop_links"): mv.x -= 1.0
	mv += Vector2(Pad.links.x, -Pad.links.y)
	var bukt := (Toetsen.ingedrukt("bukken") or Pad.rem > 0.35) and not swim and not air
	buk = move_toward(buk, 1.0 if bukt else 0.0, dt * 5.0)
	var run := (Toetsen.ingedrukt("rennen") or Pad.rennen) and not bukt
	var cy: float = main.cam_yaw
	var fw := Vector2(-cos(cy), sin(cy))
	var rt := Vector2(-fw.y, fw.x)
	var dir := fw * mv.y + rt * mv.x
	var mag := minf(1.0, dir.length())
	if mag > 0.01:
		dir = dir.normalized()
	var vt := mag * (SWIM_V if swim else (RUN_V if run else WALK_V) * tempo * lerpf(1.0, BUK_V, buk))
	var af := 0.0      # hoever je nog moet draaien
	if mag > 0.05:
		var want := atan2(dir.x, -dir.y)
		af = atan2(sin(want - hdg), cos(want - hdg))
		vt *= lerpf(1.0, 0.12, smoothstep(0.3, 1.5, absf(af)))      # een scherpe bocht maak je bijna op de plaats, ook op een smal dek
	_draai = move_toward(_draai, clampf(af * 8.0, -DRAAI_V, DRAAI_V), dt * DRAAI_A)
	hdg += _draai * dt
	speed += (vt - speed) * minf(1.0, dt * (6.0 if vt > speed else 9.0))
	var nx := clampf(p.x + sin(hdg) * speed * dt, -5990.0 if main.lake.route != null and p.x < -1100.0 else -1150.0, 1150.0)
	var nz := clampf(p.z - cos(hdg) * speed * dt, -1150.0, 3290.0 if p.x < -1200.0 else 1150.0)
	if site.blocked(nx, nz):   # muren, hekken en gebouwen: langs de muur schuiven
		if not site.blocked(nx, p.z):
			nz = p.z
		elif not site.blocked(p.x, nz):
			nx = p.x
		else:
			nx = p.x; nz = p.z
		speed *= 0.85
	for sc in schepen:     # wanden, rompen en daken van de Thor en de Avontuur
		if not sc.mag(p, nx, nz, swim):
			var langs: Vector2 = sc.schuif(p, nx, nz, swim)
			nx = langs.x; nz = langs.y
			speed *= 0.85
	if vletten != null and not vletten.mag(p, nx, nz, swim):      # de mast en de romp van een vlet
		var om := vletten.schuif(p, nx, nz, swim)
		nx = om.x; nz = om.y
		speed *= 0.85
	if swim:      # om de boten heen (lopen op een dek regelt de boot zelf)
		var om := _uit_rompen(nx, nz)
		if not site.blocked(om.x, om.y):
			nx = om.x; nz = om.y
	var s := surface_at(nx, nz)
	if not (float(s["h"]) - p.y > 0.55 and not swim and not air):   # a step up > 0.55 m needs a jump (or swimming)
		p.x = nx; p.z = nz
	else:
		speed *= 0.3
	var here := surface_at(p.x, p.z)
	var wh: float = main.lake.water_y(main.env, p.x, p.z, main.env.sim_time)
	var was_air := air
	var was_swim := swim
	if air:
		vy -= 9.81 * dt
		p.y += vy * dt
		if not bool(here["water"]) and p.y <= float(here["h"]):
			p.y = float(here["h"]); air = false; vy = 0.0
		if bool(here["water"]) and p.y <= wh - 0.3:
			air = false; vy = 0.0
	elif bool(here["water"]):
		if not swim and p.y > wh + 0.2:
			air = true; vy = 0.0       # walked off the edge: fall in
		else:
			swim = true
			p.y = lerpf(p.y, wh - 0.3, minf(1.0, dt * 6.0))
	else:
		if p.y - float(here["h"]) > 0.35 and not swim:
			air = true; vy = 0.0       # stepped off a jetty onto lower ground
		else:
			swim = false
			p.y = lerpf(p.y, float(here["h"]), minf(1.0, dt * 14.0))
	if was_air and not air and not swim:
		land_t = 0.22
	land_t = maxf(0.0, land_t - dt)
	if swim and not was_swim and main.hud.has_method("flash_tip"):
		main.hud.flash_tip("Je zwemt. Zwem naar de kant, een steiger of je boot.")
	phase += dt * (2.6 if swim else TAU * (0.9 + speed * 0.42) / 2.0 * minf(1.0, speed / 0.3 + 0.2))
	sailor.global_position = p
	sailor.rotation = Vector3(0.0, PI / 2.0 - hdg, 0.0)
	var mode := "land" if land_t > 0.0 else ("jump" if air else ("swim" if swim else ("run" if speed > (WALK_V + RUN_V) * 0.5 else ("walk" if speed > 0.15 else "stand"))))
	if buk > 0.0 and mode in ["stand", "walk", "run"]:
		mode = "buk"
	houding = mode
	sailor.pose({"mode": mode, "phase": phase, "speed": speed, "t": t, "diep": smoothstep(0.0, 1.0, buk)})
	stappen.update(self)
	for sc in schepen:
		sc.onthoud(self)
	if vletten != null:
		vletten.onthoud(self)
	near = not instap().is_empty()
