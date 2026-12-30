// Vastmaken aan een steiger, de kade of een paal, en weer losgooien. De lijnen trekken zoals in scripts/physics/neus_lijn.gd.
#include "langszij.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double STEIGER_HOOG = 0.45, PAAL_HOOG = 1.5;           // m boven het water
constexpr double BEREIK = 2.2, BEREIK_PAAL = 3.0, BEREIK_KOLK = 6.5;                // m van het oog tot de steiger of de paal: zo ver kun je een lijn leggen
constexpr double OEVER_STUK = 0.2, OEVER_LUS = 0.05;              // m: zo fijn zoeken we de oever, en zo hoog boven de grond ligt de lus
constexpr double STEIGER_V = 0.6, PAAL_V = 1.2;                  // m/s: sneller lukt het niet
constexpr double SLIP = 900.0;                                   // N: in de sluis slipt de lijn dan om de bolder, zo rem je er netjes mee af
constexpr double SPRING = 1.2;                                   // m langs de steiger naar buiten, anders schuift de boot heen en weer
constexpr double EA = 6.0e4, DEMP = 1500.0, KORT = 1.5;          // rekstijfheid (N), N per m/s, m
constexpr double ANKER = 8.0, DIEP = -1.6;                       // m: de lengte van de ankerlijn, en waar het anker op de bodem ligt
constexpr double HAAL = 0.15, HAAL_REK = 0.015;                    // m/s waarmee je de boot in de sluis naar de kant trekt, en hoe strak de lijn dan hooguit staat (m rek)
constexpr double SLIP_V = 1.5;                                   // m/s, zo hard laat je hem hooguit lopen
constexpr double INHAAL = 0.4, KNAPT = 2.0;                      // m/s waarmee je een slappe lijn inhaalt; m te ver: de boot is ergens anders neergezet

/// In de sluis leg je de lijn om een bolder en laat je hem slippen: dat kan ook als je nog wat vaart hebt.
double steiger_v(const std::vector<Landvast>& l) { return !l.empty() && l[0].vlak > 0.0 ? PAAL_V : STEIGER_V; }
}

/// De dichtste plek waar je kunt staan: een grasoever, een strandje, een kade. Daar steek je een pen in de grond of pak je wat er staat.
bool VletSpel::Binnen::oever_bij(const Vector2& p, double reik, Vector3& uit) const {
	if (plas.land_sdf(p.x, p.y) < -reik - 3.0 && !plas.op_route(p.x)) return false;
	for (double d = OEVER_STUK; d <= reik; d += OEVER_STUK) for (int i = 0; i < 16; i++) {
		const double h = GD_TAU * i / 16.0;
		const Vector2 q(p.x + std::cos(h) * d, p.y + std::sin(h) * d);
		if (!kaart.droog(q.x, q.y)) continue;
		uit = Vector3(q.x, kaart.op(q.x, q.y).hoogte + OEVER_LUS, q.y);
		return true;
	}
	return false;
}

/// Wat hier kan: 0 niets, 1 steiger, 2 paal. Vult lijnen met waar ze naartoe gaan.
int VletSpel::Binnen::zoek_wal(std::vector<Landvast>& uit) {
	uit.clear();
	const Basis stand = vlet.get_boat_basis();
	const Vector3 langs = stand * Vector3(1.0, 0.0, 0.0);
	const Vector2 vooruit = Vector2(langs.x, langs.z);
	const Vorm* paal = nullptr;
	double paal_ver = BEREIK_PAAL;
	// in een kolk gaan allebei de lijnen naar dezelfde kant, anders trek je de boot dwars tussen de muren vast
	double kant = 0.0;
	int nr = -1;
	for (const Vector3& oog : {boeg, hek_oog}) {
		const Vector3 w = stand * oog + vlet.pos;
		const int hier = plas.op_route(w.x) ? plas.route->sluizen.kolk(Vector2(w.x, w.z)) : -1;
		if (hier < 0) continue;
		const double af = plas.route->sluizen.opzij(hier, Vector2(w.x, w.z));
		if (absf(af) > absf(kant)) kant = af;
		nr = hier;
	}
	for (const Vector3& oog : {boeg, hek_oog}) {
		const Vector3 w = stand * oog + vlet.pos;
		const Vector2 p(w.x, w.z);
		const double bereik = nr >= 0 ? BEREIK_KOLK : BEREIK;
		double best = bereik;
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
			if (nr >= 0 && plas.route->sluizen.opzij(nr, v.a + r * t) * kant < 0.0) continue;
			best = ver;
			// ligt hij erlangs, dan gaat de lijn een stukje naar voren en naar achteren
			const double mee = r.dot(vooruit), schuin = absf(mee) > 0.7 ? SPRING * signf(mee) * signf(oog.x) : 0.0;
			const Vector2 q = v.a + r * clampf(t + schuin, 0.0, lang), af = p - (v.a + r * t);
			const double af_l = af.length();
			Vector2 rand = af_l > 0.01 ? q + af / af_l * v.r : q;
			double hoog = plas.peil(rand.x, rand.y, env.sim_time) + STEIGER_HOOG;      // achter de sluis ligt alles hoger
			const bool sluis = plas.op_route(p.x) && plas.route->sluizen.kade_bij(rand, hoog);
			const bool kolk = sluis && plas.route->sluizen.in_kolk(p);
			const Vector3 bolder = kolk ? plas.route->sluizen.bolder(p) : Vector3();
			if (kolk) rand = rand + r * (Vector2(bolder.x, bolder.z) - rand).dot(r);      // recht voor de bolder over de rand
			l = {oog, Vector3(rand.x, hoog, rand.y), 0.0, kolk ? maxf(0.4, rand.distance_to(p)) + 0.05 : 0.0, bolder};
		}
		if (best < bereik) uit.push_back(l);
	}
	if (nr >= 0 && !uit.empty()) {      // een van de twee moet je wel van dichtbij kunnen omleggen
		double dichtbij = BEREIK_KOLK;
		for (const Landvast& l : uit) dichtbij = minf(dichtbij, l.vlak);
		if (dichtbij > BEREIK) uit.clear();
	}
	int soort = uit.empty() ? 0 : 1;
	if (soort == 0 && paal != nullptr) {
		soort = 2;
		uit.push_back({boeg, Vector3(paal->a.x, plas.peil(paal->a.x, paal->a.y, env.sim_time) + PAAL_HOOG, paal->a.y), 0.0, 0.0, Vector3()});
	}
	if (soort == 0 && nr < 0) {      // een vlet kan overal een landvast kwijt (Victor, 2026-12-30), liefst iets naar voren en naar achteren
		for (const Vector3& oog : {boeg, hek_oog}) {
			const Vector3 w = stand * oog + vlet.pos;
			const Vector2 p(w.x, w.z), verder = p + vooruit * (SPRING * signf(oog.x));
			Vector3 wal;
			if (!(oever_bij(verder, BEREIK, wal) && p.distance_to(Vector2(wal.x, wal.z)) < BEREIK + SPRING) && !oever_bij(p, BEREIK, wal)) continue;
			uit.push_back({oog, wal, 0.0, 0.0, Vector3()});
		}
		soort = uit.empty() ? 0 : 1;
	}
	for (Landvast& l : uit) l.hand = l.wal.y - (stand * l.oog + vlet.pos).y;
	for (Landvast& l : uit) l.lang = maxf(soort == 2 ? KORT : 0.4, (stand * l.oog + vlet.pos).distance_to(l.wal) + 0.05);
	return soort;
}

/// Wat er nu meteen kan, dus ook niet te snel.
int VletSpel::Binnen::kan_vast() {
	if (const boten::Wachtschip* schip = aan_stuur >= 0 ? motorboten[aan_stuur].boot->wachtschip() : nullptr) {      // de Avontuur in een kolk; je eigen vlet ligt ergens anders
		const Vector2 ik(schip->plek().x, schip->plek().z);
		return plas.op_route(ik.x) && plas.route->sluizen.in_kolk(ik) && !schip->vast && schip->trossen.aantal_vast() == 0 ? 1 : 0;
	}
	const double v = std::sqrt(vlet.u * vlet.u + vlet.v * vlet.v);
	if (vast != 0 || v > PAAL_V) return 0;
	if (ponton.wil_anker()) return 3;
	std::vector<Landvast> l;
	const int soort = zoek_wal(l);
	return soort == 1 && v > steiger_v(l) ? 0 : soort;
}

void VletSpel::Binnen::wissel_vast() {
	if (sleper >= 0) {
		meters.bericht = slepen->los_van(Slepen::EIGEN);
		return;
	}
	if (langszij->vast(Slepen::EIGEN)) {
		meters.bericht = langszij->los(Slepen::EIGEN);
		return;
	}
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
		landvasten = {{boeg, Vector3(neus.x, DIEP, neus.z), ANKER, 0.0, Vector3()}};
		return ponton.roep("Anker zakt");
	}
	if (const int id = soort == 0 && slepen->leeg(Slepen::EIGEN) ? langszij->zoek(Slepen::EIGEN) : -1; id >= 0) meters.bericht = langszij->maak_vast(Slepen::EIGEN, id);
	else if (soort == 0 && !slepen->leeg(Slepen::EIGEN)) meters.bericht = slepen->los(Slepen::EIGEN);
	else if (const auto k = soort == 0 ? slepen->kies(Slepen::EIGEN, false) : Slepen::Keus(); k.id >= 0) meters.bericht = slepen->haak(k.voor, k.id);
	else if (soort == 0) meters.bericht = "Hier kun je niet vastmaken";
	else if (v > (soort == 2 ? PAAL_V : steiger_v(l))) meters.bericht = "Te snel om vast te maken";
	else {
		vast = soort;
		landvasten = l;
		meters.bericht = soort == 2 ? "Vast aan de paal" : l[0].vlak > 0.0 ? "Vast. Je houdt de lijnen in de hand" : "Vastgemaakt";
	}
}

/// Voor elke rekenstap: de kracht van elke lijn die strak staat, in de vorm van BoatPhysics.trek.
void VletSpel::Binnen::trek_lijnen() {
	Variant uit = Variant::lijst({});
	const Basis stand = vlet.get_boat_basis();
	const Vector3 snel = vlet.get_world_velocity();
	bool strak = false;
	meters.lijnen.clear();
	if (!landvasten.empty() && landvasten[0].vlak > 0.0) {
		std::vector<double> boven;
		for (const Landvast& l : landvasten) boven.push_back(l.wal.y - (stand * l.oog + vlet.pos).y);
		houd_lijnen(boven);
	}
	for (Landvast& l : landvasten) {
		const Vector3 arm = stand * l.oog, r = l.wal - (arm + vlet.pos);
		const boten::Omleiding::Pad pad = l.om.volg(vast == 2 ? &palen : nullptr, arm + vlet.pos, l.wal);      // van paal tot paal is er ruimte om te draaien; aan een steiger niet
		const double d = pad.lang;
		if (l.vlak > 0.0) {      // de bemanning haalt hem rustig binnen, tot de boot langs de kant ligt
			if (d < std::hypot(l.vlak, l.hand) + HAAL_REK && absf(l.hand - r.y) < 0.02) l.vlak = maxf(0.4, l.vlak - HAAL * STAP);
			l.lang = std::hypot(l.vlak, l.hand);
		}
		if (d > l.lang + KNAPT) {
			vast = 0;
			landvasten.clear();
			uit = Variant::lijst({});
			break;
		}
		strak = strak || d > l.lang - 1.0;
		if (vast == 2 && d < l.lang) l.lang = maxf(KORT, l.lang - INHAAL * STAP);
		if (d <= l.lang) continue;
		const Vector3 v(snel.x + vlet.r * arm.z, 0.0, snel.z - vlet.r * arm.x), n = pad.bij_a;
		double veer = EA / maxf(l.lang, KORT) * (d - l.lang);
		if (l.vlak > 0.0 && veer > SLIP) {
			l.vlak += minf((veer - SLIP) / veer * (d - l.lang), SLIP_V * STAP);
			veer = SLIP;
		}
		uit.append(Variant::lijst({l.oog, n * (veer + clampf(-DEMP * v.dot(n), -veer, veer))}));
	}
	const Vector2 stroom = plas.stroom(Vector2(vlet.pos.x, vlet.pos.z), env.sim_time);
	if (stroom.length() > 0.0) uit.append(Variant::lijst({Vector3(0.6 * std::sin(env.sim_time * 0.8), 0.0, 0.0), Vector3(stroom.x, 0.0, stroom.y)}));      // niet precies in het midden: hij draait ook wat
	vlet.trek = uit;
	invoer["anker"] = vast == 3;      // voor het ankeren bij een ponton (lessen/les_stand.cpp)
	invoer["lijn_strak"] = vast == 3 && strak;
}

}  // namespace vletspel
