// De speler van test_klus.cpp: loopt, kijkt, pakt spullen en wrijft over de romp zoals iemand met toetsen en een muis dat doet.
#pragma once
#include <cmath>
#include <functional>

#include "../eigen/loods_hout.h"
#include "../helling/erf.h"
#include "vlet_spel.h"

namespace klusproef {

using namespace vletspel;
using namespace eigen;

struct Speler {
	VletSpel s;
	helling::Terrein t;
	Invoer in;
	std::function<void()> klok;      // bij samen zeilen: na elk beeld de server en de andere speler
	int vreemd = 0;      // beelden waarin een hand of arm niet bij je is

	void stap(int n = 1) {
		for (int i = 0; i < n; i++) {
			s.verder(1.0 / 60.0, in);
			if (klok) klok();
			if (!s.klus().bezig) continue;
			for (const Houding* h : {&s.klus().hand[0], &s.klus().hand[1], &s.klus().arm[0], &s.klus().arm[1]})
				if (h->zichtbaar && !(std::hypot(h->plek.x - s.loper().x, h->plek.z - s.loper().z) < 2.0 && std::isfinite(h->x.x + h->y.y + h->z.z))) vreemd++;
		}
	}
	void druk(const std::function<void(Invoer&)>& toets) {
		const Invoer was = in;
		toets(in);
		stap();
		in = was;
	}
	void e() { druk([](Invoer& i) { i.gebruiken = true; }); }
	helling::Plek ik() const { return t.naar_terrein(s.loper().x, s.loper().z); }
	Punt kaart(double a, double d) const { Punt p; t.naar_kaart({a, d}, p.x, p.z); return p; }
	/// Lopen kan ook al klussend: de looprichting is dan waar je heen kijkt.
	bool loop(double a, double d, double tijd = 12.0) {
		for (int i = 0; i < static_cast<int>(tijd * 60.0); i++) {
			const helling::Plek p = ik();
			in.lopen = {};
			if (std::hypot(a - p.a, d - p.d) < 0.12) return true;
			const Punt w = kaart(a, d);
			const double wil = std::atan2(w.z - s.loper().z, -(w.x - s.loper().x));
			in.lopen.vooruit = 1.0;
			if (s.klus().bezig) {
				const Punt k = s.klus().kijk;
				const double af = wil - std::atan2(k.z, -k.x);      // schuin lopen in plaats van draaien
				in.lopen.vooruit = std::cos(af);
				in.lopen.opzij = -std::sin(af);
			} else in.lopen.kijk = wil;
			stap();
		}
		in.lopen = {};
		return false;
	}
	/// Draait je hoofd naar een punt op de kaart.
	void mik(const Punt& w) {
		const Punt o = s.klus().oog, k = s.klus().kijk;
		const double x = w.x - o.x, y = w.y - o.y, z = w.z - o.z;
		in.kijk_x = -std::remainder(std::atan2(z, -x) - std::atan2(k.z, -k.x), 6.283185307179586);
		in.kijk_y = -(std::atan2(y, std::hypot(x, z)) - std::asin(k.y));
		stap();
		in.kijk_x = in.kijk_y = 0.0;
	}
	Punt op_boot(const Plaats& p) const {
		const Houding h = s.boot();
		return {h.plek.x + h.x.x * p.x + h.y.x * p.y + h.z.x * p.z, h.plek.y + h.x.y * p.x + h.y.y * p.y + h.z.y * p.z, h.plek.z + h.x.z * p.x + h.y.z * p.y + h.z.z * p.z};
	}
	bool neem(int spul) {
		const Houding h = s.klus().spul[spul];
		mik({h.plek.x, h.plek.y + (spul == WATER ? 0.2 : spul == AMMONIA ? 0.13 : spul == BRANDER ? 0.30 : spul <= HAMER && spul >= VERF_ROOD ? 0.09 : 0.01), h.plek.z});
		stap();
		if (s.klus().kijkt != spul) return false;
		e();
		return s.klus().stand.heb[spul];
	}
	void kies(int spul) { druk([spul](Invoer& i) { i.klus_kies = spul; }); }
	/// Gaat met spul heen en weer over een vlak tot klaar ja zegt, of nee na zoveel s. punt(u, v): -1..1.
	bool wrijf(const std::function<Punt(double, double)>& punt, const std::function<bool()>& klaar, double tijd) {
		in.klus_werk = true;
		bool goed = false;
		for (int i = 0; i < static_cast<int>(tijd * 60.0) && !goed; i++) {
			mik(punt(std::sin(i * 0.11), std::sin(i * 0.073)));
			goed = klaar();
		}
		in.klus_werk = false;
		stap();
		return goed;
	}
};

/// Waar de boot op de kar heen wijst, in de assen van het terrein.
inline double kar_hoek(const Speler& p) {
	const Houding& k = p.s.helling().kar;
	return std::atan2(-(k.x.x * p.t.langs[0] + k.x.z * p.t.langs[1]), k.x.x * p.t.uit[0] + k.x.z * p.t.uit[1]);
}

/// De kar over het erf duwen, of trekken. Ja: hij is er.
inline bool duw(Speler& p, double a, double d, bool achteruit = false) {
	for (int i = 0; i < 3600; i++) {
		const helling::Plek b = p.t.naar_terrein(p.s.boot().plek.x, p.s.boot().plek.z);
		const double wa = a - b.a, wd = d - b.d;
		p.in = {};
		if (std::hypot(wa, wd) < 0.25) return true;
		const double af = std::remainder(std::atan2(wa, -wd) + (achteruit ? 3.141592653589793 : 0.0) - kar_hoek(p), 6.283185307179586);
		p.in.lopen.opzij = af > 0.03 ? -1.0 : af < -0.03 ? 1.0 : 0.0;
		if (std::fabs(af) < 0.12) p.in.lopen.vooruit = achteruit ? -1.0 : 1.0;
		p.stap();
	}
	p.in = {};
	return false;
}

/// Ligt de boot in de loods? Helling op, erf over en parkeren. samen: met helpers over het erf.
/// ver: m voor de kant waar hij begint. zet_start vaart 3 s vooruit, dus van 7 m kan hij al tegen de kant liggen.
inline bool naar_binnen(Speler& p, int plek = helling::VRIJE_PLEK, bool samen = false, double ver = 7.0) {
	Punt w = p.kaart(20.9, ver);
	p.s.zet_start(w.x, w.z, p.t.koers(0.0, -1.0) * 57.29577951308232);
	p.in = {};
	p.druk([](Invoer& i) { i.zwaard = i.hijs_groot = i.hijs_fok = true; });
	p.in.grootschoot = -1.0;
	for (int i = 0; i < 2400 && p.s.meters().vast == 0; i++) p.stap();
	p.in = {};
	p.stap(180);
	p.druk([](Invoer& i) { i.in_uit = true; });
	const double kant = p.ik().a > 20.9 ? 23.6 : 17.4;
	p.loop(kant, -8.0);
	p.loop(kant, -14.8);
	p.loop(21.1, -15.0);
	p.e();
	p.in.lopen.vooruit = 1.0;
	p.druk([](Invoer& i) { i.lopen.springen = true; });
	for (int i = 0; i < 9000 && p.t.naar_terrein(p.s.boot().plek.x, p.s.boot().plek.z).d > -16.85; i++) p.stap();
	p.in = {};
	p.stap(60);
	p.loop(22.8, -17.5);
	p.e();
	if (samen) {
		p.druk([](Invoer& i) { i.lopen.springen = true; });
		p.stap(60 * 25);
	}
	duw(p, 17.8, -15.7);
	duw(p, 10.2, -15.7);
	p.in = {};
	p.e();
	p.stap(600);
	return p.s.helling().bok[plek].zichtbaar;
}

/// Naast de boot gaan staan, bij x op de romp aan kant z.
inline void naast(Speler& p, const Plaats& bij) {
	const Punt w = p.op_boot({bij.x, 0.0, bij.z > 0.0 ? 1.75 : -1.75});
	const helling::Plek q = p.t.naar_terrein(w.x, w.z);
	p.loop(q.a, q.d, 14.0);
	p.in.lopen.bukken = bij.y < 0.2;
	p.stap(30);
}

}  // namespace klusproef
