// De controller: drukt op de knoppen zoals een speler dat doet en kijkt wat de boot ervan merkt.
#include <cmath>
#include <cstdio>

#include "meterbeeld.h"
#include "pad.h"
#include "voorkeuren.h"

using namespace vletspel;

int test_pad(VletSpel& s) {
	int mis = 0;
	const auto kijk = [&](bool goed, const std::string& wat) {
		if (!goed) mis++;
		std::printf("%s controller: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
	};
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
	const auto druk = [&](PadKnop k) {
		nu.knop[k] = true;
		beeld();
		const Invoer in_was = in;
		const PadUit uit_was = uit;
		nu.knop[k] = false;
		beeld();
		in = in_was;
		uit = uit_was;
	};
	/// Wijst in het open wiel deze knop aan; bladert er zo nodig naartoe.
	const auto wijs = [&](const std::string& naam) {
		for (size_t b = 0; b < pad.bladen().size(); b++) {
			const auto& k = pad.bladen()[static_cast<size_t>(pad.blad())].knoppen;
			for (size_t i = 0; i < k.size(); i++) {
				if (k[i].naam != naam) continue;
				const double h = 6.283185307 * static_cast<double>(i) / static_cast<double>(k.size());
				nu.rx = std::sin(h);
				nu.ry = std::cos(h);
				beeld();
				nu.rx = nu.ry = 0.0;
				beeld();
				return true;
			}
			druk(PAD_RB);
		}
		return false;
	};
	/// L3 vasthouden, aanwijzen en loslaten.
	const auto wiel = [&](const std::string& naam) {
		nu.knop[PAD_L3] = true;
		beeld(0.3);
		const bool er = pad.wiel_open() && wijs(naam);
		nu.knop[PAD_L3] = false;
		beeld(0.1);
		return er && !pad.wiel_open();
	};

	s.zet_windkracht(3.0);
	s.zet_start(-283.0, -351.0, 73.0);
	beeld();
	nu.lx = 0.1;
	beeld();
	const double dood = in.stick;
	nu.lx = 0.5;
	beeld();
	const double half = in.stick;
	nu.lx = 0.75;
	beeld();
	const double driekwart = in.stick;
	nu.lx = -1.0;
	beeld();
	kijk(dood == 0.0 && half > 0.05 && half < 0.10 && driekwart > 0.25 && driekwart < 0.40 && std::fabs(in.stick + 1.0) < 1e-9, "sturen is fijn rond het midden, vol roer pas aan het eind");
	nu.lx = 0.0;

	const bool vanzelf = s.meters().vanzelf_uitzitten;
	druk(PAD_L3);
	kijk(s.meters().vanzelf_uitzitten != vanzelf && !pad.wiel_open(), "een tik op L3 wisselt vanzelf uitzitten");
	kijk(wiel("Grootzeil strijken") && !s.meters().grootzeil_op, "strijken met het wiel");
	kijk(wiel("Grootzeil hijsen") && s.meters().grootzeil_op, "en weer hijsen");
	const auto rif = [&](const char* naam, int hoort) {      // een rif steken kost tijd
		const bool er = wiel(naam);
		beeld(8.0);
		return er && s.meters().rif == hoort;
	};
	kijk(rif("Reven", 1) && rif("Rif erbij", 2) && rif("Rif eruit", 1) && rif("Rif eruit", 0), "reven, een rif erbij en eruit");
	kijk(wiel("Meer wind") && s.meters().windkracht == 4.0 && wiel("Minder wind") && s.meters().windkracht == 3.0, "meer en minder wind op een ander blad");
	const double was = s.meters().wind_uit;
	kijk(wiel("Wind draaien") && std::fabs(std::fmod(s.meters().wind_uit - was + 360.0, 360.0) - 45.0) < 1e-6, "wind draait 45 graden, uit het " + windstreek(s.meters().wind_uit));
	kijk(wiel("Wrikken") && s.meters().wrikt && wiel("Stoppen met wrikken") && s.meters().grootzeil_op && s.meters().fok_op, "wrikken en weer zeilen");

	// trimmen met de triggers, zonder dat de schoten meegaan
	nu.knop[PAD_L3] = true;
	beeld(0.3);
	const bool er = wijs("Piekeval");
	const double val = s.meters().piekeval, schoot = s.meters().grootschoot;
	nu.rt = 1.0;
	beeld(0.5);
	nu.rt = 0.0;
	kijk(er && std::fabs(s.meters().piekeval - val - 0.25) < 0.02 && std::fabs(s.meters().grootschoot - schoot) < 1e-9, "piekeval trimmen met de triggers");
	nu.knop[PAD_B] = true;
	const double zwaard = s.meters().zwaard;
	beeld();
	nu.knop[PAD_B] = nu.knop[PAD_L3] = false;
	beeld(0.5);
	kijk(!pad.wiel_open() && s.meters().zwaard == zwaard, "B sluit het wiel en laat het zwaard met rust");

	nu.rx = 1.0;
	beeld();
	const double kijk_x = uit.kijk_x;
	nu.rx = 0.0;
	druk(PAD_R3);
	kijk(std::fabs(kijk_x - 1.0) < 1e-9 && uit.zoom && pad_zoom(12.0) == 20.0 && pad_zoom(32.0) == 7.0, "rondkijken en zoomen");
	druk(PAD_VIEW);
	const bool kaart = pad.kaart_open();
	const size_t dingen = pad.beeld(1920.0, 960.0, 540.0, s.meters()).size();
	druk(PAD_A);
	kijk(kaart && dingen > 20 && !pad.kaart_open() && !in.fok_over, "de knoppenkaart, en elke knop doet hem weg");
	druk(PAD_MENU);
	kijk(uit.menu, "het menu");

	// de toetsen links onder liggen nooit onder het wiel of de knoppenkaart, waar de boot ook in beeld is
	const auto raakt = [&](bool open) {      // open: weten de meters dat het wiel openstaat
		int n = 0;
		MeterVraag v;
		v.uitleg = v.controller = true;
		v.pad_open = open;
		for (int i = 0; i < 9; i++) {
			std::vector<MeterDing> boven;
			for (int k = 0; k < 60; k++) boven = pad.beeld(1920.0, (i % 3) * 960.0, (i / 3) * 540.0, s.meters());      // het wiel schuift rustig naar de boot
			for (const MeterDing& a : meterbeeld(s.meters(), v)) {
				if (a.soort != MeterDing::VAK || a.punten[0] > 28.0f || a.punten[1] < 200.0f) continue;      // alleen de lijst met toetsen
				for (const MeterDing& b : boven)
					if (b.soort == MeterDing::VAK && a.punten[0] < b.punten[0] + b.punten[2] && b.punten[0] < a.punten[0] + a.punten[2] && a.punten[1] < b.punten[1] + b.punten[3] && b.punten[1] < a.punten[1] + a.punten[3]) n++;
			}
		}
		return n;
	};
	nu.knop[PAD_L3] = true;
	beeld(0.5);
	const bool los_wiel = pad.wiel_open() && raakt(false) > 0 && raakt(true) == 0;
	druk(PAD_B);
	nu.knop[PAD_L3] = false;
	beeld();
	druk(PAD_VIEW);
	const bool los_kaart = pad.kaart_open() && raakt(false) > 0 && raakt(true) == 0;
	druk(PAD_A);
	kijk(los_wiel && los_kaart, "de lijst met toetsen maakt plaats voor het wiel en de kaart");

	// aan de kant: X maakt vast, stapt uit en stapt weer in; losgooien zit in het wiel
	s.zet_start(-541.3, -73.7, 138.4);
	kijk(std::fabs(s.meters().wind_uit - was) < 1e-6, "op een nieuwe plek is de wind weer gewoon");
	wiel("Wrikken");
	for (int i = 0; i < 1200 && s.meters().kan_vast == 0; i++) beeld();
	druk(PAD_X);
	const bool vast = s.meters().vast == 1;
	beeld(2.0);
	druk(PAD_X);
	const bool wal = s.meters().te_voet;
	nu.ly = 1.0;
	nu.knop[PAD_B] = true;
	beeld();
	kijk(vast && wal && in.lopen.rennen && in.lopen.vooruit > 0.99, "vastmaken, uitstappen en rennen");
	nu.ly = 0.0;
	nu.knop[PAD_B] = false;
	beeld();
	druk(PAD_X);
	kijk(!s.meters().te_voet && wiel("Losgooien") && s.meters().vast == 0, "instappen en losgooien");

	// de RIB
	kijk(wiel("Naar de RIB") && s.meters().motor_soort == "rib", "de RIB oproepen");
	kijk(wiel("Motor uittrimmen") && s.meters().motortrim > 0.99 && wiel("Motor half") && std::fabs(s.meters().motortrim - 0.4) < 0.01, "de motor trimmen");
	const double kaartje = wil(KAARTJE);
	const bool om = wiel("Kaartje") && wil(KAARTJE) != kaartje;
	zet_voorkeur(KAARTJE, kaartje);
	kijk(om, "het kaartje met het wiel");
	kijk(wiel("RIB opruimen") && s.meters().motorboot.empty(), "en weer in de vlet");

	// elk vak heeft een plaatje, en de namen passen bij de controller
	std::string leeg;
	Meters m = s.meters();
	for (const char* soort : {"", "rib", "baldur", "thor"}) {
		m.motor_soort = m.motorboot = soort;
		for (int stand = 0; stand < 2; stand++) {
			m.grootzeil_op = m.fok_op = m.heeft_stormfok = m.wrikt = stand > 0;
			m.zwaard = m.rif = m.vast = stand;
			m.op_schip = m.sluis_knop = stand > 0;
			m.sleper = stand ? "Thor" : "";
			for (const WielBlad& b : wiel_bladen(m, "volgen")) for (const WielKnop& k : b.knoppen) if (!heeft_icoon(k.icoon)) leeg += " " + k.icoon;
		}
	}
	kijk(leeg.empty(), "elk vak heeft een plaatje" + leeg);
	zet_pad_soort("DualSense Wireless Controller");
	const bool ps = pad_tekst("RT  RB") == "R2  R1" && pad_naam(PAD_X) == "Vierkant";
	zet_pad_soort("Nintendo Switch Pro Controller");
	const bool nintendo = pad_naam(PAD_A) == "B" && pad_tekst("stick") == "stick";
	zet_pad_soort("XInputController");
	kijk(ps && nintendo && pad_naam(PAD_X) == "X", "namen voor PlayStation, Nintendo en Xbox");
	{
		// klussen in de loods: andere knoppen, en de camera en de boot merken er niets van
		Pad pad;
		KlusStand scherm;
		Meters mk;
		mk.te_voet = true;
		mk.klus = &scherm;
		PadStand p;
		p.rt = p.rx = 1.0;
		p.knop[PAD_NEER] = p.knop[PAD_B] = true;
		Invoer i;
		PadUit u;
		pad.volg(0.1, p, mk, "volgen", i, u);
		kijk(i.klus_werk && i.in_uit && i.klus_volgende == 1 && i.kijk_x > 0.2 && u.kijk_x == 0.0 && !i.lopen.rennen, "klussen met de controller");
	}
	s.zet_windkracht(4.0);
	return mis;
}
