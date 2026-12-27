// Gemaakt uit scripts/physics/rib_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "boat_physics.h"

namespace zeil {

class RibPhysics {
public:
	virtual ~RibPhysics() = default;
	// 6-DOF fysica van een kleine RIB (2,5 m) met een (veel te grote) 25 pk buitenboordmotor.
	//
	// De romp is een rij druk-/liftpunten onder een V-bodem (deadrise). Per punt dat onder het
	// (golvende) wateroppervlak zit:
	//   * hydrostatisch drijfvermogen   rho g A d            (d = onderdompeling, begrensd)
	//   * hydrodynamische druk          0,5 rho A Cn |v_n| v_n langs de bodemnormaal, alleen als
	//                                   het water tegen de bodem "aanstroomt" (v_n < 0). Bij een romp
	//                                   die met trim vooruit glijdt geeft dit vanzelf planeerlift
	//                                   (∝ V² sin τ) én de bijbehorende geïnduceerde weerstand.
	//   * huidwrijving                  0,5 rho A Cf |v_t| v_t langs de bodem (ITTC-achtige Cf)
	//   * dwarsweerstand (chines/V)     extra grip tegen wegglijden
	// Zodra de romp door de lift omhoogkomt, wordt het natte oppervlak kleiner: dat ís planeren.
	// Geen punt meer onder water = alleen zwaartekracht en luchtweerstand: de boot vliegt.
	//
	// Stuwkracht: schroef op de motorpoot achter, richting = stuurhoek (helmstok) + trimhoek
	// van de motor; alleen als de schroef onder water zit. T = min(T_statisch, eta·P / v).
	//
	// Assen (zoals BoatPhysics): boot-lokaal +X = boeg, +Y = omhoog, +Z = stuurboord.
	// Wereld: +X Oost, +Y omhoog, -Z Noord.

	static constexpr double RHO = 1000.0;
	static constexpr double G = 9.81;
	// --- Boot (RIB 2,5 m, ~40 kg romp + 52 kg motor + benzine + 1 bestuurder) ---
	static constexpr int64_t SECTIES = 7;
	static constexpr int64_t DWARS = 4;
	static constexpr double LENGTH = 2.5;
	static constexpr double BEAM = 1.5;
	static constexpr double MASS = 175.0;
	static constexpr double DEADRISE = 0.26;  // rad (~15°) V-bodem
	static constexpr double P_MAX = 18640.0;  // W (25 pk)
	static constexpr double PROP_EFF = 0.55;  // schroefrendement bij planeren
	static constexpr double T_STATIC = 1350.0;  // N trekkracht bij stilstand (vol gas)
	static constexpr double P_TURBO = 73550.0;  // W (100 pk), alleen met turbo aan
	static constexpr double T_TURBO = 2200.0;  // N, idem bij stilstand
	// In het echt slaat 2,5 m boot met 100 pk meteen achterover. Turbo houdt hem daarom kunstmatig recht: de motor kantelt de boot
	// niet, een veer en demper trekken hem vlak, en op snelheid slaat het roer minder ver uit.
	static constexpr double TURBO_VEER = 9000.0;  // N·m/rad
	static constexpr double TURBO_DEMP = 1500.0;  // N·m·s
	static constexpr double TURBO_BOEG = 0.03;  // rad, boeg omhoog in planee: genoeg lift om bijna los van het water te lopen
	static constexpr double TURBO_STUUR_V = 20.0;  // m/s, daarboven neemt de uitslag af
	static constexpr double REVERSE_FRAC = 0.35;
	static constexpr double STEER_MAX = 0.55;  // rad helmstok-uitslag
	static constexpr double CN = 1.25;  // druk-coëfficiënt op de bodem
	static constexpr double CF = 0.0036;  // huidwrijving (incl. ruwheid/spray)
	static constexpr double CLAT = 1.4;  // dwarsweerstand (chines, motorpoot)
	static constexpr double D_MAX = 0.45;  // m, maximale onderdompeling per punt (daarboven = tube onder)
	static constexpr double AIR_CDA = 0.55;  // m², Cd·A van boot + bestuurder
	static constexpr double DYN_LIFT = 0.40;  // lineaire planeerlift ∝ |v_t|·|v_n| (vlakke-plaat/Wagner)
	static constexpr double CG_AFT = 0.30;  // m, zwaartepunt achter het midden (motor + bestuurder achterin)
	static const Vector3 SCHROEF;
	static constexpr double LEG_AREA = 0.06;  // m², zijvlak van de motorpoot/skeg (koersstabiliteit)
	static constexpr double LOW_DRAG = 28.0;  // N·s/m per m² nat oppervlak (golfmaken bij lage snelheid)
	static constexpr int64_t SUBSTEPS = 2;
	// --- In de bocht ---
	static constexpr double BESTUURDER = 75.0;  // kg, zit al in MASS
	static constexpr double LEUN = 0.30;  // m die hij in een stevige bocht naar binnen leunt
	static constexpr double LEUN_G = 0.4;  // g opzij waarbij hij helemaal leunt
	static constexpr double SCHUIN = 2.0;  // per m naast het midden: het water komt schuin aan en de buitenkant draagt meer
	// --- Wheelie ("vliegen"): boeg hoog op de spiegel door gas te geven met de motor uitgetrimd ---
	// Een uitgetrimde motor duwt de spiegel omlaag en de boeg omhoog (stuwlijn onder en schuin achter het
	// draaipunt), de bestuurder zit achterin en leunt achterover, en zodra de boeg uit het water komt
	// drukt er geen water meer op de voorkant: positieve terugkoppeling. Net als bij een fiets-wheelie
	// is dat een labiel evenwicht: met het gas doseer je de hoek, te veel gas = achterover.
	static constexpr double WHEELIE_ARM = 0.85;  // m, effectieve hefboom van de stuwkracht bij volledig uitgetrimd
	static constexpr double PUNCH_K = 0.30;  // extra moment (N·m per N stuw per 1/s gasstoot): de "hole shot"
	static constexpr double WHEELIE_DAMP = 160.0;  // N·m·s, stampdemping zodra de boeg omhoog staat
	// --- Overpowered: 25 pk op 2,5 m (fabrikanten keuren hier 6-10 pk voor) ---
	static constexpr double PROP_Q = 75.0;  // N·m schroefkoppel bij vol gas: rolt de boot naar bakboord
	static constexpr double PROP_WALK = 0.015;  // zijdelingse schroefkracht (deel van de stuw): trekt de boeg naar bakboord
	static constexpr double VENT_DEPTH = 0.16;  // m, ondieper dan dit begint de schroef lucht te happen
	static constexpr double VENT_LOSS = 0.75;  // deel van de stuw dat wegvalt als de schroef doorslaat
	static constexpr double CW_K = 135.0;  // N·m·s, chine walk: negatieve rolldemping op topsnelheid met de motor uitgetrimd
	static constexpr double PP_K = 120.0;  // N·m·s, stampen (porpoising) idem in de stamprichting
	static constexpr double BOW_AIR = 1.6;  // m², luchtlift onder de opstaande bodem (lift ∝ q·sin 2θ)
	Vector3 pos = Vector3::ZERO;
	Basis basis = Basis::IDENTITY;
	Vector3 vel = Vector3::ZERO;  // wereld
	Vector3 omega = Vector3::ZERO;  // wereld
	Vector3 inertia_body = Vector3(28.0, 95.0, 78.0);  // roll (X), yaw (Y), pitch (Z) in kg m²
	// Bediening
	double throttle = 0.0;  // -1 .. 1 (negatief = achteruit)
	double steer = 0.0;  // -1 .. 1 (+ = boeg naar stuurboord)
	double trim = 0.0;  // 0 = motor ingetrimd, 1 = uitgetrimd (boeg omhoog)
	bool turbo = false;  // ontwikkeloptie: 100 pk in plaats van 25 (TenderMode zet hem, nooit bij samen zeilen)
	// Uitlezing
	double speed = 0.0;  // m/s over grond, horizontaal
	bool airborne = false;
	double air_time = 0.0;
	double wet_frac = 0.0;  // deel van de bodempunten dat nat is
	bool planing = false;
	double trim_angle = 0.0;  // rad, boeg omhoog = +
	double thrust = 0.0;
	int64_t impact_count = 0;
	bool on_land = false;
	double hang = 0.0;  // m, zo ver leunt de stuurman nu opzij (+ = stuurboord)
	// Optioneel: func(x, z) -> bool, true = hier is water ook al zegt de meerdata land (bv. een insteekhaventje)
	std::function<bool(double, double)> water_override;
	// Bodempunten (boot-lokaal) en hun oppervlak/normaal
	Lijst<Vector3> _pts;
	Lijst<Vector3> _nrm;
	Lijst<double> _area;
	Variant obstacles = Variant::lijst({});  // zelfde capsule-formaat als BoatPhysics.obstacles
	bool _was_touching = false;
	double _prev_throttle = 0.0;
	double vent = 0.0;  // 0..1, schroef slaat door (lucht in de schroef): toeren omhoog, stuw weg
	double chine_walk = 0.0;  // 0..1, hoe sterk de rol-instabiliteit nu speelt
	double porpoise = 0.0;  // 0..1, idem stampen
	double _leg_slip = 0.0;
	double wheelie = 0.0;  // rad, boeghoek t.o.v. het wateroppervlak wanneer de boeg los is (anders 0)
	RibPhysics();
	virtual void _build_points();
	virtual void reset_state(double x, double z, double compass_heading, double y = 0.0);
	Vector3 forward();
	// Maten die het water en de golven nodig hebben; de Baldur (BaldurPhysics) heeft andere.
	virtual double massa();
	virtual Vector3 schroef();
	virtual double stuw_vol();
	virtual double lengte();
	double get_compass_heading();
	virtual void step(EnvState& env, LakeData* lake, double dt);
	virtual void _substep(EnvState& env, LakeData* lake, double dt);
	// Moment van de stuurman die de bocht in leunt. Hij reageert op de kracht opzij, dus vanzelf meer bij meer snelheid.
	Vector3 _hang(double dt, double kg, double ver, double tegen = 0.0);
	// Hoek van de motorpoot (rad).
	virtual double uitslag();
	Basis _inv_inertia_world();
	// Kapseisd? (te ver op zijn kant of ondersteboven)
	bool is_capsized();
};

}  // namespace zeil
