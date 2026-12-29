// Waar geen water hoort: in de rompen van de dichtstbijzijnde boten. Een tabel voor het watermateriaal (Content/Python/plas/water.py, romp_code).
#pragma once
#include <string>
#include <vector>

namespace vletspel {

struct Houding;
struct RompVak;

class Rompen {
public:
	static constexpr int MAX = 24, RIJEN = 5;                               // zoveel boten tegelijk, en zoveel rijen getallen per boot
	static constexpr int ATLAS_B = 128, ATLAS_H = 64, ATLAS_RIJEN = 10;      // rompatlas.png: per soort een vak (gereedschap/rompatlas.py)
	static constexpr double BOVEN_BOORD = 0.25;                              // m: zo hoog boven het boord tekenen we ook nog geen water, zolang de boot vrij recht ligt

	/// De rij in rompatlas.png, of -1.
	static int vorm(const std::string& soort);
	/// Alles ten opzichte van dit punt op de kaart: waar het net van het water ligt.
	void begin(double x, double z);
	void erbij(int vorm, const Houding& boot, const RompVak& vak);
	/// MAX breed, RIJEN hoog, vier getallen per punt: plek en 1 als er een boot is; de drie assen met soort en breedte; begin en 1 / maat van het plaatje.
	const std::vector<float>& klaar();

private:
	struct Romp { double ver; float w[RIJEN * 4]; };
	std::vector<Romp> lijst;
	std::vector<float> uit;
	double x0 = 0.0, z0 = 0.0;
};

}  // namespace vletspel
