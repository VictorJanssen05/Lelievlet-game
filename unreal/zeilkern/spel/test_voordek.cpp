// Met een tros op het dek van de Avontuur: trekt de lijn met krachten die kloppen, bij elke vaart, kan hij om elke paal van de kaart, en doen de knoppen
// wat de melding zegt?   test_voordek <map van het spel>
#include <cmath>
#include <cstdio>

#define private public      // het schip wordt hier zelf neergelegd
#include "vlet_spel.h"
#undef private
#include "lees_los.h"
#include "palen.h"
#include "samen.h"
#include "voordek.h"

using namespace vletspel;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s voordek: %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}

struct Proef {
	VletSpel s;
	VletSpel::Binnen* b = nullptr;
	int nr = -1;
	Vector2 open;                 // midden op het water
	bool laad(const std::string& map, int gebied) {
		const std::string fout = s.laad([&](const char* n) { return lees_los(map, n); }, gebied);
		if (!fout.empty()) return std::printf("[FOUT] laden: %s\n", fout.c_str()), false;
		b = s.b.get();
		for (size_t i = 0; i < b->motorboten.size(); i++) if (b->motorboten[i].hut) nr = static_cast<int>(i);
		double beste = 0.0;
		for (double x = -600.0; x < 600.0; x += 20.0) for (double z = -600.0; z < 600.0; z += 20.0) if (const double vrij = -b->plas.land_sdf(x, z); vrij > beste) beste = vrij, open = Vector2(x, z);
		return true;
	}
	VletSpel::Binnen::Motorplek& m() const { return b->motorboten[static_cast<size_t>(nr)]; }
	boten::Wachtschip& w() const { return *m().boot->wachtschip(); }
	const boten::Trossen::Lijn& lijn(int i) const { return w().trossen.lijnen[static_cast<size_t>(i)]; }
	/// Het schip op deze plek (koers in rad), en de speler op deze plek van het dek, met lege handen.
	void zet(double x, double z, double koers, double vaart, double lx, double lz) {
		b->leg_neer(m(), x, z, koers);
		w().trossen.zet_alle(false);
		w().vast = false;
		w().neem_vaart(w().houding().kolom(0) * vaart);
		b->aan_stuur = -1;
		b->te_voet = true;
		m().dek->zet(w().houding(), w().plek());
		m().dek->lok = Vector3(lx, m().hut->top(lx, lz), lz);
		m().dek->aan_boord = m().boot->iemand = true;
		m().dek_koers = m().boot->koers();
		b->draag(1.0, 0.0);
		b->voordek->leg_weg();
	}
	Invoer naar(const Vector3& p) const {
		Invoer in;
		in.lopen.kijk = std::atan2(p.z - b->loper.z, -(p.x - b->loper.x));
		return in;
	}
};

/// Zonder motor langs een paal: de spring remt hem af, en nooit harder dan een mens met drie slagen om de bolder kan houden.
void remmen(Proef& p, int nr, double vaart, bool achteruit) {
	const double richting = achteruit ? -1.0 : 1.0;
	p.zet(p.open.x, p.open.y, 0.3, vaart * richting, nr < 2 ? 9.0 : -9.5, 0.0);
	const Vector3 bolder = p.lijn(nr).thuis_bolder, paal = p.w().houding() * Vector3(bolder.x, 0.0, 4.0) + p.w().plek();
	p.w().leg_om(nr, Vector3(paal.x, 1.1, paal.z), 0.12);
	double meest = 0.0, langst = 0.0, sneller = 0.0, was = vaart, stil = -1.0;
	for (int i = 0; i < 60 * 40; i++) {
		p.b->stap_motorboten();
		p.b->env.sim_time += 1.0 / 60.0;
		const double v = p.w().vaart();
		meest = std::fmax(meest, p.lijn(nr).spanning);
		if (p.lijn(nr).vast) langst = std::fmax(langst, p.lijn(nr).lengte);
		sneller = std::fmax(sneller, v - was);
		was = v;
		if (stil < 0.0 && v < 0.25) stil = i / 60.0;
	}
	const std::string naam = p.lijn(nr).naam + (achteruit ? " achteruit" : "") + " bij " + std::to_string(vaart).substr(0, 3) + " m/s";
	kijk(meest > 1000.0 && meest <= 25001.0, naam + ": trekkracht (N), langst (m)", meest, langst);
	kijk(p.lijn(nr).vast && stil > 0.0, naam + ": hij houdt het schip tegen (s tot het bijna stil is, vaart na 40 s)", stil, p.w().vaart());
	kijk(sneller < 0.012, naam + ": de lijn geeft geen klap (m/s per stap)", sneller);
}

/// Zet hem voor elke paal van de kaart: hij kan er een lijn omheen leggen als hij ernaar kijkt.
void elke_paal(Proef& p) {
	int alles = 0, raak = 0, ander = 0, thuis = 0;
	for (const Paalplek& q : PALEN) {
		const bool voor = alles++ % 2 == 0;
		const double lx = voor ? 9.0 : -9.4, lz = 1.0, koers = alles * 0.7;
		p.zet(0.0, 0.0, koers, 0.0, lx, lz);
		const Vector3 v = p.w().houding() * Vector3(lx, 0.0, 3.2) + p.w().plek();      // 1,2 m buiten het boord
		p.zet(q.x - v.x, q.z - v.z, koers, 0.0, lx, lz);
		p.b->voordek->vastmaken();
		p.b->voordek->stap(1.0 / 60.0, p.naar(Vector3(q.x, 0.0, q.z)).lopen.kijk);
		const auto& d = p.b->voordek->paal();
		if (!d.er) {
			if (!p.b->voordek->heeft() && p.b->ligging(p.m()).thuis) thuis++;      // op zijn eigen plek maakt hij meteen vast, zonder te gooien
			continue;
		}
		std::hypot(d.wal.x - q.x, d.wal.z - q.z) < 0.35 ? raak++ : ander++;
	}
	kijk(alles > 1500 && raak + ander + thuis == alles, "bij elke paal van de kaart kan hij een lijn leggen (palen)", alles);
	kijk(ander < alles * 0.03, "en het is de paal waar hij naar kijkt; anders staat er een vlak naast (palen, waarvan een andere)", alles, ander);
}

/// Varend langs een paal midden op het water, met de knoppen.
void knoppen(Proef& p, bool voor) {
	// voorop is de spring het beste als hij erlangs vaart; achterop wordt het een landvast zodra de paal voorbij is
	const std::string eind = voor ? "voorop" : "achterop", spring = voor ? "voorspring" : "achterspring", land = voor ? "koplijn" : "achterlandvast";
	const int s = voor ? 1 : 2, l = voor ? 0 : 3;
	const double lx = voor ? 8.6 : -9.0, V = 2.0;
	p.zet(p.open.x, p.open.y, 1.1, V, lx, 0.6);
	const Vector3 pl = p.w().houding() * Vector3(lx + 7.0, 0.0, 3.6) + p.w().plek();
	p.b->vormen.push_back({Vector2(pl.x, pl.z), Vector2(pl.x, pl.z), 0.15, false});
	const auto tik = [&](bool vast, bool anders) {
		Invoer in = p.naar(pl);
		in.vastmaken = vast;
		in.gebruiken = anders;
		p.s.verder(1.0 / 60.0, in);
	};
	tik(false, false);
	kijk(p.s.meters().tros == "tros pakken", eind + ": " + p.s.meters().tros);
	tik(true, false);
	tik(false, false);
	Punt doel;
	kijk(p.s.meters().tros == "tros wegleggen" && !p.s.doel(doel), eind + ", de paal is nog te ver: " + p.s.meters().tros);
	int i = 0;
	while (i++ < 300 && !p.b->voordek->paal().er) tik(false, false);
	kijk(p.s.meters().tros == spring + " om de paal" && p.s.doel(doel), eind + ", hij komt eraan (m/s): " + p.s.meters().tros, p.w().vaart());
	for (int k = 0; k < 60 && p.m().dek->naar_schip(pl).x > lx - 1.0; k++) tik(false, false);
	tik(false, true);
	tik(false, false);
	const std::string na = p.s.meters().tros;
	const size_t touw = p.s.motorboten()[static_cast<size_t>(p.nr)].touwen.size();
	kijk(touw > 40 && !p.s.meters().tros_anders.empty(), eind + ", de tros is te zien (stukjes); gekozen: " + na + ", " + p.s.meters().tros_anders, static_cast<double>(touw));
	const double v = p.w().vaart();
	tik(true, false);
	const int nu = p.lijn(s).vast ? s : l;
	kijk(p.lijn(nu).vast && na == p.lijn(nu).naam + " om de paal" && p.lijn(nu).worp < 1.0, eind + ", gegooid terwijl hij vaart (m/s): " + p.s.meters().bericht, v);
	double meest = 0.0;
	for (int k = 0; k < 60 * 25; k++) tik(false, false), meest = std::fmax(meest, p.lijn(nu).spanning);
	kijk(p.lijn(nu).vast && meest > 5000.0 && p.w().vaart() < 0.4, eind + ", de lijn houdt hem (N, m/s)", meest, p.w().vaart());
	p.w().trossen.zet_alle(false);
	p.b->vormen.pop_back();
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	Proef p;
	if (!p.laad(map, 0)) return 1;
	p.b->windkracht = 0.0;
	p.b->zet_wind();
	for (const double v : {0.5, 1.5, 2.7}) remmen(p, 1, v, false);
	remmen(p, 2, 1.5, false);
	remmen(p, 2, 1.5, true);
	elke_paal(p);
	knoppen(p, true);
	knoppen(p, false);
	return mis;
}
