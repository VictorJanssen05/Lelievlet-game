// Hoe Mijn Vlet eruitziet: het formulier en het paspoort.
#include "vlet_scherm.h"

namespace vletspel {

using namespace kleur;

namespace {
constexpr double KOLOM = 614.0, X = 36.0, B = KOLOM - 72.0;      // de kolom links, net als bij de lessen
constexpr uint32_t LET_OP = 0xFF9D86FF;
}

void VletScherm::teken() {
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	if (wat == PASPOORT) return teken_paspoort();
	doek.tekst(X + 8, 26, wat == ONTVANGST ? "Jouw eigen vlet" : "Mijn Vlet", WIT, 52);
	double y = 104.0;
	if (wat == ONTVANGST) y += doek.blok(X + 8, y, B - 16, "Deze lelievlet van Maasgroep 18 is van jou. Zorg er goed voor.", DIM, 26) + 18.0;
	teken_formulier(y);
	knoppen.knop(doek, KLAAR, X, 878, B, 96, wat == ONTVANGST ? "Neem je vlet in ontvangst" : "Bewaren", "zeilboot", Knoppen::HOOFD, wat == ONTVANGST ? 31 : 36);
	knoppen.knop(doek, TERUG, X, 990, B, 66, wat == WIJZIGEN && eigen::naam_goed(spel.p.vlet, spel.filter()) ? "Annuleren" : "Terug", "terug");
}

void VletScherm::teken_formulier(double y) {
	doek.tekst(X + 8, y, "Naam", GEEL, 26);
	naam.teken(doek, knoppen, NAAMVELD, X, y + 38, B, "Bijvoorbeeld Zilvermeeuw", veld == NAAM, t);
	y += 38.0 + Tikveld::HOOG + 8.0;
	if (!fout_naam.empty()) y += doek.blok(X + 8, y, B - 16, fout_naam, LET_OP, 24) + 8.0;
	y += 10.0;
	doek.tekst(X + 8, y, "Zeilnummer", GEEL, 26);
	nummer.teken(doek, knoppen, NUMMERVELD, X, y + 38, B, "1 tot 4 cijfers", veld == NUMMER, t);
	y += 38.0 + Tikveld::HOOG + 8.0;
	if (!fout_nummer.empty()) y += doek.blok(X + 8, y, B - 16, fout_nummer, LET_OP, 24) + 8.0;
	y += 10.0;
	doek.tekst(X + 8, y, "Kleur van het beslag", GEEL, 26);
	doek.tekst(X + B - 8, y + 1, eigen::KLEUREN[beslag].naam, DIM, 24, 1);
	std::vector<uint32_t> rgb;
	for (const eigen::Kleur& k : eigen::KLEUREN) rgb.push_back(k.rgb);
	y += 42.0 + kleurvakken(doek, knoppen, KLEUR, X, y + 42.0, B, rgb, beslag);
	if (wat == WIJZIGEN) doek.blok(X + 8, y + 6, B - 16, "Krassen en deuken blijven zitten. Repareren doe je in de loods.", DIM, 24);
}

void VletScherm::teken_paspoort() {
	const eigen::EigenVlet& v = spel.p.vlet;
	const std::string heet = eigen::toon_naam(v, spel.filter());
	const double maat = std::fmin(52.0, 52.0 * (B - 16.0) / std::fmax(1.0, tekst_breed(heet, 52.0)));
	doek.tekst(X + 8, 26 + (52.0 - maat) * 0.5, heet, WIT, maat);
	doek.tekst(X + 8, 92, "Lelievlet van " + (spel.p.zeiler.naam.empty() ? "jou" : spel.p.zeiler.naam) + ", Maasgroep 18", GEEL, 24);
	double y = 140.0;
	char ver[24];
	std::snprintf(ver, sizeof ver, "%.1f km", v.meters / 1000.0);
	for (char& c : ver) if (c == '.') c = ',';
	const std::pair<const char*, std::string> regels[] = {{"Zeilnummer", v.nummer}, {"Beslag", eigen::KLEUREN[v.beslag].naam}, {"In de vaart sinds", v.gemaakt > 0 ? eigen::dag_tekst(v.gemaakt) : "onbekend"},
			{"Gevaren", eigen::uren_tekst(v.uren)}, {"Afstand", ver},
			{"Botsingen", std::to_string(v.botsingen)}, {"Reparaties", std::to_string(v.reparaties)}};
	for (const auto& [wat_, hoe] : regels) {
		doek.tekst(X + 8, y, wat_, DIM, 26);
		doek.tekst(X + 230, y, hoe, WIT, 26);
		y += 34.0;
	}
	doek.tekst(X + 8, y, "Nu te doen", DIM, 26);
	y += std::fmax(32.0, doek.blok(X + 230, y, B - 238, eigen::te_doen(v), WIT, 26)) + 8.0;
	y += doek.blok(X + 8, y, B - 16, eigen::staat_tekst(v), GEEL, 28) + 10.0;
	doek.tekst(X + 8, y, "Zeillessen", GEEL, 26);
	y += 34.0;
	const auto lessen = spel.lessen();
	if (lessen.empty()) y += doek.blok(X + 8, y, B - 16, "Nog geen les gedaan. Begin bij Zeillessen.", DIM, 24);
	for (const std::string& l : lessen) {
		doek.tekst(X + 8, y, l, WIT, 24);
		y += 29.0;
	}
	if (const std::string diplomas = spel.diplomas(); !diplomas.empty()) {
		doek.tekst(X + 8, y + 6, "Speldiploma's", GEEL, 26);
		doek.tekst(X + 230, y + 6, diplomas, WIT, 26);
		y += 42.0;
	}
	y += doek.blok(X + 8, y + 4, B - 16, "Een echt WSA-diploma haal je op het water, bij een instructeur.", DIM, 22) + 4.0;
	if (!melding.empty()) doek.blok(X + 8, y + 12, B - 16, melding, GROEN, 26);
	if (kan_beurt() && (!v.plekken.empty() || !v.deuken.empty() || v.vuil >= 0.02)) knoppen.knop(doek, BEURT, X, 802, B, 76, "Volledige onderhoudsbeurt", "", Knoppen::HOOFD, 30);
	knoppen.knop(doek, VERANDER, X, 892, B, 84, "Naam, nummer en beslag", "zeilboot", Knoppen::GEWOON, 30);
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Terug", "terug");
}

}  // namespace vletspel
