// De zeilen van zeeschouw Aphrodite in beeld: het doek, de stand van giek, gaffel, boegspriet en zwaarden, en het lopend want.
// Alles volgt uit drie waarden van boten::Waarde (hoe ver gehesen, de hoek van de giek en hoe bol het doek staat), zodat het ook klopt als een ander haar vaart.
// De vormen komen uit Victors model: Bron/aphrodite_zeilen.json, gemaakt door gereedschap/aphrodite/tuigdelen.py.
#pragma once
#include <array>
#include <functional>
#include <vector>

#include "beeld.h"
#include "stand3.h"

namespace vletspel {

class Zeilbeeld {
public:
	/// Wat nooit verandert, van elk zeil: grootzeil, fok, kluiver.
	struct Vorm {
		std::vector<Vector3> punten, bol, neer;
		std::vector<float> uv;
		std::vector<int32_t> driehoeken;
		size_t schoothoek = 0;
	};
	std::vector<Vorm> vormen;

	bool lees(const Variant& v);
	/// Wat de delen doen, in de volgorde van Binnen::Beeldwaarde vanaf B_ROER2. OP en NEER lopen van 0 tot 1, de rest in rad.
	enum Waarde { ROER2, GIEK, GAFFEL, GAFFEL_OP, SPRIET_NEER, STAG_WEG, GROOT_OP, FOK_OP, KLUIVER_OP, ZWAARD_BB, ZWAARD_SB, WAARDEN };
	/// Een beeld verder, voor de delen neergezet worden. w: boten::Waarde.
	std::array<double, WAARDEN> volg(double dt, const double* w);
	/// Daarna het doek en de touwen. waar: de stand van een deel in de boot, op naam; "" is de boot zelf.
	void maak(std::vector<ZeilDoek>& doeken, const std::function<Stand3(const std::string&)>& waar, const std::function<void(const Vector3&, const Vector3&, double)>& touw);

private:
	struct Eind { std::string deel; Vector3 plek; int zeil = -1; };
	struct Lijn { Eind van, naar; double straal = 0.0; int kant = 0, zeil = -1; };
	std::vector<Lijn> lijnen;
	double op[4] = {}, bol = 0.0, tijd = 0.0, gaffel_op = 0.0, gaffel_neer = 0.0, zwaard[2] = {};

	Vector3 punt_van(size_t zeil, size_t i) const;
};

}  // namespace vletspel
