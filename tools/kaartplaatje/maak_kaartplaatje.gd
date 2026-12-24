extends SceneTree
## Maakt het plaatje van de zeilschoolkaart: het staat bij de keuze van de kaart en de server, en in het laadscherm. Een echt beeld
## uit het spel, met de Bootjes van de zeilschool, het bandenponton en de steiger. Opnieuw maken na elke grafische verandering:
## godot --path . --resolution 1920x1080 --script res://tools/kaartplaatje/maak_kaartplaatje.gd -- --kaart=harderhaven --kwaliteit=hoog
## Zonder videokaart duurt dat een paar minuten. Ander bestand: --uit=/tmp/proef.jpg

const WIND := 250.0                      # kompas (graden): halve wind voor boten die naar het zuidoosten varen
const OOG := Vector2(-424.0, -287.0)     # x, z van de camera, in de haven voor het bandenponton
const HOOG := 3.1
const KIJK := Vector2(-352.0, -398.0)    # naar de grote steiger van de zeilschool
## [boot uit Vloot.ZEILSCHOOL, m vooruit vanaf de camera, m naar rechts, koers]
const BOTEN := [[3, 18.0, -5.5, 340.0], [5, 50.0, 0.5, 340.0], [4, 62.0, 24.0, 160.0], [8, 82.0, -9.0, 340.0]]
const INLOOP := 5.0                      # s varen, zodat zeilen en hekgolven goed staan

var _main: Node
var _uit := "res://assets/kaarten/harderhaven.jpg"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uit="):
			_uit = a.substr(6)
	_go.call_deferred()


static func _kompas(graden: float) -> Vector2:
	return CourseLoader.compass_to_dir(deg_to_rad(graden))


func _go() -> void:
	seed(7)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	_main = current_scene
	while not _main.is_processing():
		await process_frame
	if _main.lake.kaart != Kaart.HARDERHAVEN:
		push_error("Start met --kaart=harderhaven")
		quit(1)
		return
	_main.set_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	Grafisch.zet_los("auto_schaal", false)
	root.scaling_3d_scale = 1.5
	_main.effects.hide()
	_main.player_boat["group"].hide()
	var env: EnvState = _main.env
	env.wind_base_from = deg_to_rad(WIND)
	env.wind_from = env.wind_base_from
	_main.phys.havens.zet_klok(env)
	Rekendraad.gebruik = false
	var wb: WorldBuilder = _main.world_builder
	var voor := (KIJK - OOG).normalized()
	for i in BOTEN.size():
		var b: Dictionary = wb.ai_boats[i]
		(b["b"]["group"] as Node3D).queue_free()
		b["b"] = _main.boat_builder.build_lelievlet({"logo": true, "crew": true, "low_detail": false, "crew_seed": 7 + i}.merged(Vloot.opties(BOTEN[i][0]), true))
		wb.add_child(b["b"]["group"])
		var p := OOG + voor * float(BOTEN[i][1]) + voor.orthogonal() * -float(BOTEN[i][2])
		var k := _kompas(BOTEN[i][3])
		var route: Array[Vector2] = [p - k * INLOOP * 1.5, p + k * 300.0]
		b["sk"].setup(route, 0, env)
	var cam: Camera3D = _main.camera
	cam.fov = 44.0
	var oog := Vector3(OOG.x, HOOG, OOG.y)
	cam.global_transform = Transform3D(Basis.IDENTITY, oog).looking_at(Vector3(KIJK.x, 4.5, KIJK.y))
	for i in int(INLOOP * 30.0):
		env.sim_time += 1.0 / 30.0
		_main.beeld_t = env.sim_time
		wb.update_world(env.sim_time, 1.0 / 30.0)
		_main._update_boat_waves(wb.ai_boats[0]["sk"].phys.pos, false, null)
	for i in 3:
		_main.daylight.sky_tick = 1.0
		_main.daylight.update(1.0 / 30.0, env, _main.water_sys, 0)
	_main.boat_builder.set_sun_direction(_main.daylight.direction)
	_main.sun.look_at_from_position(_main.daylight.direction * 40.0, Vector3.ZERO, Vector3.UP)
	for o: OeverGroen in wb.find_children("*", "OeverGroen", true, false):      # het riet meteen helemaal
		o.ververs(OOG)
		while o._taak >= 0:
			o._wacht_af()
			o._hang(o._bezig, o._uitkomst)
			o.ververs(OOG)
	for i in 4:
		_main.water_sys.update_water(oog, wb.ai_boats[0]["sk"].phys.pos, Vector2(1, 0), 0.0, 0.0, 0.0, 1.0 / 30.0, cam)
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_uit, 0.88)
	print("klaar: ", _uit)
	quit()
