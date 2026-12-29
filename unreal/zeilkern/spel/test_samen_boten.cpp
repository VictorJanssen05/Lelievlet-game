// Samen zeilen: de boten van de club zijn van iedereen. Anna, Bram en Cas stappen in elkaars boten, laten ze ergens liggen en maken ze vast en los.
//   test_samen_boten <map van het spel>
#include "test_samen.h"

namespace {
constexpr int POORT_HIER = 48984;
constexpr double DT = 1.0 / 60.0;
VletSpel c;
VletSpel* const ALLE[] = {&a, &b, &c};

void stap(VletSpel* wie = nullptr, const Invoer& in = {}) {
	nu += DT;
	huis.verder(nu);
	for (VletSpel* s : ALLE) s->verder(DT, s == wie ? in : Invoer());
}
template <class F> bool wacht(double s, F&& klaar) {
	for (int i = 0; i < static_cast<int>(s * 60.0); i++) {
		if (klaar()) return true;
		stap();
	}
	return klaar();
}
void even(double s) { wacht(s, [] { return false; }); }
void druk(VletSpel& s, bool Invoer::*toets) {
	Invoer in;
	in.*toets = true;
	stap(&s, in);
}
bool naar(VletSpel& s, const Punt& doel, double ruim) {
	for (int i = 0; i < 2400; i++) {
		if (ver(s.loper(), doel) < ruim) return true;
		Invoer in;
		in.lopen.kijk = std::atan2(doel.z - s.loper().z, -(doel.x - s.loper().x));
		in.lopen.vooruit = 1.0;
		stap(&s, in);
	}
	return false;
}
/// Over de steiger naar de spiegel van een boot in zijn box.
bool naar_boot(VletSpel& s, const Houding& h) { return naar(s, {h.plek.x - h.x.x * 3.6, h.plek.y, h.plek.z - h.x.z * 3.6}, 0.4); }
const AndereBoot* van(const VletSpel& s, const std::string& naam, int nr) {
	for (const AndereBoot& q : s.anderen()) if (q.vloot == nr) return &q;
	return nullptr;
}
std::string las;
bool zegt(VletSpel& s, const char* zin, double t = 2.0) {
	las.clear();
	return wacht(t, [&] { las += s.meters().bericht; return las.find(zin) != std::string::npos; });
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	const std::string map = argv[1];
	for (VletSpel* s : ALLE) {
		const std::string fout = s->laad([&](const char* n) { return lees_los(map, n); }, 0);
		if (!fout.empty()) kijk(false, fout);
		s->samen_klok([] { return nu; });
		s->vul_haven(true);
	}
	net::Instellingen i;
	i.naam = "Boten";
	i.spelversie = net::SPELVERSIE;
	i.poort = POORT_HIER;
	i.wind = {2.0, 225.0};
	i.boten = a.vloot().aantal;
	kijk(huis.begin(i, false, nu), "de server draait");
	const char* const NAAM[] = {"Anna", "Bram", "Cas"};
	for (int k = 0; k < 3; k++) {
		ALLE[k]->zet_samen_keuze(std::string("0 4 5 0 1 0 60 ") + NAAM[k]);
		ALLE[k]->samen_verder("127.0.0.1," + std::to_string(POORT_HIER) + ",");
		wacht(4.0, [&] { return ALLE[k]->samen(); });
	}
	even(2.0);
	kijk(a.samen() && b.samen() && c.samen() && a.te_voet() && b.te_voet() && c.te_voet(), "alle drie binnen, op de steiger");

	// Anna neemt de boot van Bram, die op de steiger staat
	const int van_anna = a.boot_nr(), van_bram = b.boot_nr();
	const Houding daar = b.boot(), hier = a.boot();
	kijk(naar_boot(a, daar), "Anna loopt naar de boot van Bram");
	druk(a, &Invoer::in_uit);
	const bool gelezen = zegt(b, "Anna vaart nu met de", 3.0);
	kijk(gelezen, "Bram leest dat: " + las);
	even(1.0);
	kijk(!a.te_voet() && a.boot_nr() == van_bram && ver(a.boot().plek, daar.plek) < 0.5, "Anna zit erin, op dezelfde plek (m): " + std::to_string(ver(a.boot().plek, daar.plek)));
	kijk(b.te_voet() && b.boot_nr() == van_anna && ver(b.boot().plek, hier.plek) < 0.5 && b.meters().vast == 1, "Bram heeft nu de boot van Anna, die nog vastligt (m): " + std::to_string(ver(b.boot().plek, hier.plek)));
	const AndereBoot *x = van(c, "Anna", van_bram), *y = van(c, "Bram", van_anna);
	kijk(x && y && ver(x->boot.plek, daar.plek) < 0.5 && ver(y->boot.plek, hier.plek) < 0.5 && x->bemand && !y->bemand, "Cas ziet allebei de boten waar ze liggen, met Anna in de hare");

	// wie erin zit houdt zijn boot
	kijk(naar_boot(b, a.boot()), "Bram loopt naar Anna");
	druk(b, &Invoer::in_uit);
	even(2.0);
	kijk(a.boot_nr() == van_bram && b.boot_nr() == van_anna, "Bram kan niet in een boot waar Anna in zit");
	if (!b.te_voet()) druk(b, &Invoer::in_uit), even(1.5);      // de zijne ligt ernaast
	kijk(naar_boot(b, a.boot()), "Bram staat bij Anna");

	// Bram maakt de boot van Anna los en weer vast
	druk(b, &Invoer::vastmaken);
	const bool los = zegt(b, "is los");
	kijk(los, "Bram gooit Anna los: " + las);
	kijk(a.meters().vast == 0, "en dan is ze los");
	druk(b, &Invoer::vastmaken);
	const bool vast = zegt(a, "Bram maakte je boot vast");
	kijk(vast, "en hij maakt haar weer vast: " + las);
	even(1.0);
	kijk(a.meters().vast == 1, "en dan ligt ze vast");

	// Anna laat haar boot midden op de plas achter en neemt een RIB; Bram zwemt erheen
	const Punt ergens{-489.0, 0.0, 33.0};
	a.zet_start(ergens.x, ergens.z, 45.0);
	even(1.0);
	a.neem_motorboot(0);
	even(1.5);
	kijk(a.aan_stuur() >= 0, "Anna vaart in de RIB");
	b.zet_start(ergens.x + 5.0, ergens.z, 45.0);
	even(1.0);
	druk(b, &Invoer::in_uit);
	even(1.0);
	kijk(b.te_voet() && b.meters().zwemt, "Bram springt in het water");
	const int laat = b.boot_nr();
	const AndereBoot* anna = van(b, "Anna", van_bram);
	kijk(anna != nullptr, "Bram ziet de boot van Anna");
	if (anna) naar(b, anna->boot.plek, 1.6);
	const Punt was = b.boot().plek;
	druk(b, &Invoer::in_uit);
	kijk(wacht(3.0, [&] { return !b.te_voet(); }), "Bram klimt in een boot: " + b.meters().bericht);
	even(1.0);
	const Punt nu_anna = a.boot().plek;
	kijk(b.boot_nr() == van_bram, "en dat is die van Anna");
	kijk(a.boot_nr() == laat && a.aan_stuur() >= 0 && ver(nu_anna, was) < 3.0, "de zijne is nu van haar, en ligt waar hij hem liet (m): " + std::to_string(ver(nu_anna, was)));

	// Bram legt een boot weg en neemt een vrije: de oude blijft voor iedereen liggen, en Cas vaart ermee weg
	b.begin_op(1);
	even(1.5);
	int vrij = 0;
	while (vrij == a.boot_nr() || vrij == b.boot_nr() || vrij == c.boot_nr()) vrij++;
	// een schouw is een ander soort boot
	const int schouw = 6;
	const Punt lag = a.ligplaats_boot(schouw).boot.plek;
	kijk(naar_boot(b, b.ligplaats_boot(schouw).boot), "Bram loopt naar een lelieschouw");
	druk(b, &Invoer::in_uit);
	kijk(wacht(3.0, [&] { return !b.te_voet() && b.boot_nr() == schouw; }) && b.schouw() && ver(b.boot().plek, lag) < 0.6 && b.meters().vast == 1, "en stapt erin waar hij ligt (m): " + std::to_string(ver(b.boot().plek, lag)));
	b.begin_op(1);
	even(1.5);
	const int oud = b.boot_nr();
	const Houding lig = b.boot();
	kijk(naar_boot(b, b.ligplaats_boot(vrij).boot), "Bram loopt naar een vrije boot");
	druk(b, &Invoer::in_uit);
	kijk(wacht(3.0, [&] { return !b.te_voet() && b.boot_nr() == vrij; }), "en stapt erin");
	even(1.0);
	bool bij_ieder = true;
	for (VletSpel* s : ALLE) bij_ieder = bij_ieder && s->ligplaats_te_zien(oud) && ver(s->ligplaats_boot(oud).boot.plek, lig.plek) < 0.5;
	kijk(bij_ieder, "zijn vorige boot ligt er bij iedereen nog");
	kijk(naar_boot(c, lig), "Cas loopt erheen");
	druk(c, &Invoer::in_uit);
	kijk(wacht(3.0, [&] { return !c.te_voet() && c.boot_nr() == oud; }) && ver(c.boot().plek, lig.plek) < 0.6 && c.meters().vast == 1, "en stapt erin; hij ligt nog vast");
	// ver van huis
	c.zet_start(ergens.x - 40.0, ergens.z, 45.0);
	even(1.0);
	b.zet_start(ergens.x - 34.0, ergens.z, 45.0);
	even(1.0);
	druk(c, &Invoer::in_uit);
	even(1.0);
	const AndereBoot* bram = van(c, "Bram", vrij);
	kijk(c.te_voet() && bram, "Cas ligt in het water");
	if (bram) naar(c, bram->boot.plek, 1.6);
	druk(b, &Invoer::in_uit);
	even(1.0);
	const Punt blijft = c.boot().plek;
	if (bram) naar(c, van(c, "Bram", vrij)->boot.plek, 1.6);
	druk(c, &Invoer::in_uit);
	wacht(3.0, [&] { return !c.te_voet(); });
	even(1.0);
	kijk(c.boot_nr() == vrij && b.boot_nr() == oud && b.te_voet() && ver(b.boot().plek, blijft) < 3.0, "op de plas ruilen Bram en Cas zo van boot (m): " + std::to_string(ver(b.boot().plek, blijft)));

	// iemand gaat weg: zijn boot ligt weer in zijn box
	const int zijn = c.boot_nr();
	c.sluit_samen();
	even(2.0);
	kijk(a.ligplaats_te_zien(zijn) && std::fabs(a.ligplaats_boot(zijn).boot.plek.x - ergens.x) > 20.0, "Cas gaat weg: zijn boot ligt weer aan de steiger");
	a.sluit_samen();
	b.sluit_samen();
	even(0.5);
	huis.stop();
	std::printf("boten van iedereen: %d fout\n", mis);
	return mis != 0;
}
