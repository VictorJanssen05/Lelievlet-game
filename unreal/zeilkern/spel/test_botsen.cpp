// Botsen en afduwen in het spel zelf, op open water met een proefsteiger: blijft alles uit elkaar, veert niets terug, en klopt het gewicht.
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

using namespace vletspel;

namespace {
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
		b.vlet.u = vaart;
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
double snel(const Vector3& v) { return std::hypot(v.x, v.z); }
}  // namespace

int test_botsen(VletSpel& s) {
	Proef p(s);
	auto& b = p.b;

	// de RIB op volle snelheid midden in de zij van de Avontuur
	for (const bool los : {false, true}) {
		p.leeg({}, 0.0, 0.0);
		p.vlet(0, 60, 0, 0, false);
		auto& avontuur = p.motor("avontuur", 0, 0, 90);
		auto& rib = p.motor("rib", 0, 45, 0);
		if (los) avontuur.iemand = true, avontuur.vast = false;
		else avontuur.vast = true;
		p.in.gas = 1.0;
		const Vector3 was = avontuur.plek();
		double hardst = 0.0, terug = 0.0, voor = 0.0;
		bool raak = false;
		p.stap(12.0, [&] {
			if (los) avontuur.iemand = true, avontuur.vast = false;
			voor = std::fmax(voor, raak ? 0.0 : rib.vaart());
			if (rib.klap_ms > 1.0) raak = true, p.in.gas = 0.0;
			hardst = std::fmax(hardst, snel(avontuur.snelheid()));
			if (raak) terug = std::fmax(terug, rib.snelheid().z);
		});
		p.meld(raak && voor > 6.0, los ? "RIB tegen een losse Avontuur, m/s" : "RIB tegen een afgemeerde Avontuur, m/s", voor);
		p.meld(hardst < 0.06 && snel(avontuur.plek() - was) < 0.6, "de Avontuur, m/s hoogstens en m opzij", hardst, snel(avontuur.plek() - was));
		p.meld(terug < 0.5 && p.diep < 0.1, "de RIB veert niet terug (m/s) en gaat er niet in (m)", terug, p.diep);
	}
	// recht op een smalle steiger: de RIB vol gas en de vlet hard
	for (const bool rib : {true, false}) {
		p.leeg({{Vector2(-12, 0), Vector2(12, 0), 0.6, false}}, 0.0, 0.0);
		p.vlet(rib ? 0 : 0.3, rib ? 80 : 8, 0, rib ? 0.0 : 3.5, false);
		boten::Motorboot* r = rib ? &p.motor("rib", 0, 45, 0) : nullptr;
		p.in.gas = rib ? 1.0 : 0.0;
		double terug = 0.0, klap = 0.0, verst = 99.0;
		p.stap(10.0, [&] {
			klap = std::fmax(klap, s.meters().klap_ms);
			const double z = (r ? r->plek().z : b.vlet.pos.z) - p.m.y;
			verst = std::fmin(verst, z);
			if (klap > 1.0) terug = std::fmax(terug, r ? r->snelheid().z : b.vlet.get_world_velocity().z), p.in.gas = 0.0;
		});
		p.meld(klap > (rib ? 6.0 : 1.5) && verst > 0.6, rib ? "RIB vol gas op een steiger: klap in m/s, m tot het midden" : "vlet hard op een steiger: klap in m/s, m tot het midden", klap, verst);
		p.meld(terug < 0.5 && p.diep < 0.1, "veert niet terug (m/s) en gaat er niet in (m)", terug, p.diep);
	}
	// de Avontuur vaart tegen een losse vlet: die gaat mee opzij
	{
		p.leeg({}, 0.0, 0.0);
		p.vlet(0, 0, 90, 0, false);
		auto& a = p.motor("avontuur", 0, 22, 0);
		p.in.gas = 0.6;
		double hard = 0.0;
		p.stap(45.0, [&] { hard = std::fmax(hard, snel(b.vlet.get_world_velocity())); });
		const Vector2 weg = Vector2(b.vlet.pos.x, b.vlet.pos.z) - p.m;
		p.meld(weg.length() > 1.0 && hard < 2.5 && p.diep < 0.15, "Avontuur duwt een losse vlet weg: m, m/s", weg.length(), hard);
		p.meld(p.diep < 0.15 && a.vaart() > 0.3, "zonder erin te gaan (m), en vaart door (m/s)", p.diep, a.vaart());
	}
	// langszij: de Thor ligt tegen de Avontuur en duwt een halve minuut
	{
		p.leeg({}, 0.0, 0.0);
		p.vlet(0, 60, 0, 0, false);
		auto& a = p.motor("avontuur", 0, 0, 90);
		auto& t = p.motor("thor", 0, 5.0, 60);
		p.in.gas = 0.3;
		double tik = 0.0, wiebel = 0.0, k = 0.0;
		int n = 0;
		Vector3 begin;
		p.stap(40.0, [&] {
			if (n == 0) begin = t.plek();
			if (++n > 1500) tik = std::fmax(tik, t.klap_ms), wiebel += std::fabs(t.koers() - k);
			k = t.koers();
		});
		p.meld(p.diep < 0.1 && tik < 0.2 && wiebel < 0.3, "Thor duwt rustig tegen de Avontuur: hardste tik (m/s), draaien (rad)", tik, wiebel);
		std::printf("  Thor schoof %.2f m, gas %.2f, koers %.1f\n", snel(t.plek() - begin), t.gas(), rad_to_deg(t.koers()));
		p.meld(snel(a.snelheid()) < 0.3, "in elkaar (m), en de vaart van de Avontuur (m/s)", p.diep, snel(a.snelheid()));
	}
	// afduwen aan lager wal: de wind drukt je tegen de steiger
	struct Geval { const char* wat; double bft, koers; bool zeilen; double stuur; bool pad; };
	for (const Geval& g : {Geval{"lager wal, 4 Bft, zeilen neer", 4, 90, false, 0, false}, Geval{"lager wal, 5 Bft, met de controller", 5, 90, false, 0, true}, Geval{"lager wal, 4 Bft, zeilen op, boeg van de kant", 4, 90, true, 1, false}, Geval{"lager wal, 4 Bft, neus op de steiger", 4, 0, false, 0, false}}) {
		p.leeg({{Vector2(-15, 0), Vector2(15, 0), 0.6, false}}, g.bft, 180);
		p.vlet(0, g.koers == 0 ? 4.0 : 2.0, g.koers, 0, g.zeilen);
		if (g.zeilen) b.invoer["sheet"] = b.invoer["jib_sheet"] = 1.0;
		p.stap(12.0);
		const auto kant = [&] { return b.vlet.pos.z - p.m.y; };
		const double z0 = kant(), k0 = b.vlet.get_compass_heading();
		(g.pad ? p.in.fok_trigger : p.in.grootschoot) = 1.0;
		p.in.stick = g.stuur;
		double verst = 0.0, draai = 0.0, bij = 0.0;
		int n = 0;
		p.stap(8.0, [&] {
			n++;
			if (kant() - z0 > verst) verst = kant() - z0, bij = n * DT;
			draai = std::fmax(draai, wrapf(b.vlet.get_compass_heading() - k0, -GD_PI, GD_PI));
		});
		p.meld(verst > 0.8, g.wat, verst, bij);
		if (g.stuur == 0.0) continue;
		p.meld(rad_to_deg(draai) > 15.0, "en de boeg draait van de kant af, graden", rad_to_deg(draai));
		p.in = Invoer();      // en dan zeil je zo weg
		b.invoer["sheet"] = b.invoer["jib_sheet"] = 0.2;
		p.in.automaat = true;
		p.in.koers_doel = 125.0;
		p.stap(30.0);
		p.meld(kant() - z0 > 8.0, "en dan zeil je weg van lager wal, m na een halve minuut", kant() - z0, rad_to_deg(b.vlet.get_compass_heading()));
	}
	// van een schip, van de wal, en in een motorboot
	{
		p.leeg({}, 3.0, 180);
		p.vlet(0, 60, 0, 0, false);
		auto& a = p.motor("avontuur", 0, 0, 90);
		b.aan_stuur = -1;
		b.vlet.pos = Vector3(p.m.x, b.vlet.pos.y, p.m.y + 3.1), b.vlet.yaw = 0.0;
		p.stap(6.0);
		const double z0 = b.vlet.pos.z - a.plek().z;
		p.in.grootschoot = 1.0;
		double verst = 0.0;
		p.stap(6.0, [&] { a.iemand = true, a.vast = false, verst = std::fmax(verst, b.vlet.pos.z - a.plek().z - z0); });
		p.meld(verst > 0.8, "vlet duwt zich af van de Avontuur (m), en die beweegt amper (m/s)", verst, snel(a.snelheid()));
	}
	for (const char* wie : {"rib", "baldur", "thor", "avontuur"}) {
		p.leeg({{Vector2(-20, 0), Vector2(20, 0), 0.6, false}}, 0.0, 180);
		p.vlet(0, 60, 0, 0, false);
		auto& r = p.motor(wie, 0, 0.6 + b.motorboten[static_cast<size_t>(p.nr(wie))].breed + 0.1, 90);
		p.stap(4.0);
		const double z0 = r.plek().z;
		p.in.afduwen = true;
		p.stap(8.0);
		const double ver = r.plek().z - z0;
		p.meld(ver > (r.massa().langs > 40000.0 ? 0.02 : 0.5) && ver < 6.0, wie, ver);
	}
	{      // de echte wal, waar geen steiger is
		p.leeg({}, 4.0, 0.0);
		const Vector2 q = p.oever();
		const Vector2 g = b.plas.land_grad(q.x, q.y);
		b.env.wind_from = b.env.wind_base_from = std::atan2(-g.x, g.y);
		b.zet_wind();
		p.vlet(q.x - p.m.x, q.y - p.m.y, rad_to_deg(std::atan2(g.x, -g.y)) + 90.0, 0, false);
		for (int i = 0; i < 90 && b.vlet.afduw_t <= 0.0; i++) p.stap(1.0);
		std::printf("  oever: afduw_t %.2f, grond %.3f, %d vormen erbij, vaart %.3f\n", b.vlet.afduw_t, b.vlet.grond_romp, int(b.vormen_rond(q, 12.0).size()), snel(b.vlet.get_world_velocity()));
		const Vector2 van(b.vlet.pos.x, b.vlet.pos.z);
		p.in.grootschoot = 1.0;
		double verst = 0.0;
		p.stap(8.0, [&] { verst = std::fmax(verst, (van - Vector2(b.vlet.pos.x, b.vlet.pos.z)).dot(g)); });
		p.meld(verst > 0.8, "afduwen van de oever aan lager wal: m, m tot het land", verst, -b.plas.land_sdf(van.x, van.y));
	}
	for (const char* wie : {"vlet", "rib", "baldur", "thor", "avontuur"}) {      // hard tegen de oever
		p.leeg({}, 0.0, 0.0);
		const Vector2 q = p.oever(), g = b.plas.land_grad(q.x, q.y), v = q - g * 45.0 - p.m;
		const double k = rad_to_deg(std::atan2(g.x, -g.y));
		const bool zeil = std::string(wie) == "vlet";
		p.vlet(zeil ? q.x - p.m.x - g.x * 6.0 : 0.0, zeil ? q.y - p.m.y - g.y * 6.0 : 0.0, k, zeil ? 3.5 : 0.0, false);
		boten::Motorboot* r = zeil ? nullptr : &p.motor(wie, v.x, v.y, k);
		p.in.gas = zeil ? 0.0 : 1.0;
		double diepst = -99.0, terug = 0.0, hard = 0.0;
		p.stap(zeil ? 8.0 : 30.0, [&] {
			const Vector3 w = r ? r->plek() : b.vlet.pos, u = r ? r->snelheid() : b.vlet.get_world_velocity();
			diepst = std::fmax(diepst, b.plas.land_sdf(w.x, w.z));
			const double heen = u.x * g.x + u.z * g.y;
			hard = std::fmax(hard, heen);
			if (hard > 1.0 && heen < 0.3 * hard) p.in.gas = 0.0;
			terug = std::fmax(terug, -heen);
		});
		std::printf("  %s op de oever: %.1f m/s, midden tot %.2f m, terug met %.2f m/s\n", wie, hard, diepst, terug);
	}
	return p.mis;
}
