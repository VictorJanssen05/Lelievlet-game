extends Node3D
## Main game scene controller for Lelievlet op de Kralingse Plas (Godot 4.8).
## Runs the full 3D VLM + FSI Cloth Sail Mesh + 3D Submerged Hull Hydrostatics physics engine
## with interactive 3D sail pressure heatmap (P), extra sail trims & crew weight controls (B/I/J/U/N/M/1-6).

const WIND_LEVELS: Array[float] = NetWereld.WINDKRACHT
const CAM_MODES: Array[String] = ["Volgen", "Vrij", "Aan boord", "Tactiekbord"]
const FIXED_DT := 1.0 / 60.0

var env: EnvState
var lake: LakeData
var model: ModelData
var phys: BoatPhysics
var _schoot_loop := SchootLoop.new()
## 4-DOF physics (scripts/physics4/), on with: godot --path . -- --phys4. BoatPhysics then only shapes the cloth sails.
var phys4: BoatPhysics4 = null
var boat_builder: BoatBuilder
var hull_in: HullInterior = null  # lake mask + shipped (bilge) water
var water_sys: WaterSystem
var world_builder: WorldBuilder
var effects: SprayAndStreaks
var audio_sys: SailingAudio
var hud: HudController
## Gekozen spelmodus uit het hoofdmenu (autoload GameState, WP-1.1); null als de scène los gestart wordt.
var game_state: Node = null
var mode_banner: ModeBanner = null
## Parkoertjes (WP-3.1, scripts/gameplay/course_mode.gd): Y = parkoerskeuze.
var course_mode: CourseMode
## Wedstrijd tegen computerboten en voorrang op het water; allebei null bij samen zeilen.
var wedstrijd: WedstrijdMode = null
var vaarregels: Vaarregels = null
## Een les of examen van de diplomalijn (scripts/academy/wsa/), alleen in GameState.Mode.WSA.
var wsa: WsaMode = null
var ponton: PontonOefening = null      # oefenen bij de pontons van de zeilschool, ook bij samen zeilen
## 3D-uitlegpijlen (WP-1.3, scripts/academy/explain_overlays.gd): X = aan/uit, F1–F6 = losse pijlen.
var explain: ExplainOverlays
var force_centres: ForceCentreOverlay
# On foot (Vrij rondzeilen): walk on the jetties and the shore, Enter = in/out of the boat (scripts/player/walker.gd)
var walker: Walker = null
var tender: TenderMode = null
var klein_spul: KleinSpul = null
var route_gids: RouteGids = null       # lage bruggen en sluizen naar de Coolhaven
var vast_hulp := VastHulp.new()  # tip als je klem ligt (scripts/gameplay/vast_hulp.gd)
var haven: VlootHaven = null      # alle vletten aan onze steiger (scripts/gameplay/vloot_haven.gd)
## De Avontuur varen (scripts/gameplay/wachtschip_mode.gd): Enter bij het wachtschip.
var wachtschip: WachtschipMode = null
## Sleepboot Thor (scripts/gameplay/thor_mode.gd): lopen aan boord en varen.
var thor: ThorMode = null
var baldur: BaldurMode = null       # motorboot Baldur (scripts/gameplay/baldur_mode.gd)
var motorboten: Array[BaldurMode] = []      # de Baldur en, op Harderhaven, de Whaly en de Animal (Bijboot.SOORTEN)
## De botenhelling: vlet op de kar varen en aan het touw de kant op trekken (scripts/gameplay/helling_mode.gd).
var helling: HellingMode = null
## Schade aan je vlet repareren in de verfhoek van de loods, in first person (scripts/gameplay/klus_mode.gd).
var klus: KlusMode = null
## Samen zeilen (WP-8.1, scripts/net/): verbinding en de boten van de anderen; null als je alleen speelt.
var net: NetClient = null
var net_spel: NetSpel = null

var camera: Camera3D
var sun: DirectionalLight3D
const Daylight := preload("res://scripts/render/daylight.gd")
var daylight: Daylight
var sun_dir: Vector3

var player_boat: Dictionary = {}
var wind_level: int = 2
var sim_t: float = 0.0
var acc: float = 0.0
var frame_idx: int = 0
var last_out: Dictionary = {"speed": 0.0, "apparent": 0.0, "gust": 1.0, "vx": 0.0}
var rekendraad: Rekendraad = null      # rekent onze vlet uit op een andere kern
var deining: BootDeining = null      # schommelen van afgemeerde boten
var golven := GolfSporen.new()         # golven van andere boten, voor de fysica (alleen varen)
var _golf_tik := 0
var _stappen_af := 0                   # hoeveel stappen daar af zijn
var stand := BeeldStand.new()          # boten vloeiend tekenen tussen de rekenstappen in
var alfa := 1.0                        # hoe ver dit beeld is tussen de vorige en de nieuwste stap
var _alfa_straks := 1.0                # idem voor het volgende beeld, als de stappen op een andere kern lopen
var beeld_t := 0.0                     # sim_t van wat er nu in beeld is
var _cam_doel := Vector3.ZERO          # waar de camera in het vorige beeld naartoe wilde
var heatmap_on: bool = false
var streamlines_on: bool = false

# Controls, sail trims, crew weight, bailing & course-keeping assist
var input_state: Dictionary = {
	"rudder": 0.0,
	"player": 0.0,
	"sheet": 0.45,
	"jib_sheet": 0.45,
	"jib_mode": "normal",
	"board": 1.0,
	"piekeval": 0.55,
	"main_hoist": 1.0,
	"wrik": 0.0,
	"wrikstand": false,
	"jib_hoist": 1.0,
	"rif": 0.0,             # rolrif: slagen van het grootzeil om de giek, 0 = heel grootzeil
	"stormfok": false,
	"outhaul": 0.50,
	"jib_lead": 0.45,
	"crew_trim_x": 0.0,
	"crew_hike_z": 0.0,
	"crew_count": 2,
	"auto_hike": true,
	"bailing": false,
	"touch_rudder": false,
	"touch_rudder_val": 0.0,
}

# Camera orbit state
var cam_yaw: float = 0.0
var cam_pitch: float = 0.22
var cam_dist: float = 12.0
var binnen_cam: BinnenCamera
var cam_idle: float = 0.0
var cam_mode: int = 0
var cam_tgt: Vector3 = Vector3.ZERO
var _dragging: bool = false

const VASTHOUDEN := 0.7     # s: reset-toets vasthouden, zodat je hem niet per ongeluk raakt
var paneel: Boordpaneel
var eigen: EigenVlet                  # alleen zonder KlusMode
var ontwikkel: OntwikkelPaneel
var _vast_t := 0.0


## Toetsen die bij de zeilboot horen (het vasthouden van A/D/W/S/Q/E, 1-6 en I/J/N/M staat in _boot_toetsen).
const ZEILTOETSEN := [KEY_F, KEY_7, KEY_8, KEY_9, KEY_Z, KEY_L, KEY_U, KEY_P, KEY_O, KEY_G, KEY_B, KEY_T, KEY_K, KEY_COMMA, KEY_PERIOD, KEY_SLASH]


const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const Opwarmen := preload("res://scripts/ui/opwarmen.gd")


func _ready() -> void:
	var laden: Laadscherm
	var na_grond := Callable()
	if Laadscherm.actief:
		set_process(false)
		set_process_unhandled_input(false)
		process_mode = Node.PROCESS_MODE_DISABLED      # niets beweegt tot alles er staat
		get_viewport().disable_3d = true               # en teken achter het laadscherm geen half gebouwde wereld
		GolfSporen.laad_vast()
		laden = Laadscherm.open(self)
		if get_node_or_null("/root/GameState") != null:
			game_state = get_node("/root/GameState")
			if game_state.mode == game_state.Mode.SAMEN:
				net = NetClient.huidig(get_tree())
		laden.zet_kaart(kaart_nu())
		na_grond = laden.stap.bind(3, 7, "Oevers en haven opbouwen")
		await laden.stap(0, 7, "Vaargebied laden")
	# 1. Core data, environment & 3D VLM+FSI+Hydro physics
	game_state = get_node_or_null("/root/GameState")
	if game_state != null and game_state.mode == game_state.Mode.SAMEN:
		net = NetClient.huidig(get_tree())
		Vloot.samen = net.mijn_id
		Vloot.passen = net.passen
	env = EnvState.new()
	await Laadscherm.op_draad(_laad_plas)

	if laden != null:
		await laden.stap(1, 7, "Schip en water voorbereiden")
	await Laadscherm.op_draad(_laad_fysica)
	if net == null and ("--phys4" in OS.get_cmdline_user_args() or "--phys4" in OS.get_cmdline_args()):
		phys4 = BoatPhysics4.new()
		print("Physics: 4-DOF (scripts/physics4/)")

	# 2. Maritime daylight, atmosphere and post-processing
	sun_dir = Daylight.light_direction(int(Grafisch.wil("tijdstip")))
	var fog_col := Color(0.82, 0.87, 0.91)
	var sun_col := Color(1.0, 0.86, 0.67)

	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("u_sun", sun_dir)

	var sky_res := Sky.new()
	sky_res.sky_material = sky_mat
	sky_res.radiance_size = Sky.RADIANCE_SIZE_256
	var world_env := WorldEnvironment.new()
	var env_res := Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky_res
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_sky_contribution = 0.86
	env_res.ambient_light_energy = 0.74
	env_res.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# AgX tonemapping: keeps the highlights of the glossy paint and varnish (clearcoat) from clipping
	env_res.tonemap_mode = Environment.TONE_MAPPER_AGX
	env_res.tonemap_exposure = 1.03
	env_res.tonemap_white = 6.5

	# Grounded cockpit & deck contact shadows (SSAO) + subtle sky/sun bounce (SSIL)
	env_res.ssao_enabled = true
	env_res.ssao_radius = 1.15
	env_res.ssao_intensity = 1.45
	env_res.ssao_power = 1.4
	env_res.ssao_detail = 0.6
	env_res.ssil_enabled = true
	env_res.ssil_radius = 4.0
	env_res.ssil_intensity = 0.50

	# Subtle cinematic Bloom / Glow
	env_res.glow_enabled = true
	env_res.glow_normalized = false
	env_res.glow_intensity = 0.21
	env_res.glow_strength = 0.82
	env_res.glow_bloom = 0.025
	env_res.glow_hdr_threshold = 1.15
	env_res.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Keep reds and greens in gamut
	env_res.adjustment_enabled = true
	env_res.adjustment_brightness = 0.98
	env_res.adjustment_contrast = 1.04
	env_res.adjustment_saturation = 1.06

	# Exponential distance haze (keep fog_sky_affect = 0 so our cloud layers remain visible)
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_light_color = fog_col
	env_res.fog_light_energy = 0.85
	# De skyline ligt 3 tot 6 km ver, precies onder de zon. Zonlicht in de nevel (sun_scatter) maakt haar onzichtbaar.
	# Nevel en mist staan standaard uit (beeld_lijst.gd); dit zijn de waarden als de speler ze aanzet.
	env_res.fog_sun_scatter = 0.0
	env_res.fog_density = 0.00016 if OmgevingData.klaar() else 0.0006
	env_res.fog_sky_affect = 0.0
	env_res.volumetric_fog_enabled = true
	env_res.volumetric_fog_density = 0.00025
	env_res.volumetric_fog_albedo = Color(0.86, 0.90, 0.95)
	env_res.volumetric_fog_emission = Color(0.035, 0.045, 0.055)
	env_res.volumetric_fog_emission_energy = 0.20
	env_res.volumetric_fog_anisotropy = 0.62
	env_res.volumetric_fog_length = 240.0
	env_res.volumetric_fog_sky_affect = 0.0

	world_env.environment = env_res
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.light_color = Color.html("#ffe9d0")
	sun.light_energy = 2.35
	sun.light_volumetric_fog_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = 0.075
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.50
	sun.shadow_blur = 1.12
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 0.82
	sun.look_at_from_position(sun_dir * 40.0, Vector3.ZERO, Vector3.UP)
	add_child(sun)
	daylight = Daylight.new(env_res, sun)
	Grafisch.pas_toe(env_res, sun, get_viewport())   # beeldkwaliteit uit het menu

	camera = Camera3D.new()
	camera.fov = Grafisch.wil("kijkhoek")
	camera.near = 0.1
	camera.far = 12000.0
	camera.current = true
	add_child(camera)

	# 3. Boat builder (player uses live FSI cloth sails + 3D pressure heatmap!), Water, World, Effects, Audio
	await Laadscherm.op_draad(func() -> void:
		boat_builder = BoatBuilder.new(model, sun_dir)
		water_sys = WaterSystem.new()
		water_sys.setup(env, lake, sun_dir, sun_col))
	water_sys.volg_zon(sun)
	add_child(water_sys)
	if laden != null:      # nog geen spiegeling tekenen van een half gebouwde wereld
		water_sys.refl_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

	if laden != null:
		await laden.stap(2, 7, "Landschap opbouwen")
	world_builder = WorldBuilder.new()
	await Laadscherm.op_draad(func() -> void:
		await world_builder.build_all(env, lake, boat_builder, false, na_grond))
	await Opwarmen.hang(self, world_builder)

	if laden != null:
		await laden.stap(4, 7, "Vlet optuigen")
	var boot_opts := {"logo": true, "crew": true, "low_detail": false, "fsi": true, "helm_look": SailorStore.load_look()}
	boot_opts.merge(Vloot.opties(Vloot.gekozen()), true)
	if net != null:
		boot_opts.merge(NetSpel.eigen_opties(net))
	hull_in = HullInterior.new()
	var binnen := [false]
	await Laadscherm.op_draad(func() -> void:
		player_boat = boat_builder.build_lelievlet(boot_opts)
		Laadscherm.rust()
		binnen[0] = hull_in.build(phys.hydro.vol)
		Laadscherm.rust()
		SchadeVel.lees_vast(player_boat["group"])
		# wat straks op de hoofddraad nodig is alvast uitrekenen; elk van deze onthoudt zijn uitkomst
		Laadscherm.rust()
		BootWissel.masker(BootType.SCHOUW)
		Laadscherm.rust()
		if net == null:
			CourseEditorMap.bereid_voor(lake)
			AvontuurVorm.haal())
	if binnen[0]:
		add_child(hull_in.make_bilge_node())
	else:
		hull_in = null
	water_sys.set_hull(hull_in)
	water_sys.set_schouw(BootWissel.masker(BootType.SCHOUW))
	water_sys.set_thor(ThorBuilder.masker())
	water_sys.set_bijboten(Bijboot.maskers())
	if laden != null:
		await laden.stap(5, 7, "Bemanning en bediening laden")
	player_boat["group"].name = "PlayerLelievlet"
	await Opwarmen.hang(self, player_boat["group"])
	_boot_spiegel(player_boat["group"])
	# Niet door de kade, de steigers of de afgemeerde boten van Maasgroep 18 heen zeilen
	phys.static_obstacles = world_builder.site.obstacles()
	phys.havens = world_builder.site.havens
	if lake.route != null:
		route_gids = RouteGids.new()
		route_gids.setup(self, phys, env, func(t: String) -> void: hud.flash_tip(t, 7.0))
		add_child(route_gids)

	effects = SprayAndStreaks.new()
	effects.setup(env)
	add_child(effects)

	audio_sys = SailingAudio.new()
	add_child(audio_sys)

	# 4. HUD & wiring
	hud = HudController.new()
	add_child(hud)
	await Laadscherm.adem()
	hud.build_ui(env, lake, phys, model)
	await Laadscherm.adem()
	hud.slider_rudder_changed.connect(func(val: float, active: bool):
		input_state["touch_rudder"] = active
		input_state["touch_rudder_val"] = val
	)
	hud.slider_sheet_changed.connect(func(val: float): input_state["sheet"] = clampf(val, 0.0, 1.0))
	hud.slider_jib_changed.connect(func(val: float): input_state["jib_sheet"] = clampf(val, 0.0, 1.0))
	paneel = Boordpaneel.new()      # Tab: wind, trim en uitleg voor deze tocht
	paneel.setup(self)
	add_child(paneel)
	await Laadscherm.adem()
	ontwikkel = OntwikkelPaneel.new()      # alleen te zien als de ontwikkelmodus aanstaat
	ontwikkel.setup(self)
	add_child(ontwikkel)
	WorldBuilder.kleine_dingen(world_builder)
	klein_spul = KleinSpul.new()
	add_child(klein_spul)
	klein_spul.erbij(world_builder)
	await Laadscherm.adem()
	if world_builder.site.heeft_loods:
		var inham := world_builder.site.to_world((Terrein.INHAM.z + Terrein.INHAM.w) * 0.5 + MaasgroepSite.SCHETS_A, (Terrein.INHAM.x + Terrein.INHAM.y) * 0.5)
		water_sys.kijk_naar_water(PackedVector2Array([inham]))
	while laden != null and not GolfSporen.laad_klaar():
		await get_tree().process_frame
	GolfSporen.laad()
	golven.voelers = {"self": GolfSporen.voeler_vlet(), "rib": GolfSporen.voeler_rib(), "thor": GolfSporen.voeler_thor(), "avontuur": GolfSporen.voeler_avontuur()}
	rekendraad = Rekendraad.new()
	add_child(rekendraad)
	world_builder.rekendraad = rekendraad
	if Vaargebied.nodig(lake):
		var rand := Vaargebied.new()
		add_child(rand)
		rand.setup(self)
	add_child(AutoSchaal.new())      # houdt het spel vlot op een langzame videokaart
	add_child(FpsTeller.new())       # linksonder, alleen in de ontwikkelmodus
	Grafisch.luister(_pas_golfsoort_toe)   # Soort golven: Echt of Woest
	audio_sys.start()

	if game_state != null:          # gekozen in het scherm vóór het uitvaren
		input_state["crew_count"] = game_state.scouts
		if net == null:
			await Laadscherm.op_draad(func() -> void: _set_wind_van(game_state.wind_van))
	_set_wind(game_state.wind_level if game_state != null else 2)
	if game_state != null and game_state.mode != game_state.Mode.VRIJ_VAREN and game_state.mode != game_state.Mode.PARKOERS and game_state.mode != game_state.Mode.WSA and net == null:
		mode_banner = ModeBanner.new()
		mode_banner.setup(game_state.mode_name(), game_state.selection_info)
		add_child(mode_banner)
	_reset_boat()
	walker = Walker.new()
	add_child(walker)
	var helm_look: Dictionary = (player_boat["parts"]["crew"][0]["node"] as Sailor).look if player_boat["parts"]["crew"].size() > 0 else {}
	walker.setup(self, helm_look, game_state == null or game_state.mode == game_state.Mode.VRIJ_VAREN or (net != null and net.soort != "race"))
	if world_builder.site != null:
		haven = VlootHaven.new()
		haven.name = "VlootHaven"
		if net == null:
			await Laadscherm.op_draad(func() -> void:
				await haven.setup(self, world_builder.site, boat_builder))
		await Opwarmen.hang(self, haven)
		if net != null:
			await haven.setup(self, world_builder.site, boat_builder)
		klein_spul.volg(haven)
		haven.zet_obstakels()
		walker.haven = haven
	if walker.enabled:
		walker.vletten = VletDek.new()
		walker.vletten.setup(self)
		walker.start_on_jetty()   # you start on the jetty, the boat moored alongside
		await Laadscherm.adem()
		tender = TenderMode.new()
		add_child(tender)
		tender.setup(self)
		await Laadscherm.adem("Schepen klaarleggen")
		wachtschip = WachtschipMode.new()
		add_child(wachtschip)
		if not wachtschip.setup(self):
			wachtschip.queue_free()
			wachtschip = null
		await Laadscherm.adem()
		thor = ThorMode.new()
		add_child(thor)
		if thor.setup(self):
			walker.thor = thor
			walker.schepen.append(thor)
		else:
			thor.queue_free()
			thor = null
		await Laadscherm.adem()
		for soort: String in Bijboot.SOORTEN:
			if not world_builder.site_builder.motorboten.has(soort):
				continue
			var mb := BaldurMode.new(soort)
			add_child(mb)
			if mb.setup(self):
				motorboten.append(mb)
				golven.voelers[soort] = GolfSporen.voeler_motorboot(mb.ship)
				if soort == Bijboot.BALDUR:
					baldur = mb
			else:
				mb.queue_free()
			await Laadscherm.adem()
		if phys4 == null and world_builder.site.heeft_loods:
			await Laadscherm.adem()
			helling = HellingMode.new()
			add_child(helling)
			helling.setup(self)
			walker.helling = helling
			klus = KlusMode.new()
			add_child(klus)
			await klus.setup(self)
		await Laadscherm.adem()
		hud.welkom()
	var in_les: bool = net == null and game_state != null and game_state.mode == game_state.Mode.WSA
	if klus == null and net == null and not in_les:      # parkoers en wedstrijd: dezelfde vlet, met zijn schade
		eigen = EigenVlet.new()
		add_child(eigen)
		eigen.setup(phys, player_boat["group"], func(t: String) -> void: hud.flash_tip(t, 7.0))

	# 5. Parkoertjes (WP-3.1): eigen input (Y), HUD en minikaart-laag
	if net != null:
		net_spel = NetSpel.new()
		add_child(net_spel)
		net_spel.setup(self, net)
	elif in_les:
		wsa = WsaMode.new()
		add_child(wsa)
		if not wsa.setup(self, game_state.selection):
			wsa.queue_free()
			wsa = null
	else:
		course_mode = CourseMode.new()
		add_child(course_mode)
		course_mode.setup(self)
		await Laadscherm.adem()
		vaarregels = Vaarregels.new()
		add_child(vaarregels)
		vaarregels.setup(self)
		if game_state != null and game_state.mode == game_state.Mode.RACE:
			wedstrijd = WedstrijdMode.new()
			add_child(wedstrijd)
			if not wedstrijd.setup(self, game_state.selection, game_state.tegenstanders, vaarregels):
				wedstrijd.queue_free()
				wedstrijd = null
				hud.flash_tip("Bij deze wind past de baan niet op de plas. Kies een andere windrichting.", 10.0)
	if game_state != null and game_state.mode == game_state.Mode.PARKOERS and game_state.selection != "":
		course_mode.start_course_by_id.call_deferred(game_state.selection)

	if wsa == null and phys.havens.pontons != null and (net == null or net.soort != "race"):
		ponton = PontonOefening.new()
		add_child(ponton)
		ponton.setup(self)
	await Laadscherm.adem()
	# Controller: nagemaakte toetsen + analoge sticks (scripts/input/)
	PadController.start(get_tree())
	phys.impact.connect(func(v: float, _soort: String, _waar: Vector2):
		Pad.tril(v * 0.4, v * 0.7, 0.25)
		audio_sys.botsing(v))

	# 6. Uitlegpijlen (WP-1.3): na de physics-stap in de boom, dus elke frame actueel
	explain = ExplainOverlays.new()
	add_child(explain)
	explain.setup(self)
	force_centres = ForceCentreOverlay.new()
	add_child(force_centres)
	if laden != null:
		await laden.stap(6, 7, "Eerste beeld opbouwen")
		_process(1.0 / 60.0)      # zet de camera en de boten op hun plek
		var vp := get_viewport()
		var schaal := vp.scaling_3d_scale
		vp.scaling_3d_scale = 0.25      # niemand ziet dit beeld, dus klein tekenen
		var spiegel := [false]
		await Opwarmen.teken_eerst(self, func() -> void:
			if vp.disable_3d:
				vp.disable_3d = false
			elif not spiegel[0]:      # de spiegeling pas een beeld later, dan is de eerste hap kleiner
				spiegel[0] = true
				water_sys._pas_beeld_toe())
		vp.scaling_3d_scale = schaal
		await laden.stap(7, 7, "Klaar")
		laden.sluit()
		process_mode = Node.PROCESS_MODE_INHERIT
		set_process(true)
		set_process_unhandled_input(true)
	if DisplayServer.get_name() != "headless":
		add_child(Waakhond.new(_waar_zijn_we))


## Voor de Waakhond: wat er in zijn verslag komt als het beeld stil blijft staan.
func _waar_zijn_we() -> String:
	var schip := schip_nu()
	var wat: String = "te voet" if walker != null and walker.on_foot else schip.naam if schip is BaldurMode else "Thor of Avontuur" if schip != null else "RIB" if tender != null and tender.driving else "vlet"
	var p := camera.global_position
	return "%s, x %.0f z %.0f, wind %d, %s, %.0f fps, %s" % [wat, p.x, p.z, wind_level,
		"samen zeilen" if net_spel != null else "alleen", Engine.get_frames_per_second(), Grafisch.NAMEN[Grafisch.niveau()]]


## Het vaargebied van dit potje: bij samen zeilen kiest wie het spel opende, lessen en wedstrijden zijn altijd op de plas.
func kaart_nu() -> String:
	if net != null:
		return net.kaart
	var los := Kaart.uit_startregel()
	if los != "":
		return los
	return game_state.kaart if game_state != null and game_state.mode == game_state.Mode.VRIJ_VAREN else Kaart.PLAS


func _laad_plas() -> void:
	lake = LakeData.new()
	lake.load_from_file(Kaart.bestand(kaart_nu()))
	model = ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()


func _laad_fysica() -> void:
	phys = BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)


func _reset_boat() -> void:
	input_state["touch_rudder"] = false
	input_state["player"] = 0.0
	if net_spel != null:
		if in_vlet():
			walker.moor = null
			walker.neuslijn = null
			input_state["main_hoist"] = 1.0
			input_state["jib_hoist"] = 1.0
		net.vraag_reset()   # de server kiest een vrije plek
		return
	if wsa != null:
		wsa.opnieuw()
		return
	if walker != null:
		walker.moor = null   # anders trekken de landvasten je meteen weer terug
		walker.neuslijn = null
	var st := lake.start_point
	var wf := env.wind_from
	var out_brg := atan2(-float(st["gx"]), float(st["gz"]))
	var best := wf + PI * 0.5
	var d1 := absf(sin((wf + PI * 0.5 - out_brg) * 0.5))
	var d2 := absf(sin((wf - PI * 0.5 - out_brg) * 0.5))
	if d2 < d1:
		best = wf - PI * 0.5
	phys.reset_state(float(st["x"]), float(st["z"]), best)
	if phys4 != null:
		phys4.reset_state(float(st["x"]), float(st["z"]), best)
	input_state["sheet"] = 0.45
	input_state["jib_sheet"] = 0.45
	input_state["main_hoist"] = 1.0
	input_state["jib_hoist"] = 1.0
	input_state["crew_trim_x"] = 0.0
	input_state["auto_hike"] = true
	input_state["bailing"] = false
	input_state["jib_mode"] = "normal"   # kiest zo de kant waar de fok staat
	water_sys.clear_wake()
	if mode_banner != null:
		mode_banner.restart_clock()
	if wedstrijd != null:
		wedstrijd.leg_klaar()
		return
	cam_tgt = phys.pos + Vector3(0.0, 1.3, 0.0)
	var fwd := phys.get_forward_xz()
	cam_yaw = atan2(-fwd.z, fwd.x) + PI


## Waarom je nu niet aan de wind mag komen (leeg = het mag wel).
func wind_op_slot() -> String:
	if net_spel != null:
		return "" if net.beheerder else "Wie het spel opende, kiest de wind."
	if wsa != null:
		return "Hoort bij deze les."
	if wedstrijd != null:
		return "Ligt vast: de baan is op deze wind gelegd."
	return "Ligt vast, zodat tijden eerlijk te vergelijken zijn." if course_mode != null and course_mode.is_active() else ""


func _wind_mag() -> bool:
	var slot := wind_op_slot()
	if slot != "":
		hud.flash_tip("Wind: " + slot)
	return slot == ""


func _set_wind(lvl: int) -> void:
	if not _wind_mag():
		return
	if net_spel != null:
		net_spel.vraag_wind(lvl, env.wind_base_from)
		return
	wind_level = clampi(lvl, 0, WIND_LEVELS.size() - 1)
	env.wind_speed = WIND_LEVELS[wind_level]
	env.rebuild_waves()
	water_sys.sync_wave_uniforms()
	if game_state != null:
		game_state.wind_level = wind_level


## Instelling "Soort golven": Echt of Woest (scripts/core/golf_spectrum.gd). Samen zeilen altijd Echt,
## want de server en de andere spelers rekenen met de echte golven.
func _pas_golfsoort_toe() -> void:
	var soort: int = 0 if net != null else int(Grafisch.wil("golfsoort"))
	if soort == GolfSpectrum.woest:
		return
	GolfSpectrum.woest = soort
	env.rebuild_waves()
	water_sys.sync_wave_uniforms()


## F7: Echt > Woest > Woest: storm.
func _wissel_golfsoort() -> void:
	if net != null:
		hud.flash_tip("Samen zeilen: altijd echte golven")
		return
	Grafisch.zet_los("golfsoort", (int(Grafisch.wil("golfsoort")) + 1) % 3)
	hud.flash_tip("Golven: " + ["Echt", "Woest", "Woest: storm"][GolfSpectrum.woest])


func _exit_tree() -> void:
	GolfSpectrum.woest = 0       # andere scènes (lab, tests) houden de echte golven


func _rotate_wind() -> void:
	_set_wind_van(env.wind_base_from + PI * 0.25)


func _set_wind_van(rad: float) -> void:
	if not _wind_mag():
		return
	if net_spel != null:
		net_spel.vraag_wind(wind_level, rad)
		return
	env.wind_base_from = fposmod(rad, TAU)
	if game_state != null:
		game_state.wind_van = env.wind_base_from
	env.wind_from = env.wind_base_from
	env.rebuild_waves()
	lake.rebuild_fetch(env.wind_base_from)
	water_sys.sync_wave_uniforms()


func _cycle_cam() -> void:
	_zet_cam((cam_mode + 1) % CAM_MODES.size())
	if cam_mode != 3:
		hud.flash_tip("Camera: " + CAM_MODES[cam_mode])


func _zet_cam(m: int) -> void:
	cam_mode = m
	if cam_mode == 2:
		cam_yaw = 0.0
		cam_pitch = 0.05
	elif cam_mode == 3 and explain != null and not explain.active:
		hud.flash_tip("Tactiekbord (bovenaf, noorden boven) · X = uitleg-pijlen · scrollen = zoomen")
	elif cam_mode == 3:
		hud.flash_tip("Camera: Tactiekbord")


func _toggle_board() -> void:
	input_state["board"] = 0.0 if float(input_state["board"]) > 0.5 else 1.0
	hud.flash_tip("Zwaard omlaag" if float(input_state["board"]) > 0.5 else "Zwaard omhoog")


func _cycle_jib() -> void:
	if phys4 != null:   # the 4-DOF test model only knows lee sheet / aback
		input_state["jib_mode"] = "bak" if str(input_state["jib_mode"]) == "normal" else "normal"
		return
	var kant := phys.wissel_fok(input_state)
	hud.flash_tip("Fok over: %sschoot aangetrokken (Q/E trimt)" % ("stuurboord" if kant == "sb" else "bakboord"))


## Zeil strijken of weer hijsen (7 = grootzeil, 8 = fok).
func _toggle_hoist(key: String, naam: String) -> void:
	var up := float(input_state[key]) < 0.5
	input_state[key] = 1.0 if up else 0.0
	var kaal := float(input_state["main_hoist"]) < 0.5 and float(input_state["jib_hoist"]) < 0.5
	if kaal and (walker == null or walker.moor == null) and (net == null or net.soort != "race") and not in_sleep():
		hud.flash_tip("Zeilen neer. Wrikken: W = vooruit, S = achteruit, A/D = sturen.", 5.0)
		return
	hud.flash_tip("%s hijsen" % naam if up else "%s strijken" % naam)


## Reven (toets . of het boordpaneel): zoveel slagen van het grootzeil om de giek, 0 = heel grootzeil.
func zet_rif(n: int) -> void:
	if not phys.kan_reven() or phys4 != null:
		hud.flash_tip("Deze boot kan niet reven")
		return
	var was := roundi(float(input_state["rif"]))
	input_state["rif"] = float(n)
	var om := int(RifBeeld.maten()["reven"]["vallen_om_vanaf"])
	if n == 0:
		hud.flash_tip("Rif eruit: het hele grootzeil weer omhoog")
	elif n >= om and was < om:
		hud.flash_tip("Rif %d: piekenval en klauwval wisselen van plek, zo hijsen ze beter" % n, 5.0)
	else:
		hud.flash_tip("Rif %d: %d %s van het zeil om de giek" % [n, n, "slag" if n == 1 else "slagen"])


## De andere fok aanslaan (toets /). Dat kan alleen als de fok beneden is; de bemanning doet dat vanzelf.
func zet_stormfok(aan: bool) -> void:
	if not phys.heeft_stormfok() or phys4 != null:
		hud.flash_tip("Deze boot heeft geen stormfok")
		return
	input_state["stormfok"] = aan
	hud.flash_tip("Stormfok aanslaan" if aan else "Gewone fok weer aanslaan")


func _stootwillen() -> void:
	if phys.soort != BootType.VLET:
		hud.flash_tip("Deze boot heeft geen stootwillen aan boord")
		return
	var uit := not bool(player_boat["group"].get_meta("stoot", false))
	zet_stootwillen(uit)
	hud.flash_tip("Stootwillen buitenboord" if uit else "Stootwillen binnenboord")


func zet_stootwillen(uit: bool) -> void:
	player_boat["group"].set_meta("stoot", uit)
	Stootwillen.zet(player_boat["group"], uit)
	if phys.meter != null:
		phys.meter.stootwillen = uit
	if net != null:
		net.vraag("stootwillen", {"uit": uit})


func _toggle_heatmap() -> void:
	heatmap_on = not heatmap_on
	hud.toon_druk(heatmap_on)
	hud.flash_tip("Druk op het zeil: aan" if heatmap_on else "Druk op het zeil: uit")


func _toggle_streamlines() -> void:
	streamlines_on = not streamlines_on
	hud.flash_tip("Luchtstroom: aan" if streamlines_on else "Luchtstroom: uit")


func _toggle_punten() -> void:
	force_centres.toggle()
	hud.flash_tip("Zeilpunt, lateraal punt en zwaartepunt: " + ("aan" if force_centres.visible else "uit"))


func _toggle_bailing() -> void:
	input_state["bailing"] = not bool(input_state["bailing"])
	hud.flash_tip("Hozen: aan" if bool(input_state["bailing"]) else "Hozen: uit")


## Terug naar het begin: van het parkoers, naar de steiger, of naar de startplek op het water. Vaar je de Avontuur, de
## Thor of de RIB, dan gaat die boot met jou erin terug naar zijn box.
func terug_naar_start() -> void:
	if ponton != null and ponton.bezig() and in_vlet():
		ponton.opnieuw()
	elif course_mode != null and course_mode.is_active():
		course_mode.restart()
	elif motorboot_nu() != null:
		motorboot_nu().naar_box()
	elif walker != null and walker.on_foot:
		walker.start_on_jetty()
	else:
		_reset_boat()


## De boot die met "Terug naar de box" teruggaat: die je stuurt, of (alleen varend) het schip waar je op loopt als dat
## niet op zijn ligplaats ligt. Null = geen.
func motorboot_nu() -> Node:
	if tender != null and tender.driving:
		return tender
	if op_schip():
		return schip_nu()
	if net == null and walker != null and walker.on_foot:
		if thor != null and thor.aan_boord and not thor.in_box():
			return thor
		if wachtschip != null and wachtschip.lopen.aan_boord and not wachtschip.in_box():
			return wachtschip
	return null


func _terug_tekst() -> String:
	if wsa != null:
		return "Opdracht opnieuw"
	if ponton != null and ponton.bezig() and in_vlet():
		return "Oefening opnieuw"
	if mode_banner != null and mode_banner.clock != null:
		return "Wedstrijd opnieuw"
	if motorboot_nu() != null:
		return "Boot terug naar de box"
	return "Terug naar de start" if in_vlet() else "Terug naar de steiger"


## Regels in het Esc-menu (scripts/ui/pauze_menu.gd).
func menu_regels() -> Array:
	if wsa != null:
		return wsa.menu_regels()
	var uit := []
	if course_mode != null and course_mode.is_active():
		uit += [["Parkoers opnieuw", course_mode.restart], ["Ander parkoers", course_mode.open_select], ["Parkoers stoppen, vrij verder zeilen", course_mode.stop_course]]
	else:
		if ponton != null:
			uit += ponton.menu_regels()
		uit.append(["Terug naar de start", _reset_boat] if ponton != null and ponton.bezig() and in_vlet() else [_terug_tekst(), terug_naar_start])
		if course_mode != null and mode_banner == null:
			uit.append(["Parkoers kiezen", course_mode.open_select])
	if wedstrijd != null:
		uit.append(["Wedstrijd stoppen, vrij verder zeilen", wedstrijd.stop])
	if net_spel != null and net.soort == "race" and net.beheerder:
		uit.append(["Race starten" if net_spel.wacht_op_start() else "Race opnieuw uitleggen", net.vraag_race.bind({"start": true} if net_spel.wacht_op_start() else {"opnieuw": true})])
	if net_spel != null:
		uit.append(["Bootnamen", func() -> void: add_child(BootnamenUi.new(net))])
	uit.append(["Boordpaneel: wind en trim", paneel.open])
	return uit


func menu_opdracht() -> String:
	return mode_banner.opdracht() if mode_banner != null else ""


## Zit je aan het roer van de lelievlet (niet te voet en niet in de RIB)? Alleen dan werken de zeilknoppen.
func in_vlet() -> bool:
	return not (walker != null and walker.on_foot) and not (tender != null and tender.driving) and not op_schip()


## Sta je aan het stuurwiel van de Avontuur, de Thor of een motorboot?
func op_schip() -> bool:
	return schip_nu() != null


## Het motorschip dat je nu stuurt (WachtschipMode, ThorMode of BaldurMode), of null.
func schip_nu() -> Node:
	if wachtschip != null and wachtschip.driving:
		return wachtschip
	for m in motorboten:
		if m.driving:
			return m
	return thor if thor != null and thor.driving else null


## Hangt je vlet achter de Thor of (in je eentje) achter een motorboot?
func in_sleep() -> bool:
	return (thor != null and thor.aangehaakt()) or motorboten.any(func(m: BaldurMode) -> bool: return m.aangehaakt())


## Voor de controller (scripts/input/pad_controller.gd): wat ben je aan het doen?
func pad_situatie() -> String:
	if course_mode != null and course_mode.editor.active:
		return "aanwijzer"
	if klus != null and klus.actief:
		return "klussen"
	if walker != null and walker.on_foot:
		return "lopen"
	return "rib" if (tender != null and tender.driving) or op_schip() else "zeilen"


## Toets voor "gebruiken" te voet: wat er als aanwijzing in beeld staat, anders instappen.
func pad_gebruik() -> int:
	var op_e := tender != null and tender.prompts != null and tender.prompts.current_text().begins_with("E:")
	op_e = op_e or (helling != null and helling.bezig())
	return KEY_E if op_e else KEY_ENTER


func pad_kaart() -> CourseEditorMap:
	return course_mode.editor.map if course_mode != null and course_mode.editor.active else null


func _unhandled_input(event: InputEvent) -> void:
	if klus != null and klus.handle_input(event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if op_schip() and schip_nu().handle_key(event):
			return
		if helling != null and helling.handle_key(event):
			return
		if thor != null and (thor.aan_boord or (net != null and Toetsen.code(event) == KEY_9) or (thor.aangehaakt() and Toetsen.code(event) == KEY_9)) and thor.handle_key(event):
			return
		for m in motorboten:
			if m.handle_key(event):
				return
		if tender != null and tender.handle_key(event):
			return
		if wachtschip != null and wachtschip.handle_key(event):
			return
		var code := Toetsen.code(event)
		if code in ZEILTOETSEN and not in_vlet() and not (code == KEY_9 and walker != null and walker.on_foot):
			return
		match code:
			KEY_ESCAPE:
				PauzeMenu.open_voor(self)
			KEY_TAB:
				paneel.wissel()
			KEY_R:
				_vast_t = 0.0001      # gaat pas na even vasthouden (_process)
			KEY_ENTER:
				if net_spel != null and net_spel.wacht_op_start() and net.beheerder:
					net.vraag_race({"start": true})
				elif walker != null:
					walker.toggle_board()
			KEY_SPACE:
				if walker != null and walker.on_foot:
					walker.jump()
				elif ponton != null:
					ponton.open()
			KEY_F: _cycle_jib()
			KEY_COMMA: _stootwillen()
			KEY_7: _toggle_hoist("main_hoist", "Grootzeil")
			KEY_8: _toggle_hoist("jib_hoist", "Fok")
			KEY_PERIOD: zet_rif(posmod(roundi(float(input_state["rif"])) + 1, phys.rif_max + 1))
			KEY_SLASH: zet_stormfok(not bool(input_state["stormfok"]))
			KEY_9:
				if walker != null:
					walker.losgooien()
			KEY_C: _cycle_cam()
			KEY_P: _toggle_heatmap()
			KEY_O: _toggle_streamlines()
			KEY_L: _toggle_bailing()
			KEY_G: hud.wissel_meetpaneel(2)
			KEY_B:
				if ontwikkel.visible:
					ontwikkel.wissel_trim()
				else:
					paneel.wissel(Boordpaneel.Tab.BOOT)
			KEY_T: hud.wissel_meetpaneel(1)
			KEY_K: _toggle_punten()
			KEY_H: PauzeMenu.open_instellingen(self, InstellingenUi.Tab.BESTURING)
			KEY_V: _rotate_wind()
			KEY_Z: _toggle_board()
			KEY_EQUAL: _set_wind(wind_level + 1)
			KEY_MINUS: _set_wind(wind_level - 1)
			KEY_F7: _wissel_golfsoort()
			KEY_F5:
				if route_gids != null:
					route_gids.bedien(net)
			KEY_U:
				input_state["auto_hike"] = not bool(input_state["auto_hike"])
				hud.flash_tip("Vanzelf uitzitten: aan" if bool(input_state["auto_hike"]) else "Zelf uitzitten (N/M)")
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_dist = clampf(cam_dist * 0.9, 5.0, 60.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_dist = clampf(cam_dist * 1.11, 5.0, 60.0)
	elif event is InputEventMouseMotion and _dragging:
		var kijk := Voorkeuren.kijk(event.relative)
		cam_yaw -= kijk.x * 0.006
		cam_pitch = clampf(cam_pitch + kijk.y * 0.004, -0.35, 1.3)
		cam_idle = 0.0


func _boot_toetsen(dt: float) -> void:
	# Keyboard rudder, sheets, sail trims & crew movement
	var kr := 0.0
	if Toetsen.ingedrukt("roer_bb"):
		kr -= 1.0
	if Toetsen.ingedrukt("roer_sb"):
		kr += 1.0
	kr = clampf(kr + Pad.stuur, -1.0, 1.0)
	if absf(kr) > 0.0 or Toetsen.ingedrukt("roer_midden"):
		input_state["touch_rudder"] = false
	if Toetsen.ingedrukt("roer_midden"):
		input_state["player"] = 0.0
	elif bool(input_state["touch_rudder"]):
		input_state["player"] = float(input_state["touch_rudder_val"])
	else:
		input_state["player"] = lerpf(float(input_state["player"]), kr, minf(1.0, dt * (8.0 if Pad.stuur != 0.0 else (3.0 if kr != 0.0 else 5.0))))

	# No hand on the tiller in solo sailing. Holding centre is an explicit command.
	input_state["free_helm"] = is_zero_approx(kr) and not bool(input_state["touch_rudder"]) and not Toetsen.ingedrukt("roer_midden")
	if input_state["free_helm"]:
		input_state["player"] = phys.rudder
	# Geen koersautomaat: het roer volgt uitsluitend de handmatige stuurinput.
	input_state["rudder"] = float(input_state["player"])
	# De fok gaat nooit vanzelf over: de schoot die je hebt blijft aan tot je zelf wisselt (F).
	if phys4 == null:
		phys.kies_fok_kant(input_state)

	# Wrikken: met gestreken zeilen en losgegooid stuwt W (of RT) de boot met de wrikriem; S (of LT of RB)
	# gaat achteruit, en harder als je ergens tegenaan ligt (afduwen)
	var gestreken := float(input_state["main_hoist"]) < 0.5 and float(input_state["jib_hoist"]) < 0.5
	var los := (walker == null or walker.moor == null) and (net == null or net.soort != "race") and not in_sleep()
	input_state["wrik"] = clampf((1.0 if Toetsen.ingedrukt("groot_aan") else 0.0) - (1.0 if Toetsen.ingedrukt("groot_vier") else 0.0) + Pad.gas - Pad.rem, -1.0, 1.0) if gestreken and los else 0.0
	input_state["wrikstand"] = gestreken and los   # stuurman staat op het achterdek met de riem in het wrikgat
	if Toetsen.ingedrukt("groot_aan"):
		input_state["sheet"] = SchootLoop.trek(float(input_state["sheet"]), -dt * 0.3)
	var vlot := _schoot_loop.factor(phys.boom, env.wind_from - phys.get_compass_heading(), dt)   # na een gijp
	if Toetsen.ingedrukt("groot_vier"):
		input_state["sheet"] = SchootLoop.trek(float(input_state["sheet"]), dt * SchootLoop.TEMPO * vlot)
	input_state["sheet"] = SchootLoop.trek(float(input_state["sheet"]), dt * 0.45 * -Pad.gas)
	input_state["jib_sheet"] = SchootLoop.trek(float(input_state["jib_sheet"]), -dt * 0.45 * Pad.rem)
	if Toetsen.ingedrukt("fok_aan"):
		input_state["jib_sheet"] = SchootLoop.trek(float(input_state["jib_sheet"]), -dt * 0.3)
	if Toetsen.ingedrukt("fok_vier"):
		input_state["jib_sheet"] = SchootLoop.trek(float(input_state["jib_sheet"]), dt * 0.3)

	# Crew fore/aft (I/J) & manual lateral hike (N/M)
	if Toetsen.ingedrukt("bem_voor"):
		input_state["crew_trim_x"] = clampf(float(input_state["crew_trim_x"]) + dt * 0.8, -1.0, 1.0)
	if Toetsen.ingedrukt("bem_achter"):
		input_state["crew_trim_x"] = clampf(float(input_state["crew_trim_x"]) - dt * 0.8, -1.0, 1.0)
	if Toetsen.ingedrukt("uitzit_bb"):
		input_state["auto_hike"] = false
		input_state["crew_hike_z"] = clampf(float(input_state["crew_hike_z"]) - dt * 1.2, -1.0, 1.0)
	if Toetsen.ingedrukt("uitzit_sb"):
		input_state["auto_hike"] = false
		input_state["crew_hike_z"] = clampf(float(input_state["crew_hike_z"]) + dt * 1.2, -1.0, 1.0)

	# Fine sail trims: 1/2 Piekeval, 3/4 Onderlijk, 5/6 Fok-leioog
	if Toetsen.ingedrukt("piekeval_min"):
		input_state["piekeval"] = clampf(float(input_state["piekeval"]) - dt * 0.4, 0.0, 1.0)
	if Toetsen.ingedrukt("piekeval_plus"):
		input_state["piekeval"] = clampf(float(input_state["piekeval"]) + dt * 0.4, 0.0, 1.0)
	if Toetsen.ingedrukt("onderlijk_min"):
		input_state["outhaul"] = clampf(float(input_state["outhaul"]) - dt * 0.4, 0.0, 1.0)
	if Toetsen.ingedrukt("onderlijk_plus"):
		input_state["outhaul"] = clampf(float(input_state["outhaul"]) + dt * 0.4, 0.0, 1.0)
	if Toetsen.ingedrukt("leioog_min"):
		input_state["jib_lead"] = clampf(float(input_state["jib_lead"]) - dt * 0.4, 0.0, 1.0)
	if Toetsen.ingedrukt("leioog_plus"):
		input_state["jib_lead"] = clampf(float(input_state["jib_lead"]) + dt * 0.4, 0.0, 1.0)


## De vaste rekenstappen van 1/60 s. Normaal rekent een andere kern onze vlet uit terwijl het beeld getekend wordt;
## hier verwerken we dan de stappen van het vorige beeld en zetten we de volgende klaar. Geeft het aantal stappen terug.
func _vaar_verder(dt: float) -> int:
	acc += dt
	if net_spel != null and not net.gestart:
		acc = 0.0   # wachten op de eerste stand van de server
	var n := mini(int(acc / FIXED_DT + 1e-6), 4)
	acc = 0.0 if n == 4 else maxf(0.0, acc - n * FIXED_DT)
	var aan_thor := net_spel != null and thor != null and net.op_thor()      # dan ligt je vlet niet op het water
	var in_rib := net_spel != null and tender != null and net.op_rib()
	var eind := env.sim_time
	var af := _stappen_af
	_stappen_af = 0
	alfa = _alfa_straks
	for k in af:      # de andere vaartuigen lopen dezelfde stappen na
		env.sim_time = eind - (af - k) * FIXED_DT
		_stap_anderen()
	env.sim_time = eind
	if af > 0:
		phys.meld_stoten()
	if Rekendraad.gebruik and rekendraad != null and not (aan_thor or in_rib or phys4 != null or last_out.is_empty() \
			or (helling != null and helling.droog) or (net_spel == null and in_sleep())):
		if n > 0:
			var inv: Dictionary = input_state.duplicate()
			rekendraad.geef(func() -> void:
				for k in n:
					_stap_vlet(inv)
				_stappen_af = n)
	else:
		for k in n:
			_stap_samen(aan_thor, in_rib)
		af += n
		alfa = acc / FIXED_DT
	_alfa_straks = acc / FIXED_DT
	sim_t += af * FIXED_DT
	return af


## Eén stap van onze eigen vlet. Raakt alleen rekenwerk aan (geen beeld), want dit kan op een andere kern lopen.
func _stap_vlet(inv: Dictionary) -> void:
	if net_spel != null:
		inv = net.voor_stap(inv, env, lake, phys)
	else:
		phys.havens.zet_klok(env)
		_trek_neuslijn(inv)
	stand.bewaar(phys)
	stand.bewaar(env)
	_golven_voor()
	last_out = phys.step(inv, env, lake, FIXED_DT)
	if net_spel != null:
		net.na_stap(phys)
	_golven_na(true)
	env.sim_time += FIXED_DT


## In je eentje: de lijn van de neus naar een paal. In een sleep zetten de Thor of de Baldur de kracht zelf.
func _trek_neuslijn(inv: Dictionary) -> void:
	if not in_sleep():
		var l: Variant = inv.get("neuslijn")
		phys.trek = NeusLijn.trek(phys, l) if l is Dictionary else []


## De golven van andere boten die ons vaartuig voelt (GolfSporen). Samen zeilen: dat doet NetClient, gelijk met de server.
func _golven_voor() -> void:
	if net_spel == null:
		_golf_tik += 1
		golven.op(_golf_tik)
		phys.hydro.extra_wh = (golven.voelers["self"] as GolfSporen.Voeler).nu


func _golven_na(vlet_vaart: bool) -> void:
	if net_spel != null:
		return
	if _golf_tik % GolfSporen.DRUK_ELKE == 0:
		_golf_slag(vlet_vaart)
	for id: String in golven.voelers:
		golven.reken(id)


func _golf_slag(vlet_vaart: bool) -> void:
	if vlet_vaart:
		var v := phys.get_world_velocity()
		golven.druk_vlet("self", _golf_tik, phys.get_boat_transform(), Vector2(v.x, v.z), phys.phi, phys.hydro.total_mass, phys.soort)
	for i in world_builder.ai_boats.size():
		var g: Variant = world_builder.ai_boats[i].get("golf")
		if g != null:
			golven.druk_vlet("ai%d" % i, _golf_tik, g[0], g[1], asin(clampf((g[0] as Transform3D).basis.z.y, -1.0, 1.0)), 900.0)
	var rib: RibPhysics = tender.rib if tender != null and tender.active else null
	if rib != null:
		golven.druk_rib("rib", _golf_tik, rib.drukken(), rib.pos, rib.vel, rib.forward())
	if thor != null:
		golven.druk_thor("thor", _golf_tik, thor.ship)
	if wachtschip != null:
		golven.druk_avontuur("avontuur", _golf_tik, wachtschip.ship)
	for m in motorboten:
		golven.druk_motorboot(m.soort, _golf_tik, m.ship)
	golven.ruim(_golf_tik)
	if vlet_vaart:
		golven.voel_vlet("self", _golf_tik, phys)
	if rib != null:
		rib.golf = golven.voelers["rib"]
		golven.voel_rib("rib", _golf_tik, rib)
	if thor != null:
		thor.ship.golf = golven.voelers["thor"]
		golven.voel_thor("thor", _golf_tik, thor.ship)
	if wachtschip != null:
		wachtschip.ship.golf = golven.voelers["avontuur"]
		golven.voel_avontuur("avontuur", _golf_tik, wachtschip.ship)
	for m in motorboten:
		m.ship.golf = golven.voelers[m.soort]
		golven.voel_rib(m.soort, _golf_tik, m.ship)


func _stap_anderen() -> void:
	for boot: Object in _motorboten():
		stand.bewaar(boot)
	if tender != null:
		tender.physics(FIXED_DT)
	if wachtschip != null:
		wachtschip.physics(FIXED_DT)
	if helling != null:
		helling.physics(FIXED_DT)
	if thor != null:
		thor.physics(FIXED_DT)
	for m in motorboten:
		m.physics(FIXED_DT)


func _motorboten() -> Array:
	var uit := []
	if tender != null:
		uit.append(tender.rib)
	if thor != null:
		uit.append(thor.ship)
	if wachtschip != null:
		uit.append(wachtschip.ship)
	for m in motorboten:
		uit.append(m.ship)
	return uit


## Zet de boten voor dit beeld tussen de laatste twee rekenstappen in (BeeldStand). Vaartuigen die een ander stuurt
## bij samen zeilen slaan we over: die zet NetClient zelf al vloeiend neer.
func _toon_stand() -> void:
	stand.toon(env, alfa)
	if helling == null or not helling.droog:
		stand.toon(phys, alfa)
	for boot: Object in _motorboten():
		if net_spel == null or (tender != null and boot == tender.rib and net.op_rib()) \
				or (thor != null and boot == thor.ship and net.stuur_ik_thor()) \
				or (wachtschip != null and boot == wachtschip.ship and wachtschip.driving) \
				or motorboten.any(func(m: BaldurMode) -> bool: return boot == m.ship and m.driving):
			stand.toon(boot, alfa)


## Eén stap van alles na elkaar op de hoofddraad: als de vlet aan de Thor hangt, op de kar staat of als wij zelf
## de Thor of de RIB sturen, werken ze binnen dezelfde stap op elkaar in.
func _stap_samen(aan_thor: bool, in_rib: bool) -> void:
	var inv := input_state
	if net_spel != null:
		inv = net.voor_stap(thor.bediening() if aan_thor else (tender.bediening() if in_rib else input_state), env, lake, phys,
			thor.ship if thor != null else null, tender.rib if tender != null else null)
	else:
		phys.havens.zet_klok(env)
		_trek_neuslijn(inv)
	stand.bewaar(phys)
	stand.bewaar(env)
	_golven_voor()
	if helling != null and helling.droog:
		pass      # de vlet staat op de kar: HellingMode zet hem neer
	elif not (aan_thor or in_rib) or last_out.is_empty():
		last_out = phys.step(inv, env, lake, FIXED_DT)
	if net_spel != null and not (aan_thor or in_rib):
		net.na_stap(phys)
	if phys4 != null:
		last_out = phys4.step(input_state, env, lake, FIXED_DT)
		phys4.copy_to(phys)
	_stap_anderen()
	if net_spel != null and in_rib:
		net.na_stap(phys, null, tender.rib)
	elif net_spel != null and aan_thor:
		net.na_stap(phys, thor.ship)
	_golven_na(helling == null or not helling.droog)
	env.sim_time += FIXED_DT


func _process(delta: float) -> void:
	if rekendraad != null:
		rekendraad.wacht()
	var dt := clampf(delta, 0.0, 0.05)
	if vaarregels != null:
		vaarregels.update(dt)
	if wedstrijd != null:
		wedstrijd.update(dt)
	frame_idx += 1

	var walking := walker != null and walker.on_foot
	var sm := schip_nu()
	var schip := sm != null
	var driving := tender != null and tender.driving or schip
	hud.set_aan_boord(not walking)
	Toetsen.waar = "wal" if walking else ("schip" if schip else ("rib" if driving else "zeilen"))
	if _vast_t > 0.0:
		_vast_t = _vast_t + dt if Toetsen.ingedrukt("reset") else 0.0
		if _vast_t > VASTHOUDEN:
			_vast_t = 0.0
			terug_naar_start()
		elif _vast_t > 0.0:
			hud.flash_tip(_terug_tekst() + ": houd vast...", 0.3)
	# On foot: WASD walks (walker.gd), the boat is unmanned (sheets let go, rudder straight)
	if walking or driving:
		input_state["touch_rudder"] = false
		input_state["player"] = 0.0
		input_state["free_helm"] = false
		walker.unmanned_input(input_state)
	else:
		var les: Node = wsa if wsa != null else ponton
		if les != null:
			les.voor()
		_boot_toetsen(dt)
		if walker != null:
			walker.roer_opzij(input_state)
		if les != null:
			les.na(dt)

	# Slow natural wind shifts
	if env.gust_enabled:
		env.wind_from = env.wind_base_from + 0.07 * sin(env.sim_time / 47.0) + 0.04 * sin(env.sim_time / 13.7 + 1.0)
	else:
		env.wind_from = env.wind_base_from   # vaste wind (wedstrijd): overal en altijd gelijk

	# Fixed-timestep 60 Hz physics stepping (3D VLM + FSI Cloth + 3D Hull Hydrostatics)
	if net_spel != null:
		net_spel.voet.voor_stappen(dt)
		net.werk_bij(phys, thor.ship if thor != null else null, tender.rib if tender != null else null)
	else:
		phys.fleet = world_builder.ai_fleet()   # vuile wind en lijboeg van de AI-boten
	var steps := _vaar_verder(0.0 if wsa != null and wsa.stil() else dt * (net.tempo if net_spel != null else 1.0))

	if net_spel == null and (phys.pos.y < -3.0 or is_nan(phys.pos.x)):
		_reset_boat()
	var vorig_t := beeld_t
	beeld_t = maxf(beeld_t, sim_t - (1.0 - alfa) * FIXED_DT)
	var beeld_dt := beeld_t - vorig_t
	_toon_stand()

	# Sync player boat mesh, live FSI cloth sails, 3D pressure heatmap, telltales, streamlines & crew positions
	var grp: Node3D = player_boat["group"]
	grp.transform = phys.get_boat_transform()
	if force_centres != null:
		if not in_vlet():
			force_centres.hide()
		else:
			force_centres.update_from_physics(phys)
	var opgedoekt := 1.0 if walker != null and walker.moor != null else 0.0      # afgemeerd: grootzeil op de giek, fok in een pakketje
	boat_builder.pose_boat_fsi(player_boat["parts"], phys, beeld_t, heatmap_on, streamlines_on, opgedoekt, opgedoekt)
	if route_gids != null:
		route_gids.update(dt, player_boat)
	if walker != null:
		walker.update(dt)
	if eigen != null:
		eigen.update(dt, in_vlet())
	if helling != null:
		helling.update_visual(dt)
	if haven != null:
		haven.update(dt, float(input_state.get("wrik", 0.0)))
	if wsa == null:
		vast_hulp.update(dt, self)
	if tender != null:
		tender.update_visual(dt)
	if wachtschip != null:
		wachtschip.update_visual(dt)
	if thor != null:
		thor.update_visual(dt)
	for m in motorboten:
		m.update_visual(dt)
	if net_spel != null:
		net_spel.toon(dt)
	if ponton != null:
		ponton.update(dt)

	# Hierboven kun je zijn over- of uitgestapt (samen zeilen: zodra de server het goedvindt). Je poppetje te voet is er alleen als je loopt.
	walking = walker != null and walker.on_foot
	sm = schip_nu()
	schip = sm != null
	driving = tender != null and tender.driving or schip
	if walker != null and not walking:
		walker.sailor.visible = false

	# Camera update (Volgen / Vrij / Aan boord)
	var fwd := phys.get_forward_xz()
	var boat_yaw := atan2(-fwd.z, fwd.x)
	cam_idle += dt
	if cam_mode == 2 and schip:   # vanuit de stuurhut van de Avontuur of de Thor, of in een motorboot
		var eye: Vector3 = sm.cam_eye()
		var ly: float = sm.yaw() + cam_yaw
		camera.look_at_from_position(eye, eye + Vector3(cos(ly) * cos(cam_pitch), sin(cam_pitch), -sin(ly) * cos(cam_pitch)) * 10.0, Vector3.UP)
	elif cam_mode == 2 and not walking and not driving:
		var helm_pos := grp.transform * Vector3(-1.6, 1.05, phys.crew_side * 0.45)
		var ly := boat_yaw + cam_yaw
		var lp := cam_pitch - 0.05
		var look_tgt := helm_pos + Vector3(cos(ly) * cos(lp) * 10.0, sin(lp) * 10.0, -sin(ly) * cos(lp) * 10.0)
		camera.look_at_from_position(helm_pos, look_tgt, Vector3.UP)
	elif cam_mode == 3 and not (walking and walker.site.in_shed(walker.p.x, walker.p.z)):   # binnen zie je van boven alleen het dak
		# Tactiekbord: recht van boven, noorden (-Z) boven in beeld; scrollen = hoogte
		cam_tgt = cam_tgt.lerp(walker.p if walking else (sm.ship.pos if schip else (tender.rib.pos if driving else phys.pos)), minf(1.0, dt * 6.0))
		camera.look_at_from_position(cam_tgt + Vector3(0.0, (cam_dist + (6.5 if walking else 0.0)) * 3.0, 0.0), cam_tgt, Vector3.FORWARD)
	else:
		var follow: float = walker.follow_yaw() if walking else (sm.yaw() if schip else (tender.yaw() if driving else boat_yaw))
		if cam_mode != 1 and cam_idle > (1.2 if walking or driving else 2.5) and (not walking or walker.speed > 0.6):
			var d := atan2(sin((follow + PI) - cam_yaw), cos((follow + PI) - cam_yaw))
			if walking:      # opzij of achteruit lopen is ten opzichte van de camera: draait die dan mee, dan blijf je tollen
				d *= smoothstep(0.75, 0.95, cos(d))
			cam_yaw += d * minf(1.0, dt * 0.8)
		var target: Vector3 = walker.focus_point() if walking else (sm.cam_target() if schip else (tender.rib.pos + Vector3(0.0, 0.9, 0.0) if driving else phys.pos + Vector3(0.0, 1.3, 0.0)))
		# een boot beweegt met de klok van de fysica, wie loopt met die van het beeld
		var k := maxf(6.0, tender.rib.speed * 0.4) if driving and not schip else 9.0 if schip and sm is BaldurMode else 6.0      # met de turbo blijft de camera anders te ver achter
		cam_tgt = BeeldStand.volg(cam_tgt, _cam_doel if _cam_doel.distance_to(target) < 2.0 else target, target, k, dt if walking else beeld_dt)
		_cam_doel = target
		var cp := cos(cam_pitch)
		var cpos := Vector3(cam_tgt.x + cos(cam_yaw) * cp * cam_dist, cam_tgt.y + sin(cam_pitch) * cam_dist, cam_tgt.z - sin(cam_yaw) * cp * cam_dist)
		var wh := lake.water_y(env, cpos.x, cpos.z, env.sim_time)
		if walking:
			wh = maxf(wh, walker.ground_mesh_h(cpos.x, cpos.z))
		if cpos.y < wh + 0.5:
			cpos.y = wh + 0.5
		if walking:
			if binnen_cam == null:
				binnen_cam = BinnenCamera.new(walker.site)
			cpos = binnen_cam.klem(cam_tgt, cpos, dt)
			walker.sailor.visible = cpos.distance_to(cam_tgt) > BinnenCamera.DICHTBIJ
		var binnen_schip := (thor != null and thor.binnen()) or (wachtschip != null and wachtschip.lopen.binnen())
		if walking and binnen_schip:   # in de kajuit van de Thor of de stuurhut van de Avontuur: door je eigen ogen
			walker.sailor.visible = false
			cpos = walker.p + Vector3(0.0, 1.64 - walker.zak(), 0.0)
			cam_tgt = walker.focus_point()
			camera.look_at_from_position(cpos, cpos + Vector3(-cos(cam_yaw), -0.55 * cam_pitch, sin(cam_yaw)) * 5.0, Vector3.UP)
		else:
			camera.look_at_from_position(cpos, cam_tgt, Vector3.UP)

	if klus != null:      # bij het klussen kijk je door je eigen ogen
		klus.update(dt)

	# Water, planar reflection, sky, world, effects, audio
	var boat_dir := Vector2(fwd.x, fwd.z)
	if hull_in != null:
		hull_in.update_bilge(grp.transform, phys.hydro.water_in_boat_kg)
	var rib: RibPhysics = sm.ship if schip and sm is BaldurMode else tender.rib if driving and not schip else null
	var fx_pos := phys.pos
	var fx_spd := float(last_out["speed"])
	var fx_vy := phys.vy
	if schip and rib == null:     # kielzog van de Avontuur of de Thor
		boat_dir = Vector2(cos(sm.yaw()), -sin(sm.yaw())); fx_spd = sm.ship.speed; fx_vy = 0.0
		fx_pos = sm.ship.pos
		if sm == thor:   # het kielzog rekent met de lengte van een vlet: schuif het naar de boeg van de Thor
			fx_pos += Vector3(boat_dir.x, 0.0, boat_dir.y) * 0.9
	elif driving:   # kielzog en spray van de RIB of de Baldur
		fx_pos = rib.pos
		boat_dir = Vector2(rib.vel.x, rib.vel.z).normalized() if rib.speed > 0.15 else Vector2(rib.basis.x.x, rib.basis.x.z).normalized()
		fx_spd = 0.0 if rib.airborne else rib.speed
		fx_vy = rib.vel.y
	world_builder.player_fleet = {"x": phys.pos.x, "z": phys.pos.z, "yaw": phys.yaw}
	world_builder.update_world(beeld_t, dt)
	_schommel(dt)
	var beweging := Vector2(rib.omega.x, rib.omega.z).length() if rib != null else absf(phys.p_roll) + absf(phys.q_pitch)
	water_sys.schroefwater.bronnen = SchroefBronnen.van(self)
	water_sys.update_water(camera.position, fx_pos, boat_dir, fx_spd, fx_vy, beweging, dt, camera, rib, not schip)
	_update_boat_waves(fx_pos, not schip and not driving and not (helling != null and helling.droog), rib)
	daylight.update(dt, env, water_sys)
	boat_builder.set_sun_direction(daylight.direction)
	sun_dir = daylight.direction
	var sun_tgt: Vector3 = walker.p if walking else fx_pos
	sun.look_at_from_position(sun_tgt + sun_dir * 40.0, sun_tgt, Vector3.UP)

	effects.update_effects(env, camera.position, fx_pos, boat_dir, fx_spd, fx_vy, float(last_out["gust"]), dt, rib)
	audio_sys.update_params(float(last_out["apparent"]), float(last_out["speed"]))
	stand.terug()

	# UI updates
	if frame_idx % 4 == 0:
		hud.update_hud(env, phys, last_out, input_state)
	if frame_idx % 2 == 0:
		hud.compass.refresh("bak" if phys.fok_staat_bak(str(input_state["jib_mode"])) else "normal", float(last_out["vx"]))
	hud.minimap.ververs_vlagen()
	if frame_idx % 10 == 0:
		hud.minimap.queue_redraw()


## Ultra: a reflection probe that moves with the player's boat, so water, shore and other boats show
## in the glossy hull. The boat itself is on render layer 5 (value 16) and the sailors on layer 3, both
## left out of the probe (otherwise the hull would mirror its own inside). The planar water reflection
## camera also sees layer 5 (water_system.gd).
func _boot_spiegel(grp: Node3D) -> void:
	if not Grafisch.wil("bootspiegel"):
		return
	for n in grp.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.layers == 1:
			mi.layers = 16
	var rp := ReflectionProbe.new()
	rp.name = "BootSpiegel"
	rp.size = Vector3(10.0, 7.0, 7.0)
	rp.position = Vector3(0.0, 1.0, 0.0)
	rp.update_mode = ReflectionProbe.UPDATE_ALWAYS
	rp.enable_shadows = false
	rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	rp.max_distance = 300.0
	rp.cull_mask = 0xFFFFF & ~16 & ~4 & ~WaterSystem.LAAG_SPIEGELZON
	grp.add_child(rp)


## Afgemeerde boten en AI-boten schommelen op de golven van wie er langsvaart (BootDeining).
func _schommel(dt: float) -> void:
	if deining == null:
		deining = BootDeining.new()
		deining.lake = lake
		world_builder.meld_deining(deining)
	world_builder.meld_ai(deining)
	if haven != null:
		haven.meld_deining(deining)
	if net_spel != null and thor != null and thor.moored and not thor.driving:
		var n: Node3D = thor.node      # in je eentje rekent zijn eigen fysica dit uit
		deining.meld("thor", n.transform, Vector2.ZERO, ThorPhysics.LWL, ThorPhysics.BWL, BootDeining.op_node(n, n.transform))
	for m in motorboten:
		m.meld_deining(deining)
	if net_spel != null:
		deining.update(dt, net.golven, net.tik, camera.position)
	else:
		deining.update(dt, golven, _golf_tik, camera.position)


## Boat waves as DRAWN: behind the player and the nearest boats (scripts/render/boat_waves.gd).
func _update_boat_waves(center: Vector3, own: bool, rib: RibPhysics = null) -> void:
	var bw: BoatWaves = water_sys.boat_waves
	if bw == null or not bw.on:
		return
	bw.tempo = 1.0 / 30.0
	var boats: Array = []
	if own:
		var vw := phys.get_world_velocity()
		boats.append({"id": "self", "p": Vector2(phys.pos.x, phys.pos.z), "vel": Vector2(vw.x, vw.z)})
	elif rib != null:
		boats.append({"id": "self", "p": Vector2(rib.pos.x, rib.pos.z), "vel": Vector2(rib.vel.x, rib.vel.z),
			"soort": (rib as BaldurPhysics).soort if rib is BaldurPhysics else "rib", "sterk": GolfSporen.op_water(rib.drukken())})
	var focus := Vector2(center.x, center.z)
	var alle: Array = net_spel.golf_boten() if net_spel != null else []
	for i in range(world_builder.ai_boats.size()):
		var ai: Dictionary = world_builder.ai_boats[i]
		var grp: Node3D = ai["b"]["group"]
		if grp.visible and grp.position.distance_to(center) < 110.0:
			alle.append({"id": "ai%d" % i, "xf": grp.transform, "vel": ai.get("vel", Vector2.ZERO)})
	if thor != null and thor.node.position.distance_to(center) < 110.0:
		var tv := thor.ship.forward() * thor.ship.u + thor.ship.starboard() * thor.ship.v
		alle.append({"id": "thor", "xf": thor.node.transform, "vel": Vector2(tv.x, tv.z), "soort": "thor", "voor": ThorPhysics.LWL * 0.5})
	if wachtschip != null and wachtschip.ship.speed > 0.3 and wachtschip.ship.pos.distance_to(center) < 140.0:
		var av := wachtschip.ship.forward() * wachtschip.ship.u + wachtschip.ship.starboard() * wachtschip.ship.v
		alle.append({"id": "avontuur", "xf": wachtschip.ship.get_transform(),
			"vel": Vector2(av.x, av.z), "soort": "avontuur", "voor": WachtschipPhysics.LWL * 0.5})
	# Na het uitstappen kan de RIB nog uitdrijven naast de vlet.
	if rib == null and tender != null and tender.active and tender.rib.pos.distance_to(center) < 110.0:
		var r := tender.rib
		alle.append({"id": "rib", "xf": r.get_transform(), "soort": "rib", "sterk": GolfSporen.op_water(r.drukken()), "vel": Vector2(r.vel.x, r.vel.z), "voor": 1.0})
	for m in motorboten:
		var r := m.ship
		if rib == r or r.speed <= 0.3 or r.pos.distance_to(center) >= 110.0:
			continue
		alle.append({"id": m.soort, "xf": r.get_transform(), "soort": m.soort, "sterk": GolfSporen.op_water(r.drukken()), "vel": Vector2(r.vel.x, r.vel.z), "voor": 1.6})
	for b: Dictionary in alle:
		b["d"] = focus.distance_to(Vector2(b["xf"].origin.x, b["xf"].origin.z))
	alle.sort_custom(func(a, b): return a.d < b.d)
	var near := alle.filter(func(b): return b.d < bw.size_m * 0.72 + (14.0 if b.id == "avontuur" else 6.0))
	for k in range(mini(near.size(), BoatWaves.SLOTS - 1)):
		var o: Vector3 = near[k]["xf"].origin
		boats.append((near[k] as Dictionary).merged({"p": Vector2(o.x, o.z)}))
	water_sys.update_boat_waves(beeld_t, focus, boats, alle)
