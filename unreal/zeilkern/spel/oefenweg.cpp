// Zie oefenweg.h.
#include "oefenweg.h"

#include "../lessen/leerlijn.h"
#include "baan_spel.h"

namespace vletspel {

using lessen::Leerlijn;
using zeil::Variant;

static constexpr int WEDSTRIJD = 3;      // Baan::groep

// eerst: de lessen op volgorde. na: na deze les kun je het parkoers aan
static const struct { const char *baan, *eerst[2], *na; } WEG[] = {
	{"T1-01", {"W1-01", "W1-03"}, "W1-03"}, {"T1-02", {"W1-04", ""}, "W1-04"}, {"T1-03", {"W1-05", "W1-07"}, "W1-07"}, {"T1-04", {"W1-06", ""}, "W1-06"},
	{"T2-01", {"W1-08", "W3-06"}, "W1-08"}, {"T2-02", {"W1-08", "W3-07"}, "W3-07"}, {"T2-03", {"W1-09", "W3-08"}, "W1-09"}, {"T2-04", {"W1-05", "W3-05"}, "W3-05"}};

static bool te_doen(const std::string& id, const Leerlijn& lijn) {
	const Variant les = lijn.les(id);
	return les.soort == Variant::BOEK && lijn.les_open(les) && lijn.sterren(id) == 0;
}

std::string les_voor(const std::string& baan, int groep, const Leerlijn& lijn) {
	if (groep == WEDSTRIJD) return te_doen("W1-07", lijn) ? "W1-07" : "";
	for (const auto& w : WEG) {
		if (baan != w.baan) continue;
		for (const char* id : w.eerst) if (te_doen(id, lijn)) return id;
	}
	return "";
}

std::string baan_na(const std::string& les, const BaanSpel& banen) {
	for (const auto& w : WEG) if (les == w.na && banen.score(w.baan).sterren == 0) return w.baan;
	return "";
}

std::string lessen_stand(const Leerlijn& lijn) {
	if (lijn.voortgang().empty()) return "Begin hier";
	if (lijn.heeft_diploma(Leerlijn::NIVEAUS)) return "Alles gehaald";
	const int n = lijn.bezig_met();
	int klaar = 0, alle = 0;
	for (const Variant& l : lijn.lessen_van(n)) alle++, klaar += lijn.sterren(tekst(l["id"])) > 0;
	return "WSA " + std::to_string(n) + ": " + std::to_string(klaar) + " van " + std::to_string(alle);
}

std::string banen_stand(const BaanSpel& banen) {
	int klaar = 0, alle = 0;
	for (const auto& b : banen.banen) if (b.groep != EIGEN_GROEP) alle++, klaar += banen.score(b.id).sterren > 0;
	return klaar == 0 ? "" : std::to_string(klaar) + " van " + std::to_string(alle);
}

}  // namespace vletspel
