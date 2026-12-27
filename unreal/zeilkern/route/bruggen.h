// De lage bruggen over de vaarroute: een staande mast loopt ertegenaan. Naar scripts/world/route/vaarroute.gd.
#pragma once
#include <map>
#include <vector>

#include "../bron/gd.h"

namespace route {

using namespace zeil;

struct Brug {
	PackedVector2Array vlak;
	double onder = 0.0, boven = 0.0;                    // m boven het water eronder
	Vector2 midden;
	std::vector<std::pair<Vector2, Vector2>> rand;
};

class Bruggen {
public:
	void lees(const Variant& lijst);
	/// De brug waar dit punt onder ligt, of niets.
	const Brug* boven(const Vector2& p) const;
	/// De dichtstbijzijnde brug binnen ver meter; afstand komt terug.
	const Brug* bij(const Vector2& p, double ver, double& afstand) const;
	/// Kracht (N) op een staande mast op plek p met snelheid v.
	Vector2 mast_kracht(const Vector2& p, const Vector2& v) const;

private:
	using Vak = std::pair<int, int>;
	std::vector<Brug> bruggen;
	std::map<Vak, std::vector<std::pair<Vector2, Vector2>>> rand_vak;
	std::map<Vak, std::vector<int>> vlak_vak;
};

}  // namespace route
