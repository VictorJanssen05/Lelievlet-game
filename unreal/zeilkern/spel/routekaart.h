// Het kaartje op weg naar de Coolhaven, voorbij de rand van het kaartje van de plas (minikaart.h). Klein schuift het mee met je boot en
// staat aan de rand hoe ver het nog is; groot staat de hele vaarroute erop.
#pragma once
#include "minikaart.h"

namespace vletspel {

class RouteKaart {
public:
	/// Elk beeld. Het water wordt alleen opnieuw opgezocht als het beeld verschoven is.
	void ververs(const zeil::Plas& plas, const zeil::Vector2& hier, int groot);
	/// Leeg als de boot van het grote beeld af is.
	std::vector<MeterDing> beeld(double breed, int groot, MiniKaart::Boot jij, std::vector<MiniKaart::Stip> stippen, const zeil::Vector2& wind, const route::Vaarroute& route) const;

private:
	struct Rij { double x0, x1, z; };              // m: een strook water
	std::vector<Rij> water;
	zeil::Vector2 midden;
	double half = 0.0, vak = 0.0;                  // m
	long bij_x = 0, bij_z = 0;
	int stand = 0;                                 // 0 nog niets opgezocht, 1 klein, 2 groot
	struct Vlak { double x, y, b, h; };      // px: hier staat al iets, de boot of een naam
	/// Van hier langs de vaarweg tot de rand van het beeld, met een bord erbij: waarheen, en hoe ver nog.
	void weg(Doek& d, double x, double y, double maat, const std::vector<zeil::Vector2>& lijn, const zeil::Vector2& hier, bool naar_eind, std::vector<Vlak>& bezet) const;
};

}  // namespace vletspel
