// Weggaan uit een spel dat op jouw computer draait: dan stopt het voor iedereen, dus dat vragen we eerst.
#include "samen_scherm.h"

namespace vletspel {

using namespace kleur;

namespace {
constexpr double X = 36.0, B = 542.0;
}

bool SamenScherm::stopt_voor_iedereen() const { return spel.hier_open() && spel.klant.spelers.size() > 1; }

void SamenScherm::weg_en_dan(std::function<void()> verder) {
	if (stopt_voor_iedereen()) {
		naar(STOPPEN, VERDER);
		daarna = std::move(verder);
		return;
	}
	spel.weg("");
	verder();
}

void SamenScherm::teken_stoppen() {
	const net::Klant& k = spel.klant;
	std::vector<std::string> anderen;
	for (const net::Speler& s : k.spelers) if (s.id != k.welkom.id) anderen.push_back(s.naam);
	std::string wie;
	for (size_t i = 0; i < anderen.size(); i++) wie += (i == 0 ? "" : i + 1 == anderen.size() ? " en " : ", ") + anderen[i];
	doek.tekst(X + 8, 26, "Spel stoppen?", WIT, 52);
	doek.blok(X + 8, 130, B - 16, anderen.empty() ? "Er is niemand anders meer in dit spel." : "Dit spel draait op jouw computer. Ga je eruit, dan stopt het ook voor " + wie + ".", WIT, 30);
	knoppen.knop(doek, VERDER, X, 790, B, 92, "Blijven varen", "verder", Knoppen::HOOFD, 34);
	knoppen.knop(doek, TOCH_WEG, X, 896, B, 72, anderen.empty() ? "Stoppen" : "Stoppen voor iedereen", "stoppen");
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Terug", "terug");
}

}  // namespace vletspel
