// Vrij spelen: uit elke boot stappen terwijl hij vaart, weer aan boord komen, het actiewiel te voet, en wat in een wedstrijd juist niet mag.
#include <cmath>
#include <cstdio>

#include "pad.h"
#include "toetsen.h"

using namespace vletspel;

int test_altijd(VletSpel& s) {
	int mis = 0;
	const auto kijk = [&](bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s altijd: %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	const auto tik = [&](const Invoer& in, double seconden = 0.0) {
		s.verder(1.0 / 60.0, in);
		for (int i = 0; i < std::lround(seconden * 60.0); i++) s.verder(1.0 / 60.0, {});
	};
	const auto ver = [](const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.z - b.z); };
	const auto zwem_naar = [&](const std::function<Punt()>& waar, const std::function<bool()>& klaar) {
		double t = 0.0;
		for (; t < 120.0 && !klaar(); t += 1.0 / 60.0) {
			const Punt p = s.loper(), d = waar();
			Invoer in;
			in.lopen.vooruit = 1.0;
			in.lopen.kijk = std::atan2(d.z - p.z, p.x - d.x);
			s.verder(1.0 / 60.0, in);
		}
		return t;
	};
	Invoer wissel;
	wissel.in_uit = true;

	// de vlet, midden op de plas
	s.zet_windkracht(3.0);
	s.zet_start(-283.0, -351.0, 73.0);
	Invoer koers;
	koers.automaat = true;
	koers.koers_doel = 73.0;
	for (int i = 0; i < 900; i++) s.verder(1.0 / 60.0, koers);
	const Punt voor = s.boot().plek;
	const double vaart = s.meters().vaart_ms;
	tik(wissel);
	const double hoog = s.loper().y - s.waterhoogte(s.loper().x, s.loper().z);
	kijk(vaart > 0.9 && s.te_voet() && ver(s.loper(), voor) < 3.0 && hoog > 0.1, "van een varende vlet springen (m/s, m boven het water)", vaart, hoog);
	double sprong = 0.0;
	Punt was = s.loper();
	for (int i = 0; i < 180; i++) {
		tik({});
		sprong = std::fmax(sprong, std::hypot(ver(s.loper(), was), s.loper().y - was.y));
		was = s.loper();
	}
	kijk(s.meters().zwemt && ver(s.boot().plek, voor) > 1.0 && sprong < 0.15, "hij valt in het water en de vlet drijft door (m, m per beeld)", ver(s.boot().plek, voor), sprong);
	const double t = zwem_naar([&] { return s.boot().plek; }, [&] { return s.meters().kan_in; });
	tik(wissel);
	kijk(!s.te_voet() && t < 60.0, "terugzwemmen en weer aan boord (s)", t);

	// te voet in het water: het wiel, met de RIB erin
	tik(wissel, 2.0);
	Pad pad;
	PadStand nu;
	PadUit uit;
	Invoer in;
	const auto beeld = [&](double seconden = 1.0 / 60.0) {
		for (int i = 0; i < std::lround(seconden * 60.0); i++) {
			in = Invoer();
			uit = PadUit();
			pad.volg(1.0 / 60.0, nu, s.meters(), "volgen", in, uit);
			s.verder(1.0 / 60.0, in);
		}
	};
	const auto wiel = [&](const std::string& naam) {
		nu.knop[PAD_L3] = true;
		beeld(0.3);
		bool er = false;
		for (size_t b = 0; b < pad.bladen().size() && !er; b++) {
			const auto& k = pad.bladen()[static_cast<size_t>(pad.blad())].knoppen;
			for (size_t i = 0; i < k.size() && !er; i++) {
				if (k[i].naam != naam) continue;
				er = true;
				const double h = 6.283185307 * static_cast<double>(i) / static_cast<double>(k.size());
				nu.rx = std::sin(h);
				nu.ry = std::cos(h);
			}
			nu.knop[PAD_RB] = !er;
			beeld();
			nu.knop[PAD_RB] = false;
			beeld();
		}
		nu = PadStand();
		beeld(0.1);
		return er;
	};
	kijk(s.te_voet() && wiel("Meer wind") && s.meters().windkracht == 4.0 && wiel("Minder wind") && s.te_voet(), "het wiel werkt ook te voet", s.meters().windkracht);
	nu.knop[PAD_L3] = true;
	beeld(0.3);
	nu.knop[PAD_A] = nu.knop[PAD_X] = true;
	nu.ly = 1.0;
	beeld();
	kijk(pad.wiel_open() && !in.in_uit && !in.lopen.springen && in.lopen.vooruit > 0.9, "met het wiel open loop je door, en de knoppen zijn voor het wiel");
	nu = PadStand();
	beeld(0.1);
	kijk(wiel("Naar de RIB") && s.aan_stuur() >= 0, "vanuit het water de RIB erbij roepen", s.aan_stuur());

	// de RIB op volle vaart
	const int rib = s.aan_stuur();
	Invoer gas;
	gas.gas = 1.0;
	for (int i = 0; i < 300; i++) s.verder(1.0 / 60.0, gas);
	const Punt daar = s.vaartuig().plek;
	const double hard = s.meters().vaart_ms;
	tik(wissel);
	const auto boot = [&] { return s.motorboten()[static_cast<size_t>(rib)].boot.plek; };
	kijk(hard > 5.0 && s.te_voet() && s.aan_stuur() < 0, "van de RIB op volle vaart springen (m/s)", hard);
	tik({}, 1.0);
	const double weg = ver(boot(), daar);
	tik({}, 14.0);
	const Punt stil = boot();
	tik({}, 2.0);
	kijk(s.meters().zwemt && weg > 2.0 && ver(boot(), stil) < 1.0 && !s.motorboten()[static_cast<size_t>(rib)].bemand, "hij vaart leeg uit en blijft liggen (m in de eerste s, m aan het eind)", weg, ver(boot(), stil));
	const double terug = zwem_naar(boot, [&] { return !s.meters().kan_motorboot.empty(); });
	tik(wissel);
	kijk(s.aan_stuur() == rib && terug < 60.0, "ernaartoe zwemmen en instappen (s)", terug);
	Invoer roep;
	roep.roep_motorboot = true;
	tik(roep);

	// spring je eraf met het gas open, dan vaart hij door op die toeren, ook als je daarna in een andere boot zit
	for (const double open : {1.0, 0.4}) {
		s.zet_start(-283.0, -351.0, 73.0);
		tik(roep);
		const int nr = s.aan_stuur();
		gas.gas = open;
		for (int i = 0; i < 420; i++) s.verder(1.0 / 60.0, gas);      // tot hij op snelheid is
		const double voor_vaart = s.meters().vaart_ms;
		const auto die = [&] { return s.motorboten()[static_cast<size_t>(nr)].boot.plek; };
		Invoer eraf = gas;
		eraf.in_uit = true;
		tik(eraf, 5.0);
		const Punt a = die();
		tik({}, 3.0);
		const double daarna = ver(die(), a) / 3.0;
		kijk(s.te_voet() && std::fabs(daarna - voor_vaart) < 0.25 * voor_vaart + 0.3, "met het gas open vaart hij door (m/s ervoor en erna)", voor_vaart, daarna);
		tik(roep);
		kijk(s.aan_stuur() == nr && ver(die(), s.loper()) < 60.0, "en je roept hem gewoon weer bij je");
		tik(roep);
	}

	// een wedstrijd: niet terug naar het begin, en geen RIB
	kijk(s.begin_parkoers("R-DRIEHOEK", false) && s.in_les(), "een wedstrijd begint");
	for (int i = 0; i < 600; i++) s.verder(1.0 / 60.0, koers);
	const Punt race = s.boot().plek;
	Invoer weer;
	weer.opnieuw = true;
	tik(weer);
	kijk(s.meters().in_race && ver(s.boot().plek, race) < 0.2, "in een wedstrijd kun je niet opnieuw beginnen (m)", ver(s.boot().plek, race));
	tik(roep);
	tik(wissel);
	kijk(s.aan_stuur() < 0 && !s.te_voet(), "en niet naar de RIB of eruit", s.aan_stuur());
	bool er = false;
	for (const WielBlad& b : wiel_bladen(s.meters(), "volgen")) for (const WielKnop& k : b.knoppen) er = er || k.naam == "Opnieuw" || k.naam == "Naar de RIB" || k.naam == "Uitstappen";
	kijk(!er, "die staan dan ook niet in het wiel");
	Meters m;
	m.te_voet = m.kan_in = true;
	m.knoppen = {{"Schuifdeuren openen", GEBRUIKEN, "RB"}};
	std::string leeg;
	size_t vakken = 0;
	for (int stand = 0; stand < 2; stand++) {
		m.vast = m.kan_vast = stand;
		m.bij_wiel = stand > 0;
		for (const WielBlad& b : wiel_bladen(m, "volgen")) for (const WielKnop& k : b.knoppen) {
			vakken++;
			if (!heeft_icoon(k.icoon)) leeg += " " + k.icoon;
		}
	}
	kijk(leeg.empty() && vakken > 15, "te voet heeft elk vak een plaatje" + leeg, static_cast<double>(vakken));
	return mis;
}
