// Een sloep bij het Kralingseverlaat: buiten wachten, pas naar binnen als wie erin lag eruit is, schutten, en weer verder.
#include "samen.h"
#include "sloepen.h"
#include "sluisgast.h"

namespace vletspel {

namespace {
constexpr int NR = 0;                                            // het Kralingseverlaat
constexpr double RUST = 4.0;                                     // s nadat de deuren open zijn
constexpr double DEUR = 3.4;                                     // m van zijn boeg of hek tot de deuren als hij in de kolk ligt
constexpr double DRUKT_BUITEN = 12.0, DRUKT_BINNEN = 9.0;        // s stil voor hij op de knop drukt
constexpr double KLEM = 6.0;                                      // s stil tussen de deuren
constexpr double GEDULD = 75.0;                                  // s dat hij wacht op wie eraan komt
constexpr double ERUIT_EERST = 120.0;                            // s dat hij wacht op wie nog in de kolk ligt
constexpr double NA_JOU = 45.0, WACHT_BIJ = 65.0;                 // s dat hij iemand die bij deze deuren ligt voor laat gaan, en m
constexpr double KOMT = 50.0;                                    // m van de deuren: wie zo dichtbij is en eropaf vaart, komt eraan
}

bool VletSpel::Binnen::Sloepen::open(int kant) const {
	const route::Sluizen& s = b.plas.route->sluizen;
	return s.stand[NR].kant == kant && s.bezig(NR, b.env.sim_time - RUST) <= 0.0;
}

bool VletSpel::Binnen::Sloepen::in_kolk(const Sloep& ik) const {
	for (const Buur& q : buren) if (q.zelf != &ik) for (const Vector2& p : {q.a, q.v.plek, q.b}) if (b.plas.route->sluizen.kolk(p) == NR) return true;
	return false;
}

bool VletSpel::Binnen::Sloepen::iemand_bij(int kant, double ver, const Sloep& ik) const {
	const route::Sluis& l = kolk();
	const Vector2 deur = kant == 0 ? l.a : l.b;
	for (const Buur& q : buren) {
		if (q.zelf == &ik) continue;
		const Vector2 d = deur - q.v.plek;
		const double af = d.length();
		if ((af < 6.0 && b.plas.route->sluizen.kolk(q.v.plek) != NR) || (af < ver && q.v.vaart.dot(d) > 0.25 * af)) return true;
	}
	return false;
}

/// Zo ver mogelijk naar voren in de kolk. Een vlet past er niet naast, dus hij ligt achter wie er al is.
bool VletSpel::Binnen::Sloepen::kies_plek(Sloep& s) const {
	const SloepWeg::Sluis& q = s.weg->sluis[s.sluis];
	const double half = LANG * 0.5;
	for (double m = q.eruit - half - DEUR; m >= q.erin + half + DEUR; m -= 1.0) {
		bool vrij = true;
		for (const Buur& w : buren) for (double l = q.erin - 5.0; l <= m + half + 0.8 && vrij && w.zelf != &s; l += 0.75) vrij = wedstrijd::afstand_lijnstuk(s.weg->op(l), w.a, w.b) > BREED * 0.5 + w.r + GEEN_BOOT;
		if (!vrij) continue;
		s.lig = m;
		return true;
	}
	return false;
}

double VletSpel::Binnen::Sloepen::rem_voor(const Sloep& s) const {
	if (s.sluis >= 2 || s.fase == ERUIT) return s.weg->lang();
	const SloepWeg::Sluis& q = s.weg->sluis[s.sluis];
	if (s.fase == LIGT) return s.m;
	if (s.fase == ERIN) return s.lig;
	double uit = q.wacht;
	for (const Sloep& a : lijst) if (&a != &s && a.sluis == s.sluis && a.fase == WACHT && a.m > s.m) uit = minf(uit, a.m - LANG - 2.0);      // achter elkaar in de rij
	return maxf(uit, s.fase == WACHT ? s.m : 0.0);
}

/// Op de knop, zoals een speler dat doet. Niet als iemand de sluis nodig heeft zoals hij nu staat.
void VletSpel::Binnen::Sloepen::bedien(Sloep& s) {
	route::Sluizen& r = b.plas.route->sluizen;
	const SloepWeg::Sluis& q = s.weg->sluis[s.sluis];
	const bool binnen = s.fase == LIGT;
	const int wil = binnen ? 1 - q.van : q.van;
	if (r.stand[NR].kant == wil || r.bezig(NR, b.env.sim_time) > 0.0 || s.wacht_t < (binnen ? DRUKT_BINNEN : DRUKT_BUITEN)) return;
	if (!binnen && in_kolk(s)) return;                      // wie erin ligt gaat over de knop
	if (iemand_bij(1 - wil, KOMT, s) && s.wacht_t < GEDULD) return;
	if (iemand_bij(1 - wil, 9.0, s)) return;                 // vlak voor deuren die dichtgaan
	for (const Buur& w : buren) if (binnen && w.zelf != &s && r.kolk(w.v.plek) == NR && w.v.vaart.length() > 0.25) return;      // hij is nog bezig met aanleggen
	if (b.te_voet && b.kaart.plank_op(b.loper.x, b.loper.z)) return;
	if (!b.samen->op_plank().empty()) return;
	std::vector<Vector2> boten, romp;
	b.sluis_boten(boten, romp);
	if (r.schut(wil == 0 ? kolk().a : kolk().b, b.env.sim_time, boten, romp).empty()) b.samen->druk_sluis();
}

/// Eerst wie eruit wil, dan wie er al bij de deuren is, en dan hij; als er plek is.
bool VletSpel::Binnen::Sloepen::mag_erin(Sloep& s) const {
	const int van = s.weg->sluis[s.sluis].van;
	if (s.eerst_eruit && s.open_t < ERUIT_EERST) return false;
	if (s.open_t < NA_JOU) for (const Buur& q : buren) {      // jullie lagen ook te wachten: ga maar voor
		const Vector2 d = q.v.plek - (van == 0 ? kolk().a : kolk().b);
		if (q.zelf != &s && (q.voorrang || q.v.naam == "Jij") && d.length() < WACHT_BIJ && d.dot(kolk().r) * (van == 0 ? -1.0 : 1.0) > 0.0 && b.plas.route->sluizen.kolk(q.v.plek) != NR) return false;
	}
	return !b.gast->gaat_erin(NR, van) && !iemand_bij(van, 25.0, s) && kies_plek(s);
}

void VletSpel::Binnen::Sloepen::schutten(Sloep& s, double dt) {
	if (s.sluis >= 2) return;
	const SloepWeg::Sluis& q = s.weg->sluis[s.sluis];
	const Fase was = s.fase;
	s.wacht_t += dt;
	const bool hier_open = open(q.van);
	if (s.fase == VAART && s.vaart < 0.05 && s.m > rem_voor(s) - 0.6) s.fase = WACHT;
	if (s.fase == WACHT || s.fase == VAART) {
		if (!hier_open) {
			s.open_t = 0.0;
			s.eerst_eruit = in_kolk(s);
		} else {
			s.open_t += dt;
			s.eerst_eruit = s.eerst_eruit && in_kolk(s);
		}
	}
	switch (s.fase) {
		case VAART:      // de sluis staat al open: meteen door, zonder stil te gaan liggen
			if (hier_open && s.m > q.wacht - 20.0 && mag_erin(s)) s.fase = ERIN;
			break;
		case WACHT:
			if (!hier_open) bedien(s);
			else if (mag_erin(s)) s.fase = ERIN;
			break;
		case ERIN:
			if (!hier_open && s.m + LANG * 0.5 < q.erin - 3.0) s.fase = WACHT;      // iemand drukte op de knop voor hij erdoor was
			else if (s.m > s.lig - 0.15 && s.vaart < 0.05) s.fase = LIGT;
			else if (s.stil_t > KLEM && s.m - LANG * 0.5 > q.erin + 0.8 * DEUR) s.fase = LIGT, s.lig = s.m;      // verder naar voren kan niet
			else if (s.stil_t > KLEM && s.m - LANG * 0.5 < q.erin + DEUR) s.fase = TERUG;
			break;
		case LIGT:
			if (open(1 - q.van)) {
				if (vrij_voor(s, s.m + LANG * 0.5 + 6.0)) s.fase = ERUIT;
			} else bedien(s);
			break;
		case ERUIT:
			if (s.m - LANG * 0.5 > q.eruit + 22.0) {
				s.fase = VAART;
				s.sluis++;
			}
			break;
		case TERUG:
			if (s.m + LANG * 0.5 < q.erin - 5.0) s.fase = WACHT, s.vaart = 0.0;
			break;
		default: break;
	}
	if (s.fase != was) s.wacht_t = s.stil_t = 0.0;
}

}  // namespace vletspel
