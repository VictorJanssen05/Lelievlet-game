// De zeiltips: ze komen als er iets aan de hand is, en blijven weg als je gewoon goed zeilt.
#include <cmath>
#include <cstdio>

#include "melding.h"
#include "pad_namen.h"
#include "toetsen.h"
#include "voorkeuren.h"
#include "zeil_tips.h"

using namespace vletspel;

int test_tips(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s tips, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	// elke tip apart: hij komt niet bij een korte beweging, wel als het zo blijft, en gaat weer weg
	const auto proef = [&](const std::string& naam, ZeilTip wil, const zeil::BoatPhysics& boot) {
		ZeilTips t;
		const zeil::BoatPhysics recht;
		for (int i = 0; i < 15; i++) t.stap(boot, true, 1.0, 1.0 / 60.0);
		const bool rustig = t.nu() == ZeilTip::GEEN;
		for (int i = 0; i < 600; i++) t.stap(boot, true, 1.0, 1.0 / 60.0);
		const bool er = t.nu() == wil;
		for (int i = 0; i < 600; i++) t.stap(recht, true, 1.0, 1.0 / 60.0);
		meld(rustig && er && t.nu() == ZeilTip::GEEN, naam, rustig, er);
	};
	zeil::BoatPhysics b;
	b.phi = -0.6;
	proef("veel helling", ZeilTip::HELLING, b);
	b.boom_in_water = true;
	proef("de giek in het water gaat voor", ZeilTip::GIEK, b);
	b = zeil::BoatPhysics();
	b.pitch = -0.05;
	proef("de boeg te diep", ZeilTip::BOEG_DIEP, b);
	b.pitch = 0.05;
	proef("de spiegel te diep", ZeilTip::SPIEGEL_DIEP, b);
	b = zeil::BoatPhysics();
	b.board_load = 1.4;
	b.u = 0.6;
	proef("opzij wegdrijven", ZeilTip::DRIJFT_AF, b);
	ZeilTips w;
	w.stap(b, true, 1.2, 1.0 / 60.0);
	const bool vlaag = w.vlaag();
	w.stap(b, true, 1.1, 1.0 / 60.0);
	const bool nog = w.vlaag();
	w.stap(b, true, 1.0, 1.0 / 60.0);
	meld(vlaag && nog && !w.vlaag(), "een vlaag", vlaag, nog);

	// klem: stil tegen iets aan komt de tip na vijf tellen, in een parkoers niet, en hij gaat weg als je loskomt
	b = zeil::BoatPhysics();
	b.afduw_t = 1.0;
	ZeilTips k, p;
	for (int i = 0; i < 4 * 60; i++) k.stap(b, true, 1.0, 1.0 / 60.0, true);
	const bool nog_niet = k.nu() == ZeilTip::GEEN;
	for (int i = 0; i < 2 * 60; i++) k.stap(b, true, 1.0, 1.0 / 60.0, true), p.stap(b, true, 1.0, 1.0 / 60.0, false);
	const bool klem = k.nu() == ZeilTip::KLEM;
	b.afduw_t = 0.0;
	for (int i = 0; i < 4 * 60; i++) k.stap(b, true, 1.0, 1.0 / 60.0, true);
	meld(nog_niet && klem && p.nu() == ZeilTip::GEEN && k.nu() == ZeilTip::GEEN, "klem tegen een steiger", nog_niet, klem);

	// vrij zeilen: stil in de wind, en een schoot die lang verkeerd staat
	const auto koers_proef = [&](const std::string& naam, ZeilTip wil, double vaart, ZeilKoers kk) {
		ZeilTips t, les, kade;
		zeil::BoatPhysics boot;
		boot.u = vaart;
		kk.er = true;
		for (int i = 0; i < 4 * 60; i++) t.stap(boot, true, 1.0, 1.0 / 60.0, true, kk);
		const bool wacht = t.nu() == ZeilTip::GEEN;
		for (int i = 0; i < 8 * 60; i++) t.stap(boot, true, 1.0, 1.0 / 60.0, true, kk);
		const bool er = t.nu() == wil;
		kk.er = false;
		for (int i = 0; i < 12 * 60; i++) t.stap(boot, true, 1.0, 1.0 / 60.0, false, kk), les.stap(boot, true, 1.0, 1.0 / 60.0, false, kk);
		kk.er = true;
		kk.ruimte = false;
		for (int i = 0; i < 12 * 60; i++) kade.stap(boot, true, 1.0, 1.0 / 60.0, true, kk);
		const bool schoot = wil == ZeilTip::TE_LOS || wil == ZeilTip::TE_STRAK;
		meld(wacht && er && t.nu() == ZeilTip::GEEN && les.nu() == ZeilTip::GEEN && (kade.nu() == ZeilTip::GEEN) == schoot, naam, wacht, er);
	};
	koers_proef("stil in de wind, boeg links ervan", ZeilTip::IN_WIND_LINKS, 0.1, {true, -15.0, 0.2});
	koers_proef("stil in de wind, boeg rechts ervan", ZeilTip::IN_WIND_RECHTS, 0.1, {true, 15.0, 0.2});
	koers_proef("schoot te los", ZeilTip::TE_LOS, 0.6, {true, -60.0, 0.9});
	koers_proef("schoot te strak", ZeilTip::TE_STRAK, 0.6, {true, 150.0, 0.1});

	// en in het spel zelf: wie doet wat de tip zegt, komt weg
	for (const double bft : {3.0, 5.0}) {
		for (const double naast : {-12.0, 12.0}) {
			s.zet_windkracht(bft);
			s.zet_start(0.0, 0.0, std::fmod(s.meters().wind_uit + naast + 360.0, 360.0));
			Invoer in;
			in.zet = {{Zet::GROOT, 0.3}, {Zet::FOK, 0.3}};
			double tip_na = -1.0, weg_na = -1.0;
			for (int i = 0; i < 90 * 60 && weg_na < 0.0; i++) {
				const ZeilTip t = s.meters().zeiltip;
				if (tip_na < 0.0 && (t == ZeilTip::IN_WIND_LINKS || t == ZeilTip::IN_WIND_RECHTS)) tip_na = i / 60.0;
				const bool in_wind = t == ZeilTip::IN_WIND_LINKS || t == ZeilTip::IN_WIND_RECHTS;
				in.fok_over = in_wind != s.meters().fok_bak;      // bak zolang de tip er staat, en daarna weer terug
				in.roer = t == ZeilTip::IN_WIND_LINKS ? -1.0 : t == ZeilTip::IN_WIND_RECHTS ? 1.0 : 0.0;
				s.verder(1.0 / 60.0, in);
				in.zet.clear();
				if (i > 600 && std::fabs(s.meters().wind_hoek) > 45.0 && s.meters().vaart_kn > 0.9) weg_na = i / 60.0;
			}
			meld(weg_na > 0.0 && weg_na < (tip_na < 0.0 ? 40.0 : tip_na + 35.0), "uit de wind komen bij windkracht " + std::to_string(static_cast<int>(bft)) + " (tip na, weg na)", tip_na, weg_na);
		}
	}

	{      // wrikken tegen harde wind in: na een halve minuut zegt hij dat zeilen sneller gaat; voor de wind, met vaart of bij een sluis niet
		zeil::BoatPhysics boot;
		const auto na = [&](double vaart, double rel, bool wrikt, int tellen) {
			ZeilTips t;
			ZeilKoers kk;
			kk.wrikt = wrikt, kk.rel = rel, boot.u = vaart;
			for (int i = 0; i < tellen * 60; i++) t.stap(boot, true, 1.0, 1.0 / 60.0, true, kk);
			return t.nu() == ZeilTip::WRIKT_TEGEN;
		};
		const bool er = na(0.3, 20.0, true, 30) && na(0.3, -20.0, true, 30);
		meld(er && !na(0.3, 20.0, true, 20) && !na(0.9, 20.0, true, 40) && !na(0.3, 150.0, true, 40) && !na(0.3, 20.0, false, 40), "wrikken tegen de wind in", er, 1.0);
	}

	// midden op de plas met de schoten goed: geen tip
	const double wind = s.meters().windkracht;
	for (const double bft : {3.0, 4.0}) {
		for (const double hoek : {55.0, 90.0, 135.0}) {
			s.zet_start(0.0, 0.0, std::fmod(s.meters().wind_uit + hoek, 360.0));
			s.zet_windkracht(bft);
			const double los = hoek < 60.0 ? 0.08 : hoek < 100.0 ? 0.3 : 0.7;
			Invoer in;
			in.automaat = true;
			in.koers_doel = std::fmod(s.meters().wind_uit + hoek, 360.0);
			in.zet = {{Zet::GROOT, los}, {Zet::FOK, los}};
			int met = 0;
			for (int i = 0; i < 60 * 60; i++) {
				s.verder(1.0 / 60.0, in);
				in.zet.clear();
				if (i > 600 && s.meters().zeiltip != ZeilTip::GEEN) met++;
			}
			meld(met < 150, "gewoon zeilen, " + std::to_string(static_cast<int>(hoek)) + " graden bij windkracht " + std::to_string(static_cast<int>(bft)) + " (tellen met een tip, knopen)", met / 60.0, s.meters().vaart_kn);
		}
	}
	// in beeld: een melding tegelijk, met het knopje erbij, wat er ook allemaal aan de hand is
	lees_instellingen("");
	Meters m;
	m.zwaard = 1.0;
	MeterVraag v;
	const auto leeg = meterbeeld(m, v);
	const auto nu = [&] {
		const Melding w = kies_melding(m, v);
		std::string uit = w.zin;
		for (const Melding::Knopje& k : w.knopjes) uit += "[" + k.knop + "] " + k.wat + " ";
		return uit;
	};
	const auto hoort = [&](const std::string& naam, const std::string& wat) {
		const std::string is = nu();
		meld(is == wat, naam + ": " + is, 0.0, 0.0);
	};
	hoort("niets aan de hand", "");
	m.kan_vast = 1;
	m.fok_bak = m.aan_de_grond = true;
	hoort("bij een steiger", "[9] Aanleggen ");
	v.controller = true;
	zet_pad_soort("DualSense Wireless Controller");
	hoort("bij een steiger met een PlayStation-controller", "[Vierkant] Aanleggen ");
	const auto beeld = meterbeeld(m, v);
	bool woord = false;
	int vakken = 0, lijnen = 0;
	for (size_t i = 0; i < beeld.size(); i++) {
		const MeterDing& d = beeld[i];
		woord = woord || d.tekst == "Vierkant";
		if (d.soort == MeterDing::VAK && d.punten[0] > 500.0f && d.punten[1] < 100.0f && d.punten[0] < 1400.0f) vakken++;
		if (d.soort == MeterDing::LIJN && d.punten.size() == 10 && d.punten[1] < 100.0f) lijnen++;
	}
	meld(!woord && vakken == 2 && lijnen == 1, "het vierkantje is getekend, in een klein vak", vakken, lijnen);
	{      // meet Unreal zijn letters breder dan de tabel, dan groeit het vakje mee
		const auto rand = [&] {
			const auto l = meterbeeld(m, v);
			double vak = 0.0, tekst = 0.0;
			for (const MeterDing& d : l) {
				if (d.soort == MeterDing::VAK && d.punten[3] == 50.0f) vak = d.punten[0] + d.punten[2];
				if (d.tekst == "Aanleggen") tekst = d.punten[0] + tekst_breed(d.tekst, d.maat);
			}
			return vak - tekst;
		};
		const double tabel = rand();
		meet_tekst = [](const std::string& t, double maat) { return static_cast<double>(t.size()) * maat; };
		const double breder = rand();
		meet_tekst = nullptr;
		meld(tabel > 12.0 && std::fabs(tabel - breder) < 0.1, "evenveel ruimte rechts in het vakje, ook bij bredere letters", tabel, breder);
	}
	zet_pad_soort("");
	v.controller = false;
	m.kan_vast = 0;
	m.fok_bak = m.aan_de_grond = false;
	m.vast = 1;
	m.kan_uit = true;
	hoort("vast", "[9] Losgooien [Enter] Uitstappen ");
	m.vast = 0;
	m.kan_uit = false;
	m.zeiltip = ZeilTip::HELLING;
	hoort("te veel helling", "[S] Schoot vieren ");
	m.zeiltip = ZeilTip::IN_WIND_LINKS;
	hoort("stil in de wind", "[F] Fok bak en stuur naar links ");
	m.fok_bak = true;
	hoort("stil in de wind met de fok bak", "Stuur naar links");
	m.fok_bak = false;
	m.zeiltip = ZeilTip::KLEM;
	hoort("klem", "[S] Afduwen ");
	m.wrikt = true;
	hoort("klem bij het wrikken", "[S] Afduwen ");
	m.zeiltip = ZeilTip::WRIKT_TEGEN;
	hoort("wrikken tegen de wind in", "[7] Zeilen hijsen ");
	m.brug = "Mast plat. Wrik onder de brug door";
	hoort("dat bij een lage brug", "[" + toets_naam(WIND_MINDER) + "] Minder wind ");
	m = Meters();
	m.zwaard = 1.0;
	m.grootzeil_op = m.fok_op = false;
	hoort("zeilen neer", "[W] Wrikken [7] Zeilen hijsen ");
	m.roeit = true;
	hoort("roeien", "");
	m.roeit = false;
	m.sluis = "Groen licht. Vaar eruit";
	m.kan_vast = 1;
	hoort("groen licht in de sluis", m.sluis);
	m.sluis = "Maak je boot eerst vast. Dan de sluis laten werken";
	hoort("eerst vastmaken in de sluis", "[9] Vastmaken ");
	m.sluis = "De sluis is dicht. Openen";
	m.sluis_knop = true;
	m.wil_tip = 1;
	hoort("voor een dichte sluis", "[" + toets_naam(SLUIS_TOETS) + "] Sluis openen [" + toets_naam(STOOTWILLEN) + "] Stootwillen buiten ");
	v.bericht = "Windkracht 3";
	m.voorrang = "Jij moet wijken";
	hoort("net veranderd", "Windkracht 3");
	v.les = true;
	m.sluis.clear();
	m.zeiltip = ZeilTip::HELLING;
	hoort("in een les zegt de les het", "");
	m.vol = true;
	hoort("volgelopen", "[R] Volgelopen: opnieuw ");
	v = MeterVraag();
	m = Meters();
	m.motorboot = "RIB";
	m.motor_soort = "rib";
	m.kan_uit = m.gas_hoe = true;
	const auto vaart = [&](const char* soort, double ms) {
		m.motor_soort = soort;
		m.vaart_ms = ms;
		return meterbeeld(m, MeterVraag())[1].tekst;
	};
	meld(vaart("avontuur", 2.5) == "9,0" && vaart("thor", 2.53) == "9,1" && vaart("baldur", 12.0) == "43,2" && vaart("rib", 2.53) == "9", "snelheid met een cijfer achter de komma, in de RIB niet", 0.0, 0.0);
	m.vaart_ms = 0.0;
	hoort("in de RIB", "[W] Gas geven [Enter] Uitstappen ");
	m = Meters();
	m.te_voet = m.kan_in = true;
	m.vast = 1;
	hoort("aan wal", "[Enter] Instappen ");
	m = Meters();
	m.zwaard = 1.0;
	m.kan_vast = 1;
	v.bericht = "Windkracht 3";
	zet_voorkeur(MELDINGEN, 0.0);
	meld(meterbeeld(m, v).size() == leeg.size(), "uitgezet: alleen de meters", 0.0, 0.0);
	lees_instellingen("");
	s.zet_windkracht(wind);
	return mis;
}
