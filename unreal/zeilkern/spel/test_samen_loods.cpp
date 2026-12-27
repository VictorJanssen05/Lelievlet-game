// De botenkar en de loods delen bij samen zeilen: Anna en Bram zetten allebei hun boot binnen, zien dat van elkaar, en pakken tegelijk het touw.
//   test_samen_loods <map van het spel>
#include "test_klusser.h"

#include <cstdio>

#include "../net/huis.h"
#include "lees_los.h"

using namespace klusproef;

namespace {
constexpr int POORT_HIER = 48988;
int mis = 0;
double nu = 1000.0;
net::Huis huis;
Speler anna, bram;

void kijk(bool goed, const std::string& wat) {
	if (!goed) mis++;
	std::printf("%s samen loods: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
}
double ver(const Punt& p, const Punt& q) { return std::hypot(std::hypot(p.x - q.x, p.z - q.z), p.y - q.y); }
helling::Plek op(const Speler& p, const Punt& w) { return p.t.naar_terrein(w.x, w.z); }
bool wacht(Speler& p, double s, const std::function<bool()>& klaar) {
	for (int i = 0; i < s * 60; i++) {
		p.stap();
		if (klaar()) return true;
	}
	return false;
}
void loop(Speler& p, const std::vector<helling::Plek>& weg) {
	for (const helling::Plek& q : weg) {
		if (p.loop(q.a, q.d)) continue;
		std::printf("       bleef steken op %.2f, %.2f voor %.2f, %.2f\n", p.ik().a, p.ik().d, q.a, q.d);
	}
}
int bokken(const Speler& p) { int n = 0; for (int i = 0; i < helling::PLEKKEN; i++) n += p.s.helling().bok[i].zichtbaar << i; return n; }

/// Bram kijkt op elk beeld mee terwijl Anna trekt en duwt.
struct Meekijken {
	double kar = 0.0, boot = 0.0;
	int helpers = 0, trekt = 0, duwt = 0, touw = 0, kaal = 0, deur = 0, mensen = 0;
	void nu() {
		const HellingBeeld &ha = anna.s.helling(), &hb = bram.s.helling();
		if (!ha.bezig || bram.s.anderen().empty() || bram.s.andere_lopers().empty()) return;
		const AndereBoot& b = bram.s.anderen()[0];
		kar = std::fmax(kar, ver(ha.kar.plek, hb.kar.plek));
		boot = std::fmax(boot, ver(b.boot.plek, anna.s.boot().plek));
		helpers = std::max(helpers, static_cast<int>(bram.s.andere_lopers().size()) - 1);
		touw += hb.touw.size() > 10;
		kaal += b.kaal;
		mensen += b.kaal && (b.bemand || b.scouts > 1);
		deur += ver(ha.deur[0].plek, hb.deur[0].plek) > 1.5;
		const int s = bram.s.andere_lopers()[0].lijf->doet();
		trekt += s == LijfStand::TREK;
		duwt += s == LijfStand::DUW;
	}
};

void spelen() {
	anna.stap(120);
	kijk(anna.s.samen() && bram.s.samen(), "allebei binnen");
	Meekijken m;
	const auto klok = anna.klok;
	std::string las;
	anna.klok = [&] { klok(); m.nu(); };
	kijk(naar_binnen(anna), "Anna zet haar vlet in de loods");
	anna.klok = klok;
	anna.stap(30);
	std::printf("       kar %.2f m, boot %.2f m, %d helpers, trekt %d, duwt %d, touw %d, kaal %d, deur %d\n", m.kar, m.boot, m.helpers, m.trekt, m.duwt, m.touw, m.kaal, m.deur);
	kijk(m.kar < 0.6 && m.boot < 0.6, "Bram ziet de kar en de boot op dezelfde plek");
	kijk(m.trekt > 60 && m.duwt > 60 && m.touw > 60 && m.kaal > 60 && m.helpers > 0, "hij ziet haar trekken en duwen, met hulp, het touw, en de mast eraf");
	kijk(m.deur < 90 && m.mensen == 0, "de deuren gaan ook bij hem open, en er zit niemand in de boot");
	kijk(bokken(anna) == 3 && bokken(bram) == 3, "de vlet staat bij allebei op plek 2, naast de reservevlet");
	kijk(ver(bram.s.anderen()[0].boot.plek, anna.s.boot().plek) < 0.02, "en precies zo");
	kijk(std::fabs(op(bram, bram.s.helling().kar.plek).d - helling::D_ONDER) < 0.05, "de lege kar staat weer onder water");

	// klussen
	loop(anna, {{12.7, -12.0}, {12.65, -14.5}, {9.0, -15.0}, {7.0, -14.5}, {6.2, -12.7}, {4.4, -12.6}});
	anna.e();
	kijk(anna.s.klus().bezig && anna.neem(HAMER), "Anna pakt gereedschap");
	anna.stap(30);
	const AndereLoper& zij = bram.s.andere_lopers()[0];
	kijk(zij.vast == "loods_hand_hamer" && ver(zij.hand.plek, anna.s.loper()) < 2.0, "Bram ziet wat ze in haar hand heeft");
	anna.druk([](Invoer& i) { i.in_uit = true; });

	// Bram erbij; Anna pakt het touw net na hem
	loop(anna, {{6.2, -12.9}, {7.0, -14.4}, {12.5, -15.0}, {15.5, -15.7}, {17.4, -14.8}, {21.1, -15.0}});
	int gepakt = 0, had = 0;
	const auto mee = bram.klok;
	bram.klok = [&] {
		if (bram.s.meters().vast != 0 && gepakt < 60) gepakt++;
		anna.in.gebruiken = gepakt == 1;
		mee();
		had += gepakt > 0 && anna.s.helling().bezig;
		if (gepakt > 0) las += anna.s.meters().bericht;
	};
	kijk(naar_binnen(bram, 2), "Bram zet zijn vlet ernaast");
	bram.klok = mee;
	kijk(had > 0 && had < 30 && las.find("Bram was net iets eerder") != std::string::npos, "tegelijk gepakt: de eerste houdt hem, Anna had hem " + std::to_string(had) + " beelden");
	bram.stap(30);
	kijk(bokken(anna) == 7 && bokken(bram) == 7, "de loods is vol, bij allebei");
	const helling::Lijn hij = helling::kiellijn(helling::LOODS_PLEK[2], helling::VLET);
	loop(anna, {{17.4, -14.8}, {15.5, -15.7}, {12.9, -14.2}, {12.9, -12.6}});
	kijk(helling::tot_lijn(anna.ik(), hij) > 0.9, "Anna loopt niet door zijn boot heen");
	anna.e();
	kijk(anna.s.meters().bericht.find("Bram staat ervoor") != std::string::npos && !anna.s.helling().bezig, "ze kan haar vlet er niet uit halen: " + anna.s.meters().bericht);

	// Bram haalt hem eruit, Anna wil het touw
	loop(bram, {{9.6, -16.6}});
	bram.e();
	kijk(bram.s.helling().bezig, "Bram haalt zijn vlet weer op: " + bram.s.meters().bericht);
	bram.stap(540);
	anna.e();
	kijk(anna.s.meters().bericht.find("Bram is bezig") != std::string::npos, "zolang heeft hij de kar: " + anna.s.meters().bericht);
	bram.s.sluit_samen();
	anna.stap(60);
	kijk(anna.s.anderen().empty() && bokken(anna) == 3, "Bram gaat weg: zijn boot ook");
	kijk(huis.spellen[0]->botenkar().wie == 0, "en de kar is weer vrij");
	kijk(bram.s.helling().bezig, "Bram duwt alleen verder");
	anna.e();
	anna.stap(30);
	kijk(anna.s.helling().bezig && huis.spellen[0]->botenkar().wie != 0, "nu kan Anna haar vlet ophalen");
}

void opnieuw() {
	const Punt w = anna.kaart(30.0, 7.0);
	anna.s.zet_start(w.x, w.z, 0.0);
	anna.in = {};
	anna.stap(60);
	kijk(huis.spellen[0]->botenkar().wie == 0, "Anna begint opnieuw en geeft de kar terug");
	kijk(!anna.s.helling().bezig && std::fabs(op(anna, anna.s.helling().kar.plek).d - helling::D_ONDER) < 0.05, "opnieuw begonnen: de kar staat onder water");
}
}  // namespace

int main(int, char** argv) {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	const std::string spel = argv[1];
	net::Instellingen i;
	i.naam = "Proefspel";
	i.spelversie = net::SPELVERSIE;
	i.poort = POORT_HIER;
	for (Speler* p : {&anna, &bram}) {
		const std::string fout = p->s.laad([&](const char* n) { return lees_los(spel, n); });
		if (!fout.empty()) return std::printf("[FOUT] %s\n", fout.c_str()), 1;
		p->t.nul[0] = -566.6, p->t.nul[1] = -68.4;
		p->t.langs[0] = -0.4132046, p->t.langs[1] = 0.9106383, p->t.uit[0] = 0.9106383, p->t.uit[1] = 0.4132046;
		p->s.samen_klok([] { return nu; });
		Speler* ander = p == &anna ? &bram : &anna;
		p->klok = [ander] {
			nu += 1.0 / 60.0;
			huis.verder(nu);
			ander->s.verder(1.0 / 60.0, ander->in);
		};
	}
	kijk(huis.begin(i, false, nu), "de server is open");
	for (Speler* p : {&anna, &bram}) {
		p->s.zet_samen_keuze(p == &anna ? "0 4 5 0 1 0 60 Anna" : "0 4 5 0 1 0 60 Bram");
		p->s.samen_verder("127.0.0.1," + std::to_string(POORT_HIER) + ",");
	}
	spelen();
	opnieuw();
	huis.stop();
	std::printf("samen loods: %d fout\n", mis);
	return mis != 0;
}
