extends Node3D
## Eigen vaart op de plas. Geen spelerinvoer, multiplayer, HUD of opgeslagen spelstatus.
const Daylight := preload("res://scripts/render/daylight.gd")
const STEP := 1.0 / 60.0
## De vaart in het menu: de vlet zeilt rechts in beeld naar links, op het menu af. De camera ligt laag aan lij, schuin voor
## de boeg, zodat je in de bolle kant van de zeilen kijkt. Links achter de boot staat de Erasmusbrug.
## De baan is zo gekozen dat de camera de hele weg tussen de bomen door vrij zicht op de brug heeft (gemeten). Een paar
## tientallen meters ernaast staat er een bosje voor. Nieuwe bomen of een andere baan: kijk de hele vaart na.
## koers en camera zijn kompasrichtingen (graden), camera is vanaf de boot gezien. wind is de hoek met de boeg (over
## stuurboord). draai schuift de boot naar rechts in beeld, zwaai is hoeveel graden de camera langzaam heen en weer gaat.
const VAART := {"koers": 73.0, "start": Vector3(-283, 0, -351), "lengte": 208.0, "zwaai": 1.0, "wind": 70.0,
	"camera": 43.0, "draai": 7.0, "beeldhoek": 27.0, "afstand": 19.0, "mik": 2.3, "oog": 1.1,
	"stand": {"sheet": 0.25, "jib_sheet": 0.28, "outhaul": 0.0, "piekeval": 0.35, "jib_lead": 0.2}}      # bolle zeilen
## Vaste vaart waarmee het menu de computer meet. Niet veranderen: Hardware.ZWAARTE is op dit beeld geijkt.
const MEETVAART := {"koers": 108.0, "start": Vector3(-175, 0, -75), "lengte": 394.0, "zwaai": 3.0, "wind": 54.0,
	"camera": 54.0, "draai": 0.0, "beeldhoek": 42.0, "afstand": 11.7, "mik": 2.74, "oog": 1.19,
	"stand": {"sheet": 0.16, "jib_sheet": 0.21, "outhaul": 0.5, "piekeval": 0.55, "jib_lead": 0.45}}
const WIND := 6.2      # m/s in het vaste menubeeld
var _vaart: Dictionary = VAART
var _keuzes := {}      # wat de speler op het scherm voor het uitvaren koos, leeg = het vaste menubeeld
var _tijd := 1
var env := EnvState.new()
var lake := LakeData.new()
var phys := BoatPhysics.new()
var water := WaterSystem.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var light: Daylight
var builder: BoatBuilder
var boat: Dictionary
var opacity := 0.0
var trim := {"sheet": 0.16, "jib_sheet": 0.21, "crew_count": 3, "auto_hike": true,
	"board": 1.0, "main_hoist": 1.0, "jib_hoist": 1.0, "jib_mode": "normal",
	"piekeval": 0.55, "outhaul": 0.5, "jib_lead": 0.45, "player": 0.0,
	"rudder": 0.0, "crew_trim_x": 0.0, "crew_hike_z": 0.0, "bailing": false,
	"touch_rudder": false, "touch_rudder_val": 0.0}


const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const Opwarmen := preload("res://scripts/ui/opwarmen.gd")


func bouw(laden: Laadscherm) -> void:
	GolfSporen.laad_vast()
	add_child(camera)
	add_child(sun)
	camera.far = 12000
	camera.current = true
	var scene := Environment.new()
	var sky := ShaderMaterial.new()
	sky.shader = load("res://shaders/sky.gdshader")
	scene.sky = Sky.new()
	scene.sky.sky_material = sky
	scene.sky.radiance_size = Sky.RADIANCE_SIZE_128
	scene.background_mode = Environment.BG_SKY
	scene.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	scene.ambient_light_sky_contribution = 0.86
	scene.tonemap_mode = Environment.TONE_MAPPER_AGX
	scene.tonemap_exposure = 0.92
	scene.fog_enabled = true
	# Houd het tegenlicht op het water en laat de skyline door de luchtlaag heen zichtbaar.
	scene.fog_density = 0.00012 * float(Grafisch.wil("nevel"))      # standaard geen nevel, net als in het spel
	scene.fog_light_energy = 0.46
	scene.fog_sun_scatter = 0.012
	scene.adjustment_enabled = true
	scene.adjustment_saturation = 1.16
	scene.adjustment_contrast = 1.045
	scene.fog_sky_affect = 0.0
	get_viewport().world_3d.environment = scene
	sun.shadow_enabled = bool(Grafisch.wil("schaduwen"))
	sun.directional_shadow_max_distance = 40
	light = Daylight.new(scene, sun)
	light.golden_menu = true
	var dir := Daylight.light_direction(1)
	var model := ModelData.new()
	await Laadscherm.op_draad(func() -> void:
		model.load_from_file("res://data/lelievlet.json")
		builder = BoatBuilder.new(model, dir)
		phys.load_config("res://data/vlet_physics.json")
		phys.init_geometry(model))
	_naar_start()
	await laden.stap(2, 10, "Kralingse Plas inladen")
	await Laadscherm.op_draad(_laad_plas)
	await laden.stap(3, 10, "Water en golven voorbereiden")
	var hull := HullInterior.new()
	await Laadscherm.op_draad(func() -> void:
		water.setup(env, lake, dir, Color.WHITE)
		if hull.build(phys.hydro.vol):
			water.set_hull(hull))
	add_child(water)
	schedule_water(false)
	await laden.stap(4, 10, "Vlet optuigen")
	await Laadscherm.op_draad(func() -> void:
		BoatBuilder.vis_model()
		Laadscherm.rust()
		var opts := {"logo": true, "crew": true, "fsi": true, "helm_look": SailorStore.load_look()}
		opts.merge(Vloot.opties(Vloot.gekozen()), true)
		boat = builder.build_lelievlet(opts))
	await Opwarmen.hang(self, boat.group)
	await laden.stap(5, 10, "Oevers opbouwen")
	_shore = WorldBuilder.new()
	await Laadscherm.op_draad(func() -> void:
		await _shore.build_all(env, lake, builder, true, laden.stap.bind(6, 10, "Bomen en gebouwen plaatsen")))
	await Opwarmen.hang(self, _shore)


func _laad_plas() -> void:
	lake.load_from_file("res://data/plas.json")
	env.wind_base_from = _wind()
	env.wind_from = env.wind_base_from
	env.amp_scale_cb = lake.amp_scale
	env.shelter_cb = lake.shelter_at
	env.fetch_cb = lake.fetch_at
	env.golf_map_cb = lake.update_golfgroei
	env.golf_at_cb = lake.golf_at
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()


func _wind() -> float:
	return deg_to_rad(float(_vaart["koers"]) + float(_vaart["wind"]))


func _naar_start() -> void:
	var s: Vector3 = _vaart["start"]
	phys.reset_state(s.x, s.z, deg_to_rad(_vaart["koers"]))
	phys.u = 2.45
	camera.fov = _vaart["beeldhoek"]
	trim.merge(_vaart["stand"], true)


## Tijdens het meten van de computer altijd dezelfde vaart, los van hoe het menu eruitziet.
func meetvaart(ja: bool) -> void:
	toon_keuzes({})
	_vaart = MEETVAART if ja else VAART
	water.clear_wake()
	_naar_start()
	env.wind_base_from = _wind()
	env.wind_from = env.wind_base_from
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()
	water.sync_wave_uniforms()


## Laat zien wat de speler kiest voor het uitvaren: {"wind": m/s, "scouts": 2..4, "tijd": 0..3}. Leeg = het vaste menubeeld.
## De windrichting doet niet mee: het beeld is op één koers ingericht. Die geldt pas in het spel zelf.
## Geeft terug of er iets veranderd is.
func toon_keuzes(k: Dictionary) -> bool:
	if ligt or k == _keuzes:
		return false
	_keuzes = k.duplicate()
	trim["crew_count"] = int(k.get("scouts", 3))
	_tijd = int(k.get("tijd", 1))
	light.golden_menu = _tijd == 1
	var kracht := float(k.get("wind", WIND))
	if kracht != env.wind_speed:
		env.wind_speed = kracht
		env.rebuild_waves()
		water.sync_wave_uniforms()
	return true


# ------------------------------------------------------------------ Mijn Vlet: dezelfde boot, stil aan de steiger
const KIJK := {      # kijkpunt in de boot, richting (rad, 0 = van voren, + = stuurboord), hoogte en afstand
	"": [Vector3(0.0, 1.7, 0.0), -2.15, 0.10, 11.5],
	"naam": [Vector3(1.75, 0.50, -0.4), -0.95, 0.12, 3.6],
	"nummer": [Vector3(-0.7, 3.6, 0.0), -1.75, 0.02, 7.2],
	"beslag": [Vector3(-0.2, 1.45, 0.0), -1.8, 0.16, 3.1],
}
var ligt := false
var _klank: HavenKlank
var _haven_klaar := false
var _shore: WorldBuilder
var _plek := {}
var _wind_was := []
var _kijk := ["", Vector3.ZERO, 0.0, 0.0, 0.0]      # waar de camera nu is
var _doel := []
var _zelf := 0.0                                     # s sinds je zelf aan de camera draaide


## De boot aan de steiger van het clubhuis leggen (of weer laten varen).
func aan_steiger(ja: bool) -> void:
	if ja == ligt:
		return
	toon_keuzes({})
	ligt = ja
	_geluid()
	water.clear_wake()
	if not ja:
		env.wind_base_from = _wind_was[0]
		env.wind_speed = _wind_was[1]
		_naar_start()
	else:
		if not _haven_klaar:
			_haven_klaar = true
			_shore._build_marina()
			_shore.site_builder.details.zonder_lijnen()
		var b: Dictionary = _shore.site.vloot_berth(Vloot.gekozen())
		_plek = VlootHaven.plek_box(_shore.site, b)
		camera.fov = 42
		_wind_was = [env.wind_base_from, env.wind_speed]
		env.wind_base_from = float(_plek["hdg"]) + 0.10      # kop in de wind: de zeilen killen zachtjes
		env.wind_speed = 2.6
		phys.reset_state(_plek["x"], _plek["z"], _plek["hdg"])
		kijk_naar("", true)
	env.wind_from = env.wind_base_from
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()
	water.sync_wave_uniforms()
	for c: Dictionary in boat.parts.get("crew", []):
		(c["node"] as Node3D).visible = not ja
	if ja:
		toon_schade()


## Zacht kabbelen, wind en vogels, zolang je aan de steiger kijkt.
func _geluid() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not ligt and _klank != null:
		_klank.queue_free()
		_klank = null
	elif ligt and _klank == null:
		_klank = HavenKlank.new()
		add_child(_klank)


func toon_schade() -> void:
	var v := SpelerProfiel.vlet()
	if not v.is_empty():
		SchadeVel.zet(boat.group, v)
		SchadeVel.vuil(boat.group, v["vuil"])


func restyle(o: Dictionary) -> void:
	builder.restyle(boat, o)


func kijk_naar(wat: String, meteen := false) -> void:
	_doel = KIJK.get(wat, KIJK[""]).duplicate()
	_zelf = 0.0
	if meteen:
		_kijk = [wat] + _doel


func draai(d: Vector2) -> void:
	_doel[1] = float(_doel[1]) - d.x
	_doel[2] = clampf(float(_doel[2]) + d.y, -0.03, 1.2)
	_zelf = 1.0


func zoom(f: float) -> void:
	_doel[3] = clampf(float(_doel[3]) * f, 2.4, 16.0)
	_zelf = 1.0


func _lig(dt: float) -> void:
	var los := trim.duplicate()
	los["sheet"] = 0.32
	los["jib_sheet"] = 0.42
	los["crew_count"] = 0
	for i in roundi(dt / STEP):
		phys.step(los, env, lake, STEP)
		env.sim_time += STEP
		phys.pos.x = lerpf(phys.pos.x, _plek["x"], 0.05)      # de landvasten
		phys.pos.z = lerpf(phys.pos.z, _plek["z"], 0.05)
		phys.yaw = lerp_angle(phys.yaw, PI * 0.5 - float(_plek["hdg"]), 0.05)
		phys.u *= 0.96; phys.v *= 0.96; phys.r *= 0.96
	var t := env.sim_time
	opacity = 1.0
	boat.group.transform = phys.get_boat_transform()
	light.update(dt, env, water, 1)
	builder.set_sun_direction(light.direction)
	builder.pose_boat_fsi(boat.parts, phys, t, false, false)
	for c: Dictionary in boat.parts.get("crew", []):
		(c["node"] as Node3D).visible = false
	sun.look_at_from_position(phys.pos + light.direction * 40, phys.pos, Vector3.UP)
	if _zelf == 0.0:      # rustig heen en weer om de boot
		_doel[1] = float(_doel[1]) + dt * 0.022 * cos(t * 0.13)
	var k := 1.0 - exp(-dt * (2.0 if _zelf == 0.0 else 9.0))
	_kijk[1] = (_kijk[1] as Vector3).lerp(_doel[0], k)
	for i in [2, 3, 4]:
		_kijk[i] = lerpf(_kijk[i], _doel[i - 1], k)
	var basis_b := Basis(Vector3.UP, PI * 0.5 - float(_plek["hdg"]))
	var target: Vector3 = Vector3(phys.pos.x, 0.0, phys.pos.z) + basis_b * (_kijk[1] as Vector3)
	var a := float(_kijk[2])
	var h := float(_kijk[3])
	var ver: float = float(_kijk[4]) * maxf(1.0, 1.05 / get_viewport().get_visible_rect().size.aspect())
	var eye := target + basis_b * Vector3(cos(a) * cos(h), sin(h), sin(a) * cos(h)) * ver
	eye.y = maxf(eye.y, 0.45)
	camera.look_at_from_position(eye, target, Vector3.UP)
	var bow := phys.get_forward_xz()
	water.update_water(eye, phys.pos, Vector2(bow.x, bow.z), 0.0, 0.0, 0.0, dt, camera)


func schedule_water(draw: bool) -> void:
	var mode := SubViewport.UPDATE_ONCE if draw else SubViewport.UPDATE_DISABLED
	for vp in water.boat_waves.get_children():
		if vp is SubViewport:
			vp.render_target_update_mode = mode
	water.refl_vp.render_target_update_mode = mode if Grafisch.wil("waterspiegel") else SubViewport.UPDATE_DISABLED


func advance(dt: float) -> void:
	if ligt:
		_lig(dt)
		return
	var koers := deg_to_rad(_vaart["koers"])
	var start: Vector3 = _vaart["start"]
	var lengte: float = _vaart["lengte"]
	# De schipper houdt koers. De bestaande solver verzorgt zeildruk, helling en beweging.
	for i in roundi(dt / STEP):
		phys.yaw = PI * 0.5 - koers
		phys.r = 0.0
		phys.step(trim, env, lake, STEP)
		env.sim_time += STEP
	var ver := (phys.pos - start).dot(phys.get_forward_xz())
	if ver >= lengte or lake.land_sdf(phys.pos.x, phys.pos.z) > -25.0:
		phys.pos.x = start.x
		phys.pos.z = start.z
		ver = 0.0
		water.clear_wake()
	var t := env.sim_time
	opacity = smoothstep(0.0, 2.5, lengte - ver)
	if t > 2.0:
		opacity *= smoothstep(0.0, 2.5, ver)
	boat.group.transform = phys.get_boat_transform()
	light.update(dt, env, water, _tijd)
	builder.set_sun_direction(light.direction)
	builder.pose_boat_fsi(boat.parts, phys, t, false, false)
	sun.look_at_from_position(phys.pos + light.direction * 40, phys.pos, Vector3.UP)
	# De camera vaart aan lij mee, schuin voor de boeg. De boeg wijst naar schermlinks.
	var a := deg_to_rad(float(_vaart["camera"]) + float(_vaart["zwaai"]) * sin(t * 0.115))
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var distance := (float(_vaart["afstand"]) + 0.45 * cos(t * 0.17)) * maxf(1.0, 0.94 / aspect)
	var target := Vector3(phys.pos.x, _vaart["mik"], phys.pos.z)
	var eye := target + Vector3(sin(a)*distance, float(_vaart["oog"]) - float(_vaart["mik"]) + 0.24*sin(t*0.3), -cos(a)*distance)
	camera.look_at_from_position(eye, target + phys.get_forward_xz()*0.32, Vector3.UP)
	camera.rotate_y(deg_to_rad(_vaart["draai"]))
	var bow := phys.get_forward_xz()
	water.update_water(eye, phys.pos, Vector2(bow.x, bow.z), phys.u, phys.vy, absf(phys.p_roll)+absf(phys.q_pitch), dt, camera)
	var bw := water.boat_waves
	if bw.on:
		var xf := phys.get_boat_transform()
		var vel := phys.get_world_velocity()
		var sources := [{"id":"self", "press":bw.player_sources(xf,phys.hydro,dt),
			"vel":Vector2(vel.x,vel.z), "pose":Vector3(phys.pos.x,phys.pos.z,atan2(bow.z,bow.x))}]
		water.update_boat_waves(t, Vector2(phys.pos.x,phys.pos.z), sources)
