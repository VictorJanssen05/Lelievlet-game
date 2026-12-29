// De plekken en deuken van een boot bijhouden terwijl je vaart of eraan klust.
#include "boot_schade.h"

#include "plaats.h"

namespace eigen {

namespace {
constexpr double STOOK_T = 4.0, KOEL_T = 16.0;      // s stoken tot het staal gloeit, en s tot het weer koud is
constexpr double BIJ_ELKAAR = 0.30;                 // m: hierbinnen is het dezelfde plek
constexpr int KLEINST = 40;                         // vakjes: een kleinere plek laat de romp hier niet toe

bool gelijk(double a, double b) { return std::fabs(a - b) < 1e-6; }
bool zelfde(const Plaats& a, const Plaats& b) { return ver(a, b) < 1e-6; }
}

void BootSchade::neem_over(const Schade& s) {
	std::vector<Bezit> oud;
	oud.swap(bezit);
	for (const SchadePlek& p : s.plekken) {
		bool er = false;
		for (Bezit& q : oud) {
			if (!q.k || q.k->d.id != p.id || !gelijk(q.k->d.ernst, p.ernst) || q.k->d.stap != p.stap) continue;
			bezit.push_back(std::move(q));
			er = true;
			break;
		}
		if (!er) erbij(p, true);
	}
	for (Bezit& q : oud) if (q.k && (q.k->d.id == 0 || q.k->d.stap == KLAAR) && bezit.size() < static_cast<size_t>(SchadeBeeld::PLEKKEN)) bezit.push_back(std::move(q));      // die staan niet in het profiel
	wijs = nullptr;
	nieuwe_vorm = true;
	zet_deuken(s.deuken);
}

void BootSchade::zet_deuken(const std::vector<Deuk>& d) {
	bool anders = d.size() != deuken.size();
	for (size_t i = 0; !anders && i < d.size(); i++) anders = d[i].id != deuken[i].id || !gelijk(d[i].diep, deuken[i].diep) || !gelijk(d[i].r, deuken[i].r);
	if (!anders) return;
	deuken = d;
	putten = kuilen(deuken);
	deuken_versie++;
	for (Bezit& q : bezit) q.p.clear();      // de plekken buigen mee
	nieuwe_vorm = true;
}

/// altijd: ook als de romp er nog niet is of de plek te klein uitvalt; hij staat dan wel in het profiel.
bool BootSchade::erbij(const SchadePlek& p, bool altijd) {
	bool bezet[SchadeBeeld::PLEKKEN] = {};
	for (const Bezit& q : bezit) bezet[q.vak] = true;
	int vak = 0;
	while (vak < SchadeBeeld::PLEKKEN && bezet[vak]) vak++;
	if (vak == SchadeBeeld::PLEKKEN) return false;
	Bezit q{std::make_unique<KlusPlek>(p), vak, {}, {}, {}};
	if (romp.er()) maak_vel(q);
	if (q.k->grootte() < KLEINST && !altijd) return false;
	bezit.push_back(std::move(q));
	nieuwe_vorm = true;
	return true;
}

bool BootSchade::bewaar(Schade& s) const {
	std::vector<SchadePlek> uit;
	for (const Bezit& q : bezit) {
		const SchadePlek& p = q.k->d;
		if (p.stap == KLAAR || (p.gaaf && p.stap == SCHUREN)) continue;
		if (p.id == 0) q.k->d.id = nieuw_id(s);
		uit.push_back(p);
	}
	bool anders = uit.size() != s.plekken.size();
	for (size_t i = 0; !anders && i < uit.size(); i++) {
		const SchadePlek &a = uit[i], &c = s.plekken[i];
		anders = a.id != c.id || a.stap != c.stap || a.gaaf != c.gaaf || !gelijk(a.ernst, c.ernst) || !zelfde(a.p, c.p);
	}
	if (anders) s.plekken = uit;
	return anders;
}

int BootSchade::verder(double dt) {
	int klaar = 0;
	for (size_t i = 0; i < bezit.size();) {
		KlusPlek& k = *bezit[i].k;
		k.wacht(dt);
		if (k.klaar_t < VERS) {
			i++;
			continue;
		}
		if (!k.d.gaaf) klaar++;
		if (wijs == &k) wijs = nullptr;
		bezit.erase(bezit.begin() + static_cast<long>(i));
		nieuwe_vorm = true;
	}
	for (auto h = hitte.begin(); h != hitte.end();) h = (h->second -= dt / KOEL_T) <= 0.0 ? hitte.erase(h) : std::next(h);
	return klaar;
}

void BootSchade::ruim_op() {
	wijs = nullptr;
	const size_t was = bezit.size();
	std::erase_if(bezit, [](const Bezit& q) { return q.k->onaangeraakt(); });
	nieuwe_vorm = nieuwe_vorm || bezit.size() != was;
}

int BootSchade::open_plekken() const {
	int n = 0;
	for (const Bezit& q : bezit) if (q.k->open()) n++;
	return n;
}

BootSchade::Raak BootSchade::raak(const Plaats& van, const Plaats& richting, double ver_, const KlusPlek* houd) const {
	Raak best;
	double bd = 1e9;
	const Romp::Raak h = bezit.size() > 1 ? romp.raak(van, richting, ver_) : Romp::Raak();
	for (const Bezit& q : bezit) {
		const KlusPlek& k = *q.k;
		const double m = punt(richting, k.d.n);
		if (m > -0.05) continue;      // van achteren of precies langs de romp
		double d = punt(k.d.p - van, k.d.n) / m, u = 0.0, v = 0.0;
		if (d < 0.0 || d > ver_) continue;
		const Plaats w = van + richting * d;
		k.uv(w, u, v);
		if (u < -0.04 || v < -0.04 || u > 1.04 || v > 1.04) continue;
		if (&k == houd) d -= 1000.0;
		if (h.er && k.d.zone != h.zone) d += 100.0;      // twee over elkaar: de kleur van het onderdeel dat je echt aankijkt
		if (k.vorm_op(u, v) <= 0.05) d += 10.0;          // ernaast
		if (d >= bd) continue;
		bd = d;
		best = {q.k.get(), u, v, w};
	}
	return best;
}

std::string BootSchade::begin_plek(const Romp::Raak& h) {
	if (open_plekken() >= MAX_PLEKKEN) return "Er liggen al " + std::to_string(MAX_PLEKKEN) + " plekken open. Maak die eerst af.";
	for (const Bezit& q : bezit) if (ver(q.k->d.p, h.punt) < BIJ_ELKAAR) return "Net ernaast: werk op de plek die al open ligt.";
	SchadePlek p;
	p.zone = h.zone;
	p.p = h.punt;
	p.n = h.normaal;
	p.r = ZELF_R;
	p.gaaf = true;
	p.zaad = static_cast<int>(std::fabs(h.punt.x * 7919.0 + h.punt.y * 104729.0 + h.punt.z * 1299.0) * 100.0) % 100000;
	return erbij(p, false) ? "" : "Hier kun je niet goed bij. Probeer het iets verderop.";
}

const Deuk* BootSchade::deuk_bij(const Plaats& q) const {
	for (const Deuk& d : deuken) if (ver(d.p, q) < d.r * 0.8 + 0.05) return &d;
	return nullptr;
}

double BootSchade::warm(const Deuk& d) const {
	const auto h = hitte.find(d.id);
	return h != hitte.end() ? h->second : 0.0;
}

BootSchade::Stook BootSchade::stook(Schade& s, const Plaats& q, double dt, int64_t tijd) {
	const Deuk* bij = deuk_bij(q);
	if (!bij) return GEEN_DEUK;
	const Deuk d = *bij;
	const double was = warm(d), nu = hitte[d.id] = std::min(1.0, was + dt / STOOK_T);
	if (was < 0.3 && nu >= 0.3) {
		bewaar(s);
		if (verbrand(s, d, huid, tijd)) neem_over(s);
	}
	return was < 1.0 && nu >= 1.0 ? HEET : BEZIG;
}

BootSchade::Stook BootSchade::sla(Schade& s, const Plaats& q, double dt) {
	const Deuk* bij = deuk_bij(q);
	if (!bij) return GEEN_DEUK;
	if (warm(*bij) < GENOEG_HEET) return KOUD;
	const auto d = std::find_if(s.deuken.begin(), s.deuken.end(), [&](const Deuk& w) { return w.id == bij->id; });
	if (d == s.deuken.end()) return GEEN_DEUK;
	d->diep -= dt * 0.007 * (0.4 + 0.6 * warm(*bij));
	deuk_t += dt;
	const bool weg = d->diep < 0.0015;
	if (weg) s.deuken.erase(d);
	if (weg || deuk_t > 0.35) {      // de romp opnieuw uitrekenen hoeft niet elk beeld
		deuk_t = 0.0;
		zet_deuken(s.deuken);
	}
	return weg ? DEUK_ERUIT : BEZIG;
}

int BootSchade::leiding(Schade& s, bool alle_deuken) {
	if (alle_deuken) {
		const int n = static_cast<int>(s.deuken.size());
		s.deuken.clear();
		hitte.clear();
		zet_deuken(s.deuken);
		return n;
	}
	int n = 0;
	for (const Bezit& q : bezit) if (!q.k->d.gaaf) n++;
	bezit.clear();
	wijs = nullptr;
	nieuwe_vorm = true;
	s.plekken.clear();
	return n;
}

}  // namespace eigen
