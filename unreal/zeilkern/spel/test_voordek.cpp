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

/// Zet hem voor elke paal en elke bolder van de kaart: hij kan er een lijn omheen leggen als hij ernaar kijkt.
void elke_paal(Proef& p) {
	std::vector<Paalplek> lijst(std::begin(PALEN), std::end(PALEN));
	lijst.insert(lijst.end(), std::begin(BOLDERS), std::end(BOLDERS));
	int alles = 0, raak = 0, ander = 0, thuis = 0;
	for (const Paalplek& q : lijst) {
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
	kijk((p.s.meters().tros == spring + " om de paal zodra het kan" || p.s.meters().tros == land + " om de paal zodra het kan") && p.s.doel(doel), eind + ", de paal is nog te ver: " + p.s.meters().tros);
	int i = 0;
	while (i++ < 300 && (p.s.meters().tros.find("zodra") != std::string::npos || p.s.meters().tros.find(spring))) tik(false, false);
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
/// Drie palen naast elkaar: bladeren, een paal kiezen die nog te ver is, en vanzelf gooien als hij dichtbij komt. Daarna strakker en losser.
void kiezen(Proef& p) {
	p.zet(p.open.x, p.open.y, 0.4, 1.5, 8.6, 0.6);
	Vector3 paal[3];
	const size_t eerst = p.b->vormen.size();
	for (int i = 0; i < 3; i++) {
		paal[i] = p.w().houding() * Vector3(12.6 + 2.0 * i, 0.0, 3.8) + p.w().plek();
		p.b->vormen.push_back({Vector2(paal[i].x, paal[i].z), Vector2(paal[i].x, paal[i].z), 0.15, false});
	}
	const auto tik = [&](bool vast, int kies, double strak) {
		Invoer in = p.naar(paal[0]);
		in.vastmaken = vast;
		in.kies = kies;
		in.strak = strak;
		p.s.verder(1.0 / 60.0, in);
	};
	const auto welke = [&] {
		Punt q;
		if (p.s.doel(q)) for (int i = 0; i < 3; i++) if (std::hypot(q.x - paal[i].x, q.z - paal[i].z) < 0.1) return i;
		return -1;
	};
	tik(false, 0, 0.0);
	tik(true, 0, 0.0);
	tik(false, 0, 0.0);
	const int a = welke();
	kijk(a == 0 && p.s.keuzes().size() == 2 && p.s.meters().tros_kies, "hij kiest waar hij naar kijkt; de andere palen staan er ook bij", a, static_cast<double>(p.s.keuzes().size()));
	tik(false, -1, 0.0);      // tegen de klok in: verder naar voren
	const int c = welke();
	for (int i = 0; i < 30; i++) tik(false, 0, 0.0);
	kijk(c == 1 && welke() == 1, "met de knop een paal verder, en die blijft het terwijl hij naar de eerste kijkt", c, welke());
	tik(false, 1, 0.0);
	const int terug = welke();
	tik(false, -1, 0.0);
	tik(false, -1, 0.0);
	kijk(terug == 0 && welke() == 2, "en terug, en twee verder", terug, welke());
	tik(true, 0, 0.0);
	const bool wacht = p.b->voordek->heeft() && p.s.meters().tros == "toch niet gooien";
	int beeld = 0;
	while (beeld++ < 900 && p.w().trossen.aantal_vast() == 0) tik(false, 0, 0.0);
	const int nr = p.lijn(0).vast ? 0 : 1;
	kijk(wacht && p.lijn(nr).vast && std::hypot(p.lijn(nr).wal.x - paal[2].x, p.lijn(nr).wal.z - paal[2].z) < 0.1, "hij wacht, en gooit vanzelf om de gekozen paal (s): " + p.s.meters().bericht, beeld / 60.0);
	for (int i = 0; i < 60 * 40; i++) tik(false, 0, 0.0);      // tot het schip stilhangt
	p.m().dek->lok = Vector3(p.lijn(nr).bolder.x - 0.5, p.m().hut->top(p.lijn(nr).bolder.x - 0.5, p.lijn(nr).bolder.z * 0.7), p.lijn(nr).bolder.z * 0.7);
	p.b->draag(1.0, 0.0);
	tik(false, 0, 0.0);
	tik(false, 0, 0.0);
	const double lang = p.lijn(nr).lengte;
	kijk(p.s.meters().lijn_m > 0.0, "bij de bolder ziet hij hoe lang de lijn is (m): " + p.s.meters().bolder, p.s.meters().lijn_m);
	for (int i = 0; i < 60 * 4; i++) tik(false, 0, -1.0);
	const double los = p.lijn(nr).lengte;
	for (int i = 0; i < 60 * 10; i++) tik(false, 0, 0.0);
	kijk(std::fabs(los - lang - 3.2) < 0.2 && std::fabs(p.lijn(nr).lengte - los) < 0.15, "vier tellen vieren maakt hem ruim drie meter langer, en zo blijft hij (m)", los - lang, p.lijn(nr).lengte - los);
	// een stil schip met de paal vijf meter naast de bolder: met de hand naar de kant trekken
	p.zet(p.open.x, p.open.y, 0.4, 0.0, 9.0, 1.0);
	const Vector3 bo = p.lijn(1).thuis_bolder, ver_weg = p.w().houding() * Vector3(bo.x, 0.0, 6.6) + p.w().plek();
	p.w().leg_om(1, Vector3(ver_weg.x, 1.1, ver_weg.z), 0.12);
	const auto ver = [&] { const Vector3 u = p.w().houding() * p.lijn(1).uit + p.w().plek(); return std::hypot(u.x - ver_weg.x, u.z - ver_weg.z); };
	for (int i = 0; i < 60; i++) tik(false, 0, 0.0);
	const double voor = ver();
	double meest = 0.0;
	for (int i = 0; i < 60 * 60 && ver() > voor - 2.5; i++) tik(false, 0, 1.0), meest = std::fmax(meest, p.lijn(1).spanning);
	kijk(ver() < voor - 2.0 && meest < 4000.0, "strakker: de lijn wordt korter en trekt het schip naar de paal (m dichterbij, meeste N)", voor - ver(), meest);
	p.w().trossen.zet_alle(false);
	p.b->vormen.resize(eerst);
}

/// De Avontuur gaat alleen aan een paal of een bolder, een vlet kan overal.
void waaraan(Proef& p) {
	int kades = 0, fout = 0, vast = 0;
	for (double x = -760.0; x < -480.0; x += 6.0) for (double z = -120.0; z < 260.0; z += 6.0) {
		if (p.b->plas.land_sdf(x, z) > -2.5 || p.b->plas.land_sdf(x, z) < -6.0) continue;
		p.zet(x, z, 0.3, 0.0, 8.6, 0.0);
		kades++;
		const boten::Ligging& l = p.b->ligging(p.m());
		if (l.kant == 0.0 || l.thuis) continue;
		vast++;
		for (int i = 0; i < 4; i++) {
			if (!l.er[i]) continue;
			double dicht = 1e9;
			for (const Paalplek& q : PALEN) dicht = std::fmin(dicht, std::hypot(q.x - l.wal[i].x, q.z - l.wal[i].z));
			for (const Paalplek& q : BOLDERS) dicht = std::fmin(dicht, std::hypot(q.x - l.wal[i].x, q.z - l.wal[i].z));
			for (const auto& t : p.w().trossen.lijnen) dicht = std::fmin(dicht, std::hypot(t.thuis_wal.x - l.wal[i].x, t.thuis_wal.z - l.wal[i].z));
			for (const auto& v : p.b->vormen) if (!v.boot && v.a.distance_to(v.b) < 0.01) dicht = std::fmin(dicht, std::hypot(v.a.x - l.wal[i].x, v.a.y - l.wal[i].z));
			if (dicht > 0.1) fout++;
		}
	}
	kijk(kades > 50 && vast > 10 && vast < kades && fout == 0, "de Avontuur: overal langs de kant geprobeerd, alleen vast aan een paal of bolder (plekken, daarvan met een paal)", kades, vast);
	int oevers = 0, kan = 0;
	p.b->te_voet = false;
	for (int i = 0; i < 360; i++) {      // vanuit het midden naar de oever toe
		const double h = i * GD_TAU / 360.0;
		double d = 0.0;
		while (d < 1500.0 && !p.b->kaart.droog(p.open.x + std::cos(h) * d, p.open.y + std::sin(h) * d)) d += 0.5;
		if (d >= 1500.0) continue;
		oevers++;
		p.b->vlet.pos = Vector3(p.open.x + std::cos(h) * (d - 4.0), 0.0, p.open.y + std::sin(h) * (d - 4.0));
		p.b->vlet.yaw = -h;
		p.b->vlet.u = p.b->vlet.v = 0.0;
		std::vector<Landvast> l;
		if (p.b->zoek_wal(l) != 0) kan++;
	}
	kijk(oevers > 200 && kan == oevers, "een vlet kan overal een landvast kwijt (oevers, gelukt)", oevers, kan);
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
	kiezen(p);
	waaraan(p);
	return mis;
}
