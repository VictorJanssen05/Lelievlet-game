// Jos van Aeolus (buurman.h): hij loopt zijn ronde als je ver weg bent, rent naar je toe als je tussen zijn boten vaart of op zijn steiger loopt, valt nooit in het water en gaat daarna verder met zijn ronde.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <set>

#include "../bron/gd.h"
#include "../helling/terrein.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_buurman(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s Jos, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	helling::Terrein t;      // zoals in motorboot_beeld.json
	t.nul[0] = -566.6, t.nul[1] = -68.4;
	t.langs[0] = -0.4132046, t.langs[1] = 0.9106383, t.uit[0] = 0.9106383, t.uit[1] = 0.4132046;
	struct { Punt p, wil; double koers = 0.0; bool er = false; } was;
	const auto begin = [&](double a, double d, double da, double dd) {
		was.er = false;
		double x = 0.0, z = 0.0;
		t.naar_kaart({a, d}, x, z);
		s.zet_start(x, z, zeil::rad_to_deg(t.koers(da, dd)));
		Invoer strijk;
		strijk.hijs_groot = strijk.hijs_fok = true;
		s.verder(1.0 / 60.0, strijk);
	};
	const auto jos = [&]() -> const AndereLoper* {
		for (const AndereLoper& l : s.klussers()) if (l.vast == "stootwil") return &l;
		return nullptr;
	};
	double stap = 0.0, draai = 0.0, wilstap = 0.0, laagst = 9.0, hoogst = 0.0, hard = 0.0, traag = 0.0;
	std::set<std::string> zinnen;
	std::string zei;
	double tijd = 0.0, begon = -99.0, kortst = 99.0;      // s tussen het begin van twee zinnen
	const auto tik = [&](const Invoer& in) {
		s.verder(1.0 / 60.0, in);
		const AndereLoper* l = jos();
		if (!l) { was.er = false; return; }
		if (was.er) {
			const double v = std::hypot(l->plek.x - was.p.x, l->plek.z - was.p.z);
			stap = std::fmax(stap, std::fmax(v, std::fabs(l->plek.y - was.p.y)));
			hard = std::fmax(hard, v * 60.0);
			draai = std::fmax(draai, std::fabs(std::remainder(l->koers - was.koers, zeil::GD_TAU)));
			wilstap = std::fmax(wilstap, std::hypot(l->hand.plek.x - was.wil.x, l->hand.plek.y - was.wil.y, l->hand.plek.z - was.wil.z));
		}
		was = {l->plek, l->hand.plek, l->koers, true};
		laagst = std::fmin(laagst, l->plek.y);
		hoogst = std::fmax(hoogst, l->plek.y);
		tijd += 1.0 / 60.0;
		if (!l->naam.empty()) zinnen.insert(l->naam);
		if (!l->naam.empty() && l->naam != zei) {
			kortst = std::fmin(kortst, tijd - begon);
			begon = tijd;
		}
		zei = l->naam;
	};
	const auto plek = [&] { const AndereLoper* l = jos(); return l ? t.naar_terrein(l->plek.x, l->plek.z) : helling::Plek{-999.0, 0.0}; };
	const auto jij = [&] { const Punt p = s.te_voet() ? Punt{s.loper().x, s.loper().y, s.loper().z} : s.boot().plek; return t.naar_terrein(p.x, p.z); };
	Invoer niets, eruit;
	eruit.in_uit = true;
	s.zet_windkracht(1.0);

	begin(2.0, 45.0, 0.0, 1.0);
	double d0 = 99.0, d1 = -99.0, opzij = 0.0;
	for (int i = 0; i < 60 * 100; i++) {      // hij loopt zijn ronde
		if (i % 600 == 0) begin(2.0, 45.0, 0.0, 1.0);
		tik(niets);
		d0 = std::fmin(d0, plek().d);
		d1 = std::fmax(d1, plek().d);
		opzij = std::fmax(opzij, std::fabs(plek().a - 36.1));
	}
	meld(d0 < 10.0 && d1 > 45.0 && opzij < 0.6, "vaar je bij Maasgroep 18, dan loopt hij heen en weer over zijn steiger (d van, tot)", d0, d1);
	meld(hard < 1.5 && zinnen.empty(), "en hij rent dan niet en zegt niets (m/s)", hard);
	begin(23.3, 3.1, -1.0, 0.0);
	for (int i = 0; i < 60 * 4; i++) tik(niets);
	meld(hard < 1.5, "ook niet als je op de ligplaats van de Baldur ligt (m/s)", hard);

	// je vaart recht op zijn haven af: hij moet er eerder zijn dan jij
	begin(2.0, 40.0, 1.0, 0.0);
	double er_t = -1.0, haven_t = -1.0;
	for (int i = 0; i < 60 * 40 && haven_t < 0.0; i++) {
		tik(niets);
		if (er_t < 0.0 && hard > 3.0) er_t = i / 60.0;
		if (jij().a > 24.0) haven_t = i / 60.0;
	}
	meld(er_t >= 0.0 && haven_t > er_t + 3.0, "hij begint te rennen voor je in zijn haven bent (s, s)", er_t, haven_t);
	meld(helling::afstand(plek(), jij()) < 13.0, "en staat dan al klaar (m)", helling::afstand(plek(), jij()), plek().d);

	// een boot in elke hoek van zijn haven
	for (const helling::Plek& q : {helling::Plek{36.0, 57.0}, {40.5, 21.0}, {27.0, 48.0}, {57.0, 50.0}, {71.0, 24.0}, {52.0, 12.0}}) {
		begin(q.a, q.d, q.d > 55.0 ? 1.0 : 0.0, q.d > 55.0 ? 0.0 : 1.0);
		double t_er = -1.0, wil_y = 9.0;
		bool wegrent = false;
		for (int i = 0; i < 60 * 25; i++) {
			tik(niets);
			const AndereLoper* l = jos();
			if (!l) break;
			const double v = helling::afstand(plek(), jij());
			if (t_er < 0.0 && v < 14.0) t_er = i / 60.0;
			if (l->lijf->hand()[1] < 0.5) wil_y = std::fmin(wil_y, l->plek.y + l->lijf->hand()[1] - 0.54);
		}
		char wat[160];
		std::snprintf(wat, sizeof wat, "boot op (%.0f, %.0f), nu (%.1f, %.1f), Jos op (%.1f, %.1f): na zoveel s bij je, onderkant stootwil", q.a, q.d, jij().a, jij().d, plek().a, plek().d);
		meld(t_er >= 0.0 && t_er < 22.0, wat, t_er, wil_y);
	}
	meld(zinnen.size() >= 4, "hij roept steeds iets anders (zinnen)", static_cast<double>(zinnen.size()));

	// en weer weg: hij loopt terug
	begin(2.0, 45.0, 0.0, 1.0);
	for (int i = 0; i < 60 * 75; i++) tik(niets);
	was.er = false, hard = 0.0;
	for (int i = 0; i < 60 * 20; i++) tik(niets);
	meld(hard > 0.5 && hard < 1.5 && std::fabs(plek().a - 36.1) < 0.6, "daarna loopt hij zijn ronde weer (m/s, a)", hard, plek().a);

	// te voet op zijn steiger
	begin(38.9, 21.0, 0.0, 1.0);
	for (int i = 0; i < 30; i++) tik(niets);
	tik(eruit);
	double dichtst = 99.0, hand = 0.0;
	for (int i = 0; i < 60 * 15; i++) {
		tik(niets);
		const AndereLoper* l = jos();
		if (!l) break;
		dichtst = std::fmin(dichtst, helling::afstand(plek(), jij()));
		hand = std::fmax(hand, l->lijf->hand()[1]);
	}
	meld(s.te_voet() && dichtst > 0.8 && dichtst < 2.6, "te voet: hij komt voor je staan (m)", dichtst, helling::afstand(plek(), jij()));
	meld(hand > 1.35 && hand < 1.7, "en zwaait met zijn stootwil (hoogte van zijn hand)", hand);
	Invoer ren;      // jij rent langs hem heen naar het eind van de steiger
	ren.lopen.vooruit = 1.0;
	ren.lopen.rennen = true;
	double xe = 0.0, ze = 0.0;
	bool hoofd = false;      // eerst van de vingersteiger af
	for (int i = 0; i < 60 * 14; i++) {
		hoofd = hoofd || jij().a < 37.0;
		const helling::Plek heen = hoofd ? helling::Plek{36.7, 45.0} : helling::Plek{36.4, 20.0};
		if (helling::afstand(jij(), heen) < 1.0) { tik(niets); continue; }
		t.naar_kaart(heen, xe, ze);
		ren.lopen.kijk = std::atan2(ze - s.loper().z, -(xe - s.loper().x));
		tik(ren);
	}
	meld(helling::afstand(plek(), jij()) < 3.0 && jij().d > 40.0, "ren je door, dan rent hij mee (m, d)", helling::afstand(plek(), jij()), jij().d);

	meld(zinnen.size() <= 17, "alleen zinnen van de eerste versie (zinnen, kortste tijd ertussen)", static_cast<double>(zinnen.size()), kortst);
	meld(laagst > 0.0 && hoogst < 0.8, "hij blijft op de steiger en de kade (laagst, hoogst, m)", laagst, hoogst);
	meld(stap < 0.12 && draai < 0.12 && wilstap < 0.35, "hij springt en tolt niet (m, rad per beeld)", stap, draai);
	meld(hard > 5.5 && hard < 6.4, "hij rent echt (m/s, grootste stap van zijn stootwil)", hard, wilstap);
	for (const std::string& z : zinnen) std::printf("       %s\n", z.c_str());
	s.zet_windkracht(4.0);
	return mis;
}
