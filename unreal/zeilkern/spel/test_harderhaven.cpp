// Harderhaven: de tweede kaart inlezen, een Bootje kiezen, varen, aanleggen, en met de Whaly en de Animal weg.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>

#include "gebied.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_harderhaven(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s Harderhaven, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }, 1);
	if (!fout.empty()) {
		std::printf("[FOUT] Harderhaven niet gelezen: %s\n", fout.c_str());
		return 1;
	}
	const Startplek& begin = STARTPLEKKEN[PLEK_HARDERHAVEN];
	const Punt p = s.boot().plek;
	meld(std::hypot(p.x - begin.x, p.z - begin.z) < 12.0, "het begin is op de startplek (m ernaast)", std::hypot(p.x - begin.x, p.z - begin.z), 0.0);
	meld(s.vloot().aantal == 12 && std::string(s.vloot()[s.boot_nr()].naam) == "Bootje Rood", "je begint in Bootje Rood", s.boot_nr(), s.vloot().aantal);
	double hoogst = 0.0;
	for (double x = -1190.0; x < 1200.0; x += 35.0) for (double z = -1190.0; z < 1200.0; z += 35.0) hoogst = std::max(hoogst, std::fabs(s.waterhoogte(x, z)));
	meld(hoogst < 0.5, "het water ligt overal even hoog, zonder de sluizen van de plas (m)", hoogst, 0.0);
	const auto tik = [&](const Invoer& in, int keer = 1) { for (int i = 0; i < keer; i++) s.verder(1.0 / 60.0, in); };
	Invoer varen;
	varen.automaat = true;
	varen.koers_doel = begin.koers;
	tik(varen, 60 * 25);
	const Punt q = s.boot().plek;
	meld(std::hypot(q.x - p.x, q.z - p.z) > 25.0 && !s.meters().aan_de_grond, "25 s zeilen (m, knopen)", std::hypot(q.x - p.x, q.z - p.z), s.meters().vaart_kn);
	// de N302 bij de Harderbrug, de galm eronder, en het terrein van de zeilschool
	const auto hoor = [&](const Punt& oor) {
		for (int i = 0; i < 300; i++) {
			s.verder(1.0 / 60.0, {});
			s.klanken(oor, 0);
		}
		return s.klanken(oor, 0);
	};
	const Klanken onder = hoor({-614.0, 1.5, 199.0}), midden = hoor({60.0, 1.5, -120.0}), school = hoor({-362.0, 1.5, -430.0});
	meld(onder.galm() > 0.9 && midden.galm() < 0.01, "onder de Harderbrug galmt het, op het water niet", onder.galm(), midden.galm());
	meld(onder.lus(L_WEG).sterkte > 0.3 && midden.lus(L_WEG).sterkte < 0.08 && midden.lus(L_WEG).sterkte > 0.005, "de N302: onder de brug hard, ver weg zacht", onder.lus(L_WEG).sterkte, midden.lus(L_WEG).sterkte);
	meld(school.lus(L_KINDEREN).sterkte > 0.2 && midden.lus(L_KINDEREN).sterkte < 0.01, "kinderen bij de zeilschool", school.lus(L_KINDEREN).sterkte, midden.lus(L_KINDEREN).sterkte);
	s.zet_boot(9);
	tik({}, 5);
	meld(s.schouw() && std::string(s.vloot()[s.boot_nr()].naam) == "Poseidon", "de schouw kan ook", s.boot_nr(), 0.0);
	s.zet_boot(3);
	tik({}, 5);
	s.laat_rondvaren(true);
	tik({}, 5);
	std::vector<Punt> eerst;
	for (const AndereBoot& a : s.anderen()) eerst.push_back(a.boot.plek);
	tik({}, 60 * 90);
	double minst = 1e9;
	for (size_t i = 0; i < eerst.size(); i++) minst = std::min(minst, std::hypot(s.anderen()[i].boot.plek.x - eerst[i].x, s.anderen()[i].boot.plek.z - eerst[i].z));
	meld(eerst.size() == 3 && minst > 40.0, "drie andere Bootjes varen rond (minste afstand in m na 90 s)", minst, static_cast<double>(eerst.size()));
	s.laat_rondvaren(false);
	tik({}, 1);
	const auto& boten = s.motorboten();
	int liggen = 0;
	for (const auto& m : boten) liggen += m.zichtbaar ? 1 : 0;
	meld(liggen == 4 && boten.size() == 8 && boten[0].sleutel == "rib" && !boten[4].zichtbaar, "vier motorboten in de haven, en RIB's op afroep", liggen, static_cast<double>(boten.size()));
	for (int nr = 0; nr < liggen; nr++) {
		s.neem_motorboot(nr);
		tik({}, 60);
		const Punt box = s.vaartuig().plek;
		Invoer gas;
		gas.gas = 1.0;
		double top = 0.0, klap = 0.0, ver = 0.0;
		for (int i = 0; i < 60 * 8; i++) {
			tik(gas);
			top = std::fmax(top, s.meters().vaart_ms * 3.6);
			const Punt nu = s.vaartuig().plek;
			ver = std::fmax(ver, std::hypot(nu.x - box.x, nu.z - box.z));
			if (ver < 8.0) klap = std::fmax(klap, s.meters().klap_ms);
		}
		// voor de RIB en de Baldur ligt na zo'n 17 m een groot schip: rechtdoor varen kan daar niet
		meld(std::fabs(box.y) < 0.6 && ver > 10.0, (boten[nr].naam + " vaart zijn box uit (m, km per uur)").c_str(), ver, top);
		meld(klap < 1.0, (boten[nr].naam + " raakt niets in de eerste 8 m (m/s)").c_str(), klap, 0.0);
		Invoer terug;
		terug.opnieuw = true;
		tik(terug);
		tik({}, 30);
		meld(s.meters().kan_uit, (boten[nr].naam + " ligt weer aan de steiger").c_str(), s.meters().vaart_ms, 0.0);
	}
	Invoer wissel;
	wissel.in_uit = true;
	tik(wissel);
	meld(s.te_voet() && !s.meters().zwemt && s.loper().y > 0.2, "op de steiger stappen (hoogte)", s.loper().y, 0.0);

	// dezelfde route als -walfoto in Unreal: van de Whaly over het klinkerpad naar het gras bij het gebouw
	tik(wissel);
	s.neem_motorboot(2);
	tik({}, 60);
	tik(wissel);
	double rest = 0.0;
	for (const Punt& naar : {Punt{-362.8, 0.0, -431.2}, Punt{-370.3, 0.0, -428.0}, Punt{-384.0, 0.0, -420.0}, Punt{-383.5, 0.0, -437.0}}) {
		double over = 1e9;
		for (int i = 0; i < 60 * 20 && over > 0.3; i++) {
			const Punt hier = s.loper();
			over = std::hypot(naar.x - hier.x, naar.z - hier.z);
			Invoer stap;
			stap.lopen.vooruit = 1.0;
			stap.lopen.kijk = std::atan2(naar.z - hier.z, hier.x - naar.x);
			tik(stap);
		}
		rest = std::fmax(rest, over);
	}
	meld(rest < 0.35 && s.loper().y > 0.8, "van de steiger naar het gras van de zeilschool (m ernaast, hoogte)", rest, s.loper().y);
	return mis;
}
