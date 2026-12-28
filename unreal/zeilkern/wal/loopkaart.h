// Waar je kunt lopen: hoogte van de grond, steigers, kade en muren. Leest Bron/loopkaart.bin (gereedschap/export/lopen.gd).
#pragma once
#include <cstdint>
#include <functional>
#include <string>
#include <unordered_map>
#include <vector>

namespace vletspel {

/// Wat er onder je voeten is, hoogte in m boven het water. water: te diep om te staan.
struct Grond {
	double hoogte = 0.0;
	bool water = true;
};

class Loopkaart {
public:
	/// false als de lengte niet klopt.
	bool lees(const std::string& bin);
	Grond op(double x, double z) const;
	/// Een steiger, kade of ponton, dus geen kale grond.
	bool vloer(double x, double z) const;
	/// Staat hier een muur, hek of gebouw?
	bool muur(double x, double z) const {
		const int k = anders ? anders(x, z) : -1;
		return k < 0 ? (vakje(x, z) & 1) != 0 : k == 1;
	}
	/// Wat er sinds het maken van de kaart verschoven is, zoals een deur: 1 een muur, 0 geen muur, -1 zoals op de kaart.
	std::function<int(double, double)> anders;
	std::function<double(double, double)> hoger;      // zoveel m ligt de vloer hier boven wat de kaart zegt, zoals in de botenloods
	/// Hoogte van het land zoals je het ziet, zonder steigers.
	double land(double x, double z) const;
	/// Droog genoeg om vanuit de boot op te stappen.
	bool droog(double x, double z) const;

	/// Een drijvend dek dat anders kan komen te liggen: de oefenpontons (spel/vlet_ponton.cpp). lx, lz = de lange kant op.
	struct Vlot { double x, z, lx, lz, half_lang, half_breed, hoogte; };
	std::vector<Vlot> vlotten;
	/// De loopplanken over de sluisdeuren, met een leuning als de deur dicht is (spel/vlet_sluis.cpp).
	struct Plank : Vlot { bool leuning; };
	std::vector<Plank> planken;
	/// Loop je hier tegen een muur of een leuning? Kijken en varen gaat over een leuning heen, dus die kent muur() niet.
	bool houdt_tegen(double x, double z) const;
	/// De plank waar je hier op staat, of niets.
	const Plank* plank_op(double x, double z) const;

	static constexpr double RAND = 1150.0;      // m, verder kun je alleen lopen waar er vakjes zijn: rond de Bergsluis (gereedschap/sluis/lopen.py)
	static bool buiten(double x, double z) { return x < -RAND || x > RAND || z < -RAND || z > RAND; }

private:
	static constexpr int N = 1201, TEGEL = 64;
	static constexpr double STAP = 2.0, HALF = 1200.0, VAK = 0.25;
	static constexpr int16_t NIETS = -32768;
	std::vector<int16_t> grond;                                    // mm; het laagste bit: er is een strandje bij
	std::unordered_map<int32_t, std::vector<int16_t>> tegels;      // mm; het laagste bit: een muur
	int16_t vakje(double x, double z) const;
	bool tegel(double x, double z) const;
	const Vlot* vlot(double x, double z) const;
};

}  // namespace vletspel
