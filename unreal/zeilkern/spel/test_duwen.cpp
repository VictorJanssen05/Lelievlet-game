// Duwen met een motorboot, en een boot zonder schipper midden op het water: die ligt nergens aan vast en moet dus opzij gaan.
#include "test_botsen.h"

using namespace vletspel;

namespace {
/// Haaks met de boeg tegen de zij van de Avontuur, vol gas. Hoeveel meter schuift de boeg langs de romp, en hoe ver gaat de Avontuur opzij?
void haaks(Proef& p, const char* wie, double langs, double bft, double wind, double hoek = 0.0) {
	p.leeg({}, bft, wind);
	p.vlet(80.0, 80.0, 0.0, 0.0, false);
	boten::Motorboot& a = p.motor("avontuur", 0.0, 0.0, 90.0);
	const auto& mp = p.b.motorboten[static_cast<size_t>(p.nr(wie))];
	const double boeg = mp.voor;
	boten::Motorboot& d = p.motor(wie, langs, 2.0 + boeg + 1.0, hoek);      // boeg naar het noorden
	const auto plek = [&] {      // van zijn boeg, langs de Avontuur
		const Vector3 q = d.houding() * Vector3(boeg, 0.0, 0.0) + d.plek() - a.plek();
		return q.dot(a.houding().kolom(0));
	};
	d.vast = false;
	double eerst = 1e9, verst = 0.0, draai = 0.0;
	const Vector3 was = a.plek();
	for (int i = 0; i < 20 * 60; i++) {
		a.vast = false;
		a.iemand = true;      // zoals wanneer een ander aan het roer staat
		p.in.gas = 1.0;
		// de schipper houdt hem haaks
		const double scheef = wrapf(d.koers() - a.koers() + GD_PI * 0.5 - deg_to_rad(hoek), -GD_PI, GD_PI);
		p.in.roer = clampf(-2.0 * scheef - 1.0 * d.draait(), -1.0, 1.0);
		p.s.verder(DT, p.in);
		if (i > 5 * 60 && eerst > 1e8) eerst = plek();
		if (eerst < 1e8) verst = std::fmax(verst, std::fabs(plek() - eerst)), draai = std::fmax(draai, std::fabs(scheef));
	}
	std::printf("%s langs %.1f wind %.0f hoek %.0f: glijdt %.2f m, scheef %.0f graden, Avontuur %.2f m opzij\n", wie, langs, bft, hoek, verst, rad_to_deg(draai), (a.plek() - was).length());
	p.meld(verst < 0.5, "haaks duwen: de boeg blijft staan (m langs de romp, graden scheef)", verst, rad_to_deg(draai));
}

/// Een boot die iemand midden op het water achterliet: hij moet meegaan met een duw, naar gewicht, en daarna weer stil komen te liggen.
void zwerver(Proef& p, const char* wie, const char* duwer) {
	p.leeg({}, 0.0, 270.0);
	p.vlet(80.0, 80.0, 0.0, 0.0, false);
	boten::Motorboot& z = p.motor(wie, 0.0, 0.0, 90.0);
	const double breed = p.b.motorboten[static_cast<size_t>(p.nr(wie))].breed;
	p.b.aan_stuur = -1;
	p.stap(1.0);
	const bool lag = z.vast;
	const Vector3 was = z.plek();
	boten::Motorboot& d = p.motor(duwer, 0.0, breed + p.b.motorboten[static_cast<size_t>(p.nr(duwer))].voor + 6.0, 0.0);
	double hardst = 0.0;
	p.in.gas = 1.0;
	p.stap(15.0, [&] { hardst = std::fmax(hardst, z.vaart()); });
	const double weg = (z.plek() - was).length();
	p.b.leg_motorboot(p.b.motorboten[static_cast<size_t>(p.nr(duwer))]);
	p.b.aan_stuur = -1;
	p.in = Invoer();
	p.stap(90.0);
	std::printf("%s tegen losse %s: %.2f m in 15 s, hoogstens %.2f m/s, stak %.3f m\n", duwer, wie, weg, hardst, p.diep);
	p.meld(lag && weg > 1.0 && p.diep < 0.05, "een lege boot op open water gaat opzij (m, m/s)", weg, hardst);
	p.meld(z.vaart() < 0.5 * hardst, "en komt daarna tot rust (m/s, m)", z.vaart(), (z.plek() - was).length());
}

/// Vlak bij een paal, maar zonder landvasten: dan houdt niets hem. Aan zijn eigen steiger houden de lijnen hem wel.
void bij_een_paal(Proef& p, const char* wie) {
	const auto& mp = p.b.motorboten[static_cast<size_t>(p.nr(wie))];
	p.leeg({{Vector2(4.0, -mp.breed - 1.0), Vector2(4.0, -mp.breed - 1.0), 0.15}}, 0.0, 270.0);
	p.vlet(80.0, 80.0, 0.0, 0.0, false);
	p.meld(mp.boot->vast && p.b.aan_lijnen(mp), "op zijn eigen plek houden landvasten hem", mp.boot->vast);
	boten::Motorboot& z = p.motor(wie, 0.0, 0.0, 90.0);
	p.b.aan_stuur = -1;
	p.stap(1.0);
	const bool lag = z.vast;
	const Vector3 was = z.plek();
	p.motor("baldur", -0.5, mp.breed + p.b.motorboten[static_cast<size_t>(p.nr("baldur"))].voor + 2.0, 0.0);
	p.in.gas = 1.0;
	p.stap(20.0);
	p.meld(lag && (z.plek() - was).length() > 1.0, "vlak bij een paal zonder landvasten gaat hij opzij (m)", (z.plek() - was).length());
}
}  // namespace

int test_duwen(VletSpel& s) {
	Proef p(s);
	for (const char* wie : {"baldur", "thor", "rib"}) for (const double langs : {0.0, 6.0}) haaks(p, wie, langs, 0.0, 270.0);
	haaks(p, "baldur", 0.0, 4.0, 270.0);
	for (const double hoek : {15.0, 25.0}) haaks(p, "baldur", 0.0, 0.0, 270.0, hoek);
	zwerver(p, "thor", "baldur");
	zwerver(p, "thor", "rib");
	zwerver(p, "rib", "thor");
	zwerver(p, "avontuur", "thor");
	for (const char* wie : {"thor", "rib"}) bij_een_paal(p, wie);
	return p.mis;
}
