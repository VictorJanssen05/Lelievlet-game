// Lessen inlezen en de voortgang bijhouden (scripts/academy/wsa/leerlijn.gd).
#include "leerlijn.h"

#include <sstream>

namespace lessen {

std::string Leerlijn::laad(const std::function<std::string(const char*)>& lees) {
	niveaus.clear();
	bool goed = false;
	for (int n = 1; n <= NIVEAUS; n++) {
		const std::string naam = "wsa" + std::to_string(n) + ".json";
		Variant w = Variant::lees_json(lees(naam.c_str()), &goed);
		if (!goed || !w.has("lessen")) return naam;
		for (Variant& l : w["lessen"]) {      // wat de les niet zelf zegt, komt van het niveau
			l["niveau"] = n;
			l["wind"] = l.get("wind", w["wind"]);
			l["tips"] = l.get("tips", w["tips"]);
			Variant h = w["hulp"].duplicate();
			const Variant eigen = l.get("hulp");
			if (eigen.soort == Variant::BOEK)
				for (const auto& [k, v] : *eigen.bk) h[k.c_str()] = v;
			l["hulp"] = h;
		}
		niveaus.push_back(w);
	}
	oorzaken = Variant::lees_json(lees("oorzaken.json"), &goed);
	return goed ? "" : "oorzaken.json";
}

Variant Leerlijn::les(const std::string& id) const {
	for (const Variant& w : niveaus)
		for (const Variant& l : w["lessen"])
			if (tekst(l["id"]) == id) return l;
	return {};
}

int Leerlijn::sterren(const std::string& id) const {
	const auto i = gehaald.find(id);
	return i == gehaald.end() ? 0 : i->second;
}

bool Leerlijn::heeft_diploma(int n) const {
	for (const Variant& l : lessen_van(n))
		if (is_examen(l)) return sterren(tekst(l["id"])) > 0;
	return false;
}

bool Leerlijn::les_open(const Variant& les) const {
	const int n = static_cast<int>(geheel(les["niveau"]));
	if (!niveau_open(n)) return false;
	if (!is_examen(les) || alles_open) return true;
	for (const Variant& l : lessen_van(n))
		if (!is_examen(l) && sterren(tekst(l["id"])) == 0) return false;
	return true;
}

Variant Leerlijn::volgende(int n) const {
	for (const Variant& l : lessen_van(n))
		if (sterren(tekst(l["id"])) == 0) return l;
	return {};
}

int Leerlijn::bezig_met() const {
	for (int n = 1; n <= NIVEAUS; n++)
		if (!heeft_diploma(n)) return n;
	return NIVEAUS;
}

bool Leerlijn::bewaar(const Variant& les, int aantal, bool geslaagd) {
	if (!geslaagd) return false;
	int& s = gehaald[tekst(les["id"])];
	const bool nieuw = s == 0;
	s = std::max(s, std::clamp(aantal, 1, 3));
	return nieuw && is_examen(les);
}

std::string Leerlijn::voortgang() const {
	std::string uit;
	for (const auto& [id, s] : gehaald) uit += (uit.empty() ? "" : " ") + id + "=" + std::to_string(s);
	return uit;
}

void Leerlijn::lees_voortgang(const std::string& regel) {
	gehaald.clear();
	std::istringstream in(regel);
	for (std::string stuk; in >> stuk;) {
		const size_t i = stuk.find('=');
		if (i == std::string::npos || i + 2 != stuk.size() || stuk[i + 1] < '1' || stuk[i + 1] > '3') continue;
		gehaald[stuk.substr(0, i)] = stuk[i + 1] - '0';
	}
}

}  // namespace lessen
