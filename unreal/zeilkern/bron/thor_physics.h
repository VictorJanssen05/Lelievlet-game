// Gemaakt uit scripts/physics/thor_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "env_state.h"
#include "schip_botsing.h"

namespace zeil {

class ThorPhysics {
public:
	// Sleepboot Thor als motorboot: 7,8 m lang, 3 m breed, 3,5 ton, één schroef, één roer. Puur natuurkunde, geen beeld.
	// Gebruikt door ThorMode (scripts/gameplay/thor_mode.gd).
	//
	// Uit het 3D-model (data/thor.bin, tools/build_thor.py): waterverplaatsing, spanten (oppervlak, breedte, diepte),
	// roerblad (0,54 x 0,70 m), schroef (3 bladen, 0,51 m, spoed 0,33 m) en de plek van alles.
	// Motor: ~43 pk (32 kW) bij 2700 tpm (opgave van de groep: 40 a 45 pk). Aannames: keerkoppeling 2,6 : 1, zwaartepunt
	// 0,15 m boven water. De schroef is groot met weinig spoed (werkschroef): los varend houdt de regulateur de motor op
	// toeren en is er vermogen over; pas met een sleep erachter trekt hij alle 43 pk weg (~4,6 kN aan de beting).
	//
	// Zes bewegingen: vooruit, opzij, draaien (krachten), rollen, stampen, deinen (veer van het water, met demping).
	//  - Weerstand: wrijving (ITTC-57) + golfweerstand naar het getal van Froude. Die loopt vanaf ~10 km/u steil op: een
	//    waterverplaatsende romp van 6,4 m zit dan in zijn eigen boeg- en hekgolf. Topsnelheid volgt uit stuwkracht =
	//    weerstand: ~13 km/u. Er is geen begrenzer.
	//  - Schroef: stuwkracht en koppel (Kt, Kq) naar de vaart; motor met regulateur en vollastkromme.
	//  - Schroefeffect: LINKSDRAAIEND. Achteruit trekt het achterschip naar stuurboord (de boeg naar bakboord), vooruit
	//    bij weinig vaart een beetje naar bakboord.
	//  - Roer: 72% van het blad staat in de schroefstraal. Vooruit geeft een gasstoot met roer dus direct draai, ook stil.
	//    Achteruit krijgt het roer geen schroefstraal: dan stuurt hij pas met vaart.
	//  - Dwarskracht: slanke-romptheorie (Jones) met de echte diepte per spant, plus dwarsstroom per spant. De diepe scheg
	//    achter geeft koersvastheid: het lateraalpunt ligt met vaart achterlijker en hij draait niet lang door.
	//  - Golven: het water duwt per spant links en rechts omhoog naar hoe diep hij daar ligt (druk neemt af met de diepte,
	//    Smith). Daaruit volgen deinen, stampen en rollen, en de golfhelling duwt hem vooruit, terug en opzij.
	//  - Inzakken: het water stroomt sneller onder de romp door en de druk daalt (Tuck, ondiep water), en het hek zakt in
	//    zijn eigen golf. Op topsnelheid ligt het achterschip ruim 20 cm dieper.
	//  - Wind: oppervlak en zwaartepunt van het zijaanzicht uit het model; aangrijpingspunt per windhoek (Blendermann).
	//
	// Assen wereld: +X = oost, -Z = noord. Boot-lokaal: +X = boeg, +Z = stuurboord. yaw + = naar bakboord draaien.

	static constexpr double RHO = 1000.0;
	static constexpr double RHO_A = 1.225;
	static constexpr double NU = 1.14e-6;
	static constexpr double G = 9.81;
	static constexpr double LOA = 7.77;
	static constexpr double LWL = 6.35;
	static constexpr double BEAM = 2.99;  // over het berghout
	static constexpr double BWL = 2.38;
	static constexpr double DRAFT = 0.70;  // gemiddeld, met de scheg (diepste punt 0,81 m)
	static constexpr double X_MID = 0.11;  // midden van de lengte over alles (zwaartepunt = 0)
	static constexpr double MASS = 3480.0;  // kg = waterverplaatsing van het model tot de waterlijn
	static constexpr double WET_S = 17.5;  // m², romp + scheg + roer
	static constexpr double AWP = 11.0;  // m², waterlijnvlak
	static constexpr double FORM_K = 0.20;
	static constexpr double ROUGH = 0.0008;
	static constexpr double CD_CROSS = 1.2;  // dwars op een romp met kim en scheg
	// Restweerstand / gewicht naar het getal van Froude (zware waterverplaatser, lengte/volume^(1/3) = 4,2)
	static const Variant FN_TAB;
	static const Variant RR_TAB;
	static const Variant RPM_TAB;
	static const Variant NM_TAB;
	static constexpr double RPM_IDLE = 750.0;
	static constexpr double RPM_MAX = 2700.0;
	static constexpr double RPM_STALL = 380.0;
	static constexpr double ENGINE_J = 0.55;  // kg·m², vliegwiel + krukas + keerkoppeling
	static constexpr double FRICTION_NM = 9.0;
	static constexpr double GEAR = 2.6;
	static constexpr double GEAR_EFF = 0.95;
	static constexpr double PROP_D = 0.507;
	static constexpr double PROP_X = -2.83;
	static constexpr double PROP_Y = -0.42;
	static constexpr double PROP_R = PROP_D * 0.5;
	static constexpr double PROP_STIL_A = 0.09;  // m², Cd x blad van een stilstaande schroef in het water
	static constexpr double PROP_HAND = -1.0;  // -1 = linksdraaiend (van achteren gezien tegen de klok in bij vooruit)
	static constexpr double KT0 = 0.265;  // 3 bladen, spoed/diameter 0,64
	static constexpr double KQ0 = 0.0270;
	static constexpr double J_T = 0.69;
	static constexpr double J_Q = 0.79;
	static constexpr double WAKE = 0.20;
	static constexpr double THRUST_DED = 0.18;
	static constexpr double ASTERN_EFF = 0.70;
	static constexpr double PROPWALK_ASTERN = 0.12;  // zijkracht als deel van de stuwkracht
	static constexpr double PROPWALK_AHEAD = 0.03;
	static constexpr double RUDDER_A = 0.376;
	static constexpr double RUDDER_X = -3.20;
	static constexpr double RUDDER_Y = -0.37;
	static constexpr double RUDDER_MAX = deg_to_rad(55.0);
	static constexpr double RUDDER_RATE = deg_to_rad(40.0);
	static constexpr double RUDDER_SLOPE = 2.24;  // 6,13·Λ/(Λ+2,25), Λ = 0,70/0,54
	static constexpr double RUDDER_CN_MAX = 1.15;  // overtrokken blad
	static constexpr double RUDDER_IN_PROP = 0.72;
	static constexpr double SLIP_KAPPA = 0.6;
	static constexpr double X_VR = 0.4;  // deel van het dwarswater dat in de bocht de vaart remt (MMG: m_y + X_vr, 0,2-0,75)
	static constexpr double RECHT = 0.5;  // de scheg vlak voor het roer richt de stroom (MMG, 0,3-0,6)
	static constexpr double X_HIEL = -2.6;  // m, achterkant van de scheg: daar laat het water de romp los
	static constexpr double X_BOEG = 2.55;  // m, idem bij achteruitvaren
	static constexpr double DIEPTE = 2.5;  // m water in de plas (data/vlet_physics.json)
	static constexpr double WIND_A_LAT = 8.1;  // m², zijaanzicht boven water uit het model
	static constexpr double WIND_A_FRONT = 4.7;
	static constexpr double WIND_X_CE = 0.38;  // m, zwaartepunt van het zijaanzicht voor het zwaartepunt
	static constexpr double WIND_Y_CE = 0.69;
	static constexpr double KG = 0.15;  // m, zwaartepunt boven de waterlijn
	static constexpr double NEUTRAL = 0.12;
	static constexpr int64_t VAKKEN = 7;  // stukken over de lengte waar hij het water voelt, elk links en rechts
	static constexpr double ZETA = 0.22;  // demping van deinen en stampen (golven die hij zelf maakt)
	Vector3 pos = Vector3::ZERO;  // zwaartepunt, op de waterlijn
	double yaw = 0.0;
	double u = 0.0;  // m/s vooruit
	double v = 0.0;  // m/s naar stuurboord
	double r = 0.0;  // rad/s, + = naar stuurboord
	double rudder = 0.0;  // rad, + = roer naar stuurboord
	double rudder_cmd = 0.0;  // -1..1
	double lever = 0.0;  // -1..1, midden = neutraal
	bool running = false;
	double rpm = 0.0;
	double fuel = 0.0;
	int64_t gear = 0;
	double thrust = 0.0;
	double prop_q = 0.0;  // N·m op de schroefas
	double prop_n = 0.0;  // omw/s van de schroef, + = vooruit
	double y_walk = 0.0;  // N, zijkracht van het schroefeffect (+ = stuurboord)
	double f_rudder = 0.0;  // N, normaalkracht op het roer
	double r_hull = 0.0;  // N, langsweerstand
	double speed = 0.0;
	double roll = 0.0;  // rad, + = stuurboord omhoog
	double pitch = 0.0;  // rad, + = boeg omhoog
	double heave = 0.0;
	Variant obstacles = Variant::lijst({});
	Variant trek = Variant::lijst({});  // lijnen aan de boot: [[punt boot-lokaal, kracht wereld in N], ...]
	int64_t impact_count = 0;
	double last_impact = 0.0;
	bool eigen_zij = false;  // dwarskrachten van water en wind komen uit boten/zijvlak.cpp
	Vector3 zij_water = Vector3::ZERO;  // N vooruit, N naar stuurboord, N.m
	Vector3 zij_wind = Vector3::ZERO;
	Variant spanten = Variant::lijst({});  // [x, oppervlak, breedte, diepte, drukpunt] uit het model
	bool _touch = false;
	double _m_rol_lijn = 0.0;
	double _m_stamp_lijn = 0.0;
	double _roll_v = 0.0;
	double _pitch_v = 0.0;
	double _heave_v = 0.0;
	double schroef_nat = 1.0;  // deel van de schroef onder water
	Variant _vak = Variant::lijst({});  // [x, breedte x lengte, halve afstand links-rechts, inhoud, diepte van het drukpunt]
	double _awp = 0.0;
	double _x_lcf = 0.0;
	double _k_stamp = 0.0;  // N·m/rad
	PackedFloat32Array _nat0;  // waterhoogte min romp van de vorige stap
	double _nat_t = -1.0;
	double _golf_x = 0.0;  // N, golven
	double _golf_y = 0.0;
	double _golf_n = 0.0;
	double _ma_hiel = 0.0;  // kg/m meebewegend water bij de achterkant van de scheg en bij de boeg
	double _ma_boeg = 0.0;
	Variant _ma = Variant::lijst({});  // [x, kg] per spant
	double _dwars_m = 0.0;  // meebewegend water bij schuiven en draaien
	double _dwars_i = 0.0;
	double _gm = 0.0;
	Variant _omtrek = SchipBotsing::omtrek(LOA, BEAM, 2.6, 0.0, X_MID);
	static double _tabel(Variant xs, Variant ys, double x);
	// De spanten uit motorboten.json (thor).
	void zet(Variant maten);
	double _diepte_bij(double x);
	// De spanten samengenomen tot VAKKEN stukken. Links en rechts op 0,29 x de breedte: dan klopt ook het traagheidsmoment.
	void _maak_vakken(double dx);
	// Diepte die bij dwars schuiven meedoet: romp plus scheg, het smalle roerstuk telt half.
	static double _diep(Variant s);
	double gm();
	void reset_state(double x, double z, double yaw_);
	Vector3 forward();
	Vector3 starboard();
	double compass_deg();
	Variant capsule();
	// Vollastkoppel van de motor (N·m).
	static double net_torque_nm(double n);
	// Langsweerstand van de romp (N) bij vaart `vx`.
	static double resistance(double vx);
	double rpm_setpoint();
	bool start_engine();
	void stop_engine();
	void _motor_en_schroef(double dt);
	// Normaalkracht op het roer (N, + = kracht naar bakboord bij roer naar stuurboord): een deel van het blad staat in
	// de schroefstraal, de rest in het volgwater van de romp.
	double _roer();
	void step(EnvState& env, LakeData* lake, double dt);
	void _stap(EnvState& env, LakeData* lake, double dt);
	// Rollen, stampen en deinen. Per vak links en rechts: hoeveel hoger het water daar staat dan de romp gewend is, maal
	// het waterlijnvlak = opwaartse kracht. Traagheid is de massa van het schip plus het water dat meebeweegt.
	void _deinen(EnvState& env, double dt, double y_hull, double y_achter, double y_wind);
};

}  // namespace zeil
