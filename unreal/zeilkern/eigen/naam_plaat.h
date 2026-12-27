// De naam van je eigen vlet op de rode boeiplaat (scripts/render/naam_plaat.gd): het plaatje met de letters, en de driehoeken van de plaat
// waar het op komt. De letters en de plaat komen uit Bron/naamplaat.bin (gereedschap/naamplaat.gd).
#pragma once
#include <cstdint>
#include <functional>
#include <map>
#include <string>
#include <utility>
#include <vector>

#include "eigen_staat.h"

namespace eigen {

/// Grijs plaatje: 255 is letter.
struct LetterBeeld {
	int breed = 0, hoog = 0;
	std::vector<uint8_t> punten;
	double verhouding = 1.0;                  // breedte gedeeld door de hoogte van een hoofdletter
};

struct NaamVorm {
	std::vector<Plaats> punten, normalen;     // m, in de assen van de boot; elke drie zijn een driehoek
	std::vector<float> uv;                    // buiten 0..1 staat geen letter
};

class NaamPlaat {
public:
	/// De inhoud van naamplaat.bin; nee als die ontbreekt of niet klopt.
	bool lees(const std::string& ruw);
	bool er() const { return !plaat.empty(); }
	LetterBeeld beeld(const std::string& naam) const;
	/// duw: verschuift een punt en zijn normaal met de deuken mee; leeg = een gave romp.
	NaamVorm vorm(const std::string& naam, const std::function<void(Plaats&, Plaats&)>& duw = {}) const;

private:
	struct Letter { int b = 0, h = 0; float x = 0.0f, y = 0.0f, verder = 0.0f; std::vector<uint8_t> punten; };
	struct Hoek { Plaats p, n; };
	struct Strook { double onder, boven, lengte; };      // van de plaat bij een x, en hoe ver langs de romp
	std::map<uint32_t, Letter> letters;
	std::map<std::pair<uint32_t, uint32_t>, float> paren;
	std::vector<Hoek> plaat;
	std::vector<Strook> stroken;
	Strook strook(double x) const;
};

}  // namespace eigen
