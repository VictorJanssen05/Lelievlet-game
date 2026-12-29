// Wat test_sloepen en test_sloepen_boord allebei nodig hebben: een spel met een sloep erin, en meten hoe dicht die langs iets vaart.
#pragma once
#include <algorithm>
#include <string>

#include "test_botsen.h"
#include "lees_los.h"
#define private public
#include "sloepen.h"
#include "sluisgast.h"
#undef private
#include "vrij.h"

using namespace vletspel;

namespace sloepentest {
using Sloepen = VletSpel::Binnen::Sloepen;
using Sloep = Sloepen::Sloep;

struct Toets {
	VletSpel s;
	VletSpel::Binnen& b;
	Sloepen& v;
	int mis = 0;
	Invoer in;
	bool zonder_gast = false;       // de vlet die met je mee de sluis in gaat blijft weg
	double kant = 1e9, deur = 1e9, sprong = 0.0, snelst = 0.0;      // het krapste, van alle sloepen

	explicit Toets(const std::string& spel) : b(*s.b), v(*b.sloepen) {
		s.laad([&](const char* n) { return lees_los(spel, n); });
		v.zaad = 7;
		s.zet_windkracht(3.0);
		s.laat_rondvaren(true);
		s.verder(DT, {});
		v.lijst.clear();
		v.volgende = 1e9;
	}
	void meld(bool goed, const std::string& wat, double a, double c = 0.0) {
		if (!goed) mis++;
		std::printf("%s sloepen, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, c);
	}
	double vrij(const Vector2& p) const {
		double d = -b.plas.land_sdf(p.x, p.y);
		for (const auto& q : b.vormen) d = std::fmin(d, wedstrijd::afstand_lijnstuk(p, q.a, q.b) - q.r);
		return d;
	}
	/// Boeg, schouders, midden en hek: m van het boord tot de wal, en tot de deuren.
	void meet(const Sloep& q) {
		const Vector2 f = q.boeg(), z(-f.y, f.x);
		for (const Vector2& w : {Vector2(3.2, 0.0), Vector2(1.5, 1.1), Vector2(1.5, -1.1), Vector2(-3.2, 0.95), Vector2(-3.2, -0.95), Vector2(-1.0, 1.17), Vector2(-1.0, -1.17)}) {
			const Vector2 p = q.nu.plek + f * w.x + z * w.y;
			kant = std::fmin(kant, vrij(p));
			route::Sluizen::Blad blad[2];
			const route::Sluizen& r = b.plas.route->sluizen;
			for (int k = 0; k < 2; k++) {
				r.bladen(0, k, r.deur_open(0, k, b.env.sim_time), blad);
				for (const auto& d : blad) deur = std::fmin(deur, wedstrijd::afstand_lijnstuk(p, d.scharnier, d.eind));
			}
		}
		sprong = std::fmax(sprong, q.nu.plek.distance_to(q.vorig.plek));
		snelst = std::fmax(snelst, q.vaart);
	}
	/// Tot klaar ja zegt; geeft hoe lang dat duurde.
	double vaar(double seconden, const std::function<bool()>& klaar = [] { return false; }) {
		int i = 0;
		for (; i < seconden * 60.0 && !klaar(); i++) {
			s.verder(DT, in);
			if (zonder_gast) b.gast->vloot = -1, b.gast->geweest = true;
			if (i % 6 == 0) for (const Sloep& q : v.lijst) meet(q);
		}
		return i / 60.0;
	}
	Vector2 bij_sluis(double langs, double dwars) const { const route::Sluis& k = b.plas.route->sluizen.lijst[0]; return k.a + k.r * langs + k.q * dwars; }
	/// Jouw vlet ligt hier stil, met de zeilen neer; van_a: hij wijst van deur a naar b.
	void leg(const Vector2& p, bool van_a) {
		const Vector2 r = b.plas.route->sluizen.lijst[0].r * (van_a ? 1.0 : -1.0);
		s.zet_start(p.x, p.y, std::atan2(r.x, -getal(r.y)) * 180.0 / GD_PI);
		b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
		b.vlet.pos.x = p.x, b.vlet.pos.z = p.y, b.vlet.u = b.vlet.v = b.vlet.r = 0.0;      // zet_start vaart alvast een paar meter
	}
	/// Jij komt met de RIB aan: hoek van zijn boeg (0 recht tegemoet, 90 van stuurboord), en over zoveel s kruisen jullie wegen. Hoe dicht komen jullie bij elkaar, en hoe lang week hij uit?
	void kruis(const std::string& naam, double hoek, bool hij_wijkt, double ms, bool zeil = false) {
		v.lijst.clear();
		Sloep* q = &v.zet(0, 0.0);
		const double begin = q->weg->sluis[0].eruit + 560.0, over = 26.0;
		v.lijst.clear();
		q = &v.zet(0, begin);
		const Vector2 l = q->weg->langs(begin + 1.35 * over), rechts(-l.y, l.x), trefpunt = q->weg->op(begin + 1.35 * over);
		const double h = deg_to_rad(hoek);
		const Vector2 van = l * std::cos(h) + rechts * std::sin(h), p = trefpunt + van * (ms * over);
		const double koers = std::atan2(-van.x, getal(van.y)) * 180.0 / GD_PI;
		if (zeil) {
			const Vector2 w = b.env.wind_vec();
			s.zet_start(p.x, p.y, koers);
			b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 1.0;
		} else s.leg_motorboot(0, p.x, p.y, koers);
		double dichtst = 1e9, week = 0.0, regel = 0.0;
		in = Invoer();
		for (int i = 0; i < 60 * 55; i++) {
			if (zeil) in.automaat = true, in.koers_doel = koers;
			else {
				const auto& m = *b.motorboten[0].boot;
				in.gas = clampf((ms - m.vaart()) * 0.5 + m.gas() * 0.0, -1.0, 1.0);
				in.roer = clampf(wrapf(deg_to_rad(koers) - m.koers(), -GD_PI, GD_PI) * 3.0, -1.0, 1.0);
			}
			s.verder(DT, in);
			const Sloep& a = v.lijst.back();
			const Vector2 ik = b.mijn_plek();
			for (const double u : {-2.6, 0.0, 2.6}) dichtst = std::fmin(dichtst, ik.distance_to(a.nu.plek + a.boeg() * u));
			week += absf(a.wijk) > 0.05 || a.hard < 0.9 ? DT : 0.0;
			regel += s.meters().voorrang.empty() ? 0.0 : DT;
		}
		in = Invoer();
		meld(dichtst > (hij_wijkt ? 7.0 : hoek > 150.0 ? 2.1 : 3.0) && (hij_wijkt ? week > 2.0 : week < 30.0), naam + (hij_wijkt ? ", hij wijkt (m, s)" : ", jij wijkt niet: hij voorkomt een botsing (m, s)"), dichtst, week);
		meld(regel > 1.0, naam + ", je krijgt hulp bij voorrang (s)", regel);
	}
};

}  // namespace sloepentest
