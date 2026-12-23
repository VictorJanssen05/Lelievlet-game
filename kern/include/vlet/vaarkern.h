// Lichte vaarphysics van de lelievlet, in gewone C++17 zonder Unreal en zonder andere bibliotheken.
//
// Vertaald uit scripts/physics4/ van het vletspel (Godot). Elk .cpp-bestand heeft dezelfde naam als zijn voorbeeld daar,
// zodat je een wijziging in het vletspel makkelijk terugvindt. Het vletspel heeft gelijk: wijkt dit af van
// referentie/physics4_golden.json, dan is deze code fout.
//
// Assen (SNAME): wereld +X noord, +Y oost, +Z omlaag. Boot +x boeg, +y stuurboord, +z omlaag (een mast heeft z < 0).
//   psi  koers, 0 = noord, +90 graden = oost        phi  helling, + = stuurboord omlaag
//   u    vooruit, v opzij (+ = stuurboord), m/s     p, r rol- en draaisnelheid, rad/s (r + = boeg naar stuurboord)
//   wind is de snelheid waar hij HEEN waait: wind uit het noorden heeft wind_x < 0.
// Alles in meters, seconden, kilo's, newton en radialen. Omrekenen naar Unreal gebeurt op een plek: in de plugin.
#pragma once

#include <array>
#include <vector>

namespace vlet {

constexpr double kPi = 3.14159265358979323846;
constexpr double rad(double graden) { return graden * kPi / 180.0; }
constexpr double graden(double radialen) { return radialen * 180.0 / kPi; }

struct Vec3 {
	double x = 0.0, y = 0.0, z = 0.0;
};

struct Bemanningslid {
	double mass = 75.0, x = 0.0, y = 0.0, z = -0.40;
};
using Bemanning = std::vector<Bemanningslid>;
Bemanning standaard_bemanning();

enum class FokStand { Auto, Weg, BakBakboord, BakStuurboord, BoomBakboord, BoomStuurboord };

// Wat de boot van zijn bediening merkt (hoeken in rad). Meestal gemaakt door Bediening::zet_om().
struct Stuurstand {
	double tiller = 0.0;          // helmstok, + = naar stuurboord
	double main_sheet_max = 0.5;  // zover mag het grootzeil uit
	double jib_sheet_max = 0.5;
	FokStand jib_mode = FokStand::Auto;
	double board_depth = 1.0;     // zwaard: 0 = op, 1 = neer
	double roughness = 0.25;      // aangroei op de romp, 0..1
	Bemanning crew = standaard_bemanning();
};

struct Buurboot {
	double X = 0.0, Y = 0.0, psi = 0.0;
};

// Kracht van buiten in het assenstelsel van de boot: een enterhaak, een sleeplijn of een duw.
struct KrachtVanBuiten {
	double x = 0.0, y = 0.0, N = 0.0;
};

struct Omgeving {
	double wind_x = 0.0, wind_y = 0.0;  // ware wind op 10 m hoogte
	KrachtVanBuiten ext;
	std::vector<Buurboot> fleet;        // boten die de wind verstoren
};

struct ZeilStand {
	double delta_main = 0.0, omega_main = 0.0, delta_jib = 0.0, omega_jib = 0.0;
};

// Uitkomst van een stap, voor beeld, geluid en stuurlui van de computer.
struct Meting {
	bool geldig = false;  // false = er is nog geen stap gezet
	double time = 0.0, speed_over_water = 0.0, leeway_angle = 0.0;
	double apparent_speed = 0.0, apparent_angle = 0.0;  // schijnbare wind; hoek 0 = recht van voren, + = over stuurboord
	double alpha_main = 0.0, alpha_jib = 0.0, alpha_rudder = 0.0, alpha_board = 0.0;
	bool rudder_stalled = false, is_by_the_lee = false, gybe_event = false, is_flooding = false;
	double sum_fx = 0.0, sum_fy = 0.0, sum_k = 0.0, sum_n = 0.0;
	double fleet_scale = 1.0, fleet_shift = 0.0;        // vuile wind: deel van de windsnelheid, draaiing in rad
};

using Toestand = std::array<double, 8>;  // X, Y, psi, phi, u, v, p, r

struct Krachten {
	double sum_fx = 0.0, sum_fy = 0.0, sum_k = 0.0, sum_n = 0.0;
	double tau_main = 0.0, tau_jib = 0.0;  // draaimoment op giek en fok
	double gamma_aw = 0.0;
	double delta_jib = 0.0;
	Meting meting;
};
Krachten krachten(const Toestand& s, const ZeilStand& zeil, const Stuurstand& stand, const Omgeving& omg);

// Van knoppen naar bootbediening: roer -1..1 (+ = naar stuurboord), schoten en zwaard 0..1.
struct Invoer {
	enum class Fok { Gewoon, Los, Bak };
	double rudder = 0.0, sheet = 0.5, jib_sheet = 0.4, board = 1.0;
	Fok jib_mode = Fok::Gewoon;
};

class Bediening {
public:
	// De bemanning hangt vanzelf naar de hoge kant.
	Stuurstand zet_om(const Invoer& in, double phi, const Meting& vorige, double dt);

private:
	double crew_y_ = 0.0;
	bool bak_ = false;
	FokStand bak_kant_ = FokStand::BakStuurboord;
};

class Vlet {
public:
	static constexpr double kStap = 1.0 / 120.0;
	static constexpr double kMaxBeeld = 0.05;

	double X = 0.0, Y = 0.0, psi = 0.0, phi = 0.0, u = 0.0, v = 0.0, p = 0.0, r = 0.0;
	ZeilStand zeil;
	double stap = kStap;  // boten van de computer mogen grover: 1/30 s
	double time = 0.0;

	// Zet de boot een beeld verder, in vaste stappen. Een beeld telt voor hooguit 0,05 s.
	const Meting& vooruit(const Stuurstand& stand, const Omgeving& omg, double beeld_dt);
	void vaste_stap(const Stuurstand& stand, const Omgeving& omg, double dt);
	const Meting& meting() const { return meting_; }

private:
	double acc_ = 0.0;
	Meting meting_;
};

}  // namespace vlet
