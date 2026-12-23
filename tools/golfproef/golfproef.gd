extends Node3D
## Testwereld: alleen water en de RIB, om de nieuwe golven te bekijken naast die van het spel. Los van het spel zelf.
## Starten: godot --path . res://tools/golfproef/golfproef.tscn
## Zonder speler (beelden, controle): zie proefvaart.gd.

const Daylight := preload("res://scripts/render/daylight.gd")
const GolfNieuw := preload("golf_nieuw.gd")
const Meer := preload("meer.gd")
const Kielzog := preload("kielzog.gd")
const Spetters := preload("spetters.gd")
const STAP := 1.0 / 60.0
const WATERS := [["Kralingse Plas", 1000.0, 2.6], ["IJsselmeer", 20000.0, 4.0]]      # naam, strijklengte, diepte (m)
enum Zog { NIEUW, SPEL, UIT }

var env := GolfNieuw.new()
var lake := Meer.new()
var water := WaterSystem.new()
var rib := RibPhysics.new()
var model := RibBuilder.new()
var node: Node3D
var driver := Sailor.new()
var feel := RibFeel.new()
var klank := MotorKlank.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var light: Daylight
var kielzog := Kielzog.new()
var spetters := Spetters.new()
var tekst := Label.new()
var hulp := Label.new()

var bft := 4
var waar := 0
var zog := Zog.NIEUW
var gas := 0.0
var stuur := 0.0
var trim := 0.4
var bediening := Callable()      # proefvaart: geeft [gas, stuur, trim] in plaats van de toetsen
var cam_mode := 0                # 0 achter de boot, 1 van boven
var cam_yaw := 0.0
var cam_pitch := 0.24
var cam_dist := 7.5
var _cam := Vector3.ZERO
var _stil := 9.0                 # s sinds de muis de camera draaide
var _rest := 0.0
var _rpm := 0.0
var _wit: Array[Vector4] = []     # wit spoor van de schroef, nieuwste eerst: x, z, leeftijd, sterkte
var _wit_t := 0.0
var _wit_k := 0.0


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("waterpeil", 0.0)
	var e := Environment.new()
	var lucht := ShaderMaterial.new()
	lucht.shader = load("res://shaders/sky.gdshader")
	e.sky = Sky.new()
	e.sky.sky_material = lucht
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.86
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.03
	e.tonemap_white = 6.5
	e.ssao_enabled = true
	e.glow_enabled = true
	e.glow_normalized = false
	e.glow_intensity = 0.21
	e.glow_strength = 0.82
	e.glow_bloom = 0.025
	e.glow_hdr_threshold = 1.15
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.adjustment_enabled = true
	e.adjustment_brightness = 0.98
	e.adjustment_contrast = 1.04
	e.adjustment_saturation = 1.06
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_bias = 0.06
	add_child(sun)
	light = Daylight.new(e, sun)
	camera.far = 12000.0
	camera.near = 0.1
	add_child(camera)
	camera.make_current()
	Grafisch.pas_toe(e, sun, get_viewport())
	camera.fov = Grafisch.wil("kijkhoek")

	lake.leeg()
	env.golf_map_cb = func(_u: float, _van: float) -> Vector2: return Vector2(env.hs_tp.y, env.hs_tp.y)
	env.golf_at_cb = func(_x: float, _z: float) -> Vector2: return env.hs_tp
	water.setup(env, lake, Daylight.light_direction(0), Color.WHITE)
	water.volg_zon(sun)
	add_child(water)
	water.boat_waves.tempo = 1.0 / 30.0
	add_child(kielzog)
	add_child(spetters)
	node = model.build()
	add_child(node)
	driver.word_mens()
	node.add_child(driver)
	add_child(klank)
	klank.setup("rib_laag", 900.0, "rib_hoog", 4500.0, 0.55)
	rib.reset_state(0.0, 0.0, deg_to_rad(20.0), 0.05)
	cam_yaw = _yaw() + PI
	_cam = rib.pos + Vector3.UP * 0.9
	zet_golven()
	_maak_tekst()


func _yaw() -> float:
	return atan2(-rib.basis.x.z, rib.basis.x.x)


## Golven opnieuw opbouwen na een andere wind, een ander water of een andere soort.
func zet_golven() -> void:
	env.wind_speed = GolfVeld.beaufort(bft)
	env.strijk = WATERS[waar][1]
	env.diepte = WATERS[waar][2]
	env.rebuild_waves()
	lake.zet_golven(env.hs_tp)
	water.sync_wave_uniforms()
	for m: ShaderMaterial in [water.mat_inner, water.mat_outer]:
		if env.nieuw:
			m.shader = load("res://tools/golfproef/water_nieuw.gdshader")
			env.zet_shader(m)
	water._pas_beeld_toe()
	zet_zog()


func zet_zog() -> void:
	kielzog.wis()
	_wit.clear()
	water.clear_wake()
	kielzog.render_target_update_mode = SubViewport.UPDATE_ALWAYS if zog == Zog.NIEUW else SubViewport.UPDATE_DISABLED
	for m: ShaderMaterial in [water.mat_inner, water.mat_outer]:
		m.set_shader_parameter("u_bw", kielzog.get_texture() if zog == Zog.NIEUW else water.boat_waves.texture())
		m.set_shader_parameter("u_bw_on", zog != Zog.UIT)


func _process(dt: float) -> void:
	if not bediening.is_valid():
		vooruit(minf(dt, 0.1))


## Alles een stuk verder: natuurkunde in vaste stappen, daarna het beeld.
func vooruit(dt: float) -> void:
	_rest += dt
	while _rest >= STAP - 1e-6:
		_rest -= STAP
		_stap()
	_beeld(dt)


func _stap() -> void:
	var g := 0.0
	var s := 0.0
	if bediening.is_valid():
		var b: Array = bediening.call()
		g = b[0]; s = b[1]; trim = b[2]
	else:
		g = float(Toetsen.ingedrukt("rib_gas")) - float(Toetsen.ingedrukt("rib_achteruit"))
		s = float(Toetsen.ingedrukt("rib_rechts")) - float(Toetsen.ingedrukt("rib_links"))
		g += maxf(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT), 0.0) - maxf(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), 0.0)
		var x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		s += x * absf(x) if absf(x) > 0.12 else 0.0
		trim += (float(Toetsen.ingedrukt("rib_trim_uit")) - float(Toetsen.ingedrukt("rib_trim_in"))) * STAP * 0.5
	g = clampf(g, -1.0, 1.0)
	s = clampf(s, -1.0, 1.0)
	trim = clampf(trim, 0.0, 1.0)
	gas = move_toward(gas, g, STAP * (1.6 if absf(g) > absf(gas) else 2.5))
	stuur = move_toward(stuur, s, STAP * (3.5 if s != 0.0 else 4.5))
	rib.throttle = gas
	rib.steer = stuur
	rib.trim = trim
	rib.step(env, lake, STAP)
	env.sim_time += STAP
	if rib.is_capsized() or rib.pos.y < -2.0:
		rechtop()


func rechtop() -> void:
	var p := rib.pos
	rib.reset_state(p.x, p.z, rib.get_compass_heading(), env.water_height(p.x, p.z, env.sim_time) + 0.05)
	gas = 0.0


func _beeld(dt: float) -> void:
	node.transform = rib.get_transform()
	_rpm = lerpf(_rpm, minf(900.0 + 4800.0 * absf(gas) + (1700.0 * rib.vent * absf(gas)), 6600.0), minf(1.0, dt * 6.0))
	model.pose(rib.uitslag(), lerpf(-0.05, 0.12, rib.trim), _rpm, dt)
	TenderMode.zet_bestuurder(driver, model, rib.steer, env.sim_time, 0.15 * clampf(rib.trim_angle * 6.0, -0.5, 1.0) - 0.3 * clampf(feel.accel / 7.0, -0.6, 1.0))
	_stil += dt
	if _stil > 1.2:
		cam_yaw += wrapf(_yaw() + PI - cam_yaw, -PI, PI) * minf(1.0, dt * 1.2)
	_cam += (rib.pos + Vector3.UP * 0.9 - _cam) * (1.0 - exp(-dt * maxf(6.0, rib.speed * 0.8)))
	if cam_mode == 1:
		camera.look_at_from_position(_cam + Vector3.UP * cam_dist * 5.0, _cam, Vector3.FORWARD)
	else:
		var oog := _cam + Vector3(cos(cam_yaw) * cos(cam_pitch), sin(cam_pitch), -sin(cam_yaw) * cos(cam_pitch)) * cam_dist
		oog.y = maxf(oog.y, env.water_height(oog.x, oog.z, env.sim_time) + 0.4)
		camera.look_at_from_position(oog, _cam, Vector3.UP)
	feel.update(dt, rib, camera, gas)
	klank.update(true, _rpm, 0.4 + 0.5 * absf(gas))
	light.update(dt, env, water, 0)
	sun.look_at_from_position(rib.pos + light.direction * 40.0, rib.pos, Vector3.UP)
	var v := Vector2(rib.vel.x, rib.vel.z)
	var r := v.normalized() if rib.speed > 0.15 else Vector2(rib.basis.x.x, rib.basis.x.z).normalized()
	water.update_water(camera.position, rib.pos, r, 0.0 if rib.airborne else rib.speed, rib.vel.y, Vector2(rib.omega.x, rib.omega.z).length(), dt, camera, rib)
	if env.nieuw:
		_wit_spoor(dt)
	var midden := Vector2(rib.pos.x, rib.pos.z)
	if zog == Zog.NIEUW:
		var dom := kielzog.werk_bij(env.sim_time, dt, midden, v, rib.airborne)
		for m: ShaderMaterial in [water.mat_inner, water.mat_outer]:
			m.set_shader_parameter("u_bw_dom", dom)
	elif zog == Zog.SPEL:
		water.update_boat_waves(env.sim_time, midden, [{"id": "self", "press": rib.golfbronnen(), "vel": v, "rib": true, "soort": "rib",
			"pose": Vector3(midden.x, midden.y, atan2(rib.basis.x.z, rib.basis.x.x))}])
	if env.nieuw:
		spetters.werk_bij(dt, rib, env)
	spetters.visible = env.nieuw
	_schrijf()


## Het witte spoor van de schroef: 32 punten met 0,19 s ertussen, zodat het in een bocht een vloeiende lijn is. De shader laat
## het vervagen voordat het laatste punt wegvalt, en een golf onder de schroef maakt geen gat.
func _wit_spoor(dt: float) -> void:
	var p := rib.get_transform() * rib.schroef()
	_wit_k = lerpf(_wit_k, sqrt(clampf(absf(rib.thrust) / rib.stuw_vol(), 0.0, 1.0)), 1.0 - exp(-dt / 0.25))
	for i in _wit.size():
		_wit[i].z += dt
	_wit_t += dt
	if _wit_t >= 0.19 or _wit.is_empty():
		_wit_t = fmod(_wit_t, 0.19)
		_wit.push_front(Vector4(p.x, p.z, 0.0, _wit_k))
		_wit.resize(mini(_wit.size(), 31))
	var u: Array[Vector4] = [Vector4(p.x, p.z, 0.0, _wit_k)]
	u.append_array(_wit)
	while u.size() < 32:
		u.append(Vector4(0.0, 0.0, 0.0, -1.0))
	for m: ShaderMaterial in [water.mat_inner, water.mat_outer]:
		m.set_shader_parameter("u_wake", u)


# ---------------------------------------------------------------- bediening en tekst
func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		cam_yaw -= ev.relative.x * 0.005
		cam_pitch = clampf(cam_pitch + ev.relative.y * 0.004, 0.02, 1.4)
		_stil = 0.0
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		cam_dist = clampf(cam_dist * (0.9 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 3.0, 40.0)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				bft = ev.keycode - KEY_0
				zet_golven()
			KEY_G:
				env.nieuw = not env.nieuw
				zet_golven()
			KEY_K:
				zog = (zog + 1) % 3 as Zog
				zet_zog()
			KEY_L:
				waar = (waar + 1) % WATERS.size()
				zet_golven()
			KEY_C:
				cam_mode = 1 - cam_mode
			KEY_R:
				rechtop()
			KEY_H:
				hulp.visible = not hulp.visible
			KEY_B:      # beeldkwaliteit
				Grafisch.zet((Grafisch.niveau() + 1) % Grafisch.NAMEN.size())
			KEY_F11:
				var vol := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if vol else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_ESCAPE:
				get_tree().quit()


func _maak_tekst() -> void:
	var laag := CanvasLayer.new()
	add_child(laag)
	for l: Label in [tekst, hulp]:
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		laag.add_child(l)
	tekst.position = Vector2(18, 14)
	hulp.text = "G  golven: nieuw of zoals in het spel\nK  golf van de boot: nieuw, zoals in het spel of uit\n1 tot 8  windkracht\nL  Kralingse Plas of IJsselmeer\n\nW S  gas en achteruit     A D  sturen     Q E  motor trimmen\nMuis slepen  rondkijken     Wiel  dichterbij     C  van boven\nB  beeldkwaliteit     F11  volledig scherm     R  rechtop\nH  deze uitleg weg     Esc  stoppen"
	hulp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hulp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hulp.position += Vector2(18, -14)


func _schrijf() -> void:
	tekst.text = "Golven: %s\nGolf van de boot: %s\n%s, windkracht %d: golven tot ongeveer %d cm\n%d km/u     %d fps     beeld: %s" % [
		"NIEUW" if env.nieuw else "zoals in het spel", ["NIEUW", "zoals in het spel", "uit"][zog],
		WATERS[waar][0], bft, roundi(env.hs_tp.x * 100.0), roundi(rib.speed * 3.6), Engine.get_frames_per_second(), Grafisch.naam()]
