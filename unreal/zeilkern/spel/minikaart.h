// Het kaartje rechts boven tijdens het varen: het water, waar het nu hard en zacht waait, je boot en de anderen (scripts/ui/minimap_view.gd).
#pragma once
#include <string>
#include <vector>

#include "plas.h"
#include "tekenlijst.h"

namespace vletspel {

class MiniKaart {
public:
	static constexpr double KLEIN = 230.0, GROOT = 620.0, BOVEN = 64.0;      // punten; erboven staat de teller van de beelden per seconde
	struct Stip { double x, z; uint32_t kleur; std::string naam = {}; };      // naam: staat er op het grote kaartje bij
	struct Boot { double x = 0.0, z = 0.0, koers = 0.0; };      // koers in rad, 0 = noord

	/// Na het laden van een vaargebied. naam: van het plaatje in Bron/menu; half: m van het midden tot de rand van dat plaatje.
	void begin(const zeil::Plas& plas, const std::string& naam, double half);
	/// Elk beeld: een paar rijen van de vlagen. Na een halve seconde is alles nieuw.
	void ververs(zeil::EnvState& env);
	double rand() const { return half; }      // m van het midden
	/// groot: 1 klein, 2 groot; leeg als de boot van de kaart af is; op weg naar de Coolhaven neemt routekaart.h het over.
	std::vector<MeterDing> beeld(double breed, int groot, const Boot& jij, const std::vector<Stip>& stippen, const zeil::Vector2& wind) const;

	/// Wat er bovenop komt: de stippen met hun namen, jouw boot, de wind en het noorden. half: m van het midden tot de rand; plekken vanaf dat midden.
	static void bovenop(Doek& d, double breed, double x, double y, double maat, double half, int groot, const Boot& jij, const std::vector<Stip>& stippen, const zeil::Vector2& wind);

private:
	static constexpr int N = 30;           // vakken over de breedte waarvan de wind bekend is
	static constexpr int FIJN = 3 * N;     // en zo fijn komt het vloeiend in beeld
	std::string plaatje;
	double half = 760.0;
	int rij = 0;
	std::vector<char> nat = std::vector<char>(FIJN * FIJN);
	std::vector<float> vlaag = std::vector<float>(N * N);      // -1 stil .. 1 hard
	/// De namen bij de stippen, zonder dat ze over elkaar staan; dezelfde naam vlak ernaast staat er een keer.
	static void namen(Doek& d, const std::vector<Stip>& stippen, double x, double y, double maat, double half);
	double midden(int i, int van) const { return ((i + 0.5) / van * 2.0 - 1.0) * half; }
	/// De vlaag in een fijn vak, vloeiend tussen de vier vakken eromheen, in stappen: -STAPPEN .. STAPPEN.
	int stap(int i, int j) const;
};

}  // namespace vletspel
