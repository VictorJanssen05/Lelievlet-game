// Vastmaken aan een steiger, de kade of een paal, en weer losgooien. De lijnen trekken zoals in scripts/physics/neus_lijn.gd.
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr double STEIGER_HOOG = 0.45, PAAL_HOOG = 1.5;           // m boven het water
constexpr double BEREIK = 2.2, BEREIK_PAAL = 3.0;                // m van het oog tot de steiger of de paal: zo ver kun je een lijn leggen
constexpr double STEIGER_V = 0.6, PAAL_V = 1.2;                  // m/s: sneller lukt het niet
constexpr double SPRING = 1.2;                                   // m langs de steiger naar buiten, anders schuift de boot heen en weer
constexpr double EA = 6.0e4, DEMP = 1500.0, KORT = 1.5;          // rekstijfheid (N), N per m/s, m
constexpr double ANKER = 8.0, DIEP = -1.6;                       // m: de lengte van de ankerlijn, en waar het anker op de bodem ligt
constexpr double INHAAL = 0.4, KNAPT = 2.0;                      // m/s waarmee je een slappe lijn inhaalt; m te ver: de boot is ergens anders neergezet
}

/// Wat hier kan: 0 niets, 1 steiger, 2 paal. Vult lijnen met waar ze naartoe gaan.
int VletSpel::Binnen::zoek_wal(std::vector<Landvast>& uit) {
	uit.clear();
	const Basis stand = vlet.get_boat_basis();
	const Vector3 langs = stand * Vector3(1.0, 0.0, 0.0);
	const Vector2 vooruit = Vector2(langs.x, langs.z);
	const Vorm* paal = nullptr;
	double paal_ver = BEREIK_PAAL;
	for (const Vector3& oog : {boeg, hek_oog}) {
		const Vector3 w = stand * oog + vlet.pos;
		const Vector2 p(w.x, w.z);
		double best = BEREIK;
		Landvast l;
		for (const Vorm& v : vormen) {
			const Vector2 d = v.b - v.a;
			const double lang = d.length();
			if (lang < 0.01) {
				const double ver = p.distance_to(v.a);
				if (oog.x > 0.0 && ver < paal_ver) {
					paal_ver = ver;
					paal = &v;
				}
				continue;
			}
			const Vector2 r = d / lang;
			const double t = clampf((p - v.a).dot(r), 0.0, lang), ver = p.distance_to(v.a + r * t) - v.r;
			if (lang < 1.5 || ver >= best) continue;
			best = ver;
			// ligt hij erlangs, dan gaat de lijn een stukje naar voren en naar achteren
			const double mee = r.dot(vooruit), schuin = absf(mee) > 0.7 ? SPRING * signf(mee) * signf(oog.x) : 0.0;
			const Vector2 q = v.a + r * clampf(t + schuin, 0.0, lang), af = p - (v.a + r * t);
			const double af_l = af.length();
			const Vector2 rand = af_l > 0.01 ? q + af / af_l * v.r : q;
			l = {oog, Vector3(rand.x, STEIGER_HOOG, rand.y), 0.0};
		}
		if (best < BEREIK) uit.push_back(l);
	}
	int soort = uit.empty() ? 0 : 1;
	if (soort == 0 && paal != nullptr) {
		soort = 2;
		uit.push_back({boeg, Vector3(paal->a.x, PAAL_HOOG, paal->a.y), 0.0});
	}
	for (Landvast& l : uit) l.lang = maxf(soort == 2 ? KORT : 0.4, (stand * l.oog + vlet.pos).distance_to(l.wal) + 0.05);
	return soort;
}

/// Wat er nu meteen kan, dus ook niet te snel.
int VletSpel::Binnen::kan_vast() {
	const double v = std::sqrt(vlet.u * vlet.u + vlet.v * vlet.v);
	if (vast != 0 || v > PAAL_V) return 0;
	if (ponton.wil_anker()) return 3;
	std::vector<Landvast> l;
	const int soort = zoek_wal(l);
	return soort == 1 && v > STEIGER_V ? 0 : soort;
}

void VletSpel::Binnen::wissel_vast() {
	if (sleper >= 0) return wissel_sleep();
	if (vast != 0) {
		if (vast == 3 && ponton.bezig()) ponton.roep("Anker op!");
		meters.bericht = vast == 3 ? "Anker op! Je vaart weer vrij" : "Los!";
		vast = 0;
		landvasten.clear();
		return;
	}
	std::vector<Landvast> l;
	const int soort = zoek_wal(l);
	const double v = std::sqrt(vlet.u * vlet.u + vlet.v * vlet.v);
	if (ponton.wil_anker()) {      // bij het ankeren laat dezelfde toets het anker zakken
		if (v > PAAL_V) return ponton.roep("Je gaat te hard om te ankeren");
		const Vector3 neus = vlet.get_boat_basis() * boeg + vlet.pos;
		vast = 3;
		landvasten = {{boeg, Vector3(neus.x, DIEP, neus.z), ANKER}};
		return ponton.roep("Anker zakt");
	}
	if (soort == 0) meters.bericht = "Hier kun je niet vastmaken";
	else if (v > (soort == 2 ? PAAL_V : STEIGER_V)) meters.bericht = "Te snel om vast te maken";
	else {
		vast = soort;
		landvasten = l;
		meters.bericht = soort == 2 ? "Vast aan de paal" : "Vastgemaakt";
	}
}

/// Voor elke rekenstap: de kracht van elke lijn die strak staat, in de vorm van BoatPhysics.trek.
void VletSpel::Binnen::trek_lijnen() {
	Variant uit = Variant::lijst({});
	const Basis stand = vlet.get_boat_basis();
	const Vector3 snel = vlet.get_world_velocity();
	bool strak = false;
	for (Landvast& l : landvasten) {
		const Vector3 arm = stand * l.oog, r = l.wal - (arm + vlet.pos);
		const double d = r.length();
		if (d > l.lang + KNAPT) {
			vast = 0;
			landvasten.clear();
			uit = Variant::lijst({});
			break;
		}
		strak = strak || d > l.lang - 1.0;
		if (vast == 2 && d < l.lang) l.lang = maxf(KORT, l.lang - INHAAL * STAP);
		if (d <= l.lang) continue;
		const Vector3 v(snel.x + vlet.r * arm.z, 0.0, snel.z - vlet.r * arm.x), n = r / d;
		const double veer = EA / maxf(l.lang, KORT) * (d - l.lang);
		uit.append(Variant::lijst({l.oog, n * (veer + clampf(-DEMP * v.dot(n), -veer, veer))}));
	}
	vlet.trek = uit;
	invoer["anker"] = vast == 3;      // voor het ankeren bij een ponton (lessen/les_stand.cpp)
	invoer["lijn_strak"] = vast == 3 && strak;
}

}  // namespace vletspel
