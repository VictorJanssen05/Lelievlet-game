// Eigen parkoersen in en uit bestanden. De naam van het bestand is de id: eigen_01.json is EIGEN-01.
#include "eigen_banen.h"

#include <algorithm>
#include <cctype>

namespace vletspel {

using namespace zeil;
using wedstrijd::Baan;

static std::string bestand_van(const std::string& id) {
	std::string s;
	for (const char c : id) s += std::isalnum(static_cast<unsigned char>(c)) ? static_cast<char>(std::tolower(static_cast<unsigned char>(c))) : '_';
	return s + ".json";
}

/// Alleen letters, cijfers en streepjes: de id staat ook in de regel met behaalde tijden.
static std::string id_van(const std::string& bestand) {
	std::string s;
	for (const char c : bestand.substr(0, bestand.rfind('.'))) s += std::isalnum(static_cast<unsigned char>(c)) ? static_cast<char>(std::toupper(static_cast<unsigned char>(c))) : '-';
	return s;
}

void EigenBanen::lees(const std::map<std::string, std::string>& nieuw) {
	teksten = nieuw;
	zet_in_lijst();
}

void EigenBanen::zet_in_lijst() {
	auto& banen = spel.banen;
	banen.erase(std::remove_if(banen.begin(), banen.end(), [](const Baan& b) { return b.groep == EIGEN_GROEP; }), banen.end());
	for (const auto& [bestand, inhoud] : teksten) {
		bool goed = false;
		const Variant d = Variant::lees_json(inhoud, &goed);
		if (!goed || d.soort != Variant::BOEK) continue;      // het bestand blijft staan
		Baan b = Baan::lees(d, spel.water().vertrek, &spel.water());
		b.id = id_van(bestand);
		b.groep = EIGEN_GROEP;
		const bool dubbel = std::any_of(banen.begin(), banen.end(), [&](const Baan& q) { return q.id == b.id; });
		if (b.fout.empty() && !dubbel) banen.push_back(b);
	}
}

void EigenBanen::bewaar(const wedstrijd::Ontwerp& o) {
	std::string& oud = teksten[bestand_van(o.id)];
	const std::string nieuw = o.json(spel.water().vertrek);
	const auto route = [](const std::string& t) { return t.substr(std::min(t.size(), t.find("\"anchor\""))); };      // na naam en uitleg
	if (route(oud) != route(nieuw)) spel.vergeet_tijd(o.id);
	oud = nieuw;
	versie++;
	zet_in_lijst();
}

void EigenBanen::gooi_weg(const std::string& id) {
	if (teksten.erase(bestand_van(id)) == 0) return;
	spel.vergeet_tijd(id);
	versie++;
	zet_in_lijst();
}

std::string EigenBanen::vrije_id() const {
	for (int i = 1;; i++) {
		const std::string id = std::string(i < 10 ? "EIGEN-0" : "EIGEN-") + std::to_string(i);
		if (!teksten.count(bestand_van(id))) return id;
	}
}

}  // namespace vletspel
