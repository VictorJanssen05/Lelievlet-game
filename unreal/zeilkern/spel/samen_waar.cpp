// Samen zeilen: elkaar terugvinden. Waar een ander echt is, en hoe ver en welke kant op dat voor jou is; op het kaartje zet
// vlet_minikaart.cpp hem neer.
#include <cmath>

#include "samen.h"

namespace vletspel {

namespace {
constexpr double VLAKBIJ = 20.0;      // m: dan zie je hem zo
const char* const KANT[8] = {"noord", "noordoost", "oost", "zuidoost", "zuid", "zuidwest", "west", "noordwest"};
}

std::optional<Vector2> VletSpel::Binnen::Samen::waar(int id) const {
	const net::Speler* s = klant.zoek(id);
	const auto a = std::find_if(anderen.begin(), anderen.end(), [&](const Ander& i) { return i.id == id && i.er; });
	if (!aan() || !s || a == anderen.end()) return {};
	if (a->toen.te_voet) for (const AndereLoper& l : lopers) if (l.naam == s->naam) return Vector2(l.plek.x, l.plek.z);
	const int m = a->toen.motor;
	if (m >= 0 && m < static_cast<int>(b.motorboten.size())) {
		const Vector3 p = b.motorboten[m].boot->plek();
		return Vector2(p.x, p.z);
	}
	return Vector2(a->toen.boot.x, a->toen.boot.z);
}

std::string VletSpel::Binnen::Samen::waar_is(const net::Speler& s) const {
	const std::optional<Vector2> daar = waar(s.id);
	if (!daar) return "";
	const Vector2 d = *daar - b.hier();
	const double ver = std::hypot(d.x, d.y);
	if (ver < VLAKBIJ) return "vlakbij";
	const int m = static_cast<int>(std::lround(ver / 10.0)) * 10, kant = static_cast<int>(std::lround(std::atan2(d.x, -d.y) / deg_to_rad(45.0))) & 7;
	const std::string maat = m < 1000 ? std::to_string(m) + " m " : std::to_string(m / 1000) + "," + std::to_string(m % 1000 / 100) + " km ";
	return maat + KANT[kant];
}

}  // namespace vletspel
