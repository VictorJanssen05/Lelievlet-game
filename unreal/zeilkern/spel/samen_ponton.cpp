// Samen zeilen: om de beurt oefenen bij een ponton van de zeilschool (scripts/academy/wsa/ponton_oefening.gd). De server houdt alleen de
// volgorde bij; de opdrachten, de hulp en de tips rekent iedere speler zelf uit (ponton_spel.cpp).
#include <algorithm>

#include "samen.h"

namespace vletspel {

constexpr double ERBIJ = 112.0;      // m van het ponton: wie verder weg is, telt niet mee

void VletSpel::Binnen::Samen::meld_oefening() {
	if (!aan() || race()) return;
	const int nr = b.ponton.oefening_nr();
	klant.wens({net::Wens::OEFEN, std::max(0, b.ponton.ponton), static_cast<double>(nr), 0.0, 0});
}

/// Alleen oefeningen aan het ponton gaan om de beurt; bij de andere is er ruimte genoeg.
std::vector<OefenPlek> VletSpel::Binnen::Samen::oefen_rij() const {
	std::vector<OefenPlek> uit;
	const auto wal = [this](int oefening) { return oefening >= 0 && oefening < b.ponton.oefeningen.size() ? b.ponton.oefeningen[oefening]["wal"].tekst() : std::string(); };
	const std::string mijn = wal(b.ponton.oefening_nr());
	if (!aan() || mijn.empty()) return uit;
	std::vector<const net::Speler*> wie;
	for (const net::Speler& s : klant.spelers) {
		if (s.ponton != b.ponton.ponton || wal(s.oefening) != mijn) continue;
		if (s.id != klant.welkom.id) {
			const auto a = std::find_if(anderen.begin(), anderen.end(), [&](const Ander& q) { return q.id == s.id; });
			if (a == anderen.end() || !a->er || a->nu.boot.onbemand) continue;
			if (Vector2(a->nu.boot.x, a->nu.boot.z).distance_to(lessen::Pontons::LIJST[s.ponton].plek()) > ERBIJ) continue;
		}
		wie.push_back(&s);
	}
	std::sort(wie.begin(), wie.end(), [](const net::Speler* p, const net::Speler* q) { return p->beurt < q->beurt; });
	for (const net::Speler* s : wie) uit.push_back({s->naam, s->id == klant.welkom.id});
	return uit;
}

std::string VletSpel::Binnen::Samen::wie_oefent(int ponton, int oefening) const {
	std::string uit;
	for (const net::Speler& s : klant.spelers) {
		if (!aan() || s.id == klant.welkom.id || s.ponton != ponton || s.oefening != oefening) continue;
		uit += (uit.empty() ? "" : ", ") + s.naam;
	}
	return uit;
}

}  // namespace vletspel
