class_name BoatPhysics
extends RefCounted
## Next-generation 6-DOF sailing physics engine for the Scouting Lelievlet.
## Combines:
##  1. Coupled 3D Vortex Lattice Method (SailVLM): 32 coupled vortex-ring panels (5x4 main + 4x3 jib),
##     exact Biot-Savart mutual induction (true Arvel Gentry circulation slot effect: main upwash on jib,
##     jib downwash on main luff, emergent partial-sail luffing & backwinding), two-way FSI cloth velocity
##     damping, mast wake shadow, wrong-side leeway inflow detection, dual-side telltales, and live 3D velocity query.
##  2. Deformable FSI Mass-Spring Cloth Sails (SailCloth): tension-only woven cloth driven by VLM Δp,
##     real boom/gaff rotational dynamics + grootschoot & fokkenschoot tensions, piekeval (twist),
##     onderlijk (camber), and fok-leioog (slot geometry), plus local front-of-sail luffing & backwinding.
##  3. 3D Waterline-Clipped Hull Hydrostatics (HullHydrostatics): 174 oriented hull triangles built from the
##     58 real Lelievlet stations, exact 2/3-depth center of pressure over live Gerstner waves,
##     dynamic 3D crew weight CG & inertia with scramble speed, bow-down "blok" drag, transom drag,
##     continuous open-boat gunwale flooding + Free-Surface Effect ("vrij vloeistofoppervlak") + bailing.
##  4. VletSim Naval Hydrodynamics: ITTC-1957 viscous drag, Delft Systematic Yacht Hull Series Froude
##     wave-making resistance, JONSWAP + Faltinsen-Fujii-Takahashi added wave resistance, 3D mirror-plane
##     foils (centreboard, lateral hull, rudder with high-heel ventilation), 6-strip cross-flow hull drag,
##     Prandtl centreboard->rudder downwash, local rudder inflow, Munk moment, and landSDF grounding.
##
## World axes (Godot): +X = East, +Y = Up, -Z = North (+Z = South).
## Boat local axes: +X = Bow, +Y = Up, +Z = Starboard (-Z = Port).

const G := 9.81
const RHO_W := 1000.0
const RHO_A := 1.225
const NU_W := 1.14e-6

# Sub-solvers
var vlm: SailVLM = SailVLM.new()
var main_cloth: SailCloth = SailCloth.new()
var jib_cloth: SailCloth = SailCloth.new()
var hydro: HullHydrostatics = HullHydrostatics.new()

# Loaded vlet_physics.json parameters & derived hydrostatics
var cfg: Dictionary = {}
var mass: float = 900.0
var x_cg_vs: float = 2.75
var z_wl: float = 0.295
var draft_body: float = 0.29   # live draft at midships along the boat's vertical (m)
var lwl: float = 4.06
var bwl: float = 1.54
var s_nat: float = 5.73
var m_x: float = 945.0
var m_y: float = 1350.0
var i_z_vs: float = 2460.0
var i_x_vs: float = 346.0
var c_roll: float = 500.0
# Rudder stock geometry in the boat-model frame (+X bow, +Y up, +Z starboard).
var rudder_stock_point_model: Vector3 = Vector3(-2.56, 0.319, 0.0)
var rudder_stock_axis_model: Vector3 = Vector3(-0.597, 0.802, 0.0).normalized()
## Roer en helmstok als puntmassa's [kg, zwaartepunt (model, roer midden), volume m3, deel onder water]:
## handboek blz. 40 (roerblad staal 520 x 410 x 5,5 mm, roerkoning 1" gaspijp x 1050, houder helmstok 250 x 160 x 2)
## met volumes en zwaartepunten uit het 3D-model (objecten 173, 174, 175/176, 138; staal 7850, oregon pine 530 kg/m3).
const ROER_MASSA := [
	[8.9, Vector3(-2.633, -0.085, 0.0), 0.00113, 0.72],   # roerblad, 0,137 van ~0,19 m2 onder water
	[6.0, Vector3(-2.604, 0.304, 0.0), 0.00077, 0.0],     # roerkoning en vingerlingen
	[1.3, Vector3(-2.783, 0.741, 0.0), 0.00016, 0.0],     # houder voor de helmstok
	[0.6, Vector3(-2.493, 0.807, 0.0), 0.00115, 0.0],     # helmstok
]
## Per boottype (config, zie _lees_boottype); zonder die velden gelden de maten van de lelievlet.
var soort := "vlet"
var roer_massa: Array = ROER_MASSA
var roer_traagheid := 2.5        # kg m2 van blad en helmstok om de roeras
var hull_half_len := HULL_HALF_LEN
var hull_half_beam := HULL_HALF_BEAM
## Optionele exacte romprand-contour (lokaal: x = +boeg, y = +stuurboord) voor nauwkeurige
## steiger-/obstakelbotsdetectie zonder het ronde capsule-luchtkussen vóór een spitse boeg.
var hull_outline: PackedVector2Array = PackedVector2Array()
var wrik_x := -2.38
## Zwaarden naast elkaar: afstand tot de hartlijn (m, + = stuurboord). De vlet heeft er een in het midden, de schouw
## twee zijzwaarden. zwaard_standen = hoe ver elk zwaard neer staat (0 op .. 1 neer).
var zwaard_dwars := PackedFloat64Array([0.0])
var zwaard_standen := PackedFloat64Array([1.0])
var _zwaard_sep := PackedFloat64Array([0.0])
var roer_gewicht_moment := 0.0   # Nm om de roeras door het gewicht van roer en helmstok (diagnose)
const HAND_W := 12.0             # 1/s, how briskly the helmsman's arm follows the chosen helm angle
const ROER_CP_DRAAI := -1.0  # draairichting van het roerblad om de as t.o.v. roer_vs (getest: zie tests)
var rudder_sep: float = 0.0     # 0 = stroming ligt aan, 1 = roer overtrokken (vorige stap); schuift het drukpunt 25% -> 50% koorde
var board_sep: float = 0.0       # 0 = flow attached on the centreboard, 1 = stalled (previous step)
var rudder_sep_dyn: float = 0.0   # lagged separation of the rudder (dynamic stall, Leishman-Beddoes T_f)
var rudder_nc_force: float = 0.0  # non-circulatory (added-mass) blade force, N
var roer_water_m3s: float = 0.0   # water the blade sweeps aside by turning relative to the boat, m3/s (0 = helm held still)
var roer_pompkracht := Vector2.ZERO   # N, part of the rudder force caused by that sweep (forward, to port); 0 with the helm held
var rudder_pitch_deg: float = 0.0 # extra incidence from the blade's own rotation, deg
var rudder_stock_moment_Nm: float = 0.0
var golf_segmenten: Array = []

# Dynamic 6-DOF state
var pos: Vector3 = Vector3(0.0, 0.04, 0.0)
var yaw: float = 0.0            # Godot Y-rot: 0 = bow East (+X), +PI/2 = bow North (-Z)
var pitch: float = 0.0          # Nose-up pitch about local +Z (+ = bow up, - = bow down!)
var phi: float = 0.0            # Heel about local +X (+ = heeled to starboard, - = port)

var u: float = 0.0              # Surge velocity along bow (+X, m/s)
var v: float = 0.0              # Sway velocity along port (-Z, m/s)
var r: float = 0.0              # Yaw rate about +Y (+ = turning port, rad/s)
var p_roll: float = 0.0         # Roll rate d(phi)/dt (rad/s)
var vy: float = 0.0             # Heave velocity (+Y up, m/s)
var q_pitch: float = 0.0        # Pitch rate d(pitch)/dt (rad/s)

# Sail, rudder, trim, crew smoothed states
var zeilkant_main: int = -1     # VletSim sign: -1 = starboard (+Z), +1 = port (-Z)
var zeilkant_jib: int = -1
var boom: float = 0.3           # Visual/compass boom angle (rad, + = starboard)
var jib: float = 0.3            # Visual/compass jib angle (rad, + = starboard)
var rudder: float = 0.0         # -1..1 (+ = turn starboard)
var rudder_max_angle_rad: float = deg_to_rad(85.0)
var free_helm_drive := 0.0
var _prev_jib_mode := "normal"
var fok_over := false            # the hauled jib sheet is the windward one: the jib stands aback
var free_helm_added_inertia := 0.0
var rudder_rate: float = 0.0
var rudder_accel: float = 0.0
var _prev_roer_vs: float = 0.0
var _prev_roer_rate: float = 0.0
var board: float = 1.0
var sheet: float = 0.45
var jib_sheet: float = 0.45
var piekeval: float = 0.55
## Hoe ver de zeilen gehesen zijn (1 = top, 0 = gestreken). Volgt de inputs "main_hoist" / "jib_hoist"
## met een realistische snelheid: strijken ~2 s (val vieren), hijsen ~4 s.
var main_hoist: float = 1.0
var jib_hoist: float = 1.0
## Reven (rolrif, input "rif"): zoveel slagen zit het grootzeil om de giek. Een rif is een slag; 0 = heel zeil, rif_max = meest gereefd.
var rif: float = 0.0
## Stormfok (input "stormfok"): welke fok er nu aan het voorstag zit. Wisselen kan alleen met de fok beneden.
var stormfok := false
var fok_wissel_t := 0.0            # s, zo lang zijn ze nog bezig met de andere fok
var rif_max := 0                   # meeste slagen om de giek (config "reven"); 0 = deze boot kan niet reven
var _reven := {}
var _rif_tijd := 4.0               # s per slag
var _fok_tijd := 8.0
var _zakt_kg := 0.0                # gaffel en doek dat bij het reven mee omlaag gaat
var _opp_groot := 0.0
var _fokken: Array = []            # [gewone fok, stormfok]: elk [hals, top, schoothoek, oppervlak m2]
const STRIKE_RATE := 0.5
const HOIST_RATE := 0.25
## Zeilkracht (boot-lokaal, N) na strijken; voor uitleg-pijlen.
var sail_force_vec: Vector3 = Vector3.ZERO
var outhaul: float = 0.50
var jib_lead: float = 0.45
var crew_trim_x: float = 0.0
var crew_hike_z: float = 0.0
var crew_count: int = 2
var _actual_crew_trim_x: float = 0.0
var _actual_crew_hike_z: float = 0.0
var auto_hike: bool = true
var rudder_ventilation: float = 0.0
var awa_leeway_shift_deg: float = 0.0
var twa_deg: float = 0.0
## Voor het kompas en het scherm: de wind op de plek van de boot zelf (met draaiingen, vlagen en de wind van andere boten).
var wind_van: float = 0.0          # rad, kompasrichting waar de ware wind vandaan komt
var schijn_hoek: float = 0.0       # rad t.o.v. de boeg, + = van stuurboord: ware wind min vaart en verlijeren
var boom_in_water: bool = false
var effective_draft_m: float = 0.72
var last_orb_surge: float = 0.0

var _aw_init: bool = false
var awx_world: float = 0.0
var awz_world: float = 0.0
var _last_ws_eff: float = 6.2
var _last_w_dir_local: Vector3 = Vector3(-1.0, 0.0, 0.0)
var _last_vel_local: Vector3 = Vector3.ZERO
var _last_omega_local: Vector3 = Vector3.ZERO
var _last_basis: Basis = Basis.IDENTITY
var _vlm_counter: int = 0
var _vlm_aic_counter: int = 0
var vlm_rhs_stride: int = 2     # Fast cached-LU RHS VLM solve at 30 Hz (when dt=1/60)
var vlm_aic_stride: int = 6     # Full Biot-Savart AIC + LU rebuild at 10 Hz (when dt=1/60)

# Outputs for HUD, compass, visuals, and tests
var fa: float = -1.0
var fr: float = 0.0
var side: float = 1.0
var jside: float = 1.0
var aoa: float = 0.0
var jaoa: float = 0.0
var flap: float = 0.0
var jflap: float = 0.0
var sail_force: float = 0.0
var main_f: float = 0.0
## Yaw moment per source (Nm, + = turn to port), filled each step for diagnosis.
var yaw_parts: Dictionary = {}
var jib_f: float = 0.0
var drive: float = 0.0
var heel: float = 0.0
var leeway: float = 0.0
var board_load: float = 0.0
var ce: float = 0.3
var clr: float = 0.2
var lat_force: float = 0.0
var board_side_force: float = 0.0  # N, horizontal sideways force of the centreboard (+ = to port); diagnostic for ExplainOverlays
var rudder_side_force: float = 0.0 # N, horizontal sideways force of the rudder (+ = to port); diagnostic for ExplainOverlays
var stall_main: bool = false
var stall_jib: bool = false
var on_land: bool = false
## WP-3.3 — Vaste obstakels zoals steigers, gezet door het parkoers (CourseMode/DockChecker):
## [{"a": Vector2, "b": Vector2, "r": float}] = capsule in wereld-XZ (x = Oost, y = wereld-Z), r = halve breedte (m).
var obstacles: Array = []
## Vaste obstakels van de wereld (kademuren, steigers en afgemeerde boten bij Maasgroep 18,
## uit MaasgroepSite.obstacles()). Zelfde formaat als `obstacles`; parkoersen laten deze staan.
var static_obstacles: Array = []
## Jachthavens (Havens): honderden steigers en boten, per vak op te vragen met bij(x, z). null = geen.
var havens: Havens = null
## Lijnen die aan de boot trekken (sleeplijn, anker): [[punt boot-lokaal, kracht wereld in N], ...]
var trek: Array = []
## Is (x, z) toch water, ook al is het op de kaart land? (func(x, z) -> bool; het haventje met de botenhelling)
var water_override := Callable()
## Andere zeilboten in de buurt, [{x, z, yaw}] in de Godot-wereld. Hun zeilen verstoren de wind die jouw
## zeilen voelen (Gentry 1971: lijboeg, vuile wind, voor de boeg; P4Fleet). Leeg = vrije wind.
var fleet: Array = []
var fleet_zone := ""        # in welke verstoorde zone van een andere boot je zit ("" = vrije wind)
var fleet_speed := 1.0      # windsnelheid t.o.v. vrije wind
var fleet_shift_deg := 0.0  # windrichting t.o.v. vrije wind (+ = ruimer)
## WP-3.3 — Botsing-uitlezing (alleen gemeten, verandert niets aan de fysica zelf):
## naderingssnelheid loodrecht op de steiger/wal (m/s) bij de laatste nieuwe aanraking.
## Luistert mee met botsingen en meet hoe hard ze zijn, voor blijvende schade (SchadeMeter). null = niemand luistert.
var meter: SchadeMeter = null
signal impact(speed: float, kind: String, point: Vector2)
var _stoten: Array = []
var impact_speed: float = 0.0
var impact_kind: String = ""        # "steiger" | "wal"
var impact_count: int = 0           # +1 bij elke nieuwe aanraking
var in_contact: bool = false        # raakt nu een steiger
const SCHEG := 0.08                 # m, zo ver steekt de scheg onder de kiel
var grond_zwaard: float = 0.0       # m, zo diep zit het zwaard in de bodem (alleen op kaarten met een dieptekaart)
var grond_romp: float = 0.0         # m, hetzelfde voor de romp: boven 0 zit je aan de grond
var contact_force: float = 0.0      # N, huidige duwkracht van steiger(s)
var wrik_kracht: float = 0.0        # N, stuwkracht van de wrikriem (0 als je niet wrikt, < 0 = achteruit of afduwen)
var afduw_t: float = 0.0            # s, zo lang kun je na de laatste aanraking nog afduwen
const AFDUW_N := 280.0
const AFDUW_NA := 1.5
# ---- Roeien: twee roeiers naast elkaar op de voorste doft, elk met een riem van 3,12 m (het model van de vlet) ----
const ROEI_DOL := Vector2(-0.02, 0.87)      # m, de dollen: x, en z aan stuurboord
const ROEI_BINNEN := 0.645                  # m van de dol tot het midden van zijn twee handen, plat gemeten: de riem ligt schuin
const ROEI_BUITEN := 1.85                   # m van de dol tot het midden van het blad onder water
const ROEI_BLAD := 0.105                    # m2, Cd x oppervlak: 0,70 m blad van gemiddeld 0,10 m breed in het water, Cd 1,5
const ROEI_UITSLAG := 0.44                  # rad naar voren en naar achteren: 0,55 m aan het handvat
const ROEI_N := 350.0                       # N die een roeier aan een stilstaand handvat trekt; hoe sneller het gaat, hoe minder
const ROEI_VLUG := 3.0                      # m/s, zo snel kan hij het handvat zonder weerstand trekken
const ROEI_TERUG := 1.15                    # s om het blad door de lucht terug te brengen
const ROEI_STRIJK := 0.6                    # deel van de kracht dat overblijft als hij het handvat van zich af duwt
const WRIKKER_WIND := 0.40                  # m2, zoveel meer wind vangt de stuurman als hij staat te wrikken
var roei_kracht: float = 0.0        # N naar voren van de twee riemen samen
var roei_x: float = 0.5             # waar het handvat is: 0 ver naar achteren in de boot (inpik), 1 bij zijn buik (uitpik)
var roei_diep: bool = false         # de bladen zijn in het water
var roei_draai: float = 0.0         # rad/s van de riemen om de dol
var _roei_t: float = 0.0            # s dat het blad al door de lucht teruggaat
var _roei_van: float = 0.5
var _was_on_land: bool = false
var flooded: bool = false
var crew_side: float = 1.0
var mast_x_local: float = 0.895

var telemetry: Dictionary = {}

## WP-3.3 — Romp als capsule voor steigerbotsingen (m) en de "fender"-veer van de steiger.
const HULL_HALF_LEN := 2.2
const HULL_HALF_BEAM := 0.8
const DOCK_K := 30000.0          # N/m
const DOCK_C := 3500.0           # N/(m/s) loodrecht
const DOCK_FRICTION_C := 900.0   # N/(m/s) langs de steiger, max 0,4 × normaalkracht


func load_config(path: String = "res://data/vlet_physics.json") -> bool:
	if not FileAccess.file_exists(path):
		push_error("BoatPhysics: missing %s" % path)
		return false
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("BoatPhysics: invalid JSON in %s" % path)
		return false
	cfg = parsed
	_lees_boottype()
	recalculate()
	return true


## Maten die per boottype anders zijn. De rekenregels zelf zijn voor elke boot gelijk.
func _lees_boottype() -> void:
	soort = str(cfg.get("soort", "vlet"))
	var romp: Dictionary = cfg.get("romp", {})
	hull_half_len = float(romp.get("half_len", HULL_HALF_LEN))
	hull_half_beam = float(romp.get("half_breed", HULL_HALF_BEAM))
	hull_outline = PackedVector2Array()
	if romp.has("contour"):
		for pt in romp["contour"]:
			if pt is Array and (pt as Array).size() >= 2:
				hull_outline.append(Vector2(float(pt[0]), float(pt[1])))
	wrik_x = float(romp.get("wrik_x", -2.38))
	var roer: Dictionary = cfg["aanhangsels"]["roer"]
	roer_traagheid = float(roer.get("traagheid", 2.5))
	roer_massa = ROER_MASSA
	if roer.has("delen"):
		roer_massa = []
		for d: Array in roer["delen"]:
			roer_massa.append([float(d[0]), Vector3(float(d[1][0]), float(d[1][1]), float(d[1][2])), float(d[2]), float(d[3])])
	zwaard_dwars = PackedFloat64Array(cfg["aanhangsels"]["zwaard"].get("dwars_m", [0.0]))
	_zet_zwaarden(1.0)


## Zijzwaarden: alleen aan lij neer, het loefzwaard gaat op.
func _zwaard_doel(k: int, stand: float) -> float:
	return stand if zwaard_dwars.size() == 1 or zwaard_dwars[k] * -float(zeilkant_main) > 0.0 else 0.0


func _zet_zwaarden(stand: float) -> void:
	board = stand
	zwaard_standen.resize(zwaard_dwars.size())
	_zwaard_sep.resize(zwaard_dwars.size())
	_zwaard_sep.fill(0.0)
	for k in zwaard_dwars.size():
		zwaard_standen[k] = _zwaard_doel(k, stand)


func init_geometry(model: ModelData) -> void:
	var mm: Dictionary = model.meta
	var hinge: Array = mm.get("hinge", [[-2.255, -0.091, 0.0], [-2.865, 0.729, 0.0]])
	var hinge_a := Vector3(float(hinge[0][0]), float(hinge[0][1]), float(hinge[0][2]))
	var hinge_b := Vector3(float(hinge[1][0]), float(hinge[1][1]), float(hinge[1][2]))
	rudder_stock_point_model = hinge_a.lerp(hinge_b, 0.5)
	rudder_stock_axis_model = (hinge_b - hinge_a).normalized()
	mast_x_local = float(mm.get("mastX", 0.895))
	var mast_foot := float(mm.get("mastFoot", -0.17))
	var mast_len := float(mm.get("mastLen", 5.388))
	var mast_top := mast_foot + mast_len
	# Real rig (data/vlet_physics.json "tuig", measured in the new 3D model)
	var tuig: Dictionary = cfg.get("tuig", {})
	var boom_y := float(tuig.get("giek_y", 0.95))
	var boom_len := float(tuig.get("giek_lengte_achter_mast", float(mm.get("boomLen", 2.88)) - 0.12))
	var gaff_len := float(tuig.get("gaffel_lengte", float(mm.get("gaffLen", 2.84)) - 0.10))
	var throat_y := float(tuig.get("gaffel_y", mast_foot + mast_len * 0.71)) - boom_y
	var stem_arr: Array = mm.get("stem", [2.855, 0.754, 0.0])
	var stem := Vector3(float(stem_arr[0]), float(stem_arr[1]), float(stem_arr[2]))

	vlm.configure(5, 4, 6, 5)
	var zeilen: Dictionary = cfg.get("zeilen", {})
	vlm.spec_area_main = float(zeilen.get("grootzeil", {}).get("oppervlak_m2", 0.0))
	vlm.spec_area_jib = float(zeilen.get("fok", {}).get("oppervlak_m2", 0.0))
	main_cloth.gaff_base_angle = deg_to_rad(float(tuig.get("gaffel_hoek_gr", 54.0)))
	main_cloth.luff_off = float(tuig.get("voorlijk_achter_mast", 0.10))
	main_cloth.foot_dy = float(tuig.get("onderlijk_boven_giek", 0.028))
	main_cloth.head_dy = float(tuig.get("bovenlijk_onder_gaffel", 0.027))
	main_cloth.losse_broek = bool(tuig.get("losse_broek", false))
	main_cloth.kop_kromming = tuig.get("bovenlijk_kromming", [])
	main_cloth.giek_traagheid = float(tuig.get("giek_traagheid", 24.0))
	main_cloth.schoot_arm = float(tuig.get("schoot_arm", 1.30))
	main_cloth.gaffel_traagheid = float(tuig.get("gaffel_traagheid", 8.0))
	main_cloth.init_mainsail(5, 4, mast_x_local, boom_y, boom_len, throat_y, gaff_len)
	var jib_t := Vector3(stem.x - 0.04, stem.y + 0.02, 0.0)
	var jib_h := jib_t.lerp(Vector3(mast_x_local + 0.04, mast_top - 0.10, 0.0), 0.97)
	var jib_c := Vector3(1.25, 0.95, 0.0)
	# Real jib corners (data/vlet_physics.json zeilen.fok.hoekpunten_xz: hals, top, schoothoek in model
	# metres, x from the transom, z up): game x = x - 2.85, y = z - 0.291. The clew sits almost straight
	# above the sheet lead on the gunwale, so the sheet pulls the leech down instead of only aft.
	var fok_cfg: Dictionary = cfg.get("zeilen", {}).get("fok", {})
	var hp: Array = fok_cfg.get("hoekpunten_xz", [])
	var corners := ModelData.jib_geometry(hp, bool(fok_cfg.get("langs_voorstag", false)))
	if not corners.is_empty():
		jib_t = corners[0]
		jib_h = corners[1]
		jib_c = corners[2]
	_reven = cfg.get("reven", {})
	rif_max = int(_reven.get("slagen_max", 0))
	_rif_tijd = float(_reven.get("slag_s", 4.0))
	_fok_tijd = float(_reven.get("fok_wissel_s", 8.0))
	_zakt_kg = float(_reven.get("gaffel_en_doek_kg", 0.0))
	_opp_groot = vlm.spec_area_main
	_fokken = [[jib_t, jib_h, jib_c, vlm.spec_area_jib]]
	var storm: Dictionary = zeilen.get("stormfok", {})
	if not storm.is_empty():
		_fokken.append(stormfok_vorm(_fokken[0], storm))
	jib_cloth.init_jib(6, 5, jib_t, jib_h, jib_c)
	var oog: Array = tuig.get("fokleioog", [])
	if oog.size() == 3:
		jib_cloth.lead_oog = Vector3(float(oog[0]), float(oog[1]), float(oog[2]))
	jib_cloth.dolboord = tuig.get("dolboord", [])
	jib_cloth.build_sheet_table()

	hydro.build_from_model(model, cfg)
	mass = hydro.total_mass


static func _interp(x: float, xs: Array, ys: Array) -> float:
	var n := xs.size()
	if n < 2:
		return float(ys[0]) if ys.size() > 0 else 0.0
	var i := 0
	if x <= float(xs[0]):
		i = 0
	elif x >= float(xs[n - 1]):
		i = n - 2
	else:
		for j in range(n - 1):
			if float(xs[j]) <= x:
				i = j
	var denom := float(xs[i + 1]) - float(xs[i])
	var t := (x - float(xs[i])) / denom if absf(denom) > 1e-12 else 0.0
	return float(ys[i]) + t * (float(ys[i + 1]) - float(ys[i]))


## Resultant aerodynamic centre in the sail plane z=0. The yaw moment is about CG.
## F_port = -F_z in the Godot boat frame (+Z = starboard).
static func resultant_lateral_centre_x(cg_x: float, cg_z: float, force: Vector3, moment: Vector3, fallback_x: float, min_lateral_force: float = 1.0) -> Dictionary:
	var f_port := -force.z
	if absf(f_port) < min_lateral_force:
		return {"x": fallback_x, "defined": false, "lateral_force": f_port}
	# M_y = (z_app - z_G) F_x + (x_app - x_G) F_port; z_app = 0.
	var x_app := cg_x + (moment.y + cg_z * force.x) / f_port
	return {"x": x_app, "defined": true, "lateral_force": f_port}


## Resultant hydrodynamic lateral centre in the horizontal plane.
## yaw_moment = Σ[(x_i-x_G) F_port,i - y_i F_x,i], so add Σ(y_i F_x,i) before dividing.
static func lateral_resistance_centre_x(cg_x: float, lateral_force_port: float, yaw_moment: float, lateral_fx_moment: float, fallback_x: float, min_lateral_force: float = 1.0) -> Dictionary:
	if absf(lateral_force_port) < min_lateral_force:
		return {"x": fallback_x, "defined": false, "lateral_force": lateral_force_port}
	return {"x": cg_x + (yaw_moment + lateral_fx_moment) / lateral_force_port, "defined": true, "lateral_force": lateral_force_port}


## Instantaneous centre of rotation (ICR) for planar body motion.
## Local convention: +x forward, +y port; x/y are relative to the centre of gravity.
static func instantaneous_centre_of_rotation(u_forward: float, v_port: float, yaw_rate: float, min_yaw_rate: float = 0.02) -> Dictionary:
	if absf(yaw_rate) < min_yaw_rate:
		return {"defined": false, "x": 0.0, "y_port": 0.0, "radius": 0.0}
	var x_icr := -v_port / yaw_rate
	var y_icr := u_forward / yaw_rate
	return {"defined": true, "x": x_icr, "y_port": y_icr, "radius": sqrt(u_forward * u_forward + v_port * v_port) / absf(yaw_rate)}


# Port-positive helm. Use the full inflow direction for force projection and
# the nearest blade edge for incidence, including sternway and lateral drift.
static func rudder_incidence(forward: float, port: float, helm: float, downwash: float) -> float:
	if forward * forward + port * port < 1e-8:
		return 0.0
	return wrapf(atan2(port, forward) + helm - downwash, -PI * 0.5, PI * 0.5)


## Water mass [kg] that moves along with a plate of this chord and immersed depth, broadside on. The surface is a
## mirror plane, so half of a plate of 2 x depth. Rectangular plate, a = short side, b = long side:
## K rho pi/4 a^2 b, with K a fit through b/a = 1: 0.58, 2: 0.76, 4: 0.87
## (DNV-RP-C205 app. D, quoted from memory; the table could not be checked online).
static func plaat_meewater(koorde: float, diepte: float) -> float:
	var kort := minf(koorde, 2.0 * diepte)
	var lang := maxf(koorde, 2.0 * diepte)
	if kort <= 0.0:
		return 0.0
	return 0.5 * RHO_W * PI * 0.25 * kort * kort * lang / (1.0 + 0.727 * pow(kort / lang, 1.15))


static func _vleugel_coefficienten(alpha: float, ar: float, clmax: float, cd0: float, eff: float) -> Vector2:
	var s := 1.0 if alpha >= 0.0 else -1.0
	var a := absf(alpha)
	var cl_a := TAU * ar / (ar + 2.0)
	var cl_aan := clmax * tanh(cl_a * a / maxf(clmax, 1e-6))
	var cd_aan := cd0 + (cl_aan * cl_aan) / (PI * ar * eff)
	var a_st := clmax / cl_a + deg_to_rad(3.0)
	var w_exp := clampf(-(a - a_st) / deg_to_rad(3.0), -40.0, 40.0)
	var w := 1.0 / (1.0 + exp(w_exp))
	var cn := 1.2 * sin(minf(a, PI))
	var cl := (1.0 - w) * cl_aan + w * cn * cos(a)
	var cd := (1.0 - w) * cd_aan + w * (cn * sin(a) + cd0)
	return Vector2(s * cl, cd)


## Which jib sheet is hauled now, as jib_mode: "sb" (starboard) or "bb" (port).
func fok_kant() -> String:
	return "sb" if zeilkant_jib == -1 else "bb"


## Does the jib stand aback with this jib_mode? For "sb"/"bb" that depends on the wind.
func fok_staat_bak(jib_mode: String) -> bool:
	return jib_mode == "bak" or ((jib_mode == "sb" or jib_mode == "bb") and fok_over)


## The player sails with one sheet of their own choice: pin the side the jib is on now, once there is wind in it.
func kies_fok_kant(inp: Dictionary) -> void:
	if _aw_init and str(inp.get("jib_mode", "normal")) == "normal" and float(inp.get("jib_hoist", 1.0)) > 0.5:
		inp["jib_mode"] = fok_kant()


## Let go of the hauled jib sheet and take the one on the other side.
func wissel_fok(inp: Dictionary) -> String:
	var m := str(inp.get("jib_mode", "normal"))
	var nu := m if m == "sb" or m == "bb" else fok_kant()
	inp["jib_mode"] = "bb" if nu == "sb" else "sb"
	return inp["jib_mode"]


## Centreboard geometry for board position b (0 up .. 1 down), interpolated from the config table:
## [area below the keel m2, depth below the keel m, x centre of pressure, x blade centre].
static func zwaard_stand(standen: Array, b: float) -> PackedFloat32Array:
	var k := 0
	while k < standen.size() - 2 and b > float(standen[k + 1][0]):
		k += 1
	var f := clampf((b - float(standen[k][0])) / (float(standen[k + 1][0]) - float(standen[k][0])), 0.0, 1.0)
	var uit := PackedFloat32Array()
	for i in range(1, 5):
		uit.append(lerpf(float(standen[k][i]), float(standen[k + 1][i]), f))
	return uit


## Same coefficients, with the stall weight w (0 attached .. 1 separated) given from outside
## (dynamic stall: a lagged separation instead of the static one).
static func _vleugel_coefficienten_w(alpha: float, ar: float, clmax: float, cd0: float, eff: float, w: float) -> Vector2:
	var s := 1.0 if alpha >= 0.0 else -1.0
	var a := absf(alpha)
	var cl_a := TAU * ar / (ar + 2.0)
	var cl_aan := clmax * tanh(cl_a * a / maxf(clmax, 1e-6))
	var cd_aan := cd0 + (cl_aan * cl_aan) / (PI * ar * eff)
	var cn := 1.2 * sin(minf(a, PI))
	var ww := clampf(w, 0.0, 1.0)
	var cl := (1.0 - ww) * cl_aan + ww * cn * cos(a)
	var cd := (1.0 - ww) * cd_aan + ww * (cn * sin(a) + cd0)
	return Vector2(s * cl, cd)


## Stall weight used in _vleugel_coefficienten: 0 = attached flow, 1 = fully separated (flat plate).
static func _overtrek_fractie(alpha: float, ar: float, clmax: float) -> float:
	var cl_a := TAU * ar / (ar + 2.0)
	var a_st := clmax / cl_a + deg_to_rad(3.0)
	return 1.0 / (1.0 + exp(clampf(-(absf(alpha) - a_st) / deg_to_rad(3.0), -40.0, 40.0)))


static func _bessel_i1(x: float) -> float:
	if x < 3.75:
		var t := pow(x / 3.75, 2.0)
		return x * (0.5 + t * (0.87890594 + t * (0.51498869 + t * (0.15084934 + t * (0.02658733 + t * (0.00301532 + t * 0.00032411))))))
	var t := 3.75 / x
	return exp(x) / sqrt(x) * (0.39894228 + t * (-0.03988024 + t * (-0.00362018 + t * (0.00163801 + t * (-0.01031555 + t * (0.02282967 + t * (-0.02895312 + t * (0.01787654 - t * 0.00420059))))))))


static func _bessel_k1(x: float) -> float:
	var xs := maxf(x, 1e-6)
	if xs <= 2.0:
		var t := pow(xs / 2.0, 2.0)
		return log(xs / 2.0) * _bessel_i1(xs) + (1.0 / xs) * (1.0 + t * (0.15443144 + t * (-0.67278579 + t * (-0.18156897 + t * (-0.01919402 + t * (-0.00110404 - t * 0.00004686))))))
	var t := 2.0 / xs
	return exp(-xs) / sqrt(xs) * (1.25331414 + t * (0.23498619 + t * (-0.03655620 + t * (0.01504268 + t * (-0.00780353 + t * (0.00325614 - t * 0.00068245))))))


static func _golfgetal(omega: float, diepte: float) -> float:
	var k := omega * omega / G
	for _i in range(20):
		var th := tanh(k * diepte)
		var f := G * k * th - omega * omega
		var df := G * th + G * k * diepte * (1.0 - th * th)
		if absf(df) < 1e-12:
			break
		k -= f / df
	return maxf(k, 1e-4)


static func golven_uit_wind(u_wind: float, strijklengte: float, ref_hoogte: float = 4.0, exponent: float = 0.11) -> Vector2:
	var u10 := maxf(0.3, u_wind * pow(10.0 / ref_hoogte, exponent))
	var x_dim := maxf(1.0, G * maxf(strijklengte, 1.0) / (u10 * u10))
	var hs := minf(0.0016 * sqrt(x_dim), 0.2433) * u10 * u10 / G
	var wp := maxf(22.0 * pow(x_dim, -0.33), 0.855) * G / u10
	return Vector2(hs, TAU / wp)


func recalculate() -> void:
	var m_cfg: Dictionary = cfg["massa"]
	mass = float(m_cfg["casco_kg"]) + float(m_cfg["tuigage_kg"])
	for b in m_cfg["bemanning"]:
		mass += float(b["kg"])
	var h_cfg: Dictionary = cfg["hydrostatica"]
	var tab: Array = h_cfg["tabel"].duplicate()
	tab.sort_custom(func(a, b): return float(a["massa_kg"]) < float(b["massa_kg"]))
	var mk: Array = []; var wl_a: Array = []; var lwl_a: Array = []; var bwl_a: Array = []; var awp_a: Array = []
	for row in tab:
		mk.append(float(row["massa_kg"]))
		wl_a.append(float(row["waterlijn_z"]))
		lwl_a.append(float(row["lwl"]))
		bwl_a.append(float(row["bwl"]))
		awp_a.append(float(row["waterlijnoppervlak"]))
	z_wl = _interp(mass, mk, wl_a)
	lwl = _interp(mass, mk, lwl_a)
	bwl = _interp(mass, mk, bwl_a)
	s_nat = float(h_cfg["nat_oppervlak_factor"]) * _interp(mass, mk, awp_a)

	var d_cfg: Dictionary = cfg["dynamica"]
	m_x = mass * (1.0 + float(d_cfg["toegevoegde_massa_vooruit"]))
	m_y = mass * (1.0 + float(d_cfg["toegevoegde_massa_opzij"]))
	i_z_vs = mass * pow(float(d_cfg["gyratiestraal_gieren_m"]), 2.0) * 1.3
	i_x_vs = mass * pow(float(d_cfg["gyratiestraal_hellen_m"]), 2.0)
	c_roll = 2.0 * float(d_cfg["helldemping_ratio"]) * sqrt(maxf(1.0, mass * G * 0.72 * i_x_vs))

	golf_segmenten.clear()
	if cfg.has("golven"):
		var wl_xy: Array = cfg["golven"]["waterlijn_xy"]
		var rand: Array[Vector2] = []
		for pt in wl_xy:
			rand.append(Vector2(float(pt[0]), float(pt[1])))
		for idx in range(wl_xy.size() - 1, -1, -1):
			var pt: Array = wl_xy[idx]
			rand.append(Vector2(float(pt[0]), -float(pt[1])))
		var rlen := rand.size()
		for i in range(rlen):
			var p0 := rand[i]
			var p1 := rand[(i + 1) % rlen]
			var dl := p0.distance_to(p1)
			if dl < 1e-6:
				continue
			var tx := (p1.x - p0.x) / dl
			var ty := (p1.y - p0.y) / dl
			golf_segmenten.append({"xm": 0.5 * (p0.x + p1.x), "ym": 0.5 * (p0.y + p1.y), "tx": tx, "ty": ty, "nx": ty, "ny": -tx, "dl": dl})


func _wind_op_hoogte(v_ref: float, h: float) -> float:
	var w_cfg: Dictionary = cfg["wind"]
	return v_ref * pow(maxf(0.3, h) / float(w_cfg["referentiehoogte_m"]), float(w_cfg["profiel_exponent"]))


func _golfkracht(hs: float, tp: float, richting_lichaam: float, u_speed: float) -> Vector3:
	if hs <= 0.005 or tp <= 0.05 or golf_segmenten.is_empty():
		return Vector3.ZERO
	var gv: Dictionary = cfg["golven"]
	var kx := -cos(richting_lichaam)
	var ky := -sin(richting_lichaam)
	var g1 := Vector3.ZERO
	var g2 := Vector3.ZERO
	for seg in golf_segmenten:
		var kn: float = kx * float(seg["nx"]) + ky * float(seg["ny"])
		if kn >= 0.0:
			continue
		var dl := float(seg["dl"])
		var tx := float(seg["tx"]); var ty := float(seg["ty"])
		var nx := float(seg["nx"]); var ny := float(seg["ny"])
		var xm := float(seg["xm"]); var ym := float(seg["ym"])
		var a1 := kn * kn * dl
		var a2 := (1.0 + tx * (tx * kx + ty * ky)) * dl
		var mom_arm := (xm - x_cg_vs) * ny - ym * nx
		g1.x -= a1 * nx; g1.y -= a1 * ny; g1.z -= a1 * mom_arm
		g2.x -= a2 * nx; g2.y -= a2 * ny; g2.z -= a2 * mom_arm

	var wp := TAU / tp
	var n_steps := int(gv["spectrum_stappen"])
	var gam := float(gv["spectrum_gamma"])
	var ratio := 3.5 / 0.7
	var ws: PackedFloat64Array = PackedFloat64Array()
	var dw: PackedFloat64Array = PackedFloat64Array()
	var vorm: PackedFloat64Array = PackedFloat64Array()
	ws.resize(n_steps); dw.resize(n_steps); vorm.resize(n_steps)
	var m0 := 0.0
	for i in range(n_steps):
		var fi := float(i); var fn := float(n_steps)
		var w := wp * 0.7 * pow(ratio, (fi + 0.5) / fn)
		var d_w := wp * 0.7 * (pow(ratio, (fi + 1.0) / fn) - pow(ratio, fi / fn))
		var sg := 0.07 if w <= wp else 0.09
		var r_exp := exp(-pow(w - wp, 2.0) / (2.0 * sg * sg * wp * wp))
		var v_s := pow(w, -5.0) * exp(-1.25 * pow(wp / w, 4.0)) * pow(gam, r_exp)
		ws[i] = w; dw[i] = d_w; vorm[i] = v_s; m0 += v_s * d_w
	if m0 <= 1e-12:
		return Vector3.ZERO
	var schaal := hs * hs / 16.0 / m0
	var uv := maxf(u_speed, 0.0)
	var diepte := float(gv["waterdiepte_m"])
	var diepgang := float(gv["diepgang_m"])
	var f_res := Vector3.ZERO
	for i in range(n_steps):
		var w := ws[i]
		var za2 := 2.0 * vorm[i] * schaal * dw[i]
		var k := _golfgetal(w, diepte)
		var kd := k * diepgang
		var i1 := _bessel_i1(kd); var k1 := _bessel_k1(kd)
		var alfa := (PI * PI * i1 * i1) / maxf(PI * PI * i1 * i1 + k1 * k1, 1e-12)
		var c := 0.5 * RHO_W * G * za2 * alfa
		var snel := 2.0 * w * uv / G * maxf(0.0, -kx)
		if kx > 0.0:
			var fac := maxf(0.0, 1.0 - uv * kx * k / w)
			c *= fac * fac
		f_res += (g1 + g2 * snel) * c
	return f_res


func reset_state(start_x: float, start_z: float, compass_heading: float) -> void:
	pos = Vector3(start_x, 0.04, start_z)
	roei_x = 0.5
	roei_diep = false
	roei_draai = 0.0
	roei_kracht = 0.0
	_roei_t = 0.0
	yaw = PI * 0.5 - compass_heading
	pitch = 0.0
	phi = 0.0
	u = 0.0; v = 0.0; r = 0.0; p_roll = 0.0; vy = 0.0; q_pitch = 0.0
	boom = 0.0; jib = 0.0
	rudder = 0.0; rudder_rate = 0.0; rudder_accel = 0.0
	free_helm_drive = 0.0
	var ro_reset: Dictionary = cfg["aanhangsels"]["roer"]
	var koorde_reset := float(ro_reset["oppervlak_m2"]) / maxf(float(ro_reset["diepte_m"]), 0.05)
	free_helm_added_inertia = plaat_meewater(koorde_reset, float(ro_reset["diepte_m"])) * 0.25 * koorde_reset * koorde_reset   # estimate for the first step
	_prev_jib_mode = "normal"
	_prev_roer_vs = 0.0; _prev_roer_rate = 0.0
	board_sep = 0.0
	_zet_zwaarden(1.0)
	rudder_sep = 0.0; rudder_sep_dyn = 0.0; rudder_nc_force = 0.0; rudder_pitch_deg = 0.0
	_aw_init = false
	_vlm_counter = 0
	_vlm_aic_counter = 0
	vlm.invalidate_cache()
	_actual_crew_trim_x = crew_trim_x
	_actual_crew_hike_z = crew_hike_z
	hydro.water_in_boat_kg = 0.0
	rudder_ventilation = 0.0
	awa_leeway_shift_deg = 0.0
	flooded = false; on_land = false; heel = 0.0
	_was_on_land = false; in_contact = false; contact_force = 0.0; afduw_t = 0.0
	main_hoist = 1.0; jib_hoist = 1.0
	main_cloth.reset_to_side(1.0, piekeval, outhaul)
	jib_cloth.reset_to_side(1.0)


## Hoeken van de stormfok aan hetzelfde voorstag: korter voorlijk, korter onderlijk en een hogere schoothoek.
## Het oppervlak schaalt met de echte driehoek.
static func stormfok_vorm(fok: Array, c: Dictionary) -> Array:
	var hals: Vector3 = fok[0]
	var top := hals.lerp(fok[1], float(c["voorlijk_deel"]))
	var schoot: Vector3 = hals + ((fok[2] as Vector3) - hals) * float(c["onderlijk_deel"]) + Vector3.UP * float(c["schoothoek_hoger_m"])
	var deel := (top - hals).cross(schoot - hals).length() / ((fok[1] as Vector3) - hals).cross((fok[2] as Vector3) - hals).length()
	return [hals, top, schoot, float(fok[3]) * deel]


func kan_reven() -> bool:
	return rif_max > 0


func heeft_stormfok() -> bool:
	return _fokken.size() > 1


## Zoveel meter doek zit er na dit aantal slagen om de giek. Elke slag is iets langer dan de vorige, want de rol wordt dikker.
static func rif_lengte(slagen: float, reven: Dictionary) -> float:
	return PI * slagen * (float(reven["giek_dikte_m"]) + slagen * float(reven["doek_dikte_m"]))


## Zoveel slagen zitten er nu in. Zeil, zeilpunt, oppervlak en gewicht gaan mee.
func zet_rif(slagen: float) -> void:
	slagen = clampf(slagen, 0.0, rif_max)
	if slagen == rif:
		return
	rif = slagen
	main_cloth.zet_rif(rif_lengte(rif, _reven) if rif > 0.0 else 0.0)
	vlm.spec_area_main = _opp_groot * main_cloth.rif_deel()
	hydro.tuig_zakt = _zakt_kg * main_cloth.rif_m / maxf(hydro.rig_kg, 1.0)


## Meteen de andere fok aan het voorstag.
func zet_stormfok(aan: bool) -> void:
	aan = aan and heeft_stormfok()
	fok_wissel_t = 0.0
	if aan == stormfok or _fokken.is_empty():
		return
	stormfok = aan
	var f: Array = _fokken[int(aan)]
	vlm.spec_area_jib = float(f[3])
	jib_cloth.init_jib(6, 5, f[0], f[1], f[2])
	jib_cloth.build_sheet_table()
	if zeilkant_jib == 1:
		jib_cloth.reset_to_side(-1.0)
	vlm.invalidate_cache()
	_vlm_counter = 0
	_vlm_aic_counter = 0


## Reven en fok wisselen gaan stap voor stap. Geeft terug hoe ver de fok nu gehesen mag zijn.
func _reef_stap(input: Dictionary, dt: float) -> float:
	if kan_reven():
		zet_rif(move_toward(rif, clampf(float(input.get("rif", 0.0)), 0.0, rif_max), dt / _rif_tijd))
	var fok_op := float(input.get("jib_hoist", 1.0))
	if not heeft_stormfok():
		return fok_op
	var wil := bool(input.get("stormfok", false))
	if wil == stormfok:
		fok_wissel_t = 0.0
		return fok_op
	if jib_hoist <= 0.0:      # beneden: losmaken en de andere aanslaan
		fok_wissel_t = (fok_wissel_t if fok_wissel_t > 0.0 else _fok_tijd) - dt
		if fok_wissel_t <= 0.0:
			zet_stormfok(wil)
			return fok_op
	return 0.0


## Zeilen in één keer omlaag: een boot die afgemeerd wordt neergelegd.
func strijk_meteen() -> void:
	main_hoist = 0.0
	jib_hoist = 0.0


static func _hoist_toward(cur: float, target: float, dt: float) -> float:
	target = clampf(target, 0.0, 1.0)
	if target < cur:
		return maxf(target, cur - STRIKE_RATE * dt)
	return minf(target, cur + HOIST_RATE * dt)


## Evaluate live 3D apparent wind velocity at any boat-local point (used by 3D slot streamlines & masthead windvane!).
func eval_wind_at_local(lp: Vector3) -> Vector3:
	var h_above_water := maxf(0.3, (pos + _last_basis * lp).y)
	var v_air_mag := _wind_op_hoogte(_last_ws_eff, h_above_water)
	var v_air := _last_w_dir_local * v_air_mag
	var v_pt := _last_vel_local + _last_omega_local.cross(lp - hydro.cg_local)
	return v_air - v_pt


## WP-3.3 — Dichtstbijzijnde punten tussen segment p1-q1 en p2-q2 (2D): [punt op 1, punt op 2].
static func _closest_point_on_segment(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-9:
		return a
	return a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0)


## Botsing van de gesloten rompcontour tegen een kleine ronde paal (a == b, straal r).
## Test elke rand (zodat een smalle paal niet tussen twee hoekpunten door glipt) en duwt ook uit de romp als de paal
## er ooit binnenin komt. Geeft {} terug zonder contact, anders {"pt", "n", "pen"} (n van paal naar romp).
static func _paal_hull_hit(hull_w: PackedVector2Array, c: Vector2, r: float) -> Dictionary:
	var n_pts := hull_w.size()
	var best_d2 := INF
	var best_q := Vector2.ZERO
	var best_e0 := Vector2.ZERO
	var best_e1 := Vector2.ZERO
	var area2 := 0.0
	for i in n_pts:
		var a := hull_w[i]
		var b := hull_w[(i + 1) % n_pts]
		area2 += a.x * b.y - b.x * a.y
		var q := _closest_point_on_segment(c, a, b)
		var d2 := q.distance_squared_to(c)
		if d2 < best_d2:
			best_d2 = d2
			best_q = q
			best_e0 = a
			best_e1 = b
	var inside := Geometry2D.is_point_in_polygon(c, hull_w)
	var dist := sqrt(best_d2)
	if not inside and dist >= r:
		return {}
	var edge := best_e1 - best_e0
	var elen := edge.length()
	var in_n := Vector2(-edge.y, edge.x) / elen if elen > 1e-6 else Vector2.ZERO
	if area2 < 0.0:
		in_n = -in_n
	var n: Vector2
	var pen: float
	if inside:
		n = in_n
		pen = r + dist
	elif dist > 1e-5:
		n = (best_q - c) / dist
		pen = r - dist
	else:
		n = in_n
		pen = r
	if n == Vector2.ZERO:
		return {}
	return {"pt": best_q, "n": n, "pen": pen}


static func closest_points_segments(p1: Vector2, q1: Vector2, p2: Vector2, q2: Vector2) -> Array:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var rr := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(rr)
	var s := 0.0
	var t := 0.0
	if a < 1e-9 and e < 1e-9:
		return [p1, p2]
	if a < 1e-9:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(rr)
		if e < 1e-9:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			s = clampf((b * f - c * e) / denom, 0.0, 1.0) if denom > 1e-9 else 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	return [p1 + d1 * s, p2 + d2 * t]


func _register_impact(speed: float, kind: String, point: Vector2) -> void:
	impact_speed = speed
	impact_kind = kind
	impact_count += 1
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		impact.emit(speed, kind, point)
	else:      # op een andere kern (Rekendraad): het beeld en geluid mogen dit pas op de hoofddraad weten
		_stoten.append([speed, kind, point])


## Stoten die op een andere kern gebeurden alsnog melden. Aanroepen op de hoofddraad, als het rekenwerk af is.
func meld_stoten() -> void:
	var s := _stoten
	_stoten = []
	for x: Array in s:
		impact.emit(x[0], x[1], x[2])


# Lesson and benchmark pilots were tuned in units of 40 degrees. Manual
# steering bypasses this conversion and always has the full blade travel.
func pilot_helm(command: float) -> float:
	return clampf(command, -1.0, 1.0) * minf(1.0, deg_to_rad(40.0) / maxf(rudder_max_angle_rad, 1e-6))


func get_forward_xz() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func get_right_xz() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func get_compass_heading() -> float:
	var f := get_forward_xz()
	return atan2(f.x, -f.z)


func get_boat_basis() -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, phi)


func get_boat_transform() -> Transform3D:
	return Transform3D(get_boat_basis(), pos)


func get_world_velocity() -> Vector3:
	var fwd := get_forward_xz()
	var port := -get_right_xz()
	return fwd * u + port * v + Vector3(0.0, vy, 0.0)


func step(input: Dictionary, env: EnvState, lake: LakeData, dt: float) -> Dictionary:
	if lake == null or lake.route == null or pos.x > Vaarroute.BRUG_OOST:
		return _stap(input, env, lake, dt)
	# voorbij de sluis staat het water hoger: hieronder rekent alles met het water op 0
	pos.y -= lake.peil(pos.x, pos.z, env.sim_time)
	var uit := _stap(input, env, lake, dt)
	pos.y += lake.peil(pos.x, pos.z, env.sim_time + dt)
	return uit


func _stap(input: Dictionary, env: EnvState, lake: LakeData, dt: float) -> Dictionary:
	var t := env.sim_time
	var fwd := get_forward_xz()
	var stbd := get_right_xz()
	var port := -stbd
	var basis := get_boat_basis()
	var basis_inv := basis.transposed()

	# ---- Read controls ----
	var brug_bij := pos.x < -780.0 and lake != null and lake.route != null      # Vaarroute: bruggen en sluizen naar de Coolhaven
	sheet = clampf(float(input.get("sheet", 0.45)), 0.0, 1.0)
	jib_sheet = clampf(float(input.get("jib_sheet", 0.45)), 0.0, 1.0)
	var jib_mode: String = str(input.get("jib_mode", "normal"))
	piekeval = clampf(float(input.get("piekeval", 0.55)), 0.0, 1.0)
	# onder een lage brug ligt de mast plat: hijsen kan daar niet
	var mast_plat := brug_bij and not Vaarroute.brug_boven(Vector2(pos.x + fwd.x * mast_x_local, pos.z + fwd.z * mast_x_local)).is_empty()
	main_hoist = _hoist_toward(main_hoist, 0.0 if mast_plat else float(input.get("main_hoist", 1.0)), dt)
	var fok_op := _reef_stap(input, dt)
	jib_hoist = _hoist_toward(jib_hoist, 0.0 if mast_plat else fok_op, dt)
	# Gestreken fok geeft geen lift meer en hangt los (vrije schoothoorn).
	if jib_hoist < 0.35:
		jib_mode = "los"
	outhaul = clampf(float(input.get("outhaul", 0.50)), 0.0, 1.0)
	jib_lead = clampf(float(input.get("jib_lead", 0.45)), 0.0, 1.0)
	crew_trim_x = clampf(float(input.get("crew_trim_x", 0.0)), -1.0, 1.0)
	crew_hike_z = clampf(float(input.get("crew_hike_z", 0.0)), -1.0, 1.0)
	crew_count = clampi(int(input.get("crew_count", 2)), 2, 4)
	auto_hike = bool(input.get("auto_hike", true))
	var bailing := bool(input.get("bailing", false))
	# Human crew scramble inertia (~2.0/s: realistic 1s weight shift across cockpit/foredeck)
	var max_shift := dt * 2.0
	_actual_crew_trim_x += clampf(crew_trim_x - _actual_crew_trim_x, -max_shift, max_shift)
	_actual_crew_hike_z += clampf(crew_hike_z - _actual_crew_hike_z, -max_shift, max_shift)

	var target_board := clampf(float(input.get("board", 1.0)), 0.0, 1.0)
	board += (target_board - board) * minf(1.0, dt * 0.6)
	if zwaard_dwars.size() == 1:
		zwaard_standen[0] = board
	else:      # lijzwaard laten vallen, loefzwaard ophalen
		for k in zwaard_dwars.size():
			zwaard_standen[k] += (_zwaard_doel(k, target_board) - zwaard_standen[k]) * minf(1.0, dt * 0.9)

	var target_rudder := clampf(float(input.get("rudder", 0.0)), -1.0, 1.0)
	var ro_cfg: Dictionary = cfg["aanhangsels"]["roer"]
	var max_roer_rad := deg_to_rad(float(ro_cfg.get("max_hoek_graden", 85.0)))
	rudder_max_angle_rad = max_roer_rad
	var target_roer_vs := -target_rudder * max_roer_rad
	var max_rate := deg_to_rad(float(ro_cfg.get("max_draaisnelheid_graden_s", 150.0)))
	# Blade and tiller inertia (kg m^2). Integrate the water's acceleration reaction as added inertia.
	var inertia := roer_traagheid + free_helm_added_inertia
	var roer_vs := -rudder * max_roer_rad
	if input.get("free_helm", false):
		# Viscous hinge damping (Nm s/rad).
		var rate := (inertia * rudder_rate + dt * free_helm_drive) / (inertia + dt * 3.0)
		roer_vs = clampf(_prev_roer_vs + dt * clampf(rate, -max_rate, max_rate), -max_roer_rad, max_roer_rad)
	elif dt > 0.0:
		# The hand moves the tiller to the chosen angle with limited strength: against heavy water load the
		# blade goes slower. The faster the arm already moves, the less it can push (Hill: linear to zero at
		# max_rate), so peak power is hand_max x max_rate / 4 = ~80 W. 120 Nm = ~11 kg pull on a 1.1 m tiller
		# (estimate for a scout, not measured). Braking is possible at full strength.
		# Brake in time (sqrt) so the hand can also stop it at the target.
		var hand_max := float(ro_cfg.get("helmstok_koppel_nm", 120.0))
		var rest := target_roer_vs - roer_vs
		var snel := minf(max_rate, sqrt(hand_max / inertia * absf(rest)))
		# An arm follows smoothly (critically damped, ~0.2 s), not at full strength for every tenth of a degree.
		var gewenst := clampf((rudder_rate + dt * HAND_W * HAND_W * rest) / (1.0 + 2.0 * HAND_W * dt + HAND_W * HAND_W * dt * dt), -snel, snel)
		var vaart := clampf(rudder_rate / max_rate, -1.0, 1.0)
		var hand := clampf(inertia * (gewenst - rudder_rate) / dt - free_helm_drive,
				-hand_max * minf(1.0, 1.0 + vaart), hand_max * minf(1.0, 1.0 - vaart))
		var rate := clampf(rudder_rate + dt * (hand + free_helm_drive) / inertia, -max_rate, max_rate)
		roer_vs = clampf(roer_vs + dt * rate, -max_roer_rad, max_roer_rad)
	rudder = -roer_vs / max_roer_rad if max_roer_rad > 1e-8 else 0.0
	rudder_rate = (roer_vs - _prev_roer_vs) / maxf(dt, 1e-4)
	# Not clipped: starting and stopping the blade must give equal and opposite impulses.
	rudder_accel = (rudder_rate - _prev_roer_rate) / maxf(dt, 1e-4)
	_prev_roer_vs = roer_vs
	_prev_roer_rate = rudder_rate

	# ---- 1. Dynamic 3D crew weight CG (2..4 scouts) + Gerstner 3D wave orbitals + 102-tri exact waterline hydrostatics ----
	hydro.step_bilge(basis, dt)
	hydro.update_crew_mass(_actual_crew_trim_x, _actual_crew_hike_z, auto_hike, phi, pitch, crew_count, bool(input.get("wrikstand", false)), bool(input.get("roeistand", false)))
	mass = hydro.total_mass
	x_cg_vs = hydro.cg_local.x + 2.85
	var vel_w := get_world_velocity()
	var omega_local := Vector3(p_roll, r, q_pitch)
	var omega_w := basis * omega_local
	var v_orb := env.wave_orbital_vel(pos.x, pos.z, -0.15, t)
	var u_orb := v_orb.x * fwd.x + v_orb.z * fwd.z
	var v_orb_port := v_orb.x * port.x + v_orb.z * port.z
	last_orb_surge = u_orb
	hydro.integrate_hydrostatics(pos, basis, vel_w, omega_w, env, v_orb.y)
	hydro.step_flooding(dt, bailing)
	var in_water := 1.0 if hydro.wet_count > 3 else 0.0
	var hydro_torque_local := basis_inv * (hydro.buoy_torque_world + hydro.damp_torque_world)

	# ---- 2. Local spatial wind field (gusts, shifts, shore shelter) ----
	var wv_world := env.wind_vec_at(pos.x, pos.z, t)
	var gust := env.gust_at(pos.x, pos.z, t)
	var ws_local := env.wind_speed * gust
	var target_wx := wv_world.x * ws_local
	var target_wz := wv_world.y * ws_local
	# Andere boten: hun zeilen buigen de stroming af en laten een zog achter (Gentry). Zelfde model als de AI-boten.
	fleet_zone = ""; fleet_speed = 1.0; fleet_shift_deg = 0.0
	if not fleet.is_empty():
		var others: Array = []
		for o: Dictionary in fleet:
			others.append({"X": -float(o["z"]), "Y": float(o["x"]), "psi": PI * 0.5 - float(o["yaw"])})
		var fw := P4Fleet.apply(-target_wz, target_wx, -pos.z, pos.x, PI * 0.5 - yaw, others)
		target_wx = float(fw["y"]); target_wz = -float(fw["x"])
		fleet_zone = str(fw["zone"]); fleet_speed = float(fw["speed_scale"]); fleet_shift_deg = rad_to_deg(float(fw["angle_shift"]))
	var first_wind := not _aw_init
	if first_wind:
		awx_world = target_wx
		awz_world = target_wz
		_aw_init = true
	else:
		var kf := minf(1.0, dt / 0.35)
		awx_world += (target_wx - awx_world) * kf
		awz_world += (target_wz - awz_world) * kf

	var ws_eff := sqrt(awx_world * awx_world + awz_world * awz_world)
	var w_dir_w := Vector3(awx_world, 0.0, awz_world) / maxf(ws_eff, 1e-6)
	var w_dir_local := basis_inv * w_dir_w

	# Boat-frame true wind direction (for VletSim windage & JONSWAP)
	var twx := w_dir_w.x * fwd.x + w_dir_w.z * fwd.z
	var twy := w_dir_w.x * port.x + w_dir_w.z * port.z
	var wr := atan2(-twy, -twx)
	twa_deg = rad_to_deg(absf(wr))
	wind_van = atan2(-w_dir_w.x, w_dir_w.z)
	# Zelfde hoogte als de zeilen (2,5 m). Zonder het zwiepen van de mast in de golven: daar reageert het zeil wel op
	# (fa, fr), maar een wijzer op het scherm zou ervan trillen.
	var ws_mast := _wind_op_hoogte(ws_eff, 2.5)
	schijn_hoek = atan2(twy * ws_mast - v, -(twx * ws_mast - u))

	# 3D apparent wind velocity function at any boat-local point (includes altitude wind shear + 6-DOF velocity!)
	var vel_local := basis_inv * vel_w
	var cg_l := hydro.cg_local
	_last_ws_eff = ws_eff
	_last_w_dir_local = w_dir_local
	_last_vel_local = vel_local
	_last_omega_local = omega_local
	_last_basis = basis
	var wind_at_local := func(lp: Vector3) -> Vector3:
		var h_above_water := maxf(0.3, (pos + basis * lp).y)
		var v_air_mag := _wind_op_hoogte(ws_eff, h_above_water)
		var v_air := w_dir_local * v_air_mag
		var v_pt := vel_local + omega_local.cross(lp - cg_l)
		return v_air - v_pt

	# Reference apparent wind at mid-mast (for sail side, HUD, compass, cloth wind vector & explicit leeway AWA shift!)
	var mid_pt := Vector3(mast_x_local, 2.5, 0.0)
	var aw_mid: Vector3 = wind_at_local.call(mid_pt)
	var a_spd := sqrt(aw_mid.x * aw_mid.x + aw_mid.z * aw_mid.z)
	fa = aw_mid.x
	fr = aw_mid.z
	var aw_angle_from_aft := atan2(fr, -fa) # + = blows to starboard (+Z)
	var gamma0 := atan2(fr, -fa)            # >0 = wind from port (blows to starboard)
	# Explicit leeway ("verlijeren") AWA shift: compare full 3D apparent wind vs zero-leeway (v=0) apparent wind!
	var v_air_mid := w_dir_local * _wind_op_hoogte(ws_eff, maxf(0.3, (pos + basis * mid_pt).y))
	var aw_no_lee := v_air_mid - Vector3(vel_local.x, vel_local.y, 0.0) - omega_local.cross(mid_pt - cg_l)
	var gamma_no_lee := atan2(aw_no_lee.z, -aw_no_lee.x)
	awa_leeway_shift_deg = rad_to_deg(absf(gamma0) - absf(gamma_no_lee))

	# Sail side hysteresis (3 deg)
	if (gamma0 < -deg_to_rad(3.0) and zeilkant_main == -1) or (gamma0 > deg_to_rad(3.0) and zeilkant_main == 1):
		zeilkant_main = -zeilkant_main
	# "Bak" = haul the jib sheet on the OTHER side: the crew lets the lee sheet go and pulls the
	# windward one. The sheeted side is windward from that moment and stays there (the bow may pass
	# through the wind: then that sheet is the lee sheet again and the jib simply draws, mode normal).
	# The jib sheet length (jib_sheet) now trims that windward sheet; the cloth does the rest.
	# "sb" / "bb" (the player): the starboard or port sheet is hauled and stays hauled, whatever the wind
	# does. After a tack that sheet is the windward one and the jib stands aback until the crew takes the
	# other one. "normal" (scripted crew, AI) always takes the lee sheet.
	if jib_mode == "sb" or jib_mode == "bb":
		zeilkant_jib = -1 if jib_mode == "sb" else 1
		jib_mode = "bak"
		_prev_jib_mode = "bak"
	if jib_mode == "bak" and _prev_jib_mode != "bak":
		zeilkant_jib = 1 if gamma0 >= 0.0 else -1
	_prev_jib_mode = jib_mode
	if jib_mode != "bak":
		if (gamma0 < -deg_to_rad(3.0) and zeilkant_jib == -1) or (gamma0 > deg_to_rad(3.0) and zeilkant_jib == 1):
			zeilkant_jib = -zeilkant_jib
	elif (gamma0 >= 0.0) != (zeilkant_jib == 1):
		jib_mode = "normal"
	fok_over = jib_mode == "bak"

	var lee_main := -float(zeilkant_main) # +1 = starboard, -1 = port
	var lee_jib := -float(zeilkant_jib)

	# Start on the actual leeward side, without a spurious opening gybe.
	if first_wind:
		if lee_main < 0.0:
			main_cloth.reset_to_side(lee_main, piekeval, outhaul)
		if lee_jib < 0.0:
			jib_cloth.reset_to_side(lee_jib)

	# ---- 3. Coupled 3D VLM Aerodynamics (Kirchhoff stall, Wagner lag, Viola LE suction) + two-way FSI Cloth ----
	if _vlm_counter <= 0:
		var rebuild_aic := (_vlm_aic_counter <= 0)
		var dt_vlm := dt * float(vlm_rhs_stride)
		vlm.solve(main_cloth.pos, jib_cloth.pos, wind_at_local, cg_l, mast_x_local, lee_main, lee_jib, true, jib_mode, rebuild_aic, main_cloth.node_vel, jib_cloth.node_vel, dt_vlm, main_hoist > 0.001)
		_vlm_counter = vlm_rhs_stride
		if rebuild_aic:
			_vlm_aic_counter = vlm_aic_stride
	_vlm_counter -= 1
	_vlm_aic_counter -= 1

	main_cloth.step_cloth(vlm, 0, dt, t, sheet, lee_main, aw_angle_from_aft, piekeval, outhaul, jib_lead, "normal")
	jib_cloth.step_cloth(vlm, vlm.n_main, dt, t, jib_sheet, lee_jib, aw_angle_from_aft, piekeval, outhaul, jib_lead, jib_mode)

	# ---- 4. Accumulate 6-DOF Forces & Torques (boat-local: +X bow, +Y up, +Z stbd) ----
	# VLM total aerodynamic force & torque (already about dynamic cg_l!)
	# Gestreken (deel van het) zeil vangt geen wind meer: haal dat deel van de kracht eraf.
	var f_local := vlm.total_force - vlm.main_force * (1.0 - main_hoist) - vlm.jib_force * (1.0 - jib_hoist)
	var t_local := vlm.total_torque - vlm.main_torque * (1.0 - main_hoist) - vlm.jib_torque * (1.0 - jib_hoist)
	sail_force_vec = f_local

	# Convert into VletSim surge/sway/roll/yaw + Godot pitch/heave
	# Fossati §7.2, figs 7.5–7.6. Heading rotates about world up.
	# Project r × F once. This includes the drive acting to leeward at heel.
	var sail_world := basis * f_local
	var sail_yaw := (basis * t_local).y
	var sail_port := sail_world.dot(port)
	var fx_tot := sail_world.dot(fwd)
	var fy_tot := sail_port         # VletSim +y = port = -Z_godot
	var k_tot := t_local.x           # Roll about +X (+ = heel to starboard)
	var n_tot := sail_yaw           # Yaw about +Y (+ = turn to port)
	var m_pitch := t_local.z         # Pitch about +Z (+ = bow up, - = bow down!)
	yaw_parts = {"main": (basis * (vlm.main_torque * main_hoist)).y, "jib": (basis * (vlm.jib_torque * jib_hoist)).y}

	# Add exact 3D submerged hull hydrostatic & damping torques + Analytical Free-Surface Effect + Gybe Impulse + Boom-in-Water!
	# (shipped water is in the mass and CG: its free surface moves the CG to the low side, so the
	#  free-surface loss of stability comes out of the hydrostatic moment itself, no extra term)
	k_tot += hydro_torque_local.x
	m_pitch += hydro_torque_local.z
	n_tot += (hydro.buoy_torque_world.y + hydro.damp_torque_world.y) * 0.25
	yaw_parts["hydrostat"] = (hydro.buoy_torque_world.y + hydro.damp_torque_world.y) * 0.25

	# Accidental gybe ("klapgijp") angular-momentum jolt when boom slams the grootschoot stop
	k_tot += main_cloth.gybe_roll_Nm
	n_tot += main_cloth.gybe_yaw_Nm

	# Boom-in-water drag ("giek in het water"): when heeled with eased sheet, boom tip drags in the waves!
	var bt_w := pos + basis * main_cloth.boom_tip_local
	var boom_sub := env.water_height(bt_w.x, bt_w.z, t) - bt_w.y
	boom_in_water = (boom_sub > 0.0 and in_water > 0.5)
	if boom_in_water:
		var u_bt := u - u_orb
		var f_bm_x := clampf(-0.5 * RHO_W * 1.15 * (0.16 * minf(boom_sub, 0.55)) * u_bt * absf(u_bt), -450.0, 450.0)
		var r_bm := main_cloth.boom_tip_local - cg_l
		var t_bm := r_bm.cross(Vector3(f_bm_x, 0.0, 0.0))
		fx_tot += f_bm_x
		k_tot += t_bm.x
		n_tot += t_bm.y
		m_pitch += t_bm.z

	# ---- 5. Windage of hull, crew & rig ----
	var w_cfg: Dictionary = cfg["weerstand"]
	var cphi := cos(phi); var sphi := sin(phi)
	var aw_hull: Vector3 = wind_at_local.call(Vector3(0.0, 0.5, 0.0))
	var vang := float(w_cfg["windvang_romp_bemanning_m2"]) + (WRIKKER_WIND if bool(input.get("wrikstand", false)) else 0.0)
	var qah := 0.5 * RHO_A * float(w_cfg["windvang_cd"]) * vang * aw_hull.length()
	var f_hull_wind := qah * aw_hull
	var r_hull_wind := Vector3(0.0, 0.5, 0.0) - cg_l
	var m_hull_wind := r_hull_wind.cross(f_hull_wind)
	fx_tot += f_hull_wind.x
	fy_tot += -f_hull_wind.z
	k_tot += m_hull_wind.x
	n_tot += (basis * m_hull_wind).y
	yaw_parts["wind_romp"] = (basis * m_hull_wind).y
	m_pitch += m_hull_wind.z

	var aw_rig: Vector3 = wind_at_local.call(Vector3(mast_x_local, 2.8, 0.0))
	var qar := 0.5 * RHO_A * 1.1 * float(w_cfg.get("windvang_tuig_m2", 0.6)) * aw_rig.length()
	var f_rig := aw_rig * qar
	var r_rig := Vector3(mast_x_local, 2.8, 0.0) - cg_l
	var t_rig := r_rig.cross(f_rig)
	fx_tot += f_rig.x; fy_tot += -f_rig.z
	k_tot += t_rig.x; n_tot += (basis * t_rig).y; m_pitch += t_rig.z
	yaw_parts["wind_tuig"] = (basis * t_rig).y

	# ---- 6. Trim-Coupled Hull Resistance (ITTC-1957 + Delft Froude + Bow Blockage + Transom + Wave Orbital Surfing) ----
	var u_water := u - u_orb
	var v_water := v - v_orb_port
	var v_abs := absf(u_water)
	var lwl_cur := hydro.lwl_live
	var s_nat_cur := hydro.s_nat_live
	# Skin friction (ITTC-1957) works on the total speed through the water, also while drifting,
	# and acts along the flow: when the boat slips sideways part of it also brakes the drift.
	var v_tw := sqrt(u_water * u_water + v_water * v_water)
	var re := maxf(1e4, v_tw * lwl_cur / NU_W)
	var log_re := log(re) / log(10.0)
	var cf := 0.075 / pow(log_re - 2.0, 2.0)
	var r_wrijving := 0.5 * RHO_W * v_tw * v_tw * s_nat_cur * cf * (1.0 + float(w_cfg["vormfactor"]))
	var fn_num := v_abs / sqrt(G * lwl_cur)
	var trim_drag := hydro.compute_trim_drag(u_water, pitch, fn_num)
	var shallow_fac := 1.0
	if lake != null:
		var sdf_sh := lake.land_sdf(pos.x, pos.z)
		if sdf_sh > -12.0:
			var sh_t := clampf((sdf_sh + 12.0) / 9.8, 0.0, 1.0)
			shallow_fac = 1.0 + 0.45 * sh_t * sh_t
	var r_golf := mass * G * _interp(fn_num, w_cfg["golf_froude"], w_cfg["golf_per_gewicht"]) * shallow_fac
	r_golf *= (1.0 + float(w_cfg["hellingtoeslag_per_rad2"]) * phi * phi) * float(trim_drag["wave_trim_factor"])
	var r_bow := float(trim_drag["bow_block_N"])
	var r_transom := float(trim_drag["transom_drag_N"])
	var r_tot := (r_wrijving + r_golf + r_bow + r_transom) * in_water
	var r_vorm := (r_golf + r_bow + r_transom) * in_water
	if v_abs > 1e-6:
		fx_tot += (-r_vorm if u_water > 0.0 else r_vorm)
	if v_tw > 1e-6:
		fx_tot += -r_wrijving * in_water * u_water / v_tw
		fy_tot += -r_wrijving * in_water * v_water / v_tw

	# ---- 7. JONSWAP + Faltinsen-Fujii-Takahashi added wave resistance ----
	# Hs en Tp van de golven waar de boot ligt: hetzelfde golfveld als het water (GolfVeld: Young & Verhagen
	# met de echte strijklengte en diepte); zonder plas (tests) de oude schatting uit wind en fetch.
	var jonswap: Vector2
	if env.spec_on and env.golf_at_cb.is_valid():
		jonswap = env.golf_at_cb.call(pos.x, pos.z)
	else:
		jonswap = golven_uit_wind(ws_eff, env.fetch_at(pos.x, pos.z))
	var hs := jonswap.x; var tp := jonswap.y
	var golf_f := Vector3.ZERO
	if in_water > 0.5 and hs > 0.01:
		golf_f = _golfkracht(hs, tp, wr, u)
		fx_tot += golf_f.x
		fy_tot += golf_f.y
		n_tot += golf_f.z

	# ---- 8. 3D Hydrodynamic Foils (centreboard, lateral hull, 6-strip cross-flow, rudder + downwash) ----
	var ah: Dictionary = cfg["aanhangsels"]
	# Live draft: the keel at midships, measured to the actual (wavy) water surface, along the boat's
	# own vertical axis. More weight (crew, shipped water) or a wave crest = deeper = more lateral plane.
	var keel_w := pos + basis * Vector3(0.0, hydro.keel_y_local, 0.0)
	var keel_depth := env.water_height(keel_w.x, keel_w.z, t) - keel_w.y
	draft_body = clampf(keel_depth / maxf(cphi * cos(pitch), 0.3), 0.0, 1.2)
	# the configured lateral areas hold at the design float; they scale with the change from it
	var draft_fac := clampf(draft_body / maxf(hydro.rest_keel_depth, 0.05), 0.0, 2.5)
	var draft_ref := z_wl - float(cfg["hydrostatica"]["kiel_z"])   # design draft (config table)
	var diep := -draft_ref * draft_fac * 0.5
	var water_fy := 0.0; var water_n := 0.0; var water_yfx := 0.0
	var zwaard_fx := 0.0; var zwaard_fy := 0.0; var zwaard_qbar := 0.0
	var romp_lateraal_fx := 0.0; var romp_lateraal_fy := 0.0
	var roer_fx := 0.0; var roer_fy := 0.0; var roer_qbar := 0.0

	# Centreboard
	var zw_cfg: Dictionary = ah["zwaard"]
	# The pivoting blade per position (config "standen"): area and depth below the keel, centre of pressure
	# with attached flow (Fossati §7.3: 25% chord at 43% of the depth) and blade centre (separated flow).
	var waterline_y := hydro.keel_y_local + draft_body
	var hull_y := hydro.lateral_centre.y
	board_side_force = 0.0
	rudder_side_force = 0.0
	var opp_z := 0.0; var diep_z := 0.0; var ar_z := 0.0; var vl_z := 0.0
	var fz_val := 0.0; var a_z := 0.0; var cl_z := 0.0; var board_y := waterline_y
	var dn_zwaard := 0.0; var x_zwaard := 0.0; var meest := -1.0
	# The vlet has one centreboard on the centreline, the schouw a leeboard on each side (only the lee one down).
	# Every board is the same foil, evaluated at its own place in the boat.
	for zi in zwaard_dwars.size():
		var zw_st := zwaard_stand(zw_cfg["standen"], zwaard_standen[zi])
		var opp_i := zw_st[0]
		var diep_i := zw_st[1]
		var x_z := lerpf(zw_st[2], zw_st[3], _zwaard_sep[zi])
		var z_z := diep - diep_i * 0.5
		var y_i := waterline_y + z_z
		var y_z := (basis * (Vector3(x_z - 2.85, y_i, zwaard_dwars[zi]) - cg_l)).dot(port)
		var uxz := u_water - r * y_z
		var uyz := (v_water + r * (x_z - x_cg_vs) - p_roll * z_z) * cphi
		var vl_i := sqrt(uxz * uxz + uyz * uyz)
		# Fossati eq. 2.37: the hull is a mirror plane at the root, so AR_eff = 2 x span^2 / area.
		# Under heel the water sees the vertical projection: span d*cos(phi), lateral area A*cos(phi),
		# so AR_eff = 2 (d cos phi)^2 / (A cos phi) = 2 d^2 cos(phi) / A. Lower AR = flatter lift curve.
		var ar_i := 2.0 * diep_i * diep_i * absf(cphi) / maxf(opp_i, 1e-4)
		var grootst := opp_i > meest      # uitlezing: het zwaard dat het diepst staat
		if grootst:
			meest = opp_i
			opp_z = opp_i; diep_z = diep_i; ar_z = ar_i; vl_z = vl_i; board_y = y_i; x_zwaard = x_z
			fz_val = 0.0; a_z = 0.0; cl_z = 0.0; board_sep = _zwaard_sep[zi]
		if vl_i < 1e-4 or opp_i <= 0.0 or in_water <= 0.5:
			continue
		var a_i := atan2(uyz, absf(uxz))
		var cdcl := _vleugel_coefficienten(a_i, ar_i, float(zw_cfg["clmax"]), float(zw_cfg["cd0"]), float(zw_cfg["rendement_e"]))
		var cd_z := cdcl.y
		_zwaard_sep[zi] = _overtrek_fractie(a_i, ar_i, float(zw_cfg["clmax"]))
		var qbar_i := 0.5 * RHO_W * vl_i * vl_i
		var q_z := qbar_i * opp_i
		var ex := uxz / vl_i; var ey := uyz / vl_i
		var sg_z := 1.0 if uxz >= 0.0 else -1.0
		var fx_z := q_z * (-cd_z * ex + sg_z * cdcl.x * ey)
		var fh_z := q_z * (-cd_z * ey - sg_z * cdcl.x * ex)
		var fy_z := fh_z * cphi
		if grootst:
			a_z = a_i; cl_z = cdcl.x; fz_val = fh_z; zwaard_qbar = qbar_i; board_sep = _zwaard_sep[zi]
		zwaard_fx += fx_z; zwaard_fy += fy_z
		board_side_force += fy_z
		fx_tot += fx_z; fy_tot += fy_z
		k_tot += y_z * (fh_z * sphi) - z_z * fy_z
		var dn_z := (x_z - x_cg_vs) * fy_z - y_z * fx_z
		n_tot += dn_z; water_fy += fy_z; water_n += dn_z; water_yfx += y_z * fx_z
		dn_zwaard += dn_z
		yaw_parts["zwaard"] = dn_zwaard; yaw_parts["zwaard_fy"] = zwaard_fy; yaw_parts["zwaard_x"] = x_zwaard - x_cg_vs

	# Hull lateral foil (CLR shifts forward when bow is pushed down -> realistic trim-helm coupling!)
	var rl_cfg: Dictionary = ah["romp_lateraal"]
	# Hard-chine hull (knikspant): the side profile the water sees is the live projection of the
	# immersed 3D mesh on the world-vertical plane (hydro.lateral_area_live). Heeled, the flat bottom
	# and the dipping lee chine add to it, the rising weather chine takes away. The configured area
	# holds upright at the design float and scales with that live projection; the span is the live
	# deepest point below the water (the lee chine when heeled), not the keel depth x cos(heel).
	var lat_fac := clampf(hydro.lateral_area_live / maxf(hydro.lateral_area_rest, 1e-3), 0.0, 3.0)
	var span_fac := clampf(hydro.draft_live / maxf(hydro.draft_rest, 0.05), 0.0, 3.0)
	var opp_rl := float(rl_cfg["oppervlak_m2"]) * lat_fac
	var span_rl := float(rl_cfg["diepte_m"]) * span_fac
	# Both area and span are already vertical projections, so no extra cos(heel): AR = 2 s^2 / A
	# (Fossati eq. 2.37, the water surface as mirror plane).
	var ar_rl := (2.0 * span_rl * span_rl / opp_rl) if opp_rl > 1e-4 else 0.0
	var x_rl := float(rl_cfg["x"]) + hydro.lateral_centre.x - hydro.lateral_rest_x
	var y_rl := (basis * (Vector3(x_rl - 2.85, hull_y, hydro.lateral_centre.z) - cg_l)).dot(port)
	var uxrl := u_water - r * y_rl
	# The profile lies in the world-vertical plane, so the cross-flow is the horizontal sway
	# velocity itself (the centreboard, a tilted plate, sees v x cos(heel) instead).
	var uyrl := v_water + r * (x_rl - x_cg_vs) - p_roll * diep
	var vl_rl := sqrt(uxrl * uxrl + uyrl * uyrl)
	var fr_val := 0.0
	if vl_rl >= 1e-4 and ar_rl > 0.0 and in_water > 0.5:
		var a_rl := atan2(uyrl, absf(uxrl))
		var cdcl_rl := _vleugel_coefficienten(a_rl, ar_rl, float(rl_cfg["clmax"]), float(rl_cfg["cd0"]), float(rl_cfg["rendement_e"]))
		var q_rl := 0.5 * RHO_W * vl_rl * vl_rl * opp_rl
		var ex := uxrl / vl_rl; var ey := uyrl / vl_rl
		var sg_rl := 1.0 if uxrl >= 0.0 else -1.0
		var fx_rl := q_rl * (-cdcl_rl.y * ex + sg_rl * cdcl_rl.x * ey)
		var fh_rl := q_rl * (-cdcl_rl.y * ey - sg_rl * cdcl_rl.x * ex)
		fr_val = fh_rl
		var fy_rl := fh_rl
		romp_lateraal_fx = fx_rl; romp_lateraal_fy = fy_rl
		fx_tot += fx_rl; fy_tot += fy_rl
		k_tot += -diep * fy_rl
		var dn_rl := (x_rl - x_cg_vs) * fy_rl - y_rl * fx_rl
		n_tot += dn_rl; water_fy += fy_rl; water_n += dn_rl; water_yfx += y_rl * fx_rl
		yaw_parts["romp_lat"] = dn_rl; yaw_parts["romp_lat_fy"] = fy_rl; yaw_parts["romp_lat_x"] = x_rl - x_cg_vs

	# 6-strip hull cross-flow drag
	var som_dw := 0.0
	var strip_load := 0.0
	if ah.has("romp_dwarsstroming") and in_water > 0.5:
		var dw_cfg: Dictionary = ah["romp_dwarsstroming"]
		var cd_dw := float(dw_cfg["cd"])
		var y_dw := -diep * sphi
		# Strips = the live wet side profile of the real hull mesh, binned along the length
		# (HullHydrostatics.lat_bin_*): the shallow cut-away bow and stern only carry their own small
		# area. A uniform draft over the whole waterline put far too much area at the ends, where
		# the yaw-damping arm is largest (moment ~ x^3), and made the boat hard to turn.
		for i in range(hydro.LAT_BINS):
			var a_strook := hydro.lat_bin_area[i] * float(dw_cfg.get("oppervlak_factor", 1.0))
			if a_strook < 1e-5:
				continue
			var xi := hydro.lat_bin_xsum[i] / hydro.lat_bin_area[i] + 2.85
			var uy_i := (v_water + r * (xi - x_cg_vs) - p_roll * diep) * cphi
			var f_i := -0.5 * RHO_W * cd_dw * a_strook * absf(uy_i) * uy_i
			var fy_i := f_i * cphi
			fy_tot += fy_i
			k_tot += y_dw * (f_i * sphi) - diep * fy_i
			var dn_i := (xi - x_cg_vs) * fy_i
			n_tot += dn_i; water_fy += fy_i; water_n += dn_i; som_dw += f_i
			strip_load += absf(fy_i)
			yaw_parts["dwarsstroom"] = float(yaw_parts.get("dwarsstroom", 0.0)) + dn_i

	# Local through-water velocity at the stern includes yaw, leeway, waves and roll.
	rudder_ventilation = clampf((absf(phi) - deg_to_rad(24.0)) / deg_to_rad(26.0), 0.0, 0.65)
	var x_ro := float(ro_cfg["x"])
	var opp_ro := float(ro_cfg["oppervlak_m2"])
	var diep_ro := float(ro_cfg["diepte_m"])
	# Fossati eq. 2.37: the blade hangs under the hull/transom near the free surface, which act as a
	# mirror plane at its root (at these Froude numbers), so AR_eff = 2 x span^2 / area, like the board.
	var ar_ro := 2.0 * diep_ro * diep_ro * absf(cphi) / maxf(opp_ro, 1e-4)
	# Fossati §§7.2–7.4: evaluate relative velocity at the appendage, not at CG.
	# Centre of pressure: on the blade at half the immersed span, 25% chord behind the leading edge
	# (hinge axis) with attached flow, moving to 50% chord when the blade is stalled (flat plate).
	# The blade turns about the raked hinge axis, so at large helm the CP swings out to the side:
	# the braking force then also gives a yaw moment.
	var cp_y := hydro.keel_y_local + hydro.rest_keel_depth - 0.5 * diep_ro
	var ax_ro := rudder_stock_axis_model
	var axis_pt := rudder_stock_point_model + ax_ro * ((cp_y - rudder_stock_point_model.y) / (ax_ro.y if absf(ax_ro.y) > 0.2 else 0.2))
	var aft_perp := (Vector3(-1.0, 0.0, 0.0) - ax_ro * ax_ro.dot(Vector3(-1.0, 0.0, 0.0))).normalized()
	# Same blade geometry as the weight (ROER_MASSA, from the 3D model): the blade's area centre lies
	# ~0.30 m from the raked hinge axis, so its leading edge sits a few cm behind the axis (pintle straps).
	# Mean immersed chord = area / depth. CP = leading edge + 25% chord (attached) .. 50% (stalled).
	var koorde_ro := float(ro_cfg["oppervlak_m2"]) / maxf(float(ro_cfg["diepte_m"]), 0.05)
	var blad_r: Vector3 = (roer_massa[0][1] as Vector3) - rudder_stock_point_model
	var blad_d := (blad_r - ax_ro * blad_r.dot(ax_ro)).length()
	var voorlijk := maxf(0.0, blad_d - 0.5 * koorde_ro)
	var cp_lever := aft_perp * (voorlijk + koorde_ro * (0.25 + 0.25 * rudder_sep))
	var rudder_cp_model := axis_pt + Basis(ax_ro, ROER_CP_DRAAI * roer_vs) * cp_lever
	var rudder_cp_world := pos + basis * rudder_cp_model
	var rudder_arm := rudder_cp_model - cg_l
	var wave_ro := env.wave_orbital_vel(rudder_cp_world.x, rudder_cp_world.z, rudder_cp_world.y, t)
	var flow_ro := basis_inv * (vel_w - wave_ro) + omega_local.cross(rudder_arm)
	# Eq. 7.9 is an upright, forward-flow estimate. Fade the wake out of line,
	# with the board raised and in reverse. Preserve the local cross-flow.
	var wake_share := board * pow(maxf(0.0, flow_ro.x) / maxf(1e-4, Vector2(flow_ro.x, flow_ro.z).length()), 2.0)
	var wake_speed := clampf(float(ro_cfg.get("zog_snelheidsfactor", 0.9)), 0.0, 1.0)
	var ux_ro := flow_ro.x * lerpf(1.0, wake_speed, wake_share)
	var uy_ro := -flow_ro.z
	var vl_ro := sqrt(ux_ro * ux_ro + uy_ro * uy_ro)
	# Prandtl lifting-line downwash: alpha_i = CL / (pi * e * AR), scaled by the configured transfer factor.
	var neer := (float(ro_cfg.get("neerstroming_factor", 0.8)) * wake_share * cl_z / (PI * maxf(0.1, float(zw_cfg["rendement_e"])) * ar_z)) if (board > 0.05 and ar_z > 0.0 and ux_ro > 0.0) else 0.0
	var froer := 0.0; var a_roer := 0.0
	free_helm_drive = 0.0
	free_helm_added_inertia = 0.0
	rudder_stock_moment_Nm = 0.0
	# Gewicht van roer en helmstok om de schuine roeras (ROER_MASSA). Bij een losgelaten helmstok hangt het
	# zware stalen blad het laagst als het roer midden staat; bij helling trekt het naar lij.
	var g_boot := basis.inverse() * Vector3(0.0, -G, 0.0)
	var roer_rot := Basis(ax_ro, ROER_CP_DRAAI * roer_vs)
	roer_gewicht_moment = 0.0
	for rm: Array in roer_massa:
		var m_eff := float(rm[0]) - RHO_W * float(rm[2]) * float(rm[3])   # min opwaartse kracht van wat onder water zit
		roer_gewicht_moment += (roer_rot * ((rm[1] as Vector3) - rudder_stock_point_model)).cross(g_boot * m_eff).dot(ax_ro)
	free_helm_drive = ROER_CP_DRAAI * roer_gewicht_moment
	var rudder_moment := Vector3.ZERO
	var rudder_vertical := 0.0
	var rudder_loaded := vl_ro >= 1e-4 and opp_ro > 0.0 and ar_ro > 0.0 and in_water > 0.5
	rudder_nc_force = 0.0; rudder_pitch_deg = 0.0
	roer_water_m3s = absf(rudder_rate) * opp_ro * (voorlijk + 0.5 * koorde_ro) if in_water > 0.5 else 0.0
	roer_pompkracht = Vector2.ZERO
	if rudder_loaded:
		a_roer = rudder_incidence(ux_ro, uy_ro, roer_vs, neer)
		# rudder_incidence() measures from the nearest blade edge. With the water coming from behind the blade
		# the normal used below points the other way, so the blade's own motion must change sign with it.
		var kant := 1.0 if cos(atan2(uy_ro, ux_ro) + roer_vs - neer) >= 0.0 else -1.0
		# Unsteady blade (Theodorsen, pivot at the leading edge = the hinge, a = -1):
		# 1) the swinging blade moves water: at 3/4 chord the blade surface moves at
		#    rate * 0.75 c normal to the chord. Add it to the inflow -> effective incidence and speed.
		#    Stalled, the load follows the mean square over the chord: c / sqrt(3) = 0.577 c.
		var a_stil := a_roer   # incidence without the blade's own motion
		var w_q := kant * rudder_rate * lerpf(0.75, 0.577, rudder_sep) * koorde_ro
		var vn := vl_ro * sin(a_roer) + w_q
		var vt := vl_ro * cos(a_roer)
		var a_eff := atan2(vn, absf(vt))
		var v_eff := sqrt(vn * vn + vt * vt)
		var turn := a_eff - a_roer
		rudder_pitch_deg = rad_to_deg(turn)
		a_roer = a_eff
		# 2) dynamic stall: separation needs time to develop, about T_f = 3 chord lengths
		#    of travel (Leishman-Beddoes). A fast pump keeps the flow attached past static stall.
		var sep_static := _overtrek_fractie(a_roer, ar_ro, float(ro_cfg["clmax"]))
		var tau_sep := 3.0 * koorde_ro / maxf(v_eff, 0.2)
		rudder_sep_dyn += (sep_static - rudder_sep_dyn) * minf(1.0, dt / tau_sep)
		# The delay only stretches so far: beyond ~10-25 deg past static stall a plate is stalled however fast it
		# swings, and the force is normal to it. Otherwise a blade swept broadside would pull itself along its chord.
		var a_stall := float(ro_cfg["clmax"]) / (TAU * ar_ro / (ar_ro + 2.0)) + deg_to_rad(3.0)
		rudder_sep = maxf(rudder_sep_dyn, smoothstep(a_stall + deg_to_rad(10.0), a_stall + deg_to_rad(25.0), absf(a_roer)))
		var cdcl_ro := _vleugel_coefficienten_w(a_roer, ar_ro, float(ro_cfg["clmax"]), float(ro_cfg["cd0"]), float(ro_cfg["rendement_e"]), rudder_sep)
		var cl_ro := cdcl_ro.x * (1.0 - rudder_ventilation)
		roer_qbar = 0.5 * RHO_W * v_eff * v_eff
		var q_ro := roer_qbar * opp_ro
		var ex0 := ux_ro / vl_ro; var ey0 := uy_ro / vl_ro
		var ct := cos(turn); var st := sin(turn)
		var ex := ex0 * ct - ey0 * st; var ey := ex0 * st + ey0 * ct
		var fx_ro := q_ro * (-cdcl_ro.y * ex + cl_ro * ey)
		var fh_ro := q_ro * (-cdcl_ro.y * ey - cl_ro * ex)
		# 3) non-circulatory (added-mass) force normal to the blade:
		#    L_nc = m (V a_dot + b a_ddot), b = c/2, V = flow along the chord. The 2D mass rho pi b^2 S only holds
		#    for a tall narrow blade: water also escapes under a shallow one (plaat_meewater).
		var b_half := 0.5 * koorde_ro
		var meewater := plaat_meewater(koorde_ro, diep_ro) * (1.0 - rudder_ventilation)
		rudder_nc_force = meewater * (vt * rudder_rate + kant * b_half * rudder_accel)
		# normal of the plate = cos(a) * lift direction + sin(a) * drag direction
		var n_x := cos(a_roer) * ey + sin(a_roer) * -ex
		var n_h := cos(a_roer) * -ex + sin(a_roer) * -ey
		fx_ro += rudder_nc_force * n_x
		fh_ro += rudder_nc_force * n_h
		# Split off the pump force: what is left of the load when the blade would not turn (same flow, same
		# separation) is ordinary flow past the rudder. A blade held still sweeps no water: exactly zero.
		if rudder_rate != 0.0 or rudder_accel != 0.0:
			var stil := _vleugel_coefficienten_w(a_stil, ar_ro, float(ro_cfg["clmax"]), float(ro_cfg["cd0"]), float(ro_cfg["rendement_e"]), rudder_sep)
			var q_stil := 0.5 * RHO_W * vl_ro * vl_ro * opp_ro
			var cl_stil := stil.x * (1.0 - rudder_ventilation)
			var pomp := basis * Vector3(fx_ro - q_stil * (-stil.y * ex0 + cl_stil * ey0), 0.0, -(fh_ro - q_stil * (-stil.y * ey0 - cl_stil * ex0)))
			roer_pompkracht = Vector2(pomp.dot(fwd), pomp.dot(port))
		froer = fh_ro
		# Use the same point for velocity, stock load and torque about CG.
		var rudder_force_model := Vector3(fx_ro, 0.0, -fh_ro)
		var rudder_world := basis * rudder_force_model
		rudder_stock_moment_Nm = (rudder_cp_model - rudder_stock_point_model).cross(rudder_force_model).dot(rudder_stock_axis_model)
		var normal := Vector3(n_x, 0.0, -n_h) * kant
		var lever := (rudder_cp_model - axis_pt).cross(normal).dot(ax_ro) * ROER_CP_DRAAI
		var added := meewater * b_half
		free_helm_added_inertia = maxf(0.0, -lever * added)
		free_helm_drive += ROER_CP_DRAAI * rudder_stock_moment_Nm - lever * added * rudder_accel
		rudder_moment = rudder_arm.cross(rudder_force_model)
		roer_fx = rudder_world.dot(fwd)
		roer_fy = rudder_world.dot(port)
		rudder_vertical = rudder_world.y
		rudder_side_force = roer_fy
		fx_tot += roer_fx; fy_tot += roer_fy
		k_tot += rudder_moment.x
		n_tot += (basis * rudder_moment).y
		yaw_parts["roer"] = (basis * rudder_moment).y; yaw_parts["roer_fy"] = roer_fy
		m_pitch += rudder_moment.z

	# No independent helm impulse: at zero local flow all rudder loads vanish.

	# Damping, Munk moment & real asymmetric submerged hull weather helm
	var d_cfg: Dictionary = cfg["dynamica"]
	# Recompute the roll damping scale from the live hydrostatic GM and live roll inertia.
	# 0.55 below remains a calibrated residual factor because the hull already has radiation damping.
	var roll_stiffness_live := maxf(0.0, mass * G * hydro.gm_t_fluid)
	c_roll = 2.0 * float(d_cfg["helldemping_ratio"]) * sqrt(maxf(1.0, roll_stiffness_live * hydro.inertia_local.x))
	k_tot += -c_roll * 0.55 * p_roll
	n_tot += -float(d_cfg["gierdemping"]) * r
	var munk := -float(d_cfg.get("munk_factor", 0.5)) * (m_y - m_x) * u_water * v_water * in_water
	n_tot += munk
	yaw_parts["gierdemping"] = -float(d_cfg["gierdemping"]) * r; yaw_parts["munk"] = munk
	# First estimate of resistance line through the submerged hull.
	# Use the actual horizontal components, including sideways skin friction.
	var resistance_arm := basis * (hydro.cb_local - cg_l)
	var friction_scale := r_wrijving * in_water / v_tw if v_tw > 1e-6 else 0.0
	var drag_x := -friction_scale * u_water - (signf(u_water) * r_vorm if v_abs > 1e-6 else 0.0)
	var drag_yaw := resistance_arm.dot(fwd) * (-friction_scale * v_water) - resistance_arm.dot(port) * drag_x
	# No separate empirical "asymmetric hull" yaw couple any more (was 480 * asymmetry * u|u|).
	# Fossati §7.2: the heel-yaw link from hull shape is "quite negligible compared with the
	# enormous influence exercised by the sail plan": heel moves the drive force outboard while
	# the resistance stays on the submerged hull, which makes the boat luff. That moment is
	# already in the VLM sail torque (r x F about the CG) and in drag_yaw, and the shift of the
	# lateral centre with heel is in the hull lateral foil. The old term flipped sign with
	# windward heel and gave lee helm when the crew hiked a near-upright boat.
	var asym_yaw := 0.0
	n_tot += drag_yaw + asym_yaw
	yaw_parts["weerstand_arm"] = drag_yaw

	# ---- 9. Shore beaching collision (landSDF) ----
	on_land = false
	if lake != null:
		var sdf_val := lake.land_sdf(pos.x, pos.z)
		if sdf_val > -2.2 and not (water_override.is_valid() and water_override.call(pos.x, pos.z)):
			on_land = true
			var grad := lake.land_grad(pos.x, pos.z)
			var push := 2600.0 * (sdf_val + 2.2)
			var push_w := Vector2(-grad.x * push - 900.0 * vel_w.x, -grad.y * push - 900.0 * vel_w.z)
			fx_tot += push_w.x * fwd.x + push_w.y * fwd.z
			fy_tot += push_w.x * port.x + push_w.y * port.z

	if on_land and not _was_on_land:
		var g_in := lake.land_grad(pos.x, pos.z)
		_register_impact(maxf(0.0, vel_w.x * g_in.x + vel_w.z * g_in.y), "wal", Vector2(pos.x, pos.z))
		if meter != null:
			meter.wal(u >= 0.0, vel_w.dot(-port), maxf(0.0, vel_w.x * g_in.x + vel_w.z * g_in.y), mass)
	_was_on_land = on_land

	# ---- 9a. Ondiep water: eerst loopt het zwaard over de bodem, dan de romp. Alleen waar de diepte bekend is (LakeData.diepte);
	# op de plas houdt de oever hierboven je tegen. Zand en slib: wrijving tegen de vaart in, meer naarmate hij dieper zit.
	grond_zwaard = 0.0
	grond_romp = 0.0
	if lake != null and lake.heeft_diepte():
		var water := -lake.bodem_op(pos.x, pos.z, lake.land_sdf(pos.x, pos.z))
		var diepst := float(zw_cfg["diepte_m"]) * board
		grond_romp = maxf(0.0, draft_body + SCHEG - water)
		grond_zwaard = clampf(draft_body + diepst - water, 0.0, diepst)
		var v_w := Vector2(vel_w.x, vel_w.z)
		if grond_zwaard + grond_romp > 0.0 and v_w.length_squared() > 1e-8:
			# het zwaard draait omhoog als het de bodem raakt, dus de kracht blijft klein; de romp ligt met zijn gewicht op het zand
			var rem := 420.0 * minf(grond_zwaard / 0.25, 1.0) + 0.2 * mass * 9.81 * minf(grond_romp / 0.25, 1.0)
			var f_grond := -v_w.normalized() * rem * minf(v_w.length() / 0.12, 1.0)
			fx_tot += f_grond.x * fwd.x + f_grond.y * fwd.z
			fy_tot += f_grond.x * port.x + f_grond.y * port.z

	# ---- 9aa. Een staande mast (er staat nog een zeil) komt niet onder een lage brug door ----
	if brug_bij and maxf(main_hoist, jib_hoist) > 0.05:
		var arm := Vector2(fwd.x, fwd.z) * mast_x_local
		var f_mast := Vaarroute.mast_kracht(Vector2(pos.x, pos.z) + arm, Vector2(vel_w.x + r * arm.y, vel_w.z - r * arm.x))
		if f_mast != Vector2.ZERO:
			fx_tot += f_mast.x * fwd.x + f_mast.y * fwd.z
			fy_tot += f_mast.x * port.x + f_mast.y * port.z
			n_tot += arm.y * f_mast.x - arm.x * f_mast.y

	# ---- 9b. WP-3.3 Steigers (capsule-obstakels): veerkracht + demping op het rompcontactpunt ----
	contact_force = 0.0
	var touching := false
	var obs := obstacles + static_obstacles if not static_obstacles.is_empty() else obstacles
	if havens != null:
		var hier := havens.bij(pos.x, pos.z)
		if not hier.is_empty():
			obs = obs + hier
	var stbd_xz := Vector2(-fwd.z, fwd.x)
	var hull_w := PackedVector2Array()
	var hull_reach := hull_half_len + hull_half_beam
	for ob: Dictionary in obs:
		var ob_a: Vector2 = ob["a"]
		var ob_b: Vector2 = ob["b"]
		var ob_r := float(ob["r"])
		var ob_v: Vector2 = ob.get("v", Vector2.ZERO)
		if hull_outline.size() >= 3:
			if ob_a.distance_squared_to(ob_b) < 1e-6:
				var max_r := hull_reach + ob_r
				if ob_a.distance_squared_to(Vector2(pos.x, pos.z)) > max_r * max_r:
					continue
				if hull_w.is_empty():
					hull_w.resize(hull_outline.size())
					for i in hull_outline.size():
						var lp := hull_outline[i]
						hull_w[i] = Vector2(pos.x + fwd.x * lp.x + stbd_xz.x * lp.y, pos.z + fwd.z * lp.x + stbd_xz.y * lp.y)
				var phit := _paal_hull_hit(hull_w, ob_a, ob_r)
				if phit.is_empty():
					continue
				var hn: Vector2 = phit["n"]
				var hp: Vector2 = phit["pt"]
				var hrel := Vector2(hp.x - pos.x, hp.y - pos.z)
				var hv := Vector2(vel_w.x + r * hrel.y, vel_w.z - r * hrel.x) - ob_v
				var vn := hv.dot(hn)
				if not touching and not in_contact:
					_register_impact(maxf(0.0, -vn), "steiger", ob_a)
				touching = true
				var f_n := maxf(0.0, DOCK_K * float(phit["pen"]) - DOCK_C * vn)
				var tang := Vector2(-hn.y, hn.x)
				var f_t := clampf(-DOCK_FRICTION_C * hv.dot(tang), -0.4 * f_n, 0.4 * f_n)
				var f_w := hn * f_n + tang * f_t
				contact_force += f_n
				fx_tot += f_w.x * fwd.x + f_w.y * fwd.z
				fy_tot += f_w.x * port.x + f_w.y * port.z
				n_tot += hrel.y * f_w.x - hrel.x * f_w.y
				if meter != null:
					var lp_hit := Vector2(hrel.x * fwd.x + hrel.y * fwd.z, hrel.dot(stbd_xz))
					var tl := Vector2(tang.x * fwd.x + tang.y * fwd.z, tang.dot(stbd_xz))
					meter.contact(ob.get("id", ob_a.snapped(Vector2(0.5, 0.5))) if ob_v == Vector2.ZERO else "boot", ob.get("mat", "vlet" if ob.has("boot") else "hout"), lp_hit,
						Vector2(hn.x * fwd.x + hn.y * fwd.z, hn.dot(stbd_xz)), vn, hv.dot(tang) * (-1.0 if tl.x < 0.0 else 1.0), f_n, 1.0, dt)
				continue
			var hits: Array = []
			var best_vn := 0.0
			var best_pt := ob_a
			for lp in hull_outline:
				var hp := Vector2(pos.x + fwd.x * lp.x + stbd_xz.x * lp.y, pos.z + fwd.z * lp.x + stbd_xz.y * lp.y)
				var q := _closest_point_on_segment(hp, ob_a, ob_b)
				var d_vec := hp - q
				var dist := d_vec.length()
				if dist >= ob_r or dist < 1e-5:
					continue
				var n := d_vec / dist
				var rel := Vector2(hp.x - pos.x, hp.y - pos.z)
				var v_pt := Vector2(vel_w.x + r * rel.y, vel_w.z - r * rel.x) - ob_v
				var vn := v_pt.dot(n)
				if vn < best_vn or hits.is_empty():
					best_vn = vn
					best_pt = q
				hits.append({"n": n, "lp": lp, "rel": rel, "v_pt": v_pt, "vn": vn, "pen": ob_r - dist})
			if hits.is_empty():
				continue
			if not touching and not in_contact:
				_register_impact(maxf(0.0, -best_vn), "steiger", best_pt)
			touching = true
			var w_inv := 1.0 / float(hits.size())
			for h: Dictionary in hits:
				var hn: Vector2 = h["n"]
				var hrel: Vector2 = h["rel"]
				var hv: Vector2 = h["v_pt"]
				var f_n := maxf(0.0, DOCK_K * float(h["pen"]) - DOCK_C * float(h["vn"])) * w_inv
				var tang := Vector2(-hn.y, hn.x)
				var f_t := clampf(-DOCK_FRICTION_C * hv.dot(tang) * w_inv, -0.4 * f_n, 0.4 * f_n)
				var f_w := hn * f_n + tang * f_t
				contact_force += f_n
				fx_tot += f_w.x * fwd.x + f_w.y * fwd.z
				fy_tot += f_w.x * port.x + f_w.y * port.z
				n_tot += hrel.y * f_w.x - hrel.x * f_w.y
				if meter != null:
					var tl := Vector2(tang.x * fwd.x + tang.y * fwd.z, tang.dot(stbd_xz))
					meter.contact(ob.get("id", ob_a.snapped(Vector2(0.5, 0.5))) if ob_v == Vector2.ZERO else "boot", ob.get("mat", "vlet" if ob.has("boot") else "hout"), h["lp"],
						Vector2(hn.x * fwd.x + hn.y * fwd.z, hn.dot(stbd_xz)), h["vn"], hv.dot(tang) * (-1.0 if tl.x < 0.0 else 1.0), f_n, w_inv, dt)
			continue
		var hull_a := Vector2(pos.x - fwd.x * hull_half_len, pos.z - fwd.z * hull_half_len)
		var hull_b := Vector2(pos.x + fwd.x * hull_half_len, pos.z + fwd.z * hull_half_len)
		var cp := closest_points_segments(hull_a, hull_b, ob_a, ob_b)
		var d_vec: Vector2 = cp[0] - cp[1]
		var dist := d_vec.length()
		var reach := ob_r + hull_half_beam
		if dist >= reach or dist < 1e-5:
			continue
		var n := d_vec / dist                       # van steiger naar boot
		# Contact on the hull side, not on the centreline: the friction along the other hull then has its lever.
		var rel := Vector2(cp[0].x - pos.x, cp[0].y - pos.z) - n * hull_half_beam
		# Snelheid van het contactpunt: omega x rel met omega = (0, r, 0) → (r*rel_z, 0, -r*rel_x)
		var v_pt := Vector2(vel_w.x + r * rel.y, vel_w.z - r * rel.x) - ob_v   # t.o.v. de ander (steiger: 0)
		var vn := v_pt.dot(n)                       # < 0 = nadert de steiger
		if not touching and not in_contact:
			_register_impact(maxf(0.0, -vn), "steiger", cp[1])
		touching = true
		var f_n := maxf(0.0, DOCK_K * (reach - dist) - DOCK_C * vn)
		var tang := Vector2(-n.y, n.x)
		var f_t := clampf(-DOCK_FRICTION_C * v_pt.dot(tang), -0.4 * f_n, 0.4 * f_n)
		var f_w := n * f_n + tang * f_t
		contact_force += f_n
		var f_fwd := f_w.x * fwd.x + f_w.y * fwd.z
		var f_port := f_w.x * port.x + f_w.y * port.z
		fx_tot += f_fwd
		fy_tot += f_port
		n_tot += rel.y * f_w.x - rel.x * f_w.y
	in_contact = touching
	if meter != null:
		meter.stap(dt)

	# ---- 9c. Sleeplijn en anker: kracht op het punt waar de lijn vastzit ----
	for l: Array in trek:
		var f_lijn: Vector3 = l[1]
		var m_lijn := (basis * ((l[0] as Vector3) - cg_l)).cross(f_lijn)
		var m_boot := basis_inv * m_lijn
		fx_tot += f_lijn.dot(fwd)
		fy_tot += f_lijn.dot(port)
		k_tot += m_boot.x
		n_tot += m_lijn.y
		m_pitch += m_boot.z
		rudder_vertical += f_lijn.y

	# ---- 10. Integrate 6-DOF Equations of Motion ----
	m_x = mass * (1.0 + float(d_cfg["toegevoegde_massa_vooruit"]))
	m_y = mass * (1.0 + float(d_cfg["toegevoegde_massa_opzij"]))
	# ---- Wrikken: één riem door het wrikgat in de spiegel (x = -2.38 m). Het blad zwaait als een vleugel heen en
	# weer; de stuwkracht valt weg als de boot zo snel gaat als het blad kan zwaaien (~1,5 m/s:
	# een slag van ~0,9 Hz, zo snel zwaait het blad dwars door het water). Eén volwassene haalt aan zo'n riem ~110 N in stilstand. Met het roer stuur je de riem
	# mee: zijwaartse component op de spiegel.
	# Achteruit (wrik < 0): het blad staat andersom schuin en duwt het water naar voren, met dezelfde kracht als vooruit
	# (vereenvoudiging: in het echt gaat het wat stroever). Schuin trekt de riem de spiegel de andere kant op dan
	# vooruit: de boot stuurt achteruit zoals met het roer. Lig je ergens tegenaan, dan duwt de bemanning af op de
	# steiger, de paal, de wal of de andere boot: twee man samen ~280 N, tot je er goed los van bent.
	var wrik := clampf(float(input.get("wrik", 0.0)), -1.0, 1.0)
	var roei := clampf(float(input.get("roei", 0.0)), -1.0, 1.0)
	afduw_t = AFDUW_NA if in_contact or on_land or grond_romp > 0.0 else maxf(0.0, afduw_t - dt)
	if roei < 0.0 and afduw_t > 0.0:      # wie roeit duwt met zijn riem af
		wrik = roei
		roei = 0.0
	wrik_kracht = 0.0
	if wrik != 0.0 and in_water > 0.0:
		var t_wrik := (AFDUW_N if wrik < 0.0 and afduw_t > 0.0 else 110.0) * wrik * clampf(1.0 - signf(wrik) * u / 1.5, 0.0, 1.2)
		var stuur := clampf(float(input.get("rudder", 0.0)), -1.0, 1.0) * 0.8   # riem tot ~45 graden schuin
		var f_fwd_w := t_wrik * cos(stuur)
		var f_lat_w := t_wrik * sin(stuur)   # zelfde draairichting als het roer (tests/test_wrikken.gd)
		fx_tot += f_fwd_w
		fy_tot += f_lat_w
		n_tot += wrik_x * f_lat_w
		wrik_kracht = t_wrik
	_roei_slag(roei if in_water > 0.0 else 0.0, dt)
	if roei_diep:
		var hoek := lerpf(-ROEI_UITSLAG, ROEI_UITSLAG, roei_x)
		for kant: float in [-1.0, 1.0]:
			var f_blad := _roei_blad(hoek, roei_draai, kant)
			var f_voor := f_blad * cos(hoek)
			var f_bak := -kant * f_blad * sin(hoek)
			fx_tot += f_voor
			fy_tot += f_bak
			n_tot += (ROEI_DOL.x - ROEI_BUITEN * sin(hoek)) * f_bak + kant * (ROEI_DOL.y + ROEI_BUITEN * cos(hoek)) * f_voor
			roei_kracht += f_voor
	var i_roll := hydro.inertia_local.x
	var i_yaw := hydro.inertia_local.y
	var i_pitch := hydro.inertia_local.z
	# Rebuild the symmetric live inertia tensor. The diagonal scale factors match the existing
	# added-inertia approximations; products of inertia come from the actual live mass distribution.
	var ip := hydro.inertia_products_local
	var ixy := ip.x * sqrt(1.25)
	var ixz := ip.y * sqrt(1.20)
	var iyz := ip.z * sqrt(1.25 * 1.20)
	var inertia_tensor := Basis(
		Vector3(i_roll, ixy, ixz),
		Vector3(ixy, i_yaw, iyz),
		Vector3(ixz, iyz, i_pitch)
	)
	var omega_body := Vector3(p_roll, r, q_pitch)
	var moment_body := Vector3(k_tot, n_tot, m_pitch - 850.0 * q_pitch)
	# Euler's rigid-body equation: M = I*omega_dot + omega x (I*omega).
	# Fall back to the former diagonal solve only if invalid mass data makes I singular.
	var angular_accel := Vector3(k_tot / i_roll, n_tot / i_yaw, (m_pitch - 850.0 * q_pitch) / i_pitch)
	if inertia_tensor.determinant() > 1e-6:
		var angular_momentum := inertia_tensor * omega_body
		angular_accel = inertia_tensor.inverse() * (moment_body - omega_body.cross(angular_momentum))
	var dr := angular_accel.y
	var dp := angular_accel.x
	var dq := angular_accel.z

	# Surge/sway coupling in a turn. The rigid-body part (mass * v * r) is pure kinematics. The added-mass
	# part is the ideal-fluid Munk/Kirchhoff term; flow separation along a drifting hull cuts it the same
	# way it cuts the Munk yaw moment above (MMG, Inoue/Kijima: X_vr = c_m * m_y_added, c_m ~ 0.5).
	var m_vr := mass + float(d_cfg.get("munk_factor", 0.5)) * (m_y - mass)
	var du := (fx_tot + m_vr * v * r) / m_x
	var dv := (fy_tot - m_x * u * r) / m_y
	var heave_added_mass_ratio := maxf(0.0, float(d_cfg.get("toegevoegde_massa_verticaal", 0.45)))
	var heave_residual_damping := maxf(0.0, float(d_cfg.get("heave_residuele_demping_per_s", 0.35)))
	var ay := (hydro.buoy_force_world.y + hydro.damp_force_world.y + rudder_vertical - mass * G) / (mass * (1.0 + heave_added_mass_ratio))

	u += du * dt
	v += dv * dt
	r += dr * dt
	p_roll += dp * dt
	q_pitch += dq * dt
	vy = (vy + ay * dt) * exp(-heave_residual_damping * maxf(dt, 0.0))

	phi = clampf(phi + p_roll * dt, -1.25, 1.25)
	pitch = clampf(pitch + q_pitch * dt, -0.35, 0.35)
	yaw += r * dt
	pos.y = clampf(pos.y + vy * dt, -1.5, 2.5)

	var fwd_new := get_forward_xz()
	var port_new := -get_right_xz()
	pos.x += (u * fwd_new.x + v * port_new.x) * dt
	pos.z += (u * fwd_new.z + v * port_new.z) * dt

	# ---- 11. Sync visual outputs & rich naval telemetry ----
	boom = main_cloth.boom_angle
	jib = jib_cloth.jib_clew_angle
	side = lee_main
	jside = lee_jib
	heel = -phi
	aoa = deg_to_rad(vlm.main_aoa_avg)
	jaoa = deg_to_rad(vlm.jib_aoa_avg)
	flap = vlm.main_luff_front
	jflap = vlm.jib_luff_avg
	main_f = vlm.main_force.length() * main_hoist
	jib_f = vlm.jib_force.length() * jib_hoist
	sail_force = main_f + jib_f
	drive = sail_world.dot(fwd)
	stall_main = vlm.main_stall_avg > 0.5
	stall_jib = vlm.jib_stall_avg > 0.5 and jib_mode == "normal"

	leeway = atan2(-v, maxf(0.05, absf(u)))
	var a_stall_z := float(zw_cfg["clmax"]) / (TAU * ar_z / (ar_z + 2.0)) + deg_to_rad(3.0)
	board_load = absf(a_z) / maxf(a_stall_z, 0.05)

	# Signed first moments of the lateral forces, separate from the yaw
	# produced by fore/aft forces. A cancelling force couple has no centre.
	var ce_sum := Vector3.ZERO
	var ce_load := 0.0
	var port_local := basis_inv * port
	for k in range(vlm.panel_force.size()):
		var side_load := vlm.panel_force[k].dot(port_local) * (main_hoist if k < vlm.n_main else jib_hoist)
		ce_sum += vlm.panel_point[k] * side_load
		ce_load += absf(side_load)
	var ce_valid := absf(sail_port) >= maxf(1.0, 0.10 * ce_load)
	var ce_point := ce_sum / sail_port if ce_valid else vlm.ce_local
	ce = ce_point.x
	var clr_load := absf(zwaard_fy) + absf(romp_lateraal_fy) + strip_load
	var clr_result := lateral_resistance_centre_x(x_cg_vs, water_fy, water_n, water_yfx, x_cg_vs, maxf(1.0, 0.10 * clr_load))
	clr = float(clr_result.x) - 2.85
	var clr_y := hull_y + (board_y - hull_y) * zwaard_fy / water_fy if clr_result.defined else hull_y
	var clr_z := hydro.lateral_centre.z * (romp_lateraal_fy + som_dw * cphi) / water_fy if clr_result.defined else 0.0
	var clr_point := Vector3(clr, clr_y, clr_z)
	var separation := basis * (ce_point - clr_point)
	var side_yaw := (basis * (ce_sum - cg_l * sail_port)).dot(fwd)
	var drive_yaw := sail_yaw - side_yaw
	# Per sail: the point on its line of action and its resultant force (boat-local frame).
	# Point = panel points weighted by each panel force projected on the sail's own resultant.
	# Yaw = ((point - CG) x F) . up, so direction and lever of each arrow give its moment.
	var sail_pts := [Vector3.ZERO, Vector3.ZERO]
	var sail_w := [0.0, 0.0]
	var sail_f := [vlm.main_force * main_hoist, vlm.jib_force * jib_hoist]
	for k in range(vlm.panel_force.size()):
		var si := 0 if k < vlm.n_main else 1
		var fk: Vector3 = sail_f[si]
		if fk.length_squared() < 1e-6:
			continue
		var wk: float = vlm.panel_force[k].dot(fk.normalized()) * (main_hoist if si == 0 else jib_hoist)
		sail_pts[si] += vlm.panel_point[k] * wk
		sail_w[si] += wk
	var sail_yaws := [0.0, 0.0]
	for si in range(2):
		if absf(sail_w[si]) > 1.0:
			sail_pts[si] = sail_pts[si] / sail_w[si]
		else:
			sail_pts[si] = vlm.ce_local
		var fv: Vector3 = sail_f[si]
		sail_yaws[si] = (basis * ((sail_pts[si] - cg_l).cross(fv))).dot(Vector3.UP)
	lat_force = -water_fy
	flooded = hydro.flooded
	if hydro.crew_positions.size() > 0:
		crew_side = 1.0 if hydro.crew_positions[0].z >= 0.0 else -1.0

	# Keuning & Sonnenberg (1998) / ORC VPP Effective Draft (Te) & hydrodynamic induced drag diagnostic
	effective_draft_m = (hydro.draft_live + diep_z) * (0.86 + 0.14 * cphi) * (1.0 - 0.18 * clampf(fn_num, 0.0, 0.5))
	var spd_w2 := maxf(u_water * u_water + v_water * v_water, 0.15)
	var r_induced_n := (water_fy * water_fy) / maxf(0.5 * RHO_W * spd_w2 * PI * effective_draft_m * effective_draft_m, 1.0)
	var spd_now := sqrt(u * u + v * v)
	var vmg_kn := spd_now * cos(wr) * 1.94384

	var icr := instantaneous_centre_of_rotation(u, v, r)
	telemetry = {
		"twa_deg": twa_deg,
		"vmg_kn": vmg_kn,
		"schijnbare_wind_hoek": rad_to_deg(gamma0),
		"schijnbare_wind": a_spd,
		"awa_leeway_shift_deg": awa_leeway_shift_deg,
		"vlm_main_dp_front": vlm.main_dp_front,
		"vlm_main_dp_back": vlm.main_dp_back,
		"vlm_main_luff_front": vlm.main_luff_front,
		"vlm_main_luff_back": vlm.main_luff_back,
		"vlm_main_backwind": vlm.main_backwind_front,
		"vlm_main_wrong_side_frac": vlm.main_wrong_side_frac,
		"vlm_main_f_sep": vlm.main_f_sep_avg,
		"vlm_aic_valid": vlm._lu_valid,
		"vlm_aic_failure_count": vlm.aic_failure_count,
		"vlm_aic_failure_reason": vlm.aic_failure_reason,
		"vlm_aic_pivot_ratio": vlm.aic_pivot_ratio,
		"vlm_aic_min_pivot": vlm.aic_min_pivot,
		"vlm_aic_max_pivot": vlm.aic_max_pivot,
		"vlm_jib_f_sep": vlm.jib_f_sep_avg,
		"vlm_mast_bubble": vlm.mast_bubble_deficit,
		"vlm_main_chord_dp": vlm.main_chord_dp.duplicate(),
		"vlm_main_chord_luff": vlm.main_chord_luff.duplicate(),
		"vlm_jib_chord_dp": vlm.jib_chord_dp.duplicate(),
		"vlm_slot_downwash_span": vlm.slot_downwash_span.duplicate(),
		"vlm_slot_upwash_jib_deg": vlm.slot_upwash_jib_deg,
		"vlm_slot_downwash_main_deg": vlm.slot_downwash_main_deg,
		"main_drive_N": (basis * vlm.main_force).dot(fwd) * main_hoist,
		"jib_drive_N": (basis * vlm.jib_force).dot(fwd) * jib_hoist,
		"main_sheet_tension_N": main_cloth.main_sheet_tension_N,
		"jib_sheet_tension_N": jib_cloth.jib_sheet_tension_N,
		"gaff_twist_deg": rad_to_deg(absf(main_cloth.gaff_twist_rad)),
		"gybe_jolt_Nm": absf(main_cloth.gybe_roll_Nm),
		"boom_in_water": boom_in_water,
		"R_wrijving_N": r_wrijving,
		"R_golf_N": r_golf,
		"R_bow_N": r_bow,
		"R_transom_N": r_transom,
		"R_induced_N": r_induced_n,
		"R_totaal_N": r_tot,
		"effective_draft_m": effective_draft_m,
		"orb_surge_ms": u_orb,
		"froude": fn_num,
		"S_nat_live": s_nat_cur,
		"Lwl_live": lwl_cur,
		"Awp_live": hydro.awp_live,
		"draft_m": hydro.draft_live,
		"bow_area": hydro.bow_proj_area,
		"transom_area": hydro.transom_area,
		"pitch_deg": rad_to_deg(pitch),
		"heave_added_mass_ratio": heave_added_mass_ratio,
		"heave_residual_damping_per_s": heave_residual_damping,
		"crew_count": crew_count,
		"total_mass_kg": mass,
		"kb_m": hydro.kb_live,
		"kg_m": hydro.kg_live,
		"bm_t_m": hydro.bm_t_live,
		"gm_t_solid_m": hydro.gm_t_solid,
		"gm_t_fluid_m": hydro.gm_t_fluid,
		"gm_l_m": hydro.gm_l_live,
		"fsc_m": hydro.fsc_live,
		"gz_m": hydro.gz_live,
		"cg_x": hydro.cg_local.x,
		"cg_y": hydro.cg_local.y,
		"cg_z": hydro.cg_local.z,
		"cb_x": hydro.cb_local.x,
		"cb_y": hydro.cb_local.y,
		"cb_z": hydro.cb_local.z,
		"golf_Hs": hs,
		"golf_kracht_x_N": golf_f.x,
		"golf_kracht_y_N": golf_f.y,
		"drifthoek_graden": rad_to_deg(leeway),
		"roer_N": froer,
		"ce_x_m": ce,
		"ce_resultant_defined": ce_valid,
		"ce_local_m": ce_point,
		"grootzeil_punt_local": sail_pts[0],
		"fok_punt_local": sail_pts[1],
		"grootzeil_kracht_local": sail_f[0],
		"fok_kracht_local": sail_f[1],
		"grootzeil_gier_Nm": sail_yaws[0],
		"fok_gier_Nm": sail_yaws[1],
		"clr_local_m": clr_point,
		"ce_clr_cross_m": separation.dot(stbd),
		"heel_drive_yaw_Nm": drive_yaw,
		"hull_asym_yaw_Nm": asym_yaw,
		"hull_drag_yaw_Nm": drag_yaw,
		"luff_rate_deg_s": rad_to_deg(r) * signf(sin(wr)) if ws_eff > 0.1 else 0.0,
		"zeil_zij_gier_Nm": side_yaw,
		"main_yaw_Nm": (basis * vlm.main_torque).y * main_hoist,
		"jib_yaw_Nm": (basis * vlm.jib_torque).y * jib_hoist,
		"clr_x_m": clr,
		"clr_resultant_defined": bool(clr_result.defined),
		"ce_clr_lead_m": separation.dot(fwd),
		"sail_Fx_N": sail_world.dot(fwd),
		"sail_Fport_N": sail_port,
		"sail_Fup_N": sail_world.y,
		"grootzeil_Fx_N": (basis * vlm.main_force).dot(fwd) * main_hoist,
		"grootzeil_Fport_N": (basis * vlm.main_force).dot(port) * main_hoist,
		"fok_Fx_N": (basis * vlm.jib_force).dot(fwd) * jib_hoist,
		"fok_Fport_N": (basis * vlm.jib_force).dot(port) * jib_hoist,
		"sail_lateral_force_N": sail_port,
		"sail_yaw_moment_Nm": sail_yaw,
		"water_lateral_force_N": water_fy,
		"water_yaw_moment_Nm": water_n,
		"water_lateral_fx_moment_Nm": water_yfx,
		"zwaard_Fx_N": zwaard_fx,
		"zwaard_Fport_N": zwaard_fy,
		"romp_lateraal_Fx_N": romp_lateraal_fx,
		"romp_lateraal_Fport_N": romp_lateraal_fy,
		"roer_Fx_N": roer_fx,
		"roer_Fport_N": roer_fy,
		"zwaard_inflow_speed_ms": vl_z,
		"zwaard_alpha_deg": rad_to_deg(a_z),
		"zwaard_dynamic_pressure_Pa": zwaard_qbar,
		"zwaard_aspect_ratio": ar_z,
		"zwaard_ondergedompeld_oppervlak_m2": opp_z,
		"zwaard_blootstellingsfractie": (opp_z / maxf(float(zw_cfg["oppervlak_m2"]), 1e-4)),
		"roer_inflow_speed_ms": vl_ro,
		"roer_zog_factor": lerpf(1.0, wake_speed, wake_share),
		"roer_gier_Nm": (basis * rudder_moment).y,
		"zeilen_gier_Nm": sail_yaw,
		"romp_zwaard_gier_Nm": water_n,
		"roer_cp_local": rudder_cp_model,
		"roer_local_forward_flow_ms": ux_ro,
		"roer_local_lateral_flow_ms": uy_ro,
		"roer_angle_deg": rad_to_deg(roer_vs),
		"roer_alpha_deg": rad_to_deg(a_roer),
		"roer_pomp_graden": rudder_pitch_deg,
		"roer_massa_kracht_N": rudder_nc_force,
		"roer_water_m3s": roer_water_m3s,
		"roer_pompkracht_N": roer_pompkracht.length(),
		"roer_loslating": rudder_sep,
		"roer_dynamic_pressure_Pa": roer_qbar,
		"roer_aspect_ratio": ar_ro,
		"romp_lateraal_aspect_ratio": ar_rl,
		"zwaard_lateral_force_N": board_side_force,
		"roer_lateral_force_N": rudder_side_force,
		"roer_roerkoningmoment_Nm": rudder_stock_moment_Nm,
		"sum_force_surge_N": fx_tot,
		"sum_force_sway_N": fy_tot,
		"sum_moment_roll_Nm": k_tot,
		"sum_moment_yaw_Nm": n_tot,
		"sum_moment_pitch_Nm": m_pitch,
		"inertia_roll_kgm2": i_roll,
		"inertia_yaw_kgm2": i_yaw,
		"inertia_pitch_kgm2": i_pitch,
		"inertia_Ixy_kgm2": ip.x,
		"inertia_Ixz_kgm2": ip.y,
		"inertia_Iyz_kgm2": ip.z,
		"angular_accel_roll_rad_s2": dp,
		"angular_accel_yaw_rad_s2": dr,
		"angular_accel_pitch_rad_s2": dq,
		"icr_defined": bool(icr.defined),
		"icr_x_m": float(icr.x),
		"icr_y_port_m": float(icr.y_port),
		"turn_radius_m": float(icr.radius),
		"yaw_rate_rad_s": r,
		"yaw_acceleration_rad_s2": dr,
		"roer_neerstroming_graden": rad_to_deg(neer),
		"roer_kick_N": 0.0, # Legacy telemetry key.
		"roer_alpha_defined": rudder_loaded,
		"roer_ventilatie": rudder_ventilation,
		"munk_moment_Nm": munk,
		"helling_graden": rad_to_deg(phi),
		"volgelopen": flooded,
		"water_in_boat_kg": hydro.water_in_boat_kg,
		"freeboard_m": hydro.gunwale_min_freeboard,
	}

	return {
		"apparent": a_spd,
		"awa": atan2(fr, -fa),
		"gust": gust,
		"speed": sqrt(u * u + v * v),
		"vx": u,
	}


## Een riem (kant 1 stuurboord, -1 bakboord) die met draai rad/s om de dol gaat: de kracht van het water op het blad, haaks op de riem.
## Het blad slipt door het water: die kracht gaat met het kwadraat van het verschil tussen hoe snel het blad gaat en hoe snel de boot
## daar vaart. Vaart de boot harder, dan moet de roeier dus sneller trekken voor dezelfde kracht.
func _roei_blad(hoek: float, draai: float, kant: float) -> float:
	var bx := ROEI_DOL.x - ROEI_BUITEN * sin(hoek)
	var bz := ROEI_DOL.y + ROEI_BUITEN * cos(hoek)
	var slip := draai * ROEI_BUITEN - (u + r * kant * bz) * cos(hoek) + kant * sin(hoek) * (v + r * bx)
	return 0.5 * RHO_W * ROEI_BLAD * slip * absf(slip)


## Een stap van de roeislag: het blad gaat door het water van inpik naar uitpik (strijken: andersom) en door de lucht terug. Hoe snel de
## haal gaat volgt uit de kracht van de roeiers tegen die van het water; dat evenwicht wordt gezocht door steeds te halveren.
func _roei_slag(roei: float, dt: float) -> void:
	roei_kracht = 0.0
	roei_draai = 0.0
	if roei == 0.0:      # rust: de bladen uit het water, de riemen dwars
		roei_diep = false
		_roei_t = 0.0
		roei_x = move_toward(roei_x, 0.5, dt * 0.6)
		return
	var heen := signf(roei)
	var eind := 1.0 if heen > 0.0 else 0.0
	if not roei_diep:
		if _roei_t <= 0.0:
			_roei_van = roei_x
		_roei_t += dt
		roei_x = lerpf(_roei_van, 1.0 - eind, smoothstep(0.0, 1.0, _roei_t / ROEI_TERUG))
		if _roei_t < ROEI_TERUG:
			return
		roei_diep = true
		_roei_t = 0.0
	var hoek := lerpf(-ROEI_UITSLAG, ROEI_UITSLAG, roei_x)
	var deel := absf(roei_x - (1.0 - eind))      # zo ver is de haal
	var kracht := ROEI_N * (0.35 + 0.65 * absf(roei)) * (1.0 if heen > 0.0 else ROEI_STRIJK) * clampf(minf(0.45 + 3.5 * deel, 0.45 + 3.5 * (1.0 - deel)), 0.0, 1.0)
	var laag := 0.0
	var hoog := ROEI_VLUG / ROEI_BINNEN
	for i in range(14):
		var om := 0.5 * (laag + hoog)
		var water := heen * (_roei_blad(hoek, heen * om, -1.0) + _roei_blad(hoek, heen * om, 1.0)) * ROEI_BUITEN
		var trek := 2.0 * kracht * (1.0 - om * ROEI_BINNEN / ROEI_VLUG) * ROEI_BINNEN
		if water < trek:
			laag = om
		else:
			hoog = om
	roei_draai = heen * 0.5 * (laag + hoog)
	roei_x = clampf(roei_x + roei_draai * dt / (2.0 * ROEI_UITSLAG), 0.0, 1.0)
	if absf(roei_x - eind) < 0.001:      # uitpik
		roei_diep = false
		_roei_t = 0.0
