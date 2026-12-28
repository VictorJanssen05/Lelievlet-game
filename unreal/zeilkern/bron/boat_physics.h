// Gemaakt uit scripts/core/boat_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "hull_hydrostatics.h"
#include "lake_data.h"
#include "sail_cloth.h"

namespace zeil {

class BoatPhysics {
public:
	// Next-generation 6-DOF sailing physics engine for the Scouting Lelievlet.
	// Combines:
	//  1. Coupled 3D Vortex Lattice Method (SailVLM): 32 coupled vortex-ring panels (5x4 main + 4x3 jib),
	//     exact Biot-Savart mutual induction (true Arvel Gentry circulation slot effect: main upwash on jib,
	//     jib downwash on main luff, emergent partial-sail luffing & backwinding), two-way FSI cloth velocity
	//     damping, mast wake shadow, wrong-side leeway inflow detection, dual-side telltales, and live 3D velocity query.
	//  2. Deformable FSI Mass-Spring Cloth Sails (SailCloth): tension-only woven cloth driven by VLM Δp,
	//     real boom/gaff rotational dynamics + grootschoot & fokkenschoot tensions, piekeval (twist),
	//     onderlijk (camber), and fok-leioog (slot geometry), plus local front-of-sail luffing & backwinding.
	//  3. 3D Waterline-Clipped Hull Hydrostatics (HullHydrostatics): 174 oriented hull triangles built from the
	//     58 real Lelievlet stations, exact 2/3-depth center of pressure over live Gerstner waves,
	//     dynamic 3D crew weight CG & inertia with scramble speed, bow-down "blok" drag, transom drag,
	//     continuous open-boat gunwale flooding + Free-Surface Effect ("vrij vloeistofoppervlak") + bailing.
	//  4. VletSim Naval Hydrodynamics: ITTC-1957 viscous drag, Delft Systematic Yacht Hull Series Froude
	//     wave-making resistance, JONSWAP + Faltinsen-Fujii-Takahashi added wave resistance, 3D mirror-plane
	//     foils (centreboard, lateral hull, rudder with high-heel ventilation), 6-strip cross-flow hull drag,
	//     Prandtl centreboard->rudder downwash, local rudder inflow, Munk moment, and landSDF grounding.
	//
	// World axes (Godot): +X = East, +Y = Up, -Z = North (+Z = South).
	// Boat local axes: +X = Bow, +Y = Up, +Z = Starboard (-Z = Port).

	static constexpr double G = 9.81;
	static constexpr double RHO_W = 1000.0;
	static constexpr double RHO_A = 1.225;
	static constexpr double NU_W = 1.14e-6;
	// Sub-solvers
	SailVLM vlm;
	SailCloth main_cloth;
	SailCloth jib_cloth;
	HullHydrostatics hydro;
	// Loaded vlet_physics.json parameters & derived hydrostatics
	Variant cfg = Variant::boek({});
	double mass = 900.0;
	double x_cg_vs = 2.75;
	double z_wl = 0.295;
	double draft_body = 0.29;  // live draft at midships along the boat's vertical (m)
	double lwl = 4.06;
	double bwl = 1.54;
	double s_nat = 5.73;
	double m_x = 945.0;
	double m_y = 1350.0;
	double i_z_vs = 2460.0;
	double i_x_vs = 346.0;
	double c_roll = 500.0;
	// Rudder stock geometry in the boat-model frame (+X bow, +Y up, +Z starboard).
	Vector3 rudder_stock_point_model = Vector3(-2.56, 0.319, 0.0);
	Vector3 rudder_stock_axis_model = Vector3(-0.597, 0.802, 0.0).normalized();
	// Roer en helmstok als puntmassa's [kg, zwaartepunt (model, roer midden), volume m3, deel onder water]:
	// handboek blz. 40 (roerblad staal 520 x 410 x 5,5 mm, roerkoning 1" gaspijp x 1050, houder helmstok 250 x 160 x 2)
	// met volumes en zwaartepunten uit het 3D-model (objecten 173, 174, 175/176, 138; staal 7850, oregon pine 530 kg/m3).
	static const Variant ROER_MASSA;  // roerblad, 0,137 van ~0,19 m2 onder water # roerkoning en vingerlingen # houder voor de helmstok # helmstok
	// Per boottype (config, zie _lees_boottype); zonder die velden gelden de maten van de lelievlet.
	std::string soort = "vlet";
	Variant roer_massa = ROER_MASSA;
	double roer_traagheid = 2.5;  // kg m2 van blad en helmstok om de roeras
	double hull_half_len = HULL_HALF_LEN;
	double hull_half_beam = HULL_HALF_BEAM;
	// Optionele exacte romprand-contour (lokaal: x = +boeg, y = +stuurboord) voor nauwkeurige
	// steiger-/obstakelbotsdetectie zonder het ronde capsule-luchtkussen vóór een spitse boeg.
	PackedVector2Array hull_outline;
	double wrik_x = -2.38;
	// Zwaarden naast elkaar: afstand tot de hartlijn (m, + = stuurboord). De vlet heeft er een in het midden, de schouw
	// twee zijzwaarden. zwaard_standen = hoe ver elk zwaard neer staat (0 op .. 1 neer).
	PackedFloat64Array zwaard_dwars = PackedFloat64Array{0.0};
	PackedFloat64Array zwaard_standen = PackedFloat64Array{1.0};
	PackedFloat64Array _zwaard_sep = PackedFloat64Array{0.0};
	double roer_gewicht_moment = 0.0;  // Nm om de roeras door het gewicht van roer en helmstok (diagnose)
	static constexpr double HAND_W = 12.0;  // 1/s, how briskly the helmsman's arm follows the chosen helm angle
	static constexpr double ROER_CP_DRAAI = -1.0;  // draairichting van het roerblad om de as t.o.v. roer_vs (getest: zie tests)
	double rudder_sep = 0.0;  // 0 = stroming ligt aan, 1 = roer overtrokken (vorige stap); schuift het drukpunt 25% -> 50% koorde
	double board_sep = 0.0;  // 0 = flow attached on the centreboard, 1 = stalled (previous step)
	double rudder_sep_dyn = 0.0;  // lagged separation of the rudder (dynamic stall, Leishman-Beddoes T_f)
	double rudder_nc_force = 0.0;  // non-circulatory (added-mass) blade force, N
	double roer_water_m3s = 0.0;  // water the blade sweeps aside by turning relative to the boat, m3/s (0 = helm held still)
	Vector2 roer_pompkracht = Vector2::ZERO;  // N, part of the rudder force caused by that sweep (forward, to port); 0 with the helm held
	double rudder_pitch_deg = 0.0;  // extra incidence from the blade's own rotation, deg
	double rudder_stock_moment_Nm = 0.0;
	Variant golf_segmenten = Variant::lijst({});
	// Dynamic 6-DOF state
	Vector3 pos = Vector3(0.0, 0.04, 0.0);
	double yaw = 0.0;  // Godot Y-rot: 0 = bow East (+X), +PI/2 = bow North (-Z)
	double pitch = 0.0;  // Nose-up pitch about local +Z (+ = bow up, - = bow down!)
	double phi = 0.0;  // Heel about local +X (+ = heeled to starboard, - = port)
	double u = 0.0;  // Surge velocity along bow (+X, m/s)
	double v = 0.0;  // Sway velocity along port (-Z, m/s)
	double r = 0.0;  // Yaw rate about +Y (+ = turning port, rad/s)
	double p_roll = 0.0;  // Roll rate d(phi)/dt (rad/s)
	double vy = 0.0;  // Heave velocity (+Y up, m/s)
	double q_pitch = 0.0;  // Pitch rate d(pitch)/dt (rad/s)
	// Sail, rudder, trim, crew smoothed states
	int64_t zeilkant_main = -1;  // VletSim sign: -1 = starboard (+Z), +1 = port (-Z)
	int64_t zeilkant_jib = -1;
	double boom = 0.3;  // Visual/compass boom angle (rad, + = starboard)
	double jib = 0.3;  // Visual/compass jib angle (rad, + = starboard)
	double rudder = 0.0;  // -1..1 (+ = turn starboard)
	double rudder_max_angle_rad = deg_to_rad(85.0);
	double free_helm_drive = 0.0;
	std::string _prev_jib_mode = "normal";
	bool fok_over = false;  // the hauled jib sheet is the windward one: the jib stands aback
	double free_helm_added_inertia = 0.0;
	double rudder_rate = 0.0;
	double rudder_accel = 0.0;
	double _prev_roer_vs = 0.0;
	double _prev_roer_rate = 0.0;
	double board = 1.0;
	double sheet = 0.45;
	double jib_sheet = 0.45;
	double piekeval = 0.55;
	// Hoe ver de zeilen gehesen zijn (1 = top, 0 = gestreken). Volgt de inputs "main_hoist" / "jib_hoist"
	// met een realistische snelheid: strijken ~2 s (val vieren), hijsen ~4 s.
	double main_hoist = 1.0;
	double jib_hoist = 1.0;
	// Reven (rolrif, input "rif"): zoveel slagen zit het grootzeil om de giek. Een rif is een slag; 0 = heel zeil, rif_max = meest gereefd.
	double rif = 0.0;
	// Stormfok (input "stormfok"): welke fok er nu aan het voorstag zit. Wisselen kan alleen met de fok beneden.
	bool stormfok = false;
	double fok_wissel_t = 0.0;  // s, zo lang zijn ze nog bezig met de andere fok
	int64_t rif_max = 0;  // meeste slagen om de giek (config "reven"); 0 = deze boot kan niet reven
	Variant _reven = Variant::boek({});
	double _rif_tijd = 4.0;  // s per slag
	double _fok_tijd = 8.0;
	double _zakt_kg = 0.0;  // gaffel en doek dat bij het reven mee omlaag gaat
	double _opp_groot = 0.0;
	Variant _fokken = Variant::lijst({});  // [gewone fok, stormfok]: elk [hals, top, schoothoek, oppervlak m2]
	static constexpr double STRIKE_RATE = 0.5;
	static constexpr double HOIST_RATE = 0.25;
	// Zeilkracht (boot-lokaal, N) na strijken; voor uitleg-pijlen.
	Vector3 sail_force_vec = Vector3::ZERO;
	double outhaul = 0.50;
	double jib_lead = 0.45;
	double crew_trim_x = 0.0;
	double crew_hike_z = 0.0;
	int64_t crew_count = 2;
	double _actual_crew_trim_x = 0.0;
	double _actual_crew_hike_z = 0.0;
	bool auto_hike = true;
	double rudder_ventilation = 0.0;
	double awa_leeway_shift_deg = 0.0;
	double twa_deg = 0.0;
	// Voor het kompas en het scherm: de wind op de plek van de boot zelf (met draaiingen, vlagen en de wind van andere boten).
	double wind_van = 0.0;  // rad, kompasrichting waar de ware wind vandaan komt
	double schijn_hoek = 0.0;  // rad t.o.v. de boeg, + = van stuurboord: ware wind min vaart en verlijeren
	bool boom_in_water = false;
	double effective_draft_m = 0.72;
	double last_orb_surge = 0.0;
	bool _aw_init = false;
	double awx_world = 0.0;
	double awz_world = 0.0;
	double _last_ws_eff = 6.2;
	Vector3 _last_w_dir_local = Vector3(-1.0, 0.0, 0.0);
	Vector3 _last_vel_local = Vector3::ZERO;
	Vector3 _last_omega_local = Vector3::ZERO;
	Basis _last_basis = Basis::IDENTITY;
	int64_t _vlm_counter = 0;
	int64_t _vlm_aic_counter = 0;
	int64_t vlm_rhs_stride = 2;  // Fast cached-LU RHS VLM solve at 30 Hz (when dt=1/60)
	int64_t vlm_aic_stride = 6;  // Full Biot-Savart AIC + LU rebuild at 10 Hz (when dt=1/60)
	// Outputs for HUD, compass, visuals, and tests
	double fa = -1.0;
	double fr = 0.0;
	double side = 1.0;
	double jside = 1.0;
	double aoa = 0.0;
	double jaoa = 0.0;
	double flap = 0.0;
	double jflap = 0.0;
	double sail_force = 0.0;
	double main_f = 0.0;
	// Yaw moment per source (Nm, + = turn to port), filled each step for diagnosis.
	Variant yaw_parts = Variant::boek({});
	double jib_f = 0.0;
	double drive = 0.0;
	double heel = 0.0;
	double leeway = 0.0;
	double board_load = 0.0;
	double ce = 0.3;
	double clr = 0.2;
	double lat_force = 0.0;
	double board_side_force = 0.0;  // N, horizontal sideways force of the centreboard (+ = to port); diagnostic for ExplainOverlays
	double rudder_side_force = 0.0;  // N, horizontal sideways force of the rudder (+ = to port); diagnostic for ExplainOverlays
	bool stall_main = false;
	bool stall_jib = false;
	bool on_land = false;
	// WP-3.3 — Vaste obstakels zoals steigers, gezet door het parkoers (CourseMode/DockChecker):
	// [{"a": Vector2, "b": Vector2, "r": float}] = capsule in wereld-XZ (x = Oost, y = wereld-Z), r = halve breedte (m).
	Variant obstacles = Variant::lijst({});
	// Vaste obstakels van de wereld (kademuren, steigers en afgemeerde boten bij Maasgroep 18,
	// uit MaasgroepSite.obstacles()). Zelfde formaat als `obstacles`; parkoersen laten deze staan.
	Variant static_obstacles = Variant::lijst({});
	// Jachthavens (Havens): honderden steigers en boten, per vak op te vragen met bij(x, z). null = geen.
	// Lijnen die aan de boot trekken (sleeplijn, anker): [[punt boot-lokaal, kracht wereld in N], ...]
	Variant trek = Variant::lijst({});
	// Is (x, z) toch water, ook al is het op de kaart land? (func(x, z) -> bool; het haventje met de botenhelling)
	std::function<bool(double, double)> water_override;
	// Andere zeilboten in de buurt, [{x, z, yaw}] in de Godot-wereld. Hun zeilen verstoren de wind die jouw
	// zeilen voelen (Gentry 1971: lijboeg, vuile wind, voor de boeg; P4Fleet). Leeg = vrije wind.
	Variant fleet = Variant::lijst({});
	std::string fleet_zone = "";  // in welke verstoorde zone van een andere boot je zit ("" = vrije wind)
	double fleet_speed = 1.0;  // windsnelheid t.o.v. vrije wind
	double fleet_shift_deg = 0.0;  // windrichting t.o.v. vrije wind (+ = ruimer)
	// WP-3.3 — Botsing-uitlezing (alleen gemeten, verandert niets aan de fysica zelf):
	// naderingssnelheid loodrecht op de steiger/wal (m/s) bij de laatste nieuwe aanraking.
	// Luistert mee met botsingen en meet hoe hard ze zijn, voor blijvende schade (SchadeMeter). null = niemand luistert.
	Vector2 impact_point = Vector2::ZERO;  // waar de laatste klap was, wereld-XZ
	// wind (x, z in m/s) naar de wind met andere boten in de buurt
	std::function<Vector2(double, double)> vuile_wind_cb;
	// luisteren mee met botsingen, voor schade aan je eigen vlet (eigen/schade_meter.h)
	std::function<void(const Variant&, const Vector2&, const Vector2&, double, double, double, double, double)> raak_cb;
	std::function<void(bool, double, double, double)> wal_cb;
	double impact_speed = 0.0;
	std::string impact_kind = "";  // "steiger" | "wal"
	int64_t impact_count = 0;  // +1 bij elke nieuwe aanraking
	bool in_contact = false;  // raakt nu een steiger
	static constexpr double SCHEG = 0.08;  // m, zo ver steekt de scheg onder de kiel
	double grond_zwaard = 0.0;  // m, zo diep zit het zwaard in de bodem (alleen op kaarten met een dieptekaart)
	double grond_romp = 0.0;  // m, hetzelfde voor de romp: boven 0 zit je aan de grond
	double contact_force = 0.0;  // N, huidige duwkracht van steiger(s)
	double wrik_kracht = 0.0;  // N, stuwkracht van de wrikriem (0 als je niet wrikt, < 0 = achteruit of afduwen)
	double afduw_t = 0.0;  // s, zo lang kun je na de laatste aanraking nog afduwen
	static constexpr double AFDUW_N = 280.0;
	static constexpr double AFDUW_NA = 1.5;
	// ---- Roeien: twee roeiers naast elkaar op de voorste doft, elk met een riem van 3,12 m (het model van de vlet) ----
	static const Vector2 ROEI_DOL;  // m, de dollen: x, en z aan stuurboord
	static constexpr double ROEI_BINNEN = 0.645;  // m van de dol tot het midden van zijn twee handen, plat gemeten: de riem ligt schuin
	static constexpr double ROEI_BUITEN = 1.85;  // m van de dol tot het midden van het blad onder water
	static constexpr double ROEI_BLAD = 0.105;  // m2, Cd x oppervlak: 0,70 m blad van gemiddeld 0,10 m breed in het water, Cd 1,5
	static constexpr double ROEI_UITSLAG = 0.44;  // rad naar voren en naar achteren: 0,55 m aan het handvat
	static constexpr double ROEI_N = 350.0;  // N die een roeier aan een stilstaand handvat trekt; hoe sneller het gaat, hoe minder
	static constexpr double ROEI_VLUG = 3.0;  // m/s, zo snel kan hij het handvat zonder weerstand trekken
	static constexpr double ROEI_TERUG = 1.15;  // s om het blad door de lucht terug te brengen
	static constexpr double ROEI_STRIJK = 0.6;  // deel van de kracht dat overblijft als hij het handvat van zich af duwt
	static constexpr double WRIKKER_WIND = 0.40;  // m2, zoveel meer wind vangt de stuurman als hij staat te wrikken
	double roei_kracht = 0.0;  // N naar voren van de twee riemen samen
	double roei_x = 0.5;  // waar het handvat is: 0 ver naar achteren in de boot (inpik), 1 bij zijn buik (uitpik)
	bool roei_diep = false;  // de bladen zijn in het water
	double roei_draai = 0.0;  // rad/s van de riemen om de dol
	double _roei_t = 0.0;  // s dat het blad al door de lucht teruggaat
	double _roei_van = 0.5;
	bool _was_on_land = false;
	bool flooded = false;
	double crew_side = 1.0;
	double mast_x_local = 0.895;
	Variant telemetry = Variant::boek({});
	// WP-3.3 — Romp als capsule voor steigerbotsingen (m) en de "fender"-veer van de steiger.
	static constexpr double HULL_HALF_LEN = 2.2;
	static constexpr double HULL_HALF_BEAM = 0.8;
	static constexpr double DOCK_K = 30000.0;  // N/m
	static constexpr double DOCK_C = 3500.0;  // N/(m/s) loodrecht
	static constexpr double DOCK_FRICTION_C = 900.0;  // N/(m/s) langs de steiger, max 0,4 × normaalkracht
	// Neemt de instellingen van data/vlet_physics.json over (Variant::lees_json).
	void load_config(Variant instellingen);
	// Maten die per boottype anders zijn. De rekenregels zelf zijn voor elke boot gelijk.
	void _lees_boottype();
	// Zijzwaarden: alleen aan lij neer, het loefzwaard gaat op.
	double _zwaard_doel(int64_t k, double stand);
	void _zet_zwaarden(double stand);
	void init_geometry(ModelData& model);
	static double _interp(double x, Variant xs, Variant ys);
	// Resultant aerodynamic centre in the sail plane z=0. The yaw moment is about CG.
	// F_port = -F_z in the Godot boat frame (+Z = starboard).
	static Variant resultant_lateral_centre_x(double cg_x, double cg_z, const Vector3& force, const Vector3& moment, double fallback_x, double min_lateral_force = 1.0);
	// Resultant hydrodynamic lateral centre in the horizontal plane.
	// yaw_moment = Σ[(x_i-x_G) F_port,i - y_i F_x,i], so add Σ(y_i F_x,i) before dividing.
	static Variant lateral_resistance_centre_x(double cg_x, double lateral_force_port, double yaw_moment, double lateral_fx_moment, double fallback_x, double min_lateral_force = 1.0);
	// Instantaneous centre of rotation (ICR) for planar body motion.
	// Local convention: +x forward, +y port; x/y are relative to the centre of gravity.
	static Variant instantaneous_centre_of_rotation(double u_forward, double v_port, double yaw_rate, double min_yaw_rate = 0.02);
	// Port-positive helm. Use the full inflow direction for force projection and
	// the nearest blade edge for incidence, including sternway and lateral drift.
	static double rudder_incidence(double forward, double port, double helm, double downwash);
	// Water mass [kg] that moves along with a plate of this chord and immersed depth, broadside on. The surface is a
	// mirror plane, so half of a plate of 2 x depth. Rectangular plate, a = short side, b = long side:
	// K rho pi/4 a^2 b, with K a fit through b/a = 1: 0.58, 2: 0.76, 4: 0.87
	// (DNV-RP-C205 app. D, quoted from memory; the table could not be checked online).
	static double plaat_meewater(double koorde, double diepte);
	static Vector2 _vleugel_coefficienten(double alpha, double ar, double clmax, double cd0, double eff);
	// Which jib sheet is hauled now, as jib_mode: "sb" (starboard) or "bb" (port).
	std::string fok_kant();
	// Does the jib stand aback with this jib_mode? For "sb"/"bb" that depends on the wind.
	bool fok_staat_bak(const std::string& jib_mode);
	// The player sails with one sheet of their own choice: pin the side the jib is on now, once there is wind in it.
	void kies_fok_kant(Variant inp);
	// Let go of the hauled jib sheet and take the one on the other side.
	std::string wissel_fok(Variant inp);
	// Centreboard geometry for board position b (0 up .. 1 down), interpolated from the config table:
	// [area below the keel m2, depth below the keel m, x centre of pressure, x blade centre].
	static PackedFloat32Array zwaard_stand(Variant standen, double b);
	// Same coefficients, with the stall weight w (0 attached .. 1 separated) given from outside
	// (dynamic stall: a lagged separation instead of the static one).
	static Vector2 _vleugel_coefficienten_w(double alpha, double ar, double clmax, double cd0, double eff, double w);
	// Stall weight used in _vleugel_coefficienten: 0 = attached flow, 1 = fully separated (flat plate).
	static double _overtrek_fractie(double alpha, double ar, double clmax);
	static double _bessel_i1(double x);
	static double _bessel_k1(double x);
	static double _golfgetal(double omega, double diepte);
	static Vector2 golven_uit_wind(double u_wind, double strijklengte, double ref_hoogte = 4.0, double exponent = 0.11);
	void recalculate();
	double _wind_op_hoogte(double v_ref, double h);
	Vector3 _golfkracht(double hs, double tp, double richting_lichaam, double u_speed);
	void reset_state(double start_x, double start_z, double compass_heading);
	// Hoeken van de stormfok aan hetzelfde voorstag: korter voorlijk, korter onderlijk en een hogere schoothoek.
	// Het oppervlak schaalt met de echte driehoek.
	static Variant stormfok_vorm(Variant fok, Variant c);
	bool kan_reven();
	bool heeft_stormfok();
	// Zoveel meter doek zit er na dit aantal slagen om de giek. Elke slag is iets langer dan de vorige, want de rol wordt dikker.
	static double rif_lengte(double slagen, Variant reven);
	// Zoveel slagen zitten er nu in. Zeil, zeilpunt, oppervlak en gewicht gaan mee.
	void zet_rif(double slagen);
	// Meteen de andere fok aan het voorstag.
	void zet_stormfok(bool aan);
	// Reven en fok wisselen gaan stap voor stap. Geeft terug hoe ver de fok nu gehesen mag zijn.
	double _reef_stap(Variant input, double dt);
	// Zeilen in één keer omlaag: een boot die afgemeerd wordt neergelegd.
	void strijk_meteen();
	static double _hoist_toward(double cur, double target, double dt);
	// Evaluate live 3D apparent wind velocity at any boat-local point (used by 3D slot streamlines & masthead windvane!).
	Vector3 eval_wind_at_local(const Vector3& lp);
	// WP-3.3 — Dichtstbijzijnde punten tussen segment p1-q1 en p2-q2 (2D): [punt op 1, punt op 2].
	static Vector2 _closest_point_on_segment(const Vector2& p, const Vector2& a, const Vector2& b);
	// Botsing van de gesloten rompcontour tegen een kleine ronde paal (a == b, straal r).
	// Test elke rand (zodat een smalle paal niet tussen twee hoekpunten door glipt) en duwt ook uit de romp als de paal
	// er ooit binnenin komt. Geeft {} terug zonder contact, anders {"pt", "n", "pen"} (n van paal naar romp).
	static Variant _paal_hull_hit(const PackedVector2Array& hull_w, const Vector2& c, double r);
	static Variant closest_points_segments(const Vector2& p1, const Vector2& q1, const Vector2& p2, const Vector2& q2);
	void _register_impact(double speed, const std::string& kind, const Vector2& point);
	// Lesson and benchmark pilots were tuned in units of 40 degrees. Manual
	// steering bypasses this conversion and always has the full blade travel.
	double pilot_helm(double command);
	Vector3 get_forward_xz();
	Vector3 get_right_xz();
	double get_compass_heading();
	Basis get_boat_basis();
	Vector3 get_world_velocity();
	Variant step(Variant input, EnvState& env, LakeData* lake, double dt);
	Variant _stap(Variant input, EnvState& env, LakeData* lake, double dt);
	// Een riem (kant 1 stuurboord, -1 bakboord) die met draai rad/s om de dol gaat: de kracht van het water op het blad, haaks op de riem.
	// Het blad slipt door het water: die kracht gaat met het kwadraat van het verschil tussen hoe snel het blad gaat en hoe snel de boot
	// daar vaart. Vaart de boot harder, dan moet de roeier dus sneller trekken voor dezelfde kracht.
	double _roei_blad(double hoek, double draai, double kant);
	// Een stap van de roeislag: het blad gaat door het water van inpik naar uitpik (strijken: andersom) en door de lucht terug. Hoe snel de
	// haal gaat volgt uit de kracht van de roeiers tegen die van het water; dat evenwicht wordt gezocht door steeds te halveren.
	void _roei_slag(double roei, double dt);
	static void _sorteer_op_massa(Variant tab);
};

}  // namespace zeil
