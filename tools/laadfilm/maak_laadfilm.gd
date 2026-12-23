extends SceneTree
## Rendert de dronevlucht van het laadscherm (assets/laadfilm.ogv) als losse beelden. Uitleg: tools/laadfilm/LEESMIJ.md
## godot --path . --fixed-fps 30 --resolution 1280x720 --script res://tools/laadfilm/maak_laadfilm.gd -- --kwaliteit=hoog --uit=/tmp/film
## Proefbeelden: --beelden=0,300,600    Een stuk van de film: --van=0 --tot=299    Sneller, minder glad: --schaal=1

const FPS := 30.0
const DUUR := 31.0      # s; de laatste seconde vloeit bij het coderen over in het begin
const LUS := 30.0       # s; de camera is na deze tijd precies rond
const STAD := Vector3(-2350.0, 60.0, 2800.0)      # de torens rond de Zalmhaven en de Kop van Zuid
const BOTEN := [[Vector2(103, -175), Vector2(-130, -220)], [Vector2(60, -57), Vector2(-70, -147)],
	[Vector2(-20, -17), Vector2(-150, -107)], [Vector2(-222, -74), Vector2(0, -134)]]      # begin en eerste boei

var _main: Node
var _uit := "user://laadfilm"
var _beelden: Array[int] = []
var _van := 0
var _tot := int(DUUR * FPS) - 1
var _schaal := 1.5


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


## Plek en kijkrichting op tijd t. Alles is een som van hele perioden, dus begin en eind sluiten aan.
static func camera_op(t: float) -> Transform3D:
	var a := TAU * t / LUS
	var oog := Vector3(110.0 + 95.0 * sin(a), 44.0 - 27.0 * cos(a), -215.0 - 85.0 * cos(a))
	var naar := STAD - oog
	var koers := atan2(naar.x, naar.z) + deg_to_rad(15.0) * sin(a + 0.5)
	var helling := deg_to_rad(-4.2 + 2.6 * cos(a))
	var kijk := Vector3(sin(koers) * cos(helling), sin(helling), cos(koers) * cos(helling))
	var xf := Transform3D(Basis.IDENTITY, oog).looking_at(oog + kijk, Vector3.UP)
	return xf.rotated_local(Vector3.FORWARD, deg_to_rad(1.6) * cos(a + 0.5))      # iets overhellen in de bocht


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
	_main.camera.fov = 34.0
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


## Vier vletten van de vloot op plekken waar de drone langskomt, en alvast een kwartminuut varen.
func _zet_boten() -> void:
	Rekendraad.gebruik = false      # elke keer precies dezelfde film
	var wb: WorldBuilder = _main.world_builder
	for i in BOTEN.size():
		var route: Array[Vector2] = [BOTEN[i][0], BOTEN[i][1]]
		wb.ai_boats[i]["sk"].setup(route, 0, _main.env)
	for i in 450:
		_vaar(1.0 / FPS)
	for b in wb.ai_boats:
		print("boot ", b["sk"].phys.pos)


func _vaar(dt: float) -> void:
	_main.env.sim_time += dt
	_main.world_builder.update_world(_main.env.sim_time, dt)
	_main._update_boat_waves(dt, _main.phys.pos, false, null)


func _licht(dt: float) -> void:
	_main.daylight.sky_tick = 1.0
	_main.daylight.update(dt, _main.env, _main.water_sys, 1)


## Zet camera, licht, water en boten op filmtijd t.
func _stap(t: float) -> void:
	var dt := 1.0 / FPS
	var cam: Camera3D = _main.camera
	cam.global_transform = camera_op(t)
	_vaar(dt)
	_licht(dt)
	_main.boat_builder.set_sun_direction(_main.daylight.direction)
	_main.sun.look_at_from_position(_main.daylight.direction * 40.0, Vector3.ZERO, Vector3.UP)
	_main.water_sys.update_water(cam.position, _main.phys.pos, Vector2(1, 0), 0.0, 0.0, 0.0, dt, cam)
