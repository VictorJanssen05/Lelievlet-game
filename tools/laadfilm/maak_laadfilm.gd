extends SceneTree
## Rendert de dronevlucht van het laadscherm (assets/laadfilm.ogv) als losse beelden. Uitleg: tools/laadfilm/LEESMIJ.md
## godot --path . --fixed-fps 30 --resolution 1280x720 --script res://tools/laadfilm/maak_laadfilm.gd -- --kwaliteit=hoog --uit=/tmp/film
## Proefbeelden: --beelden=0,300,600    Een stuk van de film: --van=0 --tot=299    Sneller, minder glad: --schaal=1

const FPS := 30.0
const DUUR := 31.0      # s; de laatste seconde vloeit bij het coderen over in het begin
const STIJGEN := 29.0   # s; zo lang doet de drone over de hele klim

# De drone kijkt de hele vlucht dezelfde kant op (kompas, graden): links de skyline met de zon, rechts Maasgroep 18.
const KIJK := 240.0
const LAAG := Vector2(13.0, 1.7)       # begin: m achter de vlet, m boven het water (giekhoogte)
const HOOG := Vector2(72.0, 24.0)      # eind
const VLET_IN_BEELD := 9.9             # graden onder het midden: de vlet blijft net boven de laadbalk
const RUIMTE := 0.10                   # de vlet vaart naar rechts, dus houden we rechts wat meer ruimte

const HELD := Vector2(-40.0, -70.0)     # de eerste vlet, midden op de plas
const HELD_KOERS := 315.0              # halve wind: de wind komt uit 225
# De rest van de vloot, gezien vanaf de eerste vlet: [m verder weg, m naar rechts, koers]. AI-vletten en daarna de schouwen.
const VLETTEN := [[58.0, -58.0, 315.0], [27.0, 78.0, 135.0], [112.0, -50.0, 318.0]]
const SCHOUWEN := [[46.0, 34.0, 314.0], [68.0, -20.0, 316.0], [98.0, 14.0, 316.0]]
const THOR := [84.0, -84.0, 322.0]
const AVONTUUR := [104.0, 120.0, 142.0]
const RIB := [[14.0, -40.0], [16.0, 22.0], [36.0, 52.0], [58.0, 14.0], [44.0, -36.0]]      # hier scheurt hij langs
const INLOOP := 12.0                   # s varen voordat de film begint

var _main: Node
var _uit := "user://laadfilm"
var _beelden: Array[int] = []
var _van := 0
var _tot := int(DUUR * FPS) - 1
var _schaal := 1.5
var _held: AISkipper
var _schouwen: Array = []      # zelfde vorm als WorldBuilder.ai_boats
var _schouw_bouwer: BoatBuilder
var _volg := Vector2.ZERO      # de plek van de vlet, zonder het schommelen: daar hangt de drone aan
var _vaart := Vector2.ZERO
var _boei := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var w := a.get_slice("=", 1)
		if a.begins_with("--uit="):
			_uit = w
		elif a.begins_with("--van="):
			_van = int(w)
		elif a.begins_with("--tot="):
			_tot = int(w)
		elif a.begins_with("--schaal="):
			_schaal = float(w)
		elif a.begins_with("--beelden="):
			for b in w.split(","):
				_beelden.append(int(b))
	if _beelden.is_empty():
		for i in range(_van, _tot + 1):
			_beelden.append(i)
	_go.call_deferred()


static func _kompas(graden: float) -> Vector2:
	var a := deg_to_rad(graden)
	return Vector2(sin(a), -cos(a))


## Een punt gezien vanaf de eerste vlet: m verder weg van de drone en m naar rechts.
static func _plek(verder: float, rechts: float) -> Vector2:
	return HELD + _kompas(KIJK) * verder + _kompas(KIJK + 90.0) * rechts


## De drone op tijd t: langzaam schuin omhoog en naar achteren, zonder draaien of hellen.
static func camera_op(t: float, vlet: Vector2) -> Transform3D:
	var f := clampf((t - 0.5) / STIJGEN, 0.0, 1.0)
	f = f * f * (3.0 - 2.0 * f)
	var d := LAAG.lerp(HOOG, f)
	var p := vlet - _kompas(KIJK) * d.x + _kompas(KIJK + 90.0) * d.x * RUIMTE
	var helling := deg_to_rad(VLET_IN_BEELD) - atan2(d.y - 0.3, d.x)
	return Transform3D(Basis.from_euler(Vector3(helling, -deg_to_rad(KIJK), 0.0)), Vector3(p.x, d.y, p.y))


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(_uit)
	seed(95)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	_main = current_scene
	while not _main.is_processing():
		await process_frame
	print("geladen na %d ms" % Time.get_ticks_msec())
	_main.set_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	Grafisch.zet_los("auto_schaal", false)
	root.scaling_3d_scale = _schaal      # groter renderen dan het beeld: rustiger golfjes in de verte
	var omg: Environment = _main.daylight.atmosphere
	omg.fog_enabled = false      # geen mist (Victor): de skyline ligt 4 km weg en moet scherp te zien zijn
	omg.volumetric_fog_enabled = false
	_main.camera.fov = 45.0
	_main.effects.hide()
	_main.player_boat["group"].hide()
	_zet_boten()
	var vorig := -1
	for nr in _beelden:
		var begin := Time.get_ticks_msec()
		while vorig < nr - 1:      # de boten varen ook door in beelden die we overslaan
			vorig += 1
			_vaar(1.0 / FPS)
			_licht(1.0 / FPS)
		vorig = nr
		_stap(nr / FPS)
		for i in 3 if nr == _beelden[0] else 1:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/f%04d.png" % [_uit, nr])
		print("beeld %d: %d ms" % [nr, Time.get_ticks_msec() - begin])
	quit()


func _zet_boten() -> void:
	Rekendraad.gebruik = false      # elke keer precies dezelfde film
	var wb: WorldBuilder = _main.world_builder
	_vervang(wb.ai_boats[0], _main.boat_builder, 3, {"crew_seed": 7})      # dicht bij de camera: het volledige model
	_held = wb.ai_boats[0]["sk"]
	_start(_held, HELD, HELD_KOERS)
	for i in VLETTEN.size():
		_start(wb.ai_boats[i + 1]["sk"], _plek(VLETTEN[i][0], VLETTEN[i][1]), VLETTEN[i][2])
	_schouw_bouwer = BootType.bouwer(BootType.SCHOUW, _main.sun_dir)
	for i in SCHOUWEN.size():
		var b := {"b": {}, "sk": AISkipper.new(), "vel": Vector2.ZERO, "st": (wb.ai_boats[1]["st"] as Dictionary).duplicate()}
		_vervang(b, _schouw_bouwer, 9 + i, {"crew_seed": 20 + i})
		_start(b["sk"], _plek(SCHOUWEN[i][0], SCHOUWEN[i][1]), SCHOUWEN[i][2])
		_schouwen.append(b)
	var thor: ThorMode = _main.thor
	var p := _plek(THOR[0], THOR[1])
	thor.ship.reset_state(p.x, p.y, PI * 0.5 - deg_to_rad(THOR[2]))
	thor.ship.running = true
	thor.ship.rpm = 1500.0      # anders slaat de motor meteen af
	thor.ship.lever = 0.6
	thor.moored = false
	thor.driver.visible = true
	var av: WachtschipMode = _main.wachtschip
	p = _plek(AVONTUUR[0], AVONTUUR[1])
	av.lijnen.zet_bits(0)
	av.ship.reset_state(p.x, p.y, PI * 0.5 - deg_to_rad(AVONTUUR[2]))
	av.ship.running = true
	av.ship.rpm = 1200.0
	av.ship.lever = 0.5
	av.moored = false
	var tender: TenderMode = _main.tender
	p = _plek(RIB[0][0], RIB[0][1])
	tender.rib.reset_state(p.x, p.y, deg_to_rad(KIJK + 90.0), 0.02)
	tender.rib.trim = 0.4
	tender.active = true
	tender.node.visible = true
	tender.driver.visible = true
	_volg = HELD
	_vaart = _kompas(HELD_KOERS) * 1.8
	for i in int(INLOOP * FPS):
		_vaar(1.0 / FPS)
	for b in wb.ai_boats + _schouwen:
		print("boot ", b["sk"].phys.pos, " vaart ", b["sk"].velocity().length())
	print("thor ", thor.ship.pos, thor.ship.speed, " avontuur ", av.ship.pos, av.ship.speed, " rib ", tender.rib.pos, tender.rib.speed)


## Zet een ander model onder een schipper.
func _vervang(b: Dictionary, bouwer: BoatBuilder, boot: int, extra: Dictionary) -> void:
	if b["b"].has("group"):
		(b["b"]["group"] as Node3D).queue_free()
	var opts := {"logo": true, "crew": true}
	opts.merge(Vloot.opties(boot))
	opts.merge(extra)
	b["b"] = bouwer.build_lelievlet(opts)
	_main.world_builder.add_child(b["b"]["group"])


func _start(sk: AISkipper, p: Vector2, koers: float) -> void:
	var route: Array[Vector2] = [p, p + _kompas(koers) * 400.0]
	sk.setup(route, 0, _main.env)


func _vaar(dt: float) -> void:
	var env: EnvState = _main.env
	var wb: WorldBuilder = _main.world_builder
	env.sim_time += dt
	wb.update_world(env.sim_time, dt)
	for b in _schouwen:
		var sk: AISkipper = b["sk"]
		sk.step(env, _main.lake, [], dt)
		b["vel"] = sk.velocity()
		sk.pose_state(b["st"], env)
		_schouw_bouwer.pose_boat(b["b"]["parts"], b["st"], env.sim_time, false)
		b["b"]["group"].transform = sk.transform()
	_vaar_motor(dt)
	# de drone volgt de gemiddelde koers en vaart, niet elke golf of windvlaag
	_vaart = _vaart.lerp(_held.velocity(), dt / 5.0)
	_volg += _vaart * dt + (_held.pos2() - _volg) * dt / 4.0
	var vletten := wb.ai_boats
	wb.ai_boats = vletten + _schouwen      # ook de schouwen maken golven
	_main._update_boat_waves(dt, _held.phys.pos, false, null)
	wb.ai_boats = vletten


## Thor en Avontuur houden hun koers, de RIB scheurt van boei naar boei tussen de zeilboten door.
func _vaar_motor(dt: float) -> void:
	var thor: ThorMode = _main.thor
	var av: WachtschipMode = _main.wachtschip
	for paar in [[thor, THOR[2]], [av, AVONTUUR[2]]]:
		var schip = paar[0].ship
		var fout := wrapf(deg_to_rad(paar[1]) - (PI * 0.5 - schip.yaw), -PI, PI)
		schip.rudder_cmd = clampf(1.5 * fout - 2.0 * schip.r, -1.0, 1.0)
	var tender: TenderMode = _main.tender
	var rib := tender.rib
	var p := Vector2(rib.pos.x, rib.pos.z)
	var doel := _boei_plek()
	if p.distance_to(doel) < 16.0:
		_boei = (_boei + 1) % RIB.size()
		doel = _boei_plek()
	var weg := doel - p
	var bocht := wrapf(atan2(weg.x, -weg.y) - rib.get_compass_heading(), -PI, PI)
	rib.steer = move_toward(rib.steer, clampf(1.1 * bocht, -0.7, 0.7), dt * 2.5)
	rib.throttle = move_toward(rib.throttle, 0.9 - 0.4 * absf(rib.steer), dt)
	for i in 2:
		thor.physics(dt * 0.5)
		av.physics(dt * 0.5)
		rib.step(_main.env, _main.lake, dt * 0.5)
	thor.update_visual(dt)
	thor._pose_driver()
	av.update_visual(dt)
	av._pose_driver()
	tender.node.transform = rib.get_transform()
	tender.model.pose(rib.steer * RibPhysics.STEER_MAX, lerpf(-0.05, 0.12, rib.trim), 4800.0, dt)
	TenderMode.zet_bestuurder(tender.driver, tender.model, rib.steer, _main.env.sim_time)


## De boeien van de RIB schuiven mee met de eerste vlet, zodat hij in beeld blijft.
func _boei_plek() -> Vector2:
	return _plek(RIB[_boei][0], RIB[_boei][1]) + _volg - HELD


func _licht(dt: float) -> void:
	_main.daylight.sky_tick = 1.0
	_main.daylight.update(dt, _main.env, _main.water_sys, 1)


## Zet camera, licht, water en boten op filmtijd t.
func _stap(t: float) -> void:
	var dt := 1.0 / FPS
	var cam: Camera3D = _main.camera
	_vaar(dt)
	cam.global_transform = camera_op(t, _volg)
	_licht(dt)
	_main.boat_builder.set_sun_direction(_main.daylight.direction)
	_main.sun.look_at_from_position(_main.daylight.direction * 40.0, Vector3.ZERO, Vector3.UP)
	_main.water_sys.update_water(cam.position, _held.phys.pos, Vector2(1, 0), 0.0, 0.0, 0.0, dt, cam)
