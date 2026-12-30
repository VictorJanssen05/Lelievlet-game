// Beginnen op elke plek in elke boot, en in Harderhaven van de steiger van de zeilschool in een Bootje of een schouw stappen en wegvaren.
//   test_startplek <map van het spel>
#include <cmath>
#include <cstdio>

#include "gebied.h"
#include "lees_los.h"
#include "test_klusser.h"

using namespace vletspel;
using klusproef::Speler;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s startplek: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
double ver(const Punt& a, double x, double z) { return std::hypot(a.x - x, a.z - z); }
double graden(const Houding& h) { return std::atan2(h.x.x, -h.x.z) * 57.29577951308232; }

/// De boot ligt goed: 6 s niets doen geeft geen klap, en daarna komt hij vooruit.
void vaart(Speler& p, const std::string& naam, const Startplek& plek) {
	VletSpel& s = p.s;
	const bool motor = s.aan_stuur() >= 0;
	const Punt hier = s.vaartuig().plek;
	const double scheef = std::remainder(graden(s.vaartuig()) - plek.koers, 360.0);
	kijk(ver(hier, plek.x, plek.z) < 12.0 && std::fabs(scheef) < 25.0, naam + " ligt op de plek en wijst goed (m ernaast, graden)", ver(hier, plek.x, plek.z), scheef);
	double klap = 0.0;
	bool grond = false;
	const auto tik = [&](int n) {
		for (int i = 0; i < n; i++) {
			p.stap();
			klap = std::fmax(klap, s.meters().klap_ms);
			grond = grond || (!motor && s.meters().aan_de_grond);
		}
	};
	p.in = {};
	if (!motor) p.in.automaat = true, p.in.koers_doel = plek.koers;
	tik(360);
	if (motor) p.in.gas = 0.4;
	tik(!motor ? 900 : naam.ends_with("Avontuur") ? 1500 : naam.ends_with("Aphrodite") ? 720 : 480);      // die wegen 45 en 6 ton
	p.in = {};
	kijk(klap < 0.3 && !grond && ver(s.vaartuig().plek, hier.x, hier.z) > 8.0, naam + " raakt niets en komt vooruit (m, m/s klap)", ver(s.vaartuig().plek, hier.x, hier.z), klap);
}

/// Zoals een speler: naar de boot kijken en instappen.
void stap_in(Speler& p, double a, double d) {
	const Punt w = p.kaart(a, d);
	p.in.lopen.kijk = std::atan2(w.z - p.s.loper().z, -(w.x - p.s.loper().x));
	p.in.lopen.vooruit = 1.0;
	p.stap(12);
	p.in.lopen = {};
	p.stap(3);
	p.druk([](Invoer& i) { i.in_uit = true; });
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	for (int g = 0; g < 2; g++) {
		Speler p;
		VletSpel& s = p.s;
		kijk(s.laad([&](const char* n) { return lees_los(map, n); }, g).empty(), "het spel laadt");
		s.vul_haven(true);
		p.stap(5);
		int n = 0;
		for (const MotorBeeld& m : s.motorboten()) n += n < aantal_motorboten(GEBIEDEN[g]) && m.naam == GEBIEDEN[g].motorboten[n] ? 1 : 0;
		kijk(n == aantal_motorboten(GEBIEDEN[g]), "de motorboten in het menu heten zoals in het spel", n);
		for (int nr = 0; nr < static_cast<int>(std::size(STARTPLEKKEN)); nr++) {
			const Startplek& plek = STARTPLEKKEN[nr];
			if (plek.gebied != g) continue;
			for (int motor = -1; motor < aantal_motorboten(GEBIEDEN[g]); motor++) {
				const std::string naam = std::string(plek.naam) + ", " + (motor < 0 ? "zeilboot" : GEBIEDEN[g].motorboten[motor]);
				s.begin_op(nr, motor);
				p.stap(2);
				if (plek.soort == Startplek::STEIGER) {
					kijk(motor < 0 ? s.te_voet() && !s.meters().zwemt : s.aan_stuur() == motor && s.meters().motor_vast, naam + ": aan de steiger");
					continue;
				}
				kijk(!s.te_voet() && s.aan_stuur() == motor, naam + ": je zit er meteen in", s.aan_stuur());
				vaart(p, naam, plek);
				if (plek.soort != Startplek::RUIM || motor < 0) continue;
				s.begin_op(nr, motor);      // achter het startmenu ligt hij een minuut stil
				double klap = 0.0;
				for (int i = 0; i < 3600; i++) p.stap(), klap = std::fmax(klap, s.meters().klap_ms);
				kijk(klap < 0.3, naam + " ligt een minuut achter het menu zonder iets te raken (m/s klap, m)", klap, ver(s.vaartuig().plek, plek.x, plek.z));
			}
		}
		s.begin_op(g == 0 ? 0 : PLEK_HARDERHAVEN);
		p.stap(2);
		kijk(s.aan_stuur() < 0 && !s.te_voet(), "daarna weer in je zeilboot");
	}

	// de steiger van de zeilschool
	Speler p;
	VletSpel& s = p.s;
	s.laad([&](const char* n) { return lees_los(map, n); }, 1);
	p.stap();
	p.s.effecten(p.s.boot().plek);
	kijk(s.liggers().size() == 9 && s.liggers()[0].zichtbaar, "zonder vul_haven blijven de Bootjes van het level");
	s.vul_haven(true);
	s.begin_op(PLEK_HARDERHAVEN + 1);
	p.t.nul[0] = -352.034, p.t.nul[1] = -436.685;
	p.t.langs[0] = -0.83512, p.t.langs[1] = 0.55007, p.t.uit[0] = 0.55007, p.t.uit[1] = 0.83512;
	p.stap(5);
	p.s.effecten(p.s.boot().plek);
	kijk(!s.liggers()[0].zichtbaar, "met vul_haven zijn die weg");
	int liggen = 0;
	for (int i = 0; i < VletSpel::ligplaatsen(); i++) liggen += s.ligplaats_te_zien(i) ? 1 : 0;
	kijk(liggen == 11 && s.te_voet() && !s.meters().zwemt, "je staat op de steiger en alle andere boten liggen er", liggen, p.ik().d);
	p.stap(600);
	double schuif = 0.0;
	for (int nr = 0; nr < s.vloot().aantal; nr++) {
		s.zet_boot(nr);
		s.begin_op(PLEK_HARDERHAVEN + 1);
		p.stap(5);
		const Punt eerst = s.boot().plek;
		p.stap(900);
		schuif = std::fmax(schuif, ver(s.boot().plek, eerst.x, eerst.z));
	}
	kijk(schuif < 1.0, "elke boot blijft 15 s aan zijn lijnen liggen (m)", schuif);
	// lopend van boot naar boot
	s.zet_boot(3);
	s.begin_op(PLEK_HARDERHAVEN + 1);
	p.stap(5);
	for (int nr = 0; nr < s.vloot().aantal; nr++) {
		const helling::Plek ligt = nr == s.boot_nr() ? p.t.naar_terrein(s.boot().plek.x, s.boot().plek.z) : p.t.naar_terrein(s.ligplaats_boot(nr).boot.plek.x, s.ligplaats_boot(nr).boot.plek.z);
		const bool er = p.loop(12.0, ligt.d, 40.0);
		stap_in(p, ligt.a, ligt.d);
		kijk(er && !s.te_voet() && s.boot_nr() == nr && s.meters().vast, std::string("van de steiger in de ") + s.vloot()[nr].naam, ligt.d, s.boot_nr());
		p.stap(20);
		p.druk([](Invoer& i) { i.in_uit = true; });
		p.stap(60);
		kijk(s.te_voet() && !s.meters().zwemt, std::string("en weer op de steiger uit de ") + s.vloot()[nr].naam, p.ik().a, p.ik().d);
	}
	// en wegvaren met een Bootje
	s.zet_boot(4);
	s.begin_op(PLEK_HARDERHAVEN + 1);
	stap_in(p, 8.05, 27.2);
	kijk(!s.te_voet() && s.boot_nr() == 4, "aan boord van Bootje Geel", s.boot_nr());
	p.druk([](Invoer& i) { i.vastmaken = i.hijs_groot = i.hijs_fok = true; });
	const Punt box = s.boot().plek;
	p.in.automaat = true;
	p.in.koers_doel = 20.0;
	p.stap(3600);
	kijk(ver(s.boot().plek, box.x, box.z) > 25.0, "los, zeilen op en weg (m in een minuut)", ver(s.boot().plek, box.x, box.z), s.meters().vaart_kn);
	std::printf(mis ? "%d fout\n" : "Alles goed.\n", mis);
	return mis ? 1 : 0;
}
