// Schutten met de vlet: beide sluizen, heen en terug, vast aan de kade terwijl het water stijgt en zakt; en wat je daarvan ziet en hoort.
#include <cmath>
#include <cstdio>

#include "voorkeuren.h"
#include "../route/sluizen.h"
#include "lees_los.h"
#include "schroefwater.h"
#include "meterbeeld.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_sluis(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s sluis, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); });
	if (!fout.empty()) {
		std::printf("[FOUT] sluis, laden: %s\n", fout.c_str());
		return 1;
	}
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(spel, "route.json"))["sluizen"]);
	double lekt = 0.0, hoort = 0.0, kraakt = 0.0;
	double kort = 99.0, lang = 0.0, stang_scheef = 0.0, in_kort = 99.0, in_lang = 0.0;      // de duwstangen, de eerste drie van de Bergsluis, terwijl de deuren draaien
	bool cilinder_goed = true;
	const auto stangen = [&] {
		const route::Sluis& sl = kaart.lijst[1];
		for (int i = 2; i < 4; i++) for (int k = 0; k < 2; k++) {
			const SluisKant& d = s.sluisdeuren()[static_cast<size_t>(i)];
			const double zij = k == 0 ? -1.0 : 1.0;
			const zeil::Vector2 eind = i == 2 ? sl.a : sl.b, kast = eind + sl.r * 1.05 + sl.q * (zij * 3.75), as = (sl.r * 1.40 + sl.q * (zij * 1.75)).normalized();
			const zeil::Vector2 stang(std::cos(d.stang_draai[k]), -std::sin(d.stang_draai[k]));
			const double ver = kast.distance_to(zeil::Vector2(d.stang[k].x, d.stang[k].z));
			kort = std::fmin(kort, ver);
			lang = std::fmax(lang, ver);
			stang_scheef = std::fmax(stang_scheef, std::acos(std::fmin(1.0, zeil::getal(stang.dot(as)))));
			const SluisKant& c = s.sluisdeuren()[static_cast<size_t>(i - 2)];      // het Kralingseverlaat: de stang komt voor uit de cilinder en stoot achter niet door
			const double uit = std::hypot(c.cilinder[k].x - c.stang[k].x, c.cilinder[k].z - c.stang[k].z);
			in_kort = std::fmin(in_kort, uit);
			in_lang = std::fmax(in_lang, uit);
			cilinder_goed = cilinder_goed && c.cilinders && !d.cilinders;
		}
	};
	double hand_op = -9.0, hand_schok = 0.0;      // m dat de hand van de sluiswachter boven zijn hoofd komt, en de grootste stap van die hand in een beeld
	std::array<double, 3> hand_was{};
	const Lijf* zwaaier = nullptr;
	const auto zwaai = [&] {
		const Lijf* l = !s.klussers().empty() ? s.klussers()[0].lijf : nullptr;
		if (l) {
			const std::array<double, 3> h = l->palm_in(l->stand_nu(), 1);
			hand_op = std::fmax(hand_op, h[1] - l->hoofd_in(l->stand_nu())[1]);
			if (l == zwaaier) hand_schok = std::fmax(hand_schok, std::hypot(h[0] - hand_was[0], h[1] - hand_was[1], h[2] - hand_was[2]));
			hand_was = h;
		}
		zwaaier = l;
	};
	const auto tik = [&](const Invoer& in) {
		stangen();
		s.verder(1.0 / 60.0, in);
		zwaai();
		const Punt p = s.boot().plek;
		s.effecten({p.x, p.y + 4.0, p.z});
		hoort = std::fmax(hoort, s.meters().sluis_water);
		kraakt = std::fmax(kraakt, s.meters().sluis_deur);
	};
	const Invoer niets;
	Invoer strijk, knop, vast;
	strijk.hijs_groot = strijk.hijs_fok = true;
	knop.sluis = true;
	vast.vastmaken = true;
	for (const double bft : {3.0, 6.0}) {
		s.zet_windkracht(bft);
		for (int nr = 0; nr < 2; nr++) {
			const route::Sluis& sl = kaart.lijst[nr];
			const std::string naam = sl.naam + (bft < 4.0 ? " bij 3 Bft" : " bij 6 Bft");
			// tegen de kade, met de neus naar de dichte deur
			const zeil::Vector2 dicht = nr == 0 ? sl.r * -1.0 : sl.r, p = (sl.a + sl.b) * 0.5 - dicht * 6.0 + sl.q * (sl.half - 1.15);
			s.zet_start(p.x, p.y, std::atan2(dicht.x, -zeil::getal(dicht.y)) * 180.0 / 3.14159265);
			tik(strijk);
			for (int i = 0; i < 60 * 20 && (s.meters().kan_vast != 1); i++) tik(niets);
			tik(vast);
			meld(s.meters().vast == 1, naam + ", ligt vast", s.meters().vast, s.meters().vaart_kn);
			for (int i = 0; i < 60 * 12; i++) tik(niets);
			const zeil::Vector2 ligt(s.boot().plek.x, s.boot().plek.z), neus(s.boot().x.x, s.boot().x.z);
			const double opzij = sl.half - std::fabs(zeil::getal((ligt - sl.a).dot(sl.q))), draai = std::asin(std::fmin(1.0, std::fabs(zeil::getal(neus.dot(sl.q)))));
			meld(opzij < 1.5 && draai < 0.12, naam + ", ligt netjes langs de kade (m van de muur tot het midden, rad scheef)", opzij, draai);
			int om = 0;
			for (const auto& q : s.lijnen()) om += q.zichtbaar ? 1 : 0;
			meld(om >= 4, naam + ", lijnen over de rand om een bolder", om, 0.0);
			for (int keer = 0; keer < 2; keer++) {      // omhoog en weer omlaag, of andersom
				const Punt van = s.boot().plek;
				double peil[4], weg = 0.0, helling = 0.0, scheef = 0.0;
				s.peilen(peil);
				const double was = peil[2 + nr];
				tik(knop);
				for (int i = 0; i < 60 * 44; i++) {
					tik(niets);
					const Punt nu = s.boot().plek;
					s.peilen(peil);
					weg = std::fmax(weg, std::hypot(nu.x - van.x, nu.z - van.z));
					helling = std::fmax(helling, std::fabs(s.meters().helling));
					scheef = std::fmax(scheef, std::fabs((nu.y - van.y) - (peil[2 + nr] - was)));
					if (i == 60 * 14) {
						Schroefwater& w = s.schroefwater();
						w.begin(nu.x, nu.z);
						for (int k = 0; k < Schroefwater::BANEN; k++) w.baan(k);
						double wit = 0.0;
						for (size_t k = 0; k < w.kaart().size(); k += 4) wit += w.kaart()[k] > 60 ? Schroefwater::TEXEL * Schroefwater::TEXEL : 0.0;
						const double spat = static_cast<double>(s.effect().spatten.size());
						meld(spat > 15.0 && spat < 200.0, naam + ", het water spat op achter de schuiven (druppels)", spat, 0.0);
						meld(wit > 1.0 && wit < 150.0, naam + ", wit water achter de schuiven (m2, vaart van de boot)", wit, s.meters().vaart_kn);
					}
					lekt = std::fmax(lekt, static_cast<double>(s.effect().spatten.size()));
				}
				const double op = s.boot().plek.y - van.y, hoort_op = peil[2 + nr] - was;
				meld(std::fabs(op - hoort_op) < 0.12 && std::fabs(hoort_op) > 0.5, naam + ", boot en water (m)", op, hoort_op);
				meld(s.meters().vast == 1 && weg < 2.0, naam + ", blijft aan zijn lijnen (m verschoven, m naast het water)", weg, scheef);
				meld(helling < 25.0 && scheef < 0.35 && !s.meters().vol, naam + ", hangt niet aan zijn lijnen (graden helling, m)", helling, scheef);
				meld(s.sluisdeuren()[nr * 2].groen != s.sluisdeuren()[nr * 2 + 1].groen, naam + ", een kant open", s.sluisdeuren()[nr * 2].groen, s.sluisdeuren()[nr * 2 + 1].groen);
			}
			const zeil::Vector2 deur = kaart.lijst[nr].a + sl.r * (s.sluisdeuren()[nr * 2].groen ? 0.0 : sl.lang);
			for (int i = 0; i < 60 * 4; i++) tik(niets);
			const bool er = !s.klussers().empty();
			const double ver = er ? std::hypot(s.klussers()[0].plek.x - deur.x, s.klussers()[0].plek.z - deur.y) : 99.0;
			meld(er && ver < sl.half + 2.5, naam + ", de sluiswachter staat bij de open deuren (m)", ver, er);
			// hooguit twee meldingen, en die staan links
			MeterVraag vraag;
			vraag.bericht = "Windkracht 3";
			zet_voorkeur(MELDINGEN, 1.0);
			int pillen = 0;
			double rechts = 0.0;
			for (const MeterDing& d : meterbeeld(s.meters(), vraag)) if (d.soort == MeterDing::VAK && d.punten[1] > 180.0f && d.punten[1] < 600.0f) {
				pillen++;
				rechts = std::fmax(rechts, d.punten[0] + d.punten[2]);
			}
			meld(pillen > 0 && pillen <= 2 && rechts < 960.0, naam + ", meldingen naast het zeil (aantal, tot waar)", pillen, rechts);
			const std::vector<SluisMast> masten = s.sluismasten();
			double laagst = 99.0;
			for (const SluisMast& q : masten) laagst = std::fmin(laagst, q.lamp.y);
			meld(masten.size() == (nr == 0 ? 3u : 4u) && laagst > 7.0, naam + ", lichtmasten (aantal, m hoog)", static_cast<double>(masten.size()), laagst);
			double hoogte = 0.0, naast = 99.0;
			const std::vector<SluisRaam> ramen = s.sluisramen();
			for (const SluisRaam& q : ramen) {
				hoogte = std::fmax(hoogte, q.hoek[2].y);
				naast = std::fmin(naast, zeil::getal((zeil::Vector2(q.hoek[0].x, q.hoek[0].z) - sl.a).dot(sl.q)) - sl.half);
			}
			if (nr == 0) meld(ramen.size() == 9 && hoogte < 7.2 && naast > 1.5, naam + ", verlichte ramen (m hoog, m vanaf de kolk)", hoogte, naast);
			else meld(ramen.empty(), naam + ", geen huis, geen ramen", static_cast<double>(ramen.size()), 0.0);
			tik(vast);
			meld(s.meters().vast == 0, naam + ", weer los", s.meters().vast, 0.0);
		}
	}
	meld(hand_op > 0.1 && hand_op < 0.4 && hand_schok < 0.12, "de sluiswachter zwaait (m hand boven zijn hoofd, grootste stap)", hand_op, hand_schok);
	// hij blijft in de kast van 0,6 m breed en 2,24 m lang, en komt er aan de achterkant niet uit
	meld(kort > 0.5 && lang > kort + 0.4 && lang < 1.65 && 1.75 - kort < 2.2 && stang_scheef < 0.28, "Bergsluis, de duwstang schuift in de witte kast (m van kast tot blad: kortst, langst; rad scheef " + std::to_string(stang_scheef) + ")", kort, lang);
	meld(cilinder_goed && in_kort > 1.98 && in_lang > in_kort + 0.8 && in_lang < 1.98 + 1.65, "Kralingseverlaat, de duwstang schuift in de witte cilinder van 2 m (m van achterste punt tot blad: kortst, langst)", in_kort, in_lang);
	const auto rand = [](double x, double breed) {      // links en rechts van wat de sluiswachter zegt, op het scherm
		for (const MeterDing& d : naambordje("Hoi! Wil je schutten?", kleur::WIT, x, 500.0, breed)) if (d.soort == MeterDing::VAK) return std::pair<double, double>(d.punten[0], d.punten[0] + d.punten[2]);
		return std::pair<double, double>(-999.0, 9999.0);
	};
	meld(rand(3.0, 1920.0).first >= 0.0 && rand(1900.0, 1920.0).second <= 1920.0 && rand(1900.0, 0.0).second > 1920.0, "wat de sluiswachter zegt valt aan de rand niet buiten beeld (px)", rand(3.0, 1920.0).first, rand(1900.0, 1920.0).second);
	// de wachtplaatsen: l en d (m) in de assen van de sluis, op het water naast de steiger, met de boeg naar de deuren
	s.zet_windkracht(3.0);
	struct { int nr; double l, d, op, schuin, peil; } wacht[] = {{0, -20.0, 2.9, 1.0, 0.107, 1.35}, {1, -62.0, -16.95, 1.0, 0.235, 1.35}, {1, 158.0, 12.8, -1.0, 0.0, 1.95}};      // schuin: zo ligt de steiger ten opzichte van de kolk
	for (const auto& w : wacht) {
		const route::Sluis& sl = kaart.lijst[static_cast<size_t>(w.nr)];
		const zeil::Vector2 p = sl.a + sl.r * w.l + sl.q * w.d, naar = sl.r * w.op + sl.q * w.schuin;
		s.zet_start(p.x, p.y, std::atan2(naar.x, -zeil::getal(naar.y)) * 180.0 / 3.14159265);
		tik(strijk);
		for (int i = 0; i < 60 * 40 && s.meters().kan_vast != 1; i++) tik(niets);
		tik(vast);
		const bool lag = s.meters().vast == 1;
		const Punt van = s.boot().plek;
		for (int i = 0; i < 60 * 20; i++) tik(niets);
		const Punt nu = s.boot().plek;
		const double weg = std::hypot(nu.x - van.x, nu.z - van.z);
		meld(lag && s.meters().vast == 1 && weg < 2.0 && !s.meters().vol && std::fabs(nu.y - w.peil) < 0.5, sl.naam + ", wachten aan de steiger (m verschoven, m hoog)", weg, nu.y);
		if (w.nr == 1) {
			meld(!s.meters().kan_uit, sl.naam + ", van een balk in het water kun je niet van boord", s.meters().kan_uit, 0.0);
			tik(knop);
			meld(s.meters().bericht.find("Ga eerst naar") == std::string::npos, sl.naam + ", de knop doet het vanaf de wachtplaats", 0.0, 0.0);
			for (int i = 0; i < 60 * 45; i++) tik(niets);
			tik(vast);
			// in de kolk: van de kade over het gras en terug, en over de grens van de kaart kom je niet
			const double kant = w.l < 0.0 ? 1.0 : -1.0;
			const zeil::Vector2 k = (sl.a + sl.b) * 0.5 - sl.r * (kant * 20.0) - sl.q * (sl.half - 1.15);
			s.zet_start(k.x, k.y, std::atan2(sl.r.x * kant, -zeil::getal(sl.r.y * kant)) * 180.0 / 3.14159265);
			tik(strijk);
			for (int i = 0; i < 60 * 40 && s.meters().kan_vast != 1; i++) tik(niets);
			tik(vast);
			for (int i = 0; i < 60 * 8; i++) tik(niets);
			Invoer eruit;
			eruit.in_uit = true;
			tik(eruit);
			const double op = s.loper().y;
			int gras = -1, steen = -1;
			const auto naar_plek = [&](double l, double d, int& soort) {
				const zeil::Vector2 doel = sl.a + sl.r * l + sl.q * d;
				for (int i = 0; i < 60 * 25; i++) {
					const zeil::Vector2 v = doel - zeil::Vector2(s.loper().x, s.loper().z);
					if (v.length() < 0.3) return true;
					Invoer in;
					in.lopen.vooruit = std::fmin(1.0, 0.3 + zeil::getal(v.length()));
					in.lopen.kijk = std::atan2(v.y, -zeil::getal(v.x));
					tik(in);
					if (s.meters().stap > 0.0) soort = s.meters().stap_op;
				}
				return false;
			};
			const double wal = w.l < 0.0 ? 20.0 : sl.lang - 2.0;
			const bool weg1 = naar_plek(wal, -14.0, gras), weg2 = naar_plek(wal, -sl.half - 0.9, steen);
			meld(op > 2.5 && weg1 && weg2 && gras == 2 && steen == 1 && s.loper().y > 2.5, sl.naam + ", van de kade over het gras en terug (m hoog, waarop)", s.loper().y, gras * 10 + steen);
			int niks = 0;
			const bool ver = naar_plek(wal, -40.0, niks);
			meld(!ver, sl.naam + ", bij het hek houdt het lopen op (m opzij)", (zeil::Vector2(s.loper().x, s.loper().z) - sl.a).dot(sl.q), 0.0);
			s.zet_start(p.x, p.y, 0.0);
			continue;
		}
		tik(vast);
	}
	meld(lekt > 10.0 && lekt <= 1300.0, "druppels uit de deuren", lekt, 1300.0);
	meld(hoort > 0.5 && kraakt > 0.2, "je hoort het water en de deuren", hoort, kraakt);
	// midden op de plas is het stil
	s.zet_windkracht(3.0);
	s.zet_start(-283.0, -351.0, 73.0);
	hoort = kraakt = 0.0;
	for (int i = 0; i < 30; i++) tik(niets);
	meld(hoort == 0.0 && kraakt == 0.0 && s.meters().sluis.empty(), "op de plas hoor je niets", hoort, kraakt);
	// los in de kolk: het water duwt hem weg, maar hij blijft binnen en loopt niet vol
	const route::Sluis& sl = kaart.lijst[0];
	const zeil::Vector2 m = (sl.a + sl.b) * 0.5;
	s.zet_start(m.x, m.y, std::atan2(-sl.r.x, zeil::getal(sl.r.y)) * 180.0 / 3.14159265);
	tik(strijk);
	for (int i = 0; i < 240; i++) tik(niets);
	const Punt van = s.boot().plek;
	double weg = 0.0;
	bool gewaarschuwd = false;
	tik(knop);
	for (int i = 0; i < 60 * 34; i++) {
		tik(niets);
		weg = std::fmax(weg, std::hypot(s.boot().plek.x - van.x, s.boot().plek.z - van.z));
		gewaarschuwd = gewaarschuwd || s.meters().sluis.find("Maak je boot vast") != std::string::npos;
	}
	const double langs = zeil::Vector2(s.boot().plek.x - sl.a.x, s.boot().plek.z - sl.a.y).dot(sl.r);
	meld(langs > 1.0 && langs < sl.lang - 1.0 && !s.meters().vol && gewaarschuwd, "los drijft hij rond in de kolk (m verschoven, m van deur a)", weg, langs);
	// aan wal: over de dichte deuren naar de overkant, en de leuning houdt je droog
	const zeil::Vector2 voor = sl.r * -1.0, ligplek = m - voor * 6.0 + sl.q * (sl.half - 1.15);
	s.zet_start(ligplek.x, ligplek.y, std::atan2(voor.x, -zeil::getal(voor.y)) * 180.0 / 3.14159265);
	tik(strijk);
	for (int i = 0; i < 60 * 20 && s.meters().kan_vast != 1; i++) tik(niets);
	tik(vast);
	for (int i = 0; i < 60 * 60 && s.meters().sluis_knop == false; i++) tik(niets);
	Invoer uit;
	uit.in_uit = true;
	tik(uit);
	meld(s.te_voet(), "uitstappen op de kade (m hoog)", s.loper().y, s.te_voet());
	const int kant = s.sluisdeuren()[0].groen ? 1 : 0;
	const zeil::Vector2 deur = kant == 0 ? sl.a : sl.b, binnen = sl.r * (kant == 0 ? 1.0 : -1.0);
	bool nat = false;
	const auto loop = [&](const zeil::Vector2& doel, int beelden) {
		for (int i = 0; i < beelden; i++) {
			const zeil::Vector2 d = doel - zeil::Vector2(s.loper().x, s.loper().z);
			if (d.length() < 0.15) return;
			Invoer in;
			in.lopen.vooruit = std::fmin(1.0, 0.3 + zeil::getal(d.length()));
			in.lopen.kijk = std::atan2(d.y, -zeil::getal(d.x));
			tik(in);
			nat = nat || s.loper().y < 1.9;
		}
	};
	route::Sluizen::Blad blad[2];
	kaart.bladen(0, kant, 0.0, blad);
	loop(deur + binnen * 3.0 + sl.q * (sl.half + 0.9), 60 * 30);
	loop(blad[1].scharnier + sl.q * 0.6, 60 * 10);
	loop(blad[1].eind, 60 * 6);
	const double midden = (zeil::Vector2(s.loper().x, s.loper().z) - deur).dot(sl.q);
	loop(blad[1].eind + sl.r * 3.0, 60 * 2);
	loop(blad[1].eind - sl.r * 3.0, 60 * 2);
	meld(!nat && std::fabs(midden) < 0.3 && s.loper().y > 2.2, "de leuning houdt je op de deur (m van het midden, m hoog)", midden, s.loper().y);
	tik(knop);
	meld(s.meters().bericht.find("Loop eerst") != std::string::npos, "de sluis werkt niet als je op de deur staat", 0.0, 0.0);
	loop(blad[0].eind, 60 * 4);
	loop(blad[0].scharnier - sl.q * 0.8, 60 * 10);
	const double over = (zeil::Vector2(s.loper().x, s.loper().z) - deur).dot(sl.q);
	meld(!nat && over < -sl.half - 0.4, "over de deuren naar de overkant (m van het midden, m hoog)", over, s.loper().y);
	return mis;
}
