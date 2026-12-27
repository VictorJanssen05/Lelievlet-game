// Een oefening kiezen bij een ponton. De balk tijdens het varen is die van de lessen (les_balk.cpp).
#include "ponton_scherm.h"

#include "les_balk.h"
#include "scherm_delen.h"
#include "toetsen.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;
using lessen::Leerlijn;

static constexpr double KOLOM = 614.0, RAND = 36.0;

void PontonScherm::doe_open() {
	open = true;
	int eerste = 0, i = 0;
	for (const Variant& o : spel.oefeningen) {
		if (spel.bezig() && tekst(o["id"]) == tekst(spel.oefening()["id"])) eerste = i;
		i++;
	}
	knoppen.nieuw(OEFENING + eerste);
}

const std::vector<MeterDing>& PontonScherm::beeld(double breed, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z) {
	pad = controller;
	const auto alles = [&] {
		doek.uit.clear();
		knoppen.begin();
		if (open) teken();
		else if (spel.bezig()) les_balk(doek, breed * 0.5, kijk_x, kijk_z, pad, {spel.verloop(), spel.kop, spel.uitslag, spel.zin, "andere oefening of stoppen: {oefenen}"});
		if (!open && spel.geroepen_t > 0.0) doek.pil(breed * 0.5, 250.0, spel.geroepen, GROEN, 46);
	};
	alles();
	if (!open) return doek.uit;
	const int id = knoppen.verwerk(in);
	if (id >= 0) doe(id);
	else if (in.terug) doe(TERUG);
	alles();
	return doek.uit;
}

void PontonScherm::doe(int id) {
	if (id >= NIVEAU && id < OEFENING) return spel.zet_niveau(id - NIVEAU);      // het scherm blijft open
	open = false;
	if (id >= OEFENING) spel.kies(spel.bezig() ? spel.ponton : spel.bij, tekst(spel.oefeningen[id - OEFENING]["id"]));
	else if (id == OPNIEUW) spel.opnieuw();
	else if (id == STOP) spel.stop("Je vaart weer vrij");
}

void PontonScherm::teken() {
	const double x = RAND, b = KOLOM - 2 * RAND;
	const int nr = spel.bezig() ? spel.ponton : spel.bij;
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	doek.tekst(x + 8, 18, "Oefenen", WIT, 48);
	doek.tekst(x + 8, 74, std::string("bij ") + lessen::Pontons::LIJST[std::max(0, nr)].naam, DIM, 27);
	doek.tekst(x + 8, 118, "Hoeveel hulp?", WIT, 25);
	const double tb = (b - 3 * 12.0) / 4.0;
	for (int n = 1; n <= Leerlijn::NIVEAUS; n++)
		knoppen.knop(doek, NIVEAU + n, x + (n - 1) * (tb + 12.0), 154, tb, 58, "WSA " + std::to_string(n), "", n == spel.niveau() ? Knoppen::HOOFD : Knoppen::GEWOON, 26);
	const double onder = spel.bezig() ? 906.0 : 990.0, h = minf(66.0, (onder - 236.0) / static_cast<double>(spel.oefeningen.size()) - 6.0);
	double y = 230.0;
	int i = 0;
	for (const Variant& o : spel.oefeningen) {
		const bool nu = spel.bezig() && tekst(o["id"]) == tekst(spel.oefening()["id"]);
		knoppen.vlak(doek, OEFENING + i++, x, y, b, h);
		doek.plaatje(x + 16, y + h * 0.16, h * 0.68, tekst(o["icoon"]));
		const std::string wie = spel.wie ? spel.wie(nr, i - 1) : "";      // wie er bij samen zeilen al mee bezig is
		doek.tekst(x + h + 16, y + h * 0.5 - (wie.empty() ? 17 : 29), tekst(o["naam"]), nu ? GEEL : WIT, 27);
		if (!wie.empty()) doek.tekst(x + h + 16, y + h * 0.5 + 5, wie, BLAUW, 19);
		const int ster = spel.sterren(tekst(o["id"]));
		if (ster > 0) sterren_rij(doek, x + b - 84, y + h * 0.5, 13, ster);
		else doek.tekst(x + b - 20, y + h * 0.5 - 14, "WSA " + std::to_string(geheel(o["wsa"])), DIM, 21, 1);
		y += h + 6.0;
	}
	if (spel.bezig()) {
		knoppen.knop(doek, OPNIEUW, x, 906, (b - 12.0) * 0.5, 66, "Opnieuw", "bocht", Knoppen::GEWOON, 26);
		knoppen.knop(doek, STOP, x + (b + 12.0) * 0.5, 906, (b - 12.0) * 0.5, 66, "Stoppen", "stoppen", Knoppen::GEWOON, 26);
	}
	knoppen.knop(doek, TERUG, x, 990, b, 66, "Verder varen", "terug");
	const int gekozen = knoppen.gekozen - OEFENING;
	if (gekozen >= 0 && gekozen < spel.oefeningen.size()) uitleg(spel.oefeningen[gekozen]);
}

/// Naast de kolom: wat je bij deze oefening achter elkaar doet.
void PontonScherm::uitleg(const Variant& o) {
	const double kx = KOLOM + 40.0, b = 760.0, maat = 27.0;
	std::vector<std::vector<std::string>> stappen;
	double h = 96.0;
	for (const Variant& t : o["opdrachten"]) {
		stappen.push_back(regels_van(met_toetsen(tekst(t["tekst"]), pad), maat, b - 118.0));
		h += static_cast<double>(stappen.back().size()) * maat * REGEL_HOOG + 12.0;
	}
	double y = 1040.0 - h;
	doek.vak(kx, y, b, h, DICHT, 22.0);
	doek.tekst(kx + 34, y + 22, tekst(o["naam"]), WIT, 40);
	y += 82.0;
	for (size_t i = 0; i < stappen.size(); i++) {
		doek.tekst(kx + 34, y, std::to_string(i + 1), GEEL, maat);
		for (const std::string& r : stappen[i]) {
			doek.tekst(kx + 74, y, r, DIM, maat);
			y += maat * REGEL_HOOG;
		}
		y += 12.0;
	}
}

}  // namespace vletspel
