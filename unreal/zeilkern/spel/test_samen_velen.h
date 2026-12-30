// Gereedschap voor test_samen_velen.cpp: tot acht spelers met een server ertussen, allemaal op een klok. Wie "stil" staat rekent niet en
// praat niet, net als een spel dat vastloopt. Met net kan de wifi van een speler wegvallen.
#pragma once
#include <cmath>
#include <cstdio>
#include <memory>

#include "../boten/vloot.h"
#include "../net/huis.h"
#include "../net/slecht_net.h"
#include "lees_los.h"
#include "vlet_spel.h"

namespace velen {

using namespace vletspel;

struct Speler {
	std::string naam;
	std::unique_ptr<VletSpel> s;
	Invoer in;
	bool stil = false;
	std::unique_ptr<net::SlechtNet> net;      // leeg: rechtstreeks
};

struct Proef {
	std::string map;
	int poort = 0, mis = 0;
	double nu = 1000.0;
	net::Huis huis;
	std::vector<Speler> p;

	void kijk(bool goed, const std::string& wat) {
		if (!goed) mis++;
		std::printf("%s samen met velen: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
	}
	bool open(int op, bool race, double bft = 3.0) {
		poort = op;
		net::Instellingen i;
		i.naam = "Proefspel";
		i.spelversie = net::SPELVERSIE;
		i.poort = op;
		i.race = race;
		i.wind = {bft, 225.0};
		i.keus.zelf_start = false;
		i.keus.aftellen = 20;
		return huis.begin(i, true, nu);
	}
	/// Laadt het spel voor een speler erbij; meedoen gaat apart.
	VletSpel& erbij(const std::string& naam, int gebied = 0) {
		p.push_back({naam, std::make_unique<VletSpel>(), {}, false, nullptr});
		VletSpel& s = *p.back().s;
		const std::string fout = s.laad([&](const char* n) { return lees_los(map, n); }, gebied);
		if (!fout.empty()) kijk(false, fout);
		s.samen_klok([this] { return nu; });
		s.zet_samen_keuze("0 4 5 0 1 0 60 " + naam);
		return s;
	}
	/// via: een eigen poort voor zijn wifi; kwijt (deel) en traag (s, enkele reis) maken die slecht.
	void doe_mee(Speler& q, int via = 0, double kwijt = 0.0, double traag = 0.0) {
		if (via > 0) q.net = std::make_unique<net::SlechtNet>(poort, via, kwijt, traag);
		q.s->samen_verder("127.0.0.1," + std::to_string(via > 0 ? via : poort) + ",");
	}
	/// Laat de tijd lopen tot klaar() of zoveel seconden. Wat een tik is, telt alleen het eerste beeld.
	template <class F> bool tot(double tijd, F&& klaar) {
		for (int i = 0; i < tijd * 60; i++) {
			nu += 1.0 / 60.0;
			for (Speler& q : p) if (q.net) q.net->stap(nu);
			huis.verder(nu);
			for (Speler& q : p) if (q.net) q.net->stap(nu);
			for (Speler& q : p) {
				if (q.stil) continue;
				q.s->verder(1.0 / 60.0, q.in);
				q.in.in_uit = q.in.sluis = q.in.vastmaken = q.in.hijs_groot = q.in.hijs_fok = q.in.roep_motorboot = q.in.stuurhut = q.in.gebruiken = q.in.slepen = false;
				q.in.sleep = q.in.anker = 0;
			}
			if (klaar()) return true;
		}
		return false;
	}
	void loop(double tijd) { tot(tijd, [] { return false; }); }
	const AndereBoot* boot(int bij, const std::string& van) const {
		for (const AndereBoot& b : p[static_cast<size_t>(bij)].s->anderen()) if (b.naam == van) return &b;
		return nullptr;
	}
	const AndereLoper* loper(int bij, const std::string& van) const {
		for (const AndereLoper& l : p[static_cast<size_t>(bij)].s->andere_lopers()) if (l.naam == van) return &l;
		return nullptr;
	}
};

inline double ver(const Punt& p, const Punt& q) { return std::hypot(p.x - q.x, p.z - q.z); }

/// Een plek op de kaart in de assen van een boot: naar voren, omhoog en naar stuurboord.
inline Punt in_boot(const Houding& h, const Punt& p) {
	const Punt d{p.x - h.plek.x, p.y - h.plek.y, p.z - h.plek.z};
	const auto langs = [&](const Punt& as) { return d.x * as.x + d.y * as.y + d.z * as.z; };
	return {langs(h.x), langs(h.y), langs(h.z)};
}

inline Proef w;
inline const char* const NAMEN[] = {"Anna", "Bram", "Casper", "Daan", "Eva", "Finn", "Guus", "Hanna"};
enum { ANNA, BRAM, CASPER, DAAN, EVA, FINN, GUUS, HANNA };
constexpr int ALLEN = 8;
constexpr int BALDUR = 1, THOR = 2, AVONTUUR = 3;
inline VletSpel& s(int i) { return *w.p[static_cast<size_t>(i)].s; }
inline Invoer& in(int i) { return w.p[static_cast<size_t>(i)].in; }
/// Losgooien: de knop een dikke tel ingedrukt houden.
inline void houd(int wie, double na = 1.0) {
	in(wie).vastmaken = in(wie).vast_houd = true;
	w.loop(1.3);
	in(wie).vast_houd = false;
	w.loop(na);
}
inline std::string getal(double g) { char b[32]; std::snprintf(b, sizeof(b), "%.2f", g); return b; }

}  // namespace velen
