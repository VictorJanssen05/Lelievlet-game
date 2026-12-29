// Hoe het scherm Samen zeilen eruitziet: een kolom links, net als bij de lessen en de parkoersen.
#include "gebied.h"
#include "samen_scherm.h"

namespace vletspel {

using namespace kleur;

namespace {
constexpr double KOLOM = 614.0, X = 36.0, B = KOLOM - 72.0;
constexpr size_t PER_BLAD = 5, PAST = 36;      // PAST: zoveel letters gaan er op een regel
const char* const KEUS_NAAM[] = {"Waar", "Wat", "Kaart", "Windkracht", "Wind", "Baan", "Aftellen", "Starten"};
const char* const ROOS[8] = {"noord", "noordoost", "oost", "zuidoost", "zuid", "zuidwest", "west", "noordwest"};

std::string kracht(double bft) { return "windkracht " + std::to_string(static_cast<int>(std::lround(bft))); }
}

void SamenScherm::teken() {
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	switch (wat) {
		case LIJST: teken_lijst(); break;
		case NIEUW: teken_nieuw(); break;
		case WACHTEN: teken_wachten(); break;
		case STOPPEN: teken_stoppen(); break;
		case MISLUKT: teken_mislukt(); break;
		case MEEDOEN: teken_spel(); break;
		case NAMEN: teken_namen(); break;
		default: break;
	}
}

/// Wat er mis is; geeft terug waar het eronder verder gaat.
double SamenScherm::let_op(double y) { return fout.empty() ? y : y + doek.blok(X + 8, y, B - 16, fout, GEEL, 26) + 16.0; }

void SamenScherm::teken_lijst() {
	doek.tekst(X + 8, 26, "Samen zeilen", WIT, 52);
	const std::string streepje = veld != NIETS && std::fmod(t, 1.0) < 0.6 ? "|" : "";
	knoppen.vlak(doek, NAAM, X, 104, B, 72);
	const std::string& naam = spel.keuze.naam;
	doek.tekst(X + 20, 124, "Je naam", DIM, 26);
	doek.tekst(X + 160, 122, veld == NAAMVELD ? naam + streepje : naam.empty() ? "Typ je naam" : naam, naam.empty() && veld != NAAMVELD ? GEEL : WIT, 30);
	double y = let_op(196.0);
	const auto r = rijen();
	if (eerste >= r.size()) eerste = 0;
	if (r.empty()) y = teken_geen_spel(y);
	for (size_t i = eerste; i < r.size() && i < eerste + PER_BLAD; i++) {
		const net::Gevonden& g = r[i].g;
		knoppen.vlak(doek, GEVONDEN + static_cast<int>(i), X, y, B, 92);
		doek.plaatje(X + 16, y + 18, 56, g.race ? "beker" : "zeilboot");
		doek.tekst(X + 90, y + 12, g.naam, WIT, 28);
		const bool oud = g.spelversie != net::SPELVERSIE;
		const std::string waar_ = g.gebied > 0 ? "Harderhaven" : g.race ? g.bezig ? "Wedstrijd is bezig" : "Wedstrijd" : "Kralingse Plas";
		doek.tekst(X + 90, y + 51, oud ? "Andere versie" : waar_ + ", " + kracht(g.wind.bft), oud ? GEEL : DIM, 22);
		doek.tekst(X + B - 18, y + 30, g.vol() ? "vol" : std::to_string(g.spelers) + " van " + std::to_string(g.hooguit), g.vol() ? GEEL : WIT, 26, 1);
		y += 102.0;
	}
	if (r.size() > PER_BLAD) knoppen.knop(doek, MEER, X, y, B, 58, "Meer spellen", "", Knoppen::GEWOON, 26);
	knoppen.knop(doek, MAAK, X, 790, B, 92, "Zelf een spel openen", "zeilboot", Knoppen::HOOFD, 34);
	knoppen.vlak(doek, ADRES, X, 896, B, 72);
	if (veld == ADRESVELD || !adres.empty()) doek.tekst(X + 20, 914, adres + streepje, WIT, 30);
	else doek.tekst(X + 20, 916, "Meedoen op een adres", WIT, 28);
	if (veld != NIETS) doek.tekst(X + B - 18, veld == NAAMVELD ? 126 : 918, "Enter = klaar", DIM, 22, 1);
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Terug", "terug");
}

void SamenScherm::teken_nieuw() {
	doek.tekst(X + 8, 26, "Nieuw spel", WIT, 52);
	double y = 112.0;
	for (int k = 0; k < KEUZES; k++) {
		if (!keus_er(k) || (k == WAAR && servers().empty())) continue;
		knoppen.vlak(doek, KEUS + k, X, y, B, 76);
		doek.tekst(X + 20, y + 23, KEUS_NAAM[k], DIM, 26);
		doek.tekst(X + B - 20, y + 21, keus_tekst(k), WIT, 28, 1);
		y += 86.0;
	}
	if (waar == 0) doek.blok(X + 8, y + 8, B - 16, "Het spel draait dan op deze computer, voor " + std::to_string(net::MAX_SPELERS) + " zeilers op dezelfde wifi. Vraagt Windows iets? Kies Toestaan.", DIM, 24);
	knoppen.knop(doek, OPENEN, X, 878, B, 96, "Openen en varen", "zeilboot", Knoppen::HOOFD, 36);
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Terug", "terug");
}

/// Tijdens het varen: wie doen er mee, de wind, en voor wie het spel opende de wedstrijd.
void SamenScherm::teken_spel() {
	const net::Klant& k = spel.klant;
	doek.blok(X + 8, 26, B, k.welkom.spelnaam, WIT, 44);
	knoppen.knop(doek, VERDER, X, 100, B, 92, "Verder varen", "verder", Knoppen::HOOFD, 36);
	double y = 212.0;
	for (const net::Speler& s : k.spelers) {
		doek.vak(X, y, B, 46, KNOP, 12.0);
		doek.vak(X + 16, y + 13, 20, 20, spel.kleur_van(s.boot), 10.0);
		doek.tekst(X + 50, y + 8, s.naam, s.id == k.welkom.id ? GEEL : WIT, 26);
		const std::string boot = spel.boot_van(s), waar_ = spel.waar_is(s), alles = waar_.empty() ? boot : boot + ", " + waar_;
		doek.tekst(X + B - 16, y + 10, waar_.empty() || s.naam.size() + alles.size() <= PAST ? alles : waar_, DIM, 22, 1);
		y += 52.0;
	}
	y += 8.0;
	if (spel.hier_open()) {
		y += doek.blok(X + 8, y, B - 16, eigen_adres().empty() ? "Je computer lijkt niet op een wifi te zitten. Dan kunnen anderen niet meedoen." : "Anderen kiezen Samen zeilen en dan jouw spel. Zien ze het niet? Laat ze dit adres typen: " + eigen_adres() + (k.poort() == net::POORT ? "" : ":" + std::to_string(k.poort())), DIM, 24) + 12.0;
	}
	const net::Wind& w = k.welkom.wind;
	const std::string wind = "Wind uit " + std::string(ROOS[static_cast<int>(std::lround(w.van / 45.0)) & 7]) + ", kracht " + std::to_string(static_cast<int>(std::lround(w.bft)));
	doek.tekst(X + 8, y, wind, WIT, 28);
	y += 46.0;
	if (spel.beheerder() || !k.welkom.race) {      // de wind is van iedereen, behalve in een wedstrijd
		const double b = (B - 24.0) / 3.0;
		knoppen.knop(doek, WIND_MIN, X, y, b, 66, "Minder", "", Knoppen::GEWOON, 26);
		knoppen.knop(doek, WIND_PLUS, X + b + 12, y, b, 66, "Meer", "", Knoppen::GEWOON, 26);
		knoppen.knop(doek, WIND_OM, X + 2 * b + 24, y, b, 66, "Draaien", "", Knoppen::GEWOON, 26);
		y += 82.0;
		if (k.welkom.race) {
			if (k.wedloop.fase == net::Wedloop::WACHT) knoppen.knop(doek, START, X, y, B, 84, "Start de wedstrijd", "beker", Knoppen::HOOFD, 34);
			else knoppen.knop(doek, OPNIEUW, X, y, B, 76, "Opnieuw beginnen", "bocht");
		}
	}
	const bool namen = namen_er();      // dan delen ze de onderste regel
	const double half = (B - 12.0) / 2.0;
	if (namen) knoppen.knop(doek, NAMEN_OPEN, X + half + 12, 990, half, 66, "Bootnamen", "", Knoppen::GEWOON, 26);
	knoppen.knop(doek, WEG, X, 990, namen ? half : B, 66, "Uit dit spel", "stoppen");
}

}  // namespace vletspel
