// Open water met een proefsteiger, om boten op elkaar te laten varen (test_botsen.cpp en test_duwen.cpp).
#pragma once
#include <cmath>
#include <cstdio>
#include <functional>

#define private public      // de boten worden hier zelf neergelegd
#include "vlet_spel.h"
#undef private
#include "vlet_binnen.h"
#include "../boten/schipper.h"
#include "race_spel.h"
#define private public
#include "botser.h"
#undef private

namespace vletspel {

constexpr double DT = 1.0 / 60.0;

struct Proef {
	VletSpel& s;
	VletSpel::Binnen& b;
	Vector2 m;                    // midden van het open water
	size_t eigen_vormen;
	int mis = 0;
	double diep = 0.0;            // m, zo ver stak er iets in elkaar
	Invoer in;

	explicit Proef(VletSpel& spel) : s(spel), b(*spel.b), eigen_vormen(spel.b->vormen.size()) {
		double beste = 0.0;
		for (double x = -600.0; x < 600.0; x += 20.0) for (double z = -600.0; z < 600.0; z += 20.0) {
			double vrij = -b.plas.land_sdf(x, z);
			if (vrij <= beste) continue;
			for (const auto& v : b.vormen) vrij = std::fmin(vrij, Vector2(x, z).distance_to((v.a + v.b) * 0.5) - v.a.distance_to(v.b));
			if (vrij > beste) beste = vrij, m = Vector2(x, z);
		}
		std::printf("open water: %.0f, %.0f, %.0f m vrij\n", double(m.x), double(m.y), beste);
	}
	void meld(bool goed, const char* wat, double a, double c = 0.0) {
		if (!goed) mis++;
		std::printf("%s botsen: %s: %.3f, %.3f\n", goed ? "[GOED]" : "[FOUT]", wat, a, c);
	}
	/// Alles weg, en een steiger van a naar b (m vanaf het midden), r m dik.
	void leeg(std::initializer_list<VletSpel::Binnen::Vorm> steigers, double bft, double wind_uit) {
		b.vormen.resize(eigen_vormen);
		for (auto v : steigers) v.a = v.a + m, v.b = v.b + m, b.vormen.push_back(v);
		b.vormen_bij = Vector2(1e9, 1e9);
		for (auto& q : b.motorboten) b.leg_motorboot(q);
		b.aan_stuur = -1;
		b.te_voet = false;
		b.vast = 0;
		b.landvasten.clear();
		b.windkracht = bft;
		b.env.wind_from = b.env.wind_base_from = deg_to_rad(wind_uit);
		b.zet_wind();
		in = Invoer();
		diep = 0.0;
	}
	/// De zeilboot op deze plek; koers in graden.
	void vlet(double x, double z, double koers, double vaart, bool zeilen) {
		s.zet_start(m.x + x, m.y + z, koers);
		b.vast = 0;
		b.landvasten.clear();
		b.te_voet = false;
		b.invoer["main_hoist"] = b.invoer["jib_hoist"] = zeilen ? 1.0 : 0.0;
		b.vlet.pos.x = m.x + x, b.vlet.pos.z = m.y + z, b.vlet.yaw = GD_PI * 0.5 - deg_to_rad(koers);      // zet_start vaart alvast een paar meter
		b.vlet.u = vaart, b.vlet.v = b.vlet.r = 0.0;
		b.vlet.obstacles = Variant::lijst({});
	}
	int nr(const char* wie) const {
		for (size_t i = 0; i < b.motorboten.size(); i++) if (b.motorboten[i].sleutel == wie) return static_cast<int>(i);
		return -1;
	}
	boten::Motorboot& motor(const char* wie, double x, double z, double koers) {
		s.leg_motorboot(nr(wie), m.x + x, m.y + z, koers);
		return *b.motorboten[static_cast<size_t>(nr(wie))].boot;
	}
	void stap(double sec, const std::function<void()>& elk = [] {}) {
		for (int i = 0; i < sec * 60.0; i++) {
			s.verder(DT, in);
			diep = std::fmax(diep, steekt());
			elk();
		}
	}
	/// Een stuk oever zonder steiger, paal of boomstam, 1,5 m uit de kant.
	Vector2 oever() const {
		Vector2 q;
		for (int h = 0; h < 36; h++) {
			q = m + Vector2(std::cos(h * 0.1745), std::sin(h * 0.1745)) * 100.0;
			for (int i = 0; i < 4000 && b.plas.land_sdf(q.x, q.y) < -1.5; i++) q = q + b.plas.land_grad(q.x, q.y) * 0.25;
			if (b.vormen_rond(q, 12.0).size() == 0) break;
		}
		return q;
	}
	/// Hoe diep steekt er een boord in iets anders? Los van de botsberekening: een punt van de een binnen de rand van de ander.
	double steekt() const {
		double uit = 0.0;
		const auto& alle = b.botser->alle;
		std::vector<boten::Lichaam> nu;
		for (const auto& w : alle) {
			boten::Lichaam l = w.l;
			if (w.motor >= 0) l = b.motorboten[static_cast<size_t>(w.motor)].boot->lichaam();
			else if (&w == &alle[0]) l.naar = Vector2(b.vlet.pos.x, b.vlet.pos.z), l.koers = -b.vlet.yaw;
			nu.push_back(l);
		}
		for (size_t i = 0; i < nu.size(); i++) {
			const auto& l = nu[i];
			const double c = std::cos(l.koers), sn = std::sin(l.koers);
			for (const Vector2& p : l.rand->punten) {
				const Vector2 q = l.naar + Vector2(p.x * c - p.y * sn, p.x * sn + p.y * c);
				for (size_t v = eigen_vormen; v < b.vormen.size(); v++) uit = std::fmax(uit, b.vormen[v].r + l.rand->rond - wedstrijd::afstand_lijnstuk(q, b.vormen[v].a, b.vormen[v].b));
				for (size_t k = 0; k < nu.size(); k++) {
					if (k == i || nu[k].rand->punten.size() < 3) continue;
					const Vector2 d = q - nu[k].naar;
					const double ck = std::cos(nu[k].koers), sk = std::sin(nu[k].koers);
					const Vector2 e(d.x * ck + d.y * sk, -d.x * sk + d.y * ck);
					double buiten = -1e9;
					const auto& r = nu[k].rand->punten;
					for (size_t j = 0; j < r.size(); j++) {
						const Vector2 z = r[(j + 1) % r.size()] - r[j];
						if (z.length() > 1e-6) buiten = std::fmax(buiten, ((e - r[j]).x * z.y - (e - r[j]).y * z.x) / z.length());
					}
					uit = std::fmax(uit, l.rand->rond + nu[k].rand->rond - buiten);
				}
			}
		}
		return uit;
	}
};

}  // namespace vletspel
