// Gemaakt uit scripts/physics/wachtschip_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "env_state.h"
#include "schip_botsing.h"

namespace zeil {

class WachtschipPhysics {
public:
	// Wachtschip Avontuur als motorschip: 40 ton, 25 m, Bedford 466 diesel (6 cilinders, 7634 cc, 1968).
	// Puur natuurkunde, geen UI. Gebruikt door WachtschipMode (scripts/gameplay/wachtschip_mode.gd).
	//
	// Model (vlak, 3 vrijheidsgraden: vooruit, opzij, draaien; stampen/rollen/deinen alleen voor het beeld):
	//  - Motor: netto koppelkromme uit het Bedford-werkplaatsboek (466 cu. in., netto koppel, 17:1), met een
	//    mechanische regulateur: de handel zet het gewenste toerental (stationair 575 → 2100 tpm), de regulateur
	//    geeft brandstof tot de vollastkromme. Traagheid van motor + vliegwiel + as.
	//  - Keerkoppeling 3:1 (vooruit / neutraal / achteruit) met één handel (zoals aan boord: midden = neutraal).
	//  - Schroef: linksdraaiend, D = 0,75 m, open-water Kt/Kq lineair in J (B-serie, P/D ≈ 0,6), volgstroom en
	//    zuiging. Afgesteld op 2100 tpm ≈ 10 km/u (Victor, 2026-12-23; eerder ≈ 9, Casper).
	//  - Romp, roer en windvang: rechtstreeks ingescand uit het echte 3D-model (assets/schepen/avontuur.glb via
	//    AvontuurVorm): nat oppervlak, waterlijn, blokcoëfficiënt, dwarsstroomstroken met echte loefbijter voor en
	//    achterscheg achter, gekoppelde toegevoegde massa (my, myr, Jz -> echt draaipunt), roeroppervlak/positie en
	//    windvangstroken (inclusief gestreken stuurhut).
	//  - Roer in de schroefstroom (Fujii-normaalkracht, MMG-koppeling): ook bij stilstand kun je met een gasstoot
	//    het achterschip wegzetten.
	//  - Schroefeffect: de Avontuur heeft een linksdraaiende schroef: achteruit trekt het achterschip licht naar
	//    stuurboord (boeg naar bakboord), vooruit bij weinig vaart een klein beetje naar bakboord.
	//  - Wind op romp en opbouw, botsen met wal, kade, steigers en boten.
	//
	// Assen wereld: +X = oost, -Z = noord. Boot-lokaal: +X = boeg, +Z = stuurboord.
	// yaw = 0 → boeg naar oost, + = tegen de klok in (naar bakboord draaien).

	static constexpr double RHO = 1000.0;
	static constexpr double RHO_A = 1.225;
	static constexpr double NU = 1.14e-6;
	static constexpr double LEN = 25.0;  // lengte over alles (zelfde als MaasgroepSite.WACHT_LEN)
	static constexpr double LWL = 23.6;
	static constexpr double BEAM = 4.6;
	static constexpr double DRAFT = 0.95;
	static constexpr double MASS = 40000.0;
	static constexpr double WET_S = 118.0;  // m², nat oppervlak
	static constexpr double CB = 0.70;
	static constexpr double CR = 0.0102;  // restweerstand (volle ronde kop en kont), afgesteld met gescand nat oppervlak (~132 m²)
	static constexpr double FORM_K = 0.30;
	static constexpr double ROUGH = 0.0006;  // aangroei / oude klinknagelhuid
	static constexpr double CD_CROSS = 1.10;  // dwarsstroom ronde romp (vlakke bodem met ronde kim)
	static constexpr double CD_FIN = 1.80;  // dwarsstroom scherpe stalen vinnen (loefbijter voor & achterscheg achter)
	// Motor (Bedford 466 diesel, netto koppel in lb·ft per 200 tpm, uit de kromme op blz. 8)
	static const Variant RPM_TAB;
	static const Variant NET_LBFT;
	static constexpr double LBFT = 1.3558;
	static constexpr double RPM_IDLE = 575.0;
	static constexpr double RPM_MAX = 2100.0;  // regulateur aan boord afgesteld op 2100 (Victor, 2026-12-23); op de kaart kan de motor 2800
	static constexpr double RPM_STALL = 330.0;
	static constexpr double ENGINE_J = 2.4;  // kg·m², krukas + vliegwiel + keerkoppeling (aan de motorzijde)
	static constexpr double FRICTION_NM = 34.0;  // wrijving/pompverlies (stationair vasthouden)
	static constexpr double GOV_GAIN = 0.020;  // brandstof per tpm toerenfout
	static constexpr double GEAR = 2.6;  // aanname; hiermee haalt hij 10 km/u op 2100 tpm
	static constexpr double GEAR_EFF = 0.95;
	static constexpr double PROP_D = 0.75;
	static constexpr double KT0 = 0.25;
	static constexpr double KQ0 = 0.0276;
	static constexpr double J_T = 0.72;  // J waar de stuwkracht nul wordt
	static constexpr double J_Q = 0.88;
	static constexpr double WAKE = 0.25;
	static constexpr double THRUST_DED = 0.20;
	static constexpr double ASTERN_EFF = 0.65;  // een schroef slaat achteruit slechter
	// Roer
	static constexpr double RUDDER_A = 0.95;  // m²
	static constexpr double RUDDER_X = -12.0;  // m, roer achter het midden
	static constexpr double RUDDER_MAX = deg_to_rad(35.0);
	static constexpr double RUDDER_RATE = deg_to_rad(9.0);  // rad/s, mechanisch stuurwerk: ~4 omwentelingen van boord tot boord
	static constexpr double RUDDER_LIFT = 1.6;  // 6,13·Λ/(Λ+2,25) bij Λ ≈ 0,8
	static constexpr double SLIP_FRAC = 0.45;  // deel van het roer in de schroefstroom
	static constexpr double PROPWALK_AHEAD = 0.015;
	static constexpr double PROPWALK_ASTERN = 0.06;  // licht, volgens Casper aan boord
	static constexpr double PROP_HAND = -1.0;  // +1 = rechtsdraaiend, -1 = linksdraaiend (Avontuur)
	// Wind
	static constexpr double WIND_A_LAT = 58.0;  // m², zijaanzicht boven water
	static constexpr double WIND_A_FRONT = 12.0;
	static constexpr double WIND_X_CE = -1.2;  // m, drukpunt van de wind (opbouw iets achter)
	Vector3 pos = Vector3::ZERO;  // midscheeps op de waterlijn
	double yaw = 0.0;
	double u = 0.0;  // m/s vooruit
	double v = 0.0;  // m/s naar stuurboord
	double r = 0.0;  // rad/s naar stuurboord draaiend (positief = rechtsom)
	double rudder = 0.0;  // rad, + = roer naar stuurboord (boeg gaat naar stuurboord)
	double rudder_cmd = 0.0;  // -1..1 (stuurwiel)
	double lever = 0.0;  // -1..1: handel; |lever| < NEUTRAL = neutraal, daarbuiten in de koppeling en gas
	bool running = false;  // motor draait
	double rpm = 0.0;
	double fuel = 0.0;  // 0..1 regulateurstand (brandstofpomp-heugel)
	double engine_q = 0.0;  // N·m, netto motorkoppel
	double prop_q = 0.0;  // N·m, schroefkoppel aan de motorzijde
	double thrust = 0.0;  // N, schroefstuw
	int64_t gear = 0;  // -1 achteruit, 0 neutraal, 1 vooruit
	double heave = 0.0;
	double roll = 0.0;
	double pitch = 0.0;
	double speed = 0.0;
	Vector3 lijn_kracht = Vector3::ZERO;  // van buiten (landvasten): x vooruit N, y stuurboord N, z moment N·m (+ = naar stuurboord)
	Variant obstacles = Variant::lijst({});  // {a: Vector2, b: Vector2, r: float} (kade, steigers, boten)
	int64_t impact_count = 0;
	double last_impact = 0.0;  // m/s, snelheid van de laatste botsing
	bool _touch = false;
	double _roll_v = 0.0;
	double _pitch_v = 0.0;
	double t = 0.0;
	static constexpr double NEUTRAL = 0.12;
	double hut_f = 0.0;  // 0 = stuurhut omhoog, 1 = stuurhut gestreken (past windvang aan)
	Variant vorm = Variant::boek({});  // gemeten aan het 3D-model: motorboten.json (avontuur)
	Variant omtrek = Variant::lijst({});  // punten langs de rand van de romp
	double massa = MASS;  // kg
	double schroef_d = PROP_D;  // m
	double keerkoppeling = GEAR;
	bool scheef_langs = false;  // het moment van scheef varen hoort bij de vaart vooruit: wie alleen opzij drijft, draait er niet van
	double tegen_water = 1.0;  // zoveel keer harder stroomt het water langs de romp in ondiep of smal water
	double ondiep_y = 1.0;  // dwarskracht door scheef varen
	double ondiep_n = 1.0;  // idem, draaien
	double ondiep_r = 1.0;  // weerstand tegen draaien
	double ondiep_dwars = 1.0;  // weerstand tegen opzij schuiven
	double ondiep_mee = 1.0;  // water dat opzij meebeweegt
	double inzakken = 0.0;  // m dat hij dieper ligt door zijn vaart
	double roer_snel = RUDDER_RATE;  // rad/s
	double roer_max = RUDDER_MAX;  // rad
	double roer_slip = SLIP_FRAC;  // zoveel van de schroefstraal telt mee in de kracht op het roer
	double straal_x = 0.0;  // N, van schroefwater dat het roer opzij buigt (boten/vaarwater.cpp)
	double straal_y = 0.0;
	double traag = 0.25;  // deel van zijn lengte: hoe ver zijn gewicht naar voren en achteren zit
	double roer_opzij = 1.0;  // zoveel keer schuift het roer hem opzij; meer legt zijn draaipunt naar voren
	bool eigen_zij = false;  // dwarskrachten van water en wind komen uit boten/zijvlak.cpp
	Vector3 zij_water = Vector3::ZERO;  // N vooruit, N naar stuurboord, N.m
	Vector3 zij_wind = Vector3::ZERO;
	double glij_romp = CD_CROSS;  // weerstand van de romp recht opzij
	double glij_scheg = CD_FIN;  // hetzelfde voor scheg en loefbijter
	double draai_deel = 1.0;  // zoveel van de weerstand tegen draaien
	double wind_opzij = 0.9;  // hoe goed de opbouw dwarswind vangt
	double rol_veer = 1.4;  // 1/s2
	double rol_demp = 0.9;  // 1/s
	double rol_kracht = 1.0 / 2.6e6;  // rad per N opzij
	double rol_bocht = 0.05;  // rad per m/s2 in de bocht
	// Zijn deel van motorboten.json.
	void zet(Variant maten);
	void reset_state(double x, double z, double yaw_);
	Vector3 forward();
	Vector3 starboard();
	// Kompaskoers in graden (0 = noord, rechtsom).
	double compass_deg();
	static double net_torque_nm(double n_rpm);
	// Gewenst toerental bij deze handelstand (regulateur): neutraal en net in de koppeling = stationair.
	double rpm_setpoint();
	bool start_engine();
	void stop_engine();
	// ------------------------------------------------------------------ één stap
	void step(EnvState& env, LakeData* lake, double dt);
	// Hoogte van het water a m voor en b m rechts van het midden.
	double _op_water(EnvState& env, double a, double b);
	// Deinen, rollen en stampen alleen voor het beeld: vier punten op het water, plus wat hellen in de bocht.
	void _deinen(EnvState& env, double dt, double side_f, double fx);
	// Capsule van de romp (voor botsen van andere boten met de Avontuur).
	Variant capsule();
};

}  // namespace zeil
