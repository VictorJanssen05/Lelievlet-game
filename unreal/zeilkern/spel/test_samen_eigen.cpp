// Samen zeilen met Mijn Vlet: twee spelers met allebei een eigen vlet op dezelfde plek van de vloot, en wat ze van elkaar zien.
//   test_samen_eigen <map van het spel>
#include "../eigen/ontvangst.h"
#include "../net/naam_filter.h"
#include "test_samen.h"
#include "bemanning.h"
#include "stand3.h"
#include "voorkeuren.h"
#include "uiterlijk.h"

namespace {
constexpr int POORT_HIER = 48985;

void geef(VletSpel& s, const std::string& naam, const std::string& nummer, int beslag, int jas) {
	eigen::Profiel p;
	p.vlet.er = true;
	p.vlet.naam = naam;
	p.vlet.nummer = nummer;
	p.vlet.beslag = beslag;
	p.vlet.plek = boten::DRAAK;
	p.zeiler.gekozen = true;
	p.zeiler.jas = jas;
	s.zet_profiel(eigen::profiel_tekst(p));
	s.zet_boot(boten::DRAAK);
}
Uiterlijk* ziet(const VletSpel& s) { return s.anderen().empty() ? nullptr : s.anderen()[0].uiterlijk.get(); }
bool heet(const VletSpel& s, const std::string& naam) { return ziet(s) && ziet(s)->boot.er && ziet(s)->boot.naam == naam; }

/// Bram zoekt Anna: eerst loopt ze op de steiger, dan vaart ze in de RIB. Haar vlet ligt dan ergens anders.
void terugvinden() {
	b.zet_start(0.0, 0.0, 0.0);
	const auto zoek = [](const Punt& waar, const std::string& wat) {
		const int m = static_cast<int>(std::lround(ver(waar, b.boot().plek) / 10.0)) * 10;
		b.open_samen();
		kijk(tekst(b).find(std::to_string(m) + " m ") != std::string::npos, "Bram ziet hoe ver Anna is " + wat + ", " + std::to_string(m) + " m");
		b.sluit_scherm();
	};
	loop(0.5);
	zoek(a.loper(), "op de steiger");
	a.neem_motorboot(1);
	loop(1.0);
	zoek(a.motorboten()[1].boot.plek, "in de RIB");
	const double was = wil(KAARTJE);
	zet_voorkeur(KAARTJE, 2.0);
	bool op_kaart = false;
	for (const MeterDing& d : b.kaartje(1920.0)) op_kaart = op_kaart || d.tekst == "Anna";
	kijk(op_kaart, "op het grote kaartje staat haar naam");
	zet_voorkeur(KAARTJE, was);
}

void varen() {
	std::string las;
	kijk(tot(4.0, [&] { las += b.meters().bericht; return a.samen() && b.samen() && ziet(a) && ziet(b) && las.find("mag hier niet") != std::string::npos; }), "allebei binnen, en Bram leest dat zijn bootnaam niet mag");
	if (!ziet(a) || !ziet(b)) return;
	kijk(a.boot_nr() != b.boot_nr() && a.in_eigen_vlet() && b.in_eigen_vlet(), "allebei in hun eigen vlet, op een andere plek in de vloot: " + std::to_string(a.boot_nr()) + " en " + std::to_string(b.boot_nr()));
	kijk(a.eigen_beeld().plek == a.boot_nr() && b.eigen_beeld().plek == b.boot_nr(), "en zo staan ze ook geverfd");
	Uiterlijk& u = *ziet(b);
	kijk(heet(b, "Zilver meeuw") && u.boot.nummer == "0071" && u.boot.beslag == eigen::KLEUREN[11].rgb && u.zeiler.gekozen && u.zeiler.jas == 4, "Bram ziet naam, nummer, beslag en kleren van Anna");
	kijk(heet(a, eigen::NEUTRAAL), "een verboden bootnaam is bij Anna Naamloos");
	kijk(u.schade.kuil().empty() && ziet(b) == b.anderen()[0].uiterlijk.get(), "nog zonder deuken");
	eigen::Klap k;
	k.stof = eigen::STAAL;
	k.x = 0.5, k.z = 0.9, k.nz = 1.0, k.e = 1400.0, k.v = 1.4, k.vt = 0.4;
	a.doe_klap(k);
	Invoer stoot;
	stoot.stootwillen = true;
	a.verder(1.0 / 60.0, stoot);
	kijk(tot(3.0, [] { return !ziet(b)->schade.kuil().empty(); }) && !ziet(b)->schade.beeld().punten.empty(), "een deuk bij Anna is bij Bram te zien, met de kapotte lak");
	int versie = 0;
	const auto &hier = a.kuilen(versie), &daar = ziet(b)->schade.kuil();
	kijk(hier.size() == daar.size() && std::fabs(hier[0].diep - daar[0].diep) < 1e-4, "even diep");
	kijk(ziet(b)->stoot == 1, "haar stootwillen hangen buitenboord");
	// het lijstje en melden
	a.open_samen();
	b.open_samen();
	kijk(tekst(b).find("Zilver meeuw") != std::string::npos && tekst(a).find(eigen::NEUTRAAL) != std::string::npos, "in de lijst staan de eigen bootnamen");
	klik(b, "Bootnamen");
	kijk(tekst(b).find("nummer 0071") != std::string::npos, "het scherm met bootnamen");
	klik(b, "Melden");
	kijk(tekst(b).find("Gemeld") != std::string::npos && tekst(b).find("Melden") == std::string::npos, "gemeld");
	klik(b, "Terug");
	klik(b, "Verder varen");
	klik(a, "Verder varen");
	las.clear();
	kijk(tot(2.0, [&] { las += b.meters().bericht + "; "; return las.find("Bedankt") != std::string::npos; }), "Bram wordt bedankt");
	// een boot van de club en terug
	int vrij = 0;
	while (vrij == a.boot_nr() || vrij == b.boot_nr()) vrij++;
	const int plek = a.boot_nr();
	a.zet_boot(vrij);
	kijk(tot(3.0, [&] { return a.boot_nr() == vrij && ziet(b) && !ziet(b)->boot.er; }) && !a.in_eigen_vlet() && ziet(b)->schade.kuil().empty(), "Anna stapt over in een boot van de club, gaaf en met de clubnaam");
	a.zet_boot(a.eigen_beeld().plek);
	kijk(tot(3.0, [] { return heet(b, "Zilver meeuw"); }) && a.in_eigen_vlet(), "en weer terug in haar eigen vlet, van " + std::to_string(plek) + " naar " + std::to_string(a.boot_nr()));
	// aan wal, bij de steiger van Maasgroep 18
	Invoer rem, vast, stap;
	rem.hijs_groot = rem.hijs_fok = vast.vastmaken = stap.in_uit = true;
	a.zet_start(-541.3, -73.7, 138.4);
	a.verder(1.0 / 60.0, rem);
	tot(20.0, [] { return a.meters().vaart_kn < 0.9 && a.meters().kan_vast != 0; });
	loop(5.0, vast);
	// Bram ziet haar voet voor voet uitstappen en weer instappen: haar enkels en handen verspringen nergens
	const auto anna = [] {
		std::array<Vector3, 4> p{};
		const bool te_voet = !b.andere_lopers().empty();
		const AndereBoot& u = b.anderen()[0];
		const Lijf* l = te_voet ? b.andere_lopers()[0].lijf : u.mensen ? u.mensen->wie[0].lijf.get() : nullptr;
		if (!l) return p;
		const Stand3 s = te_voet ? Stand3{draai_y(GD_PI * 0.5 - b.andere_lopers()[0].koers), vec(b.andere_lopers()[0].plek)} : stand(u.boot);
		for (int k = 0; k < 4; k++) {
			const auto q = k < 2 ? l->enkel_in(l->stand_nu(), k) : l->palm_in(l->stand_nu(), k - 2);
			p[static_cast<size_t>(k)] = s * Vector3(q[0], q[1], q[2]);
		}
		return p;
	};
	for (const char* wat : {"uitstappen", "weer instappen"}) {
		auto was = anna();
		double sprong = 0.0;
		a.verder(1.0 / 60.0, stap);
		tot(5.0, [&] {
			const auto p = anna();
			for (size_t k = 0; k < p.size(); k++) sprong = std::fmax(sprong, (p[k] - was[k]).length());
			was = p;
			return false;
		});
		std::printf("       grootste stap per beeld %.3f m\n", sprong);
		kijk(sprong < 0.20 && sprong > 0.02, std::string("Bram ziet Anna voet voor voet ") + wat);
	}
	loop(0.5, stap);
	loop(4.0);
	kijk(b.andere_lopers().size() == 1 && b.andere_lopers()[0].kleren.gekozen && b.andere_lopers()[0].kleren.jas == 4, "ook als Anna loopt heeft ze haar eigen kleren aan");
	terugvinden();
	// alleen verder
	b.sluit_samen();
	loop(1.0);
	kijk(!b.samen() && b.in_eigen_vlet() && b.boot_nr() == boten::DRAAK && b.eigen_beeld().plek == boten::DRAAK, "Bram vaart alleen verder in zijn eigen vlet, weer op zijn eigen plek");
	kijk(a.anderen().empty(), "bij Anna is hij weg");
}
}

int main(int, char** argv) {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	const std::string spel = argv[1];
	std::ifstream f(spel + "/unreal/LelievletUnreal/Bron/vlet_romp.glb", std::ios::binary);
	std::ostringstream glb;
	glb << f.rdbuf();
	for (VletSpel* s : {&a, &b}) {
		const std::string fout = s->laad([&](const char* n) { return lees_los(spel, n); });
		if (!fout.empty()) return std::printf("[FOUT] %s\n", fout.c_str()), 1;
		s->samen_klok([] { return nu; });
		kijk(s->zet_romp(glb.str()), "de romp is te lezen");
	}
	const auto filter = std::make_shared<net::NaamFilter>();
	filter->laad([&](const char* n) { return lees_los(spel, n); }, "knakworst");
	huis.gedeeld.neem(filter);
	geef(a, "Zilver meeuw", "0071", 11, 4);
	geef(b, "Knakworst", "12", 2, 1);
	net::Instellingen i;
	i.naam = "Proefspel";
	i.spelversie = net::SPELVERSIE;
	i.poort = POORT_HIER;
	kijk(huis.begin(i, false, nu), "de server is open");
	for (VletSpel* s : {&a, &b}) {
		s->zet_samen_keuze(s == &a ? "0 4 5 0 1 0 60 Anna" : "0 4 5 0 1 0 60 Bram");
		s->samen_verder("127.0.0.1," + std::to_string(POORT_HIER) + ",");
	}
	varen();
	huis.stop();
	std::printf("samen eigen: %d fout\n", mis);
	return mis != 0;
}
