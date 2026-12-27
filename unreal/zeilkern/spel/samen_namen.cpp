// Samen zeilen: de namen van de eigen vletten onder elkaar. Iedereen kan er een melden, wie het spel opende kan hem afkeuren
// (scripts/ui/bootnamen_ui.gd).
#include "../eigen/ontvangst.h"
#include "samen_scherm.h"

namespace vletspel {

using namespace kleur;

namespace {
constexpr double KOLOM = 614.0, X = 36.0, B = KOLOM - 72.0, KNOP_B = 170.0;
}

/// Heeft een ander hier een eigen vlet?
bool SamenScherm::namen_er() const {
	return std::any_of(spel.klant.passen.begin(), spel.klant.passen.end(), [](const auto& i) { return i.second.pas.vlet.er; });
}

void SamenScherm::teken_namen() {
	doek.tekst(X + 8, 26, "Bootnamen", WIT, 52);
	const bool baas = spel.beheerder();
	double y = 104.0;
	y += doek.blok(X + 8, y, B - 16, baas ? "Keur je een naam af, dan ziet iedereen Naamloos en kiest de speler een andere." : "Staat er een naam op een boot die niet kan? Meld hem, dan kijkt wie het spel opende ernaar.", DIM, 24) + 16.0;
	for (const net::Speler& s : spel.klant.spelers) {
		const auto i = spel.klant.passen.find(s.id);
		if (i == spel.klant.passen.end() || !i->second.pas.vlet.er) continue;
		const std::string& naam = i->second.pas.vlet.naam;
		doek.vak(X, y, B, 84, KNOP, 12.0);
		doek.tekst(X + 16, y + 10, naam, WIT, 26);
		doek.tekst(X + 16, y + 46, s.naam + ", nummer " + i->second.pas.vlet.nummer, DIM, 22);
		const auto al = gemeld.find(s.id);
		if (al != gemeld.end() && al->second == naam) doek.tekst(X + B - 20, y + 28, baas ? "Afgekeurd" : "Gemeld", DIM, 24, 1);
		else if (naam != eigen::NEUTRAAL) knoppen.knop(doek, MELD + s.id, X + B - KNOP_B - 8, y + 9, KNOP_B, 66, baas ? "Afkeuren" : "Melden", "", Knoppen::GEWOON, 24);
		y += 94.0;
	}
	if (!namen_er()) doek.blok(X + 8, y, B - 16, "Er is nu niemand anders met een eigen vlet.", DIM, 26);
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Terug", "terug");
}

void SamenScherm::meld_naam(int id) {
	const auto i = spel.klant.passen.find(id);
	if (i == spel.klant.passen.end()) return;
	gemeld[id] = i->second.pas.vlet.naam;
	spel.klant.wens({net::Wens::MELD_NAAM, id, 0.0, 0.0, 0});
	knoppen.nieuw(TERUG);
}

}  // namespace vletspel
