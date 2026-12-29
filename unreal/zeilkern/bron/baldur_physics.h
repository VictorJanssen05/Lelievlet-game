// Gemaakt uit scripts/physics/baldur_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "rib_physics.h"
#include "thor_physics.h"

namespace zeil {

class BaldurPhysics : public RibPhysics {
public:
	// 6-DOF fysica van motorboot Baldur: 4 m staal (3 mm), 550 kg met stuurman, Mercury 25 pk aan een steun achter de spiegel.
	//
	// De huid komt uit het echte 3D-model, verdeeld in ~150 panelen (tools/build_baldur.py). Per nat paneel:
	//   * waterdruk rho g d op het paneel: drijfvermogen, stabiliteit en trim volgen daaruit
	//   * stuwdruk van water dat tegen het paneel stroomt (bodem: planeerlift; zijkanten: grip tegen wegglijden)
	//   * zuiging waar de bodem naar achteren oploopt: die trekt de spiegel omlaag, ook op topsnelheid
	//   * wrijving, en golfweerstand zolang de romp in het water hangt
	// Onder de spiegel zaten eerst twee vlakke platen (de vinnen of kimplaten). Die zijn eraf; met vinnen = true rekent hij ze nog mee.
	// Achteruit klapt hij vanaf ongeveer 3 km/u door: hij draait dan om zijn achterdek (KLAP).
	//
	// Afgesteld op wat Victor van de echte boot vertelt: hij haalt 36 km/u, stabiel, met de neus uit het water en
	// de kont diep: het water staat achter tussen de waterlijn en de gele rand. Bij gas los valt hij binnen een
	// paar seconden terug tot de rompsnelheid; daarna loopt hij rustig uit op de weerstand van zijn romp. In een bocht leunt hij naar binnen; dat volgt uit de krachten (C_SCHUIN, HANG, zijkanten).
	// Met een sleep (sleept) staat de motor recht en hangt de stuurman tegen de lijn in; zo blijft het achterdek droog.
	// Assen en gebruik als RibPhysics, zodat water, golven en camera hetzelfde werken.

	static constexpr double MASSA = 550.0;
	static constexpr double LANG = 4.0;
	static constexpr double BREED = 1.61;
	static constexpr double STATISCH = 1350.0;  // N trekkracht bij stilstand (zelfde motor als de RIB)
	static constexpr double VERMOGEN = 18640.0;  // W (25 pk)
	static constexpr double SCHROEF_ETA = 0.43;  // gewone schroef; hiermee komt hij op de 36 km/u die Victor opgeeft
	static constexpr double ACHTERUIT = 0.35;
	static constexpr double NEUTRAL = 0.06;  // deel van de handel dat neutraal is
	static constexpr double ROER_MAX = 0.5;  // rad
	static const Vector3 NEER;  // van de klem van de motor naar de schroef
	static const Vector3 _KLEM;  // in het 3D-model (mm)
	static constexpr double VIN_OPP = 0.108;  // m², per plaat
	static constexpr double VIN_LIFT = 2.6;  // per rad, twee korte platen naast elkaar
	static const Vector3 _VIN_PLAAT;
	static constexpr double VIN_HOEK = 0.02;  // rad, de platen staan iets omlaag
	static constexpr double NEERSTROOM = 0.95;  // de romp ervoor drukt het water omlaag: dit deel van de invalshoek voelen de vinnen niet
	static constexpr double KANTEL = -0.24;  // rad, de motor staat uitgetrimd: de schroef trekt de spiegel omlaag en duwt de neus op
	static constexpr double KANTEL_SLEEP = 0.0;  // rad, met een sleep staat de motor recht: anders trekt hij de spiegel nog dieper
	static constexpr double STAART = 0.0034;  // m², weerstand van de staart onder water
	static constexpr double REM = 0.02;  // m², erbij zonder gas: de schroef wordt dan door het water rondgeduwd en remt
	static constexpr double REM_LOS = 0.022;  // m², daar nog bij in neutraal boven de rompsnelheid: van het gas af valt hij meteen terug (Victor)
	static constexpr double UITLOOP = 200.0;  // N·s/m, ook alleen boven de rompsnelheid, zonder gas en zonder lijn (Victor)
	static constexpr double ROMP_VAN = 2.4;  // m/s, hieronder is hij een gewone waterverplaatser en loopt hij uit op zijn eigen weerstand
	static constexpr double ROMP_TOT = 3.2;  // m/s, hierboven werkt de rem van het gas-los helemaal
	static constexpr double LANG_DEMP = 0.0;  // deel van C_DEMP dat onder de rompsnelheid ook rechtuit remt; dat hoort bij golven, niet bij uitlopen
	static constexpr double C_DRUK = 1.15;
	static constexpr double C_PLANEER = 0.2;
	static constexpr double C_ZIJ = 1.0;  // hetzelfde voor de schuine zijkanten: die geven in de bocht grip en duwen de buitenkant omhoog
	static constexpr double C_ZUIG = 4.0;
	static constexpr double ZUIG_MAX = 8.0;  // keer de waterdruk ter plekke, daarna komt er lucht bij
	static constexpr double C_SCHUIN = 8.0;  // per m naast het midden: in de bocht komt het water schuin aan en draagt de buitenkant meer
	static constexpr double C_DEMP = 420.0;  // N·s/m per m² huid: golven door op en neer bewegen
	static constexpr double C_GRIP = 0.1;
	static constexpr double C_WRIJF = 0.0025;
	static constexpr double POOT = 0.05;  // m², zijvlak van de motorpoot
	static constexpr double LUCHT = 0.65;  // m², Cd·A met een staande stuurman
	static constexpr double STUURMAN = 75.0;  // kg, zit al in MASSA
	static constexpr double KLAP = 2.0;  // m², achteruit snijdt de brede spiegel in het water: het achterdek houdt zijn spoor en de boeg zwaait vrij om
	static constexpr double KLAP_MUNK = 2700.0;  // kg per m² KLAP; een romp die scheef achteruit gaat, wil verder scheef (afgesteld op wat Victor vertelt)
	static constexpr double KLAP_X = -1.2;  // m, midden van het achterdek
	static constexpr double KLAP_VAN = 0.55;  // m/s achteruit; vanaf ongeveer 3 km/u klapt hij door (Victor)
	static constexpr double KLAP_TOT = 1.0;
	static constexpr double HANG_SLEEP = 0.3;  // m die hij tegenhangt als de sleeplijn de boot scheef trekt
	static constexpr double HANG = 0.2;  // m die de stuurman in een stevige bocht naar binnen leunt
	// Golfweerstand per gewicht tegen v / wortel(g L): de bult waar hij overheen moet om op te stijgen.
	static const Variant FN;
	static const Variant RW;
	static constexpr double STIL_ROL = 220.0;  // N·m·s, demping door water langs de kimmen
	double u = 0.0;  // m/s vooruit
	double lever = 0.0;  // gashendel -1 .. 1
	double rudder_cmd = 0.0;  // stuurwiel -1 .. 1
	double rudder = 0.0;  // rad, stand van de motor
	bool running = false;
	double rpm = 0.0;
	Variant trek = Variant::lijst({});  // sleeplijn: [[plek in de boot, kracht in N (wereld)]]
	bool sleept = false;  // er hangt een sleep aan de beting (zet BaldurMode)
	double kantel = KANTEL;
	double last_impact = 0.0;
	bool vinnen = false;  // Victor (2026-12-29): kimplaten eraf
	double vin_kracht = 0.0;
	double water_weerstand = 0.0;  // N, wat de romp aan golven en opspattend water verliest (voor tools/kielzog/reken_weerstand.gd)
	Vector3 schroef_plek = Vector3::ZERO;
	// Wat per boot verschilt (soort: Bijboot.SOORTEN). Hier de Baldur; BijbootPhysics zet ze voor de Whaly en de Animal.
	double massa_kg = MASSA;
	double lang = LANG;
	double breed = BREED;
	double statisch = STATISCH;
	double vermogen = VERMOGEN;
	double schroef_eta = SCHROEF_ETA;
	double kantel_vrij = KANTEL;
	double staart = STAART;
	double lucht = LUCHT;
	double c_zuig = C_ZUIG;
	double c_wrijf = C_WRIJF;
	double c_schuin = C_SCHUIN;
	double c_grip = C_GRIP;
	double c_zij = C_ZIJ;
	double poot = POOT;
	double rem_los = REM_LOS;
	double uitloop = UITLOOP;
	double lang_demp = LANG_DEMP;
	double klap = KLAP;
	double golf_lang = 3.6;  // m, waterlijn voor de golfweerstand
	double golf_deel = 1.0;  // golfweerstand van deze romp naast die van de Baldur
	double water_z = 0.42;  // m uit het midden: daar meet hij de hoogte van het water
	double rem_v = 11.0;  // m/s waarbij de motor op toeren is
	Lijst<Vector3> _vin;
	Lijst<Vector3> _paneel_v;  // oppervlak als vector, naar buiten
	PackedInt32Array _sectie;
	double dwars_vrij = 0.0;  // zoveel van de demping door golven telt onder de rompsnelheid niet mee als hij opzij drijft
	double _x0 = 0.0;
	double _rust = 0.0;  // idem, gladgestreken over 0,3 s
	double stil = 0.0;  // rad, zo ligt hij stil
	// Alles waarin de open motorboten verschillen, uit motorboten.json. Daarna reset_state.
	void zet(Variant maten);
	static Vector3 _drie(Variant p);
	void reset_state(double x, double z, double compass_heading, double y = 0.0);
	bool start_engine();
	void stop_engine();
	Vector3 starboard();
	double yaw_hoek();
	double massa();
	Vector3 schroef();
	double stuw_vol();
	double lengte();
	double uitslag();
	Variant capsule();
	// Gas dat de motor krijgt, na het neutrale stukje van de handel.
	double gas();
	void step(EnvState& env, LakeData* lake, double dt);
	void _substep(EnvState& env, LakeData* lake, double dt);
	// Kracht en moment van de wal en van alles waar je tegenaan kunt varen.
	Variant _rand(LakeData* lake);
};

}  // namespace zeil
