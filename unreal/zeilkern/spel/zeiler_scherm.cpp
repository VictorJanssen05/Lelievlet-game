// Wat de knoppen van Jouw zeiler doen en hoe het eruitziet.
#include "zeiler_scherm.h"

#include "../eigen/zeiler.h"
#include "../net/afspraken.h"

namespace vletspel {

using namespace kleur;

namespace {
constexpr double KOLOM = 614.0, X = 36.0, B = KOLOM - 72.0;
constexpr size_t TERUG_MAX = 40;
constexpr uint32_t LET_OP = 0xFF9D86FF;
const char* const BLADNAAM[ZeilerScherm::BLADEN] = {"", "Gezicht", "Haar", "Kleding", "Naam"};
}

void ZeilerScherm::open() {
	wat = GEZICHT;
	t = 0.0;
	typend = false;
	fout.clear();
	eerder.clear();
	eigen::keur(spel.p.zeiler);
	naam = Tikveld();
	naam.lang = net::NAAM_MAX;
	naam.tekst = spel.p.zeiler.naam;
	knoppen.nieuw(BLAD + static_cast<int>(GEZICHT));
}

/// De naam hoort niet bij Terug en Willekeurig.
void ZeilerScherm::zet(const eigen::Zeiler& z) {
	const std::string heet = spel.p.zeiler.naam;
	spel.p.zeiler = z;
	spel.p.zeiler.naam = heet;
	spel.veranderd();
}

void ZeilerScherm::klaar_met_typen() {
	typend = false;
	naam.tekst = net::nette_naam(naam.tekst, "");
	fout = spel.filter() && !naam.tekst.empty() ? spel.filter()->oordeel(naam.tekst) : "";
	if (!fout.empty() || naam.tekst == spel.p.zeiler.naam) return;      // een afgekeurde naam wordt niet bewaard
	spel.p.zeiler.naam = naam.tekst;
	spel.veranderd();
}

const std::vector<MeterDing>& ZeilerScherm::beeld(double, double dt, const SchermInvoer& in) {
	t += dt;
	const auto alles = [&] {
		doek.uit.clear();
		knoppen.begin();
		if (wat != DICHT) teken();
	};
	alles();
	if (typend && !in.klik) {
		if (naam.typ(in)) fout.clear();
		if (in.ok || in.terug) klaar_met_typen();
	} else {
		if (typend) klaar_met_typen();
		const int id = knoppen.verwerk(in);
		if (id >= 0) doe(id);
		else if (in.terug) doe(KLAAR);
	}
	alles();
	return doek.uit;
}

void ZeilerScherm::doe(int id) {
	if (id >= HUIDKLEUR || id == WILLEKEURIG) {
		eigen::Zeiler z = spel.p.zeiler;
		z.gekozen = true;
		if (id >= WIE) z.wie = id - WIE;
		else if (id >= BROEK) z.broek = id - BROEK;
		else if (id >= JAS) z.jas = id - JAS;
		else if (id >= HAARKLEUR) z.haar = id - HAARKLEUR;
		else if (id >= HUIDKLEUR) z.huid = id - HUIDKLEUR;
		else z = eigen::willekeurig(z, zaad = zaad * 69069u + 1u);
		eerder.push_back(spel.p.zeiler);
		if (eerder.size() > TERUG_MAX) eerder.erase(eerder.begin());
		return zet(z);
	}
	if (id >= BLAD) {
		wat = static_cast<Wat>(id - BLAD);
		if (wat != NAAM) return;
		naam.tekst = spel.p.zeiler.naam;
		fout.clear();
	} else if (id == NAAMVELD) {
		typend = true;
		t = 0.0;
	} else if (id == TERUG && !eerder.empty()) {
		zet(eerder.back());
		eerder.pop_back();
		if (eerder.empty()) knoppen.gekozen = WILLEKEURIG;
	} else if (id == KLAAR) wat = DICHT;
}

/// Zes mensen, twee naast elkaar. Hoe ze eruitzien zie je rechts zodra je er een kiest.
double ZeilerScherm::mensen(double y, int gekozen) {
	doek.tekst(X + 8, y, "Wie ben jij?", GEEL, 28);
	y += 46.0;
	const double b = (B - 12.0) * 0.5;
	for (int i = 0; i < eigen::MENSEN; i++) knoppen.knop(doek, WIE + i, X + (i % 2) * (b + 12.0), y + (i / 2) * 76.0, b, 64, eigen::MENS[i], "", i == gekozen ? Knoppen::HOOFD : Knoppen::GEWOON, 28);
	return y + 3 * 76.0 + 18.0;
}

double ZeilerScherm::vakken(int eerste, const std::string& kop, double y, const uint32_t* rgb, int aantal, int gekozen) {
	doek.tekst(X + 8, y, kop, GEEL, 28);
	return y + 46.0 + kleurvakken(doek, knoppen, eerste, X, y + 46.0, B, {rgb, rgb + aantal}, gekozen) + 18.0;
}

void ZeilerScherm::teken() {
	const eigen::Zeiler& z = spel.p.zeiler;
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	doek.tekst(X + 8, 26, "Jouw zeiler", WIT, 52);
	const double b = (B - 12.0) * 0.5;
	for (int i = GEZICHT; i < BLADEN; i++) {
		const int k = i - GEZICHT;
		knoppen.knop(doek, BLAD + i, X + (k % 2) * (b + 12.0), 108.0 + (k / 2) * 82.0, b, 70, BLADNAAM[i], "", i == wat ? Knoppen::HOOFD : Knoppen::GEWOON, 30);
	}
	double y = 300.0;
	if (wat == GEZICHT) y = mensen(y, z.wie), vakken(HUIDKLEUR, "Huidskleur", y, eigen::HUID, eigen::HUIDEN, z.huid);
	else if (wat == HAAR) vakken(HAARKLEUR, "Haarkleur", y, eigen::HAAR, eigen::HAREN, z.haar);
	else if (wat == KLEDING) {
		y = vakken(JAS, "Shirt", y, eigen::STOF, eigen::STOFFEN, z.jas);
		vakken(BROEK, "Broek", y, eigen::STOF, eigen::STOFFEN, z.broek);
	} else {
		doek.tekst(X + 8, y, "Jouw naam", GEEL, 28);
		naam.teken(doek, knoppen, NAAMVELD, X, y + 46.0, B, "Typ je naam", typend, t);
		y += 46.0 + Tikveld::HOOG + 14.0;
		if (!fout.empty()) y += doek.blok(X + 8, y, B - 16, fout, LET_OP, 26) + 10.0;
		doek.blok(X + 8, y, B - 16, "Deze naam zien andere zeilers als je samen zeilt.", DIM, 26);
	}
	knoppen.knop(doek, WILLEKEURIG, X, 896, b, 76, "Willekeurig", "", Knoppen::GEWOON, 30);
	if (!eerder.empty()) knoppen.knop(doek, TERUG, X + b + 12.0, 896, b, 76, "Terug", "terug", Knoppen::GEWOON, 30);
	else {
		doek.vak(X + b + 12.0, 896, b, 76, 0x17364A70);
		doek.tekst(X + b + 32.0, 896 + 38.0 - 30.0 * 0.62, "Terug", 0xA9C0CF70, 30);
	}
	knoppen.knop(doek, KLAAR, X, 984, B, 76, "Klaar", "verder", Knoppen::HOOFD, 34);
}

}  // namespace vletspel
