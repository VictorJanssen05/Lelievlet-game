// Over de buitentrap naar het balkon, een bamischijf pakken en gooien: in het water een plons, op land en op een boot een vlek van vijf minuten.
//   test_frituur <map van het spel>
#include <cmath>
#include <cstdio>
#include <functional>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <unordered_map>
#include <vector>

#define private public      // de speler en de wind worden hier zelf neergezet
#include "vlet_spel.h"
#include "frituur.h"
#undef private
#include "helling.h"
#include "lees_los.h"
#include "test_klusser.h"

using namespace vletspel;
using klusproef::Speler;

namespace {
constexpr double BOVEN = helling::KADE + helling::Balkon::DEK;
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s frituur: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
void zet(Speler& p, double a, double d, double y = NAN) {
	auto& q = *p.s.b;
	const Punt w = p.kaart(a, d);
	q.te_voet = true;
	q.aan_stuur = -1;
	q.overboord.stop();
	q.loper.zet(q.kaart, w.x, w.z, 0.0, 0.0);
	if (!std::isnan(y)) q.loper.y = y;
	p.in = {};
	p.stap(20);
}
void kijk_naar(Speler& p, double a, double d) {
	const Punt w = p.kaart(a, d);
	p.in.lopen.kijk = std::atan2(w.z - p.s.loper().z, -(w.x - p.s.loper().x));
}
std::string knop(const Speler& p) { return p.s.meters().knoppen.empty() ? "" : p.s.meters().knoppen[0].wat; }

/// Een kant op de stick vasthouden, vanaf de grond of vanaf boven: hij volgt de bocht en valt nergens doorheen.
void trap(Speler& p) {
	for (const double kant : {0.0, 0.6, -0.6}) {
		zet(p, 12.2, -7.3);
		kijk_naar(p, 12.45 + kant, -8.4);
		p.in.lopen.vooruit = 1.0;
		double sprong = 0.0, was = p.s.loper().y, s = 0.0;
		for (; s < 25.0 && !(p.s.loper().y > BOVEN - 0.05 && p.ik().a < 11.3); s += 1.0 / 60.0) {
			p.stap();
			sprong = std::fmax(sprong, std::fabs(p.s.loper().y - was));
			was = p.s.loper().y;
		}
		kijk(p.s.loper().y > BOVEN - 0.05 && p.ik().a < 11.3, "vooruit vasthouden brengt je van de grond op het balkon (s, m per beeld)", s, sprong);
	}
	kijk(!p.s.b->loper.lucht, "je staat er gewoon");
	for (double t = 0.0; t < 20.0 && p.s.loper().y > helling::KADE + 0.05; t += 1.0 / 60.0) {
		const helling::Plek q = p.ik();
		if (p.s.loper().y > BOVEN - 0.05 && q.a < 11.6) kijk_naar(p, 12.0, -9.05);
		p.in.lopen.vooruit = 1.0;
		p.stap();
	}
	kijk(p.s.loper().y < helling::KADE + 0.05, "en weer naar beneden", p.ik().a, p.ik().d);
	p.in = {};
	p.stap(30);
	kijk(p.loop(12.5, -5.5, 8.0), "en van de trap af weg over de tegels", p.ik().a, p.ik().d);
}

/// Wie wild rondloopt op het balkon, valt er niet af en loopt niet door de pui of de tafel.
void hekken(Speler& p) {
	zet(p, 9.0, -9.5, BOVEN);
	uint32_t zaad = 7;
	double laagst = 9.0, a0 = 99.0, a1 = -99.0, d0 = 99.0, d1 = -99.0, tafel = 9.0;
	for (int i = 0; i < 60 * 120; i++) {
		if (i % 50 == 0) {
			zaad = zaad * 1664525U + 1013904223U;
			kijk_naar(p, (zaad >> 8) % 1200 / 100.0, -14.0 + (zaad >> 20) % 1000 / 100.0);
			p.in.lopen.rennen = zaad & 0x40000000U;
		}
		p.in.lopen.vooruit = 1.0;
		p.in.lopen.springen = i % 170 == 0;
		p.stap();
		const helling::Plek q = p.ik();
		if (q.a > 11.5) { zet(p, 9.0, -9.5, BOVEN); continue; }      // hij nam de trap
		laagst = std::fmin(laagst, p.s.loper().y);
		a0 = std::fmin(a0, q.a), a1 = std::fmax(a1, q.a), d0 = std::fmin(d0, q.d), d1 = std::fmax(d1, q.d);
		tafel = std::fmin(tafel, std::fmax(std::fabs(q.a - helling::Balkon::PAN_A) - 0.55, std::fabs(q.d - helling::Balkon::PAN_D) - 0.35));
	}
	kijk(laagst > BOVEN - 0.05, "je valt nergens van het balkon", laagst, BOVEN);
	kijk(a0 > 4.1 && d0 > -11.0 && d1 < -8.65, "en blijft binnen de reling en de pui", d0, d1);
	kijk(a0 < 5.5 && a1 > 11.0, "maar je kunt het hele balkon over", a0, a1);
	kijk(tafel > 0.1, "en niet door de tafel (m)", tafel);
}

void windstil(Speler& p, double ms) {
	p.s.b->zet_wind(ms);
	for (int i = 0; i < 3; i++) p.stap();
}
bool pak(Speler& p) {
	zet(p, 9.95, -9.75, BOVEN);
	const std::string k = knop(p);
	p.in.gebruiken = p.in.gebruiken_houd = true;
	p.stap();
	p.in.gebruiken = false;
	p.stap(5);
	p.in.gebruiken_houd = false;
	p.stap(20);
	return k == "Bamischijf pakken" && p.s.b->frituur->heeft();
}
/// Gooit naar deze kant, na zoveel s vasthouden. Geeft waar hij neerkwam; water: of het een plons was.
Vector3 gooi(Speler& p, double a, double d, double s, bool& water) {
	kijk_naar(p, a, d);
	p.in.gebruiken = p.in.gebruiken_houd = true;
	p.stap();
	p.in.gebruiken = false;
	p.stap(static_cast<int>(s * 60.0));
	p.in.gebruiken_houd = false;
	Vector3 waar(NAN, NAN, NAN);
	for (int i = 0; i < 600 && std::isnan(waar.x); i++) {
		p.stap();
		for (const Bamibaan::Klap& k : p.s.b->frituur->baan.klappen) waar = k.plek, water = k.water;
	}
	return waar;
}

void worpen(Speler& p) {
	auto& f = *p.s.b->frituur;
	windstil(p, 0.0);
	kijk(pak(p), "bij de pan pak je met een tik een bamischijf (" + knop(p) + ")");
	zet(p, 8.9, -9.0, BOVEN);
	f.vast = f.los = true;
	const Punt van = p.s.loper();
	bool water = false;
	kijk_naar(p, 2.0, 30.0);
	const int al = p.s.bami_geworpen();
	Vector3 w = gooi(p, 2.0, 30.0, 2.0, water);
	kijk(water && std::fabs(std::hypot(w.x - van.x, w.z - van.z) - 30.0) < 1.0, "lang vasthouden: 30 meter ver, met een plons in het water (m)", std::hypot(w.x - van.x, w.z - van.z));
	kijk(p.s.bami_geworpen() == al + 1 && !f.heeft(), "en hij is geteld");
	int druppels = 0;
	p.s.effecten({w.x, 3.0, w.z});
	p.stap(3);
	p.s.effecten({w.x, 3.0, w.z});
	for (const Spat& q : p.s.effect().spatten) druppels += std::hypot(q.plek.x - w.x, q.plek.z - w.z) < 1.5;
	kijk(druppels > 20, "je ziet het water opspatten (druppels)", druppels);
	kijk(p.s.frituur().vlekken.empty(), "en daar blijft geen vlek");

	pak(p);
	zet(p, 8.9, -9.0, BOVEN);
	f.vast = f.los = true;
	w = gooi(p, 8.0, 30.0, 0.05, water);
	kijk(!water && p.s.frituur().vlekken.size() == 1 && w.y > 0.6 && std::hypot(w.x - van.x, w.z - van.z) < 5.0, "kort tikken: vlakbij, met een vlek op wat daar staat (hoogte, m ver)", w.y, std::hypot(w.x - van.x, w.z - van.z));
	const Houding v = p.s.frituur().vlekken.at(0);
	p.stap(60 * 280);
	kijk(p.s.frituur().vlekken.size() == 1 && std::fabs(p.s.frituur().vlekken[0].x.x - v.x.x) < 0.01, "na 280 s ligt hij er nog net zo");
	p.stap(60 * 15);
	kijk(p.s.frituur().vlekken.size() == 1 && std::hypot(p.s.frituur().vlekken[0].x.x, p.s.frituur().vlekken[0].x.z) < 0.9, "op het laatst wordt hij kleiner");
	p.stap(60 * 7);
	kijk(p.s.frituur().vlekken.empty(), "en na vijf minuten is hij weg");
}

/// Op een boot blijft de vlek op die boot liggen, ook als hij beweegt.
void op_boot(Speler& p) {
	auto& q = *p.s.b;
	auto& f = *q.frituur;
	for (const char* sleutel : {"avontuur", "rib"}) {
		size_t m = 0;
		while (m < q.motorboten.size() && q.motorboten[m].sleutel != sleutel) m++;
		if (m == q.motorboten.size()) { kijk(false, std::string("geen ") + sleutel); continue; }
		f.baan.vlekken.clear();
		const Houding b = q.motor_beeld[m].boot;
		f.baan.schijven.push_back({vec(b.plek) + Vector3(0.0, 9.0, 0.0), Vector3(), Vector2(), 0.0, false});
		p.stap(200);
		const auto& v = p.s.frituur().vlekken;
		kijk(v.size() == 1 && f.baan.vlekken[0].boot == 100 + static_cast<int>(m), std::string("op de ") + sleutel + ": een vlek die bij de boot hoort (hoogte)", v.empty() ? 0.0 : v[0].plek.y);
	}
	f.baan.vlekken.clear();
}

void tegenwind(Speler& p) {
	auto& f = *p.s.b->frituur;
	windstil(p, 10.0);
	zet(p, 8.9, -9.0, BOVEN);
	f.vast = f.los = true;
	bool water = false;
	const Punt van = p.s.loper();
	const Vector3 w = gooi(p, 8.9, 30.0, 2.0, water);
	kijk(std::fabs(std::hypot(w.x - van.x, w.z - van.z) - 30.0) > 0.5, "de wind neemt hem een stuk mee of houdt hem tegen (m)", std::hypot(w.x - van.x, w.z - van.z));
	// een schijf in je hand verdwijnt als je te water gaat
	f.vast = true;
	p.s.b->loper.zwemt = true;
	f.verder(1.0 / 60.0);
	kijk(!f.heeft(), "zwemmend heb je geen schijf vast");
}
}

int main(int argc, char** argv) {
	setvbuf(stdout, nullptr, _IONBF, 0);
	const std::string map = argc > 1 ? argv[1] : ".";
	Speler p;
	const std::string fout = p.s.laad([&](const char* n) { return lees_los(map, n); });
	if (!fout.empty()) { kijk(false, fout); return 1; }
	p.t = p.s.b->helling->t;
	kijk(p.s.b->frituur->er, "de hoogtes zijn gelezen", static_cast<double>(p.s.b->frituur->baan.vorm.size()));
	trap(p);
	hekken(p);
	worpen(p);
	op_boot(p);
	tegenwind(p);
	std::printf("frituur: %d fout\n", mis);
	return mis;
}
