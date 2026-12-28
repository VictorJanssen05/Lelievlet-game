// Een wedstrijd tegen computerboten in het echte spel: ze liggen in de weg, storen de wind, en iemand let op de voorrang.
#pragma once
#include <string>
#include <vector>

#include "../bron/boat_physics.h"
#include "../wedstrijd/baanloop.h"
#include "../wedstrijd/race.h"

namespace vletspel {

/// Hoe een computerboot erbij ligt, na een rekenstap.
struct BootStand {
	zeil::Vector2 plek;
	double yaw = 0.0, hoogte = 0.0, duik = 0.0, helling = 0.0, giek = 0.0, fok = 0.0, roer = 0.0, wind = 0.0;      // rad, m; roer -1..1
};
BootStand stand_van(const boten::Schipper& s);
BootStand meng(const BootStand& a, const BootStand& b, double t);

class RaceSpel {
public:
	static constexpr int MEESTE = 3;           // zoveel computerboten passen er rustig bij
	RaceSpel(const wedstrijd::Baan& baan, int aantal, zeil::BoatPhysics& boot, zeil::EnvState& weer, const zeil::LakeData& plas, int eigen_boot, double voorsprong = 0.0);
	~RaceSpel();
	RaceSpel(const RaceSpel&) = delete;

	struct Nieuws { std::string soort, zin; double straf; };
	/// Na elke rekenstap van de speler. klap: hij botste ergens tegen.
	std::vector<Nieuws> stap(double dt, bool klap);
	/// Ligt er zo dicht bij de speler een computerboot dat de klap daarvan komt?
	bool raakt_boot() const;
	/// De plaats van de speler, 1 = eerste.
	int plaats(const wedstrijd::BaanLoop& speler) const;

	wedstrijd::Race race;
	wedstrijd::Scheidsrechter scheids;
	std::vector<BootStand> vorig, nieuw;       // voor het beeld, tussen twee rekenstappen in

private:
	zeil::BoatPhysics& phys;
	zeil::EnvState& env;
	zeil::Vector2 was;
	double kijk_t = 0.0;
	bool gebotst = false, getoeterd = false, los = false;      // los: ook de computerboten mogen
	std::string dichtstbij(double binnen) const;
	std::vector<BootStand> standen() const;
	void leg_in_de_weg();
};

}  // namespace vletspel
