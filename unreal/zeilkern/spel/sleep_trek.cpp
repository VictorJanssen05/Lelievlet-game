// Wat elke sleeplijn trekt, met van elke boot zijn echte gewicht (slepen.h). De kracht in een lijn staat in boten/sleep.cpp.
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"
#include "vrij.h"

namespace vletspel {

namespace {
constexpr double NET_RUK = 4.0, NET_WEG = 25.0;      // m/s2, harder rukt die lijn niet; en m rek voor we denken dat de boot is teruggezet: hapert de wifi, dan blijft zijn plek even achter
constexpr double NET_DEMP = 0.9;                      // van kritisch
constexpr double NET_VEER = 3.0;                      // (rad/s)2: een lichte boot die een ander uitrekent hangt aan een rekbaarder lijn, anders gaat hij door de vertraging slingeren
constexpr double UITGEDREVEN = 0.15;                  // m/s: dan is een losgegooide boot uitgedreven
constexpr double ZEIL_EA = 6.0e4, ZEIL_SLIP = 900.0;      // N: de lijn achter een zeilboot, en de voorste houdt niet meer dan de slag om de klamp; een aanname
constexpr double WEG_S = 2.0;                         // s dat een boot te ver weg mag lijken voor we de lijn opgeven
}

// ------------------------------------------------------------------ natuurkunde

double VletSpel::Binnen::Slepen::kg(int id) const {
	constexpr double ZEILBOOT = 900.0;      // een vlet met tuig en bemanning
	double som = 0.0;
	for (int n = 0; id >= 0 && n < KETEN; n++, id = erachter(id)) som += id >= MOTOR && id < VRIJ ? b.motorboten[static_cast<size_t>(id - MOTOR)].kg : ZEILBOOT;
	return som;
}

void VletSpel::Binnen::Slepen::duw(int id, const Vector3& oog, const Vector3& f) {
	id %= ACHTER;
	if (id == EIGEN) b.vlet.trek.append(Variant::lijst({oog, f}));
	else if (id < VRIJ) b.motorboten[static_cast<size_t>(id - MOTOR)].boot->sleeplijn.append(Variant::lijst({oog, f}));
	else if (id < LIGGER) b.vrij->boten[static_cast<size_t>(id - VRIJ)].schipper.boot.duw(Vector2(f.x, f.z), oog.x);
	else if (const auto z = zwervers.find(id - LIGGER); id < SPELER && z != zwervers.end()) z->second.boot.duw(Vector2(f.x, f.z), oog.x);
}

/// Een rekenstap van de lijn achter deze boot. Wie de voorste boot uitrekent, rekent de lijn uit; vaart een ander de achterste, dan stuurt hij hem
/// hoe hard het trekt. Rekent niemand de voorste uit (die ligt stil), dan doet de achterste het.
void VletSpel::Binnen::Slepen::trek_lijn(int voor) {
	const int id = erachter(voor);
	if (id < 0) return;
	boten::Sleep& sleep = lijn(voor);
	const int daar = kind(voor);      // met de kant van het schip waar deze lijn aan zit
	const bool hij = b.samen->reken_ik(id), ik = b.samen->reken_ik(voor) || (hij && b.samen->van_niemand(voor));
	if (hij && id >= LIGGER && zwervers.count(id - LIGGER) == 0 && b.ligplaatsen->te_zien(id - LIGGER)) maak_los(id);      // overgenomen van een ander
	boten::Sleep::Link& l = sleep.links[0];
	boten::Sleepling a, s;
	Vector3 va, v;
	if (!ik && !hij) {
		l.f = 0.0;
		if (haal(voor, a, va) && haal(daar, s, v, true)) l.om.volg(sleep.palen, a.stand * a.hek + a.plek, s.stand * s.boeg + s.plek);      // voor het beeld
		return;
	}
	if (!haal(voor, a, va)) return ik ? los_lijn(voor) : void();
	if (!haal(daar, s, v, true)) return hij ? los_lijn(voor) : void();
	if (!ik) {
		const Vector3 f = b.samen->trekt_aan(voor);
		l.f = f.length();
		l.d = l.om.volg(sleep.palen, a.stand * a.hek + a.plek, s.stand * s.boeg + s.plek).lang;
		l.lang = maxf(l.lang, l.d);
		return duw(id, s.boeg, f);
	}
	if (!hij) zet_schaduw(voor, s, v);
	boten::Sleep nu = sleep;
	const bool motor = voor >= MOTOR && voor < VRIJ;
	if (!motor) nu.ea = ZEIL_EA, nu.slip = ZEIL_SLIP;
	if (!motor || aan_achter(voor)) nu.hek_x = a.hek.x;      // de lijn zit aan het uiteinde zelf
	if (achter_wie(voor) >= 0) nu.slip = 0.0;      // midden in een sleep ligt hij belegd
	if (!hij) {
		const double m = kg(id);
		nu.ea = minf(nu.ea, m * sleep.links[0].lang * NET_VEER);
		nu.demp = maxf(nu.demp, 2.0 * NET_DEMP * m * std::sqrt(NET_VEER));
		nu.ver = 1.0 + NET_WEG / sleep.links[0].lang;
	}
	nu.beting = a.hek;
	if (achter_wie(voor) >= 0) til_over(voor, v, nu);
	std::vector<boten::Sleep::Kracht> k;
	Vector3 f = nu.stap(a.stand, a.plek, {s}, k, STAP);
	if (nu.links.empty()) {      // teruggezet, of zijn plek komt door haperende wifi of overstappen een tel te laat: dan trekt er even niets
		sleep.links[0].f = 0.0;
		return (weg_t[voor] += STAP) > WEG_S ? los_lijn(voor) : void();
	}
	weg_t.erase(voor);
	if (const double meest = kg(id) * NET_RUK; !hij && nu.links[0].f > meest) {
		f *= meest / nu.links[0].f;
		k[0].boeg *= meest / nu.links[0].f;
		nu.links[0].f = meest;
	}
	sleep.links = nu.links;
	duw(voor, a.hek, f);
	if (hij) duw(id, s.boeg, k[0].boeg);
	else duw_schaduw(voor, k[0].boeg);
}

void VletSpel::Binnen::Slepen::trek() {
	if (b.sleper >= 0 && b.vast != 0) laat_los(EIGEN);      // hij is aan de kant vastgemaakt
	std::erase_if(schaduw, [&](const auto& q) { return leeg(q.first) || b.samen->reken_ik(erachter(q.first)); });
	for (Motorplek& m : b.motorboten) m.boot->sleeplijn = Variant::lijst({});
	for (size_t i = 0; i < b.motorboten.size(); i++) trek_lijn(MOTOR + static_cast<int>(i));
	std::vector<int> wie;
	for (const auto& [voor, s] : zeilers) wie.push_back(voor);
	for (const int voor : wie) trek_lijn(voor);
	if (b.sleper >= 0) b.invoer["free_helm"] = b.aan_stuur >= 0 || b.te_voet;      // niemand aan het roer: hij kan gaan slingeren
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		boten::Motorboot& m = *b.motorboten[i].boot;
		b.motorboten[i].geduwd += STAP;
		const int id = MOTOR + static_cast<int>(i);
		if (b.motorboten[i].volgt || !b.samen->reken_ik(id)) {
			m.drijft = false;
			continue;
		}
		m.sleept = !leeg(id) && !m.vast;
		if (achter_wie(id) >= 0) {
			if (m.vast) maak_los(id);
			m.drijft = true;
		} else if (m.drijft && m.vaart() < UITGEDREVEN && b.motorboten[i].geduwd > DUW_NA) m.drijft = false;
	}
}

}  // namespace vletspel
