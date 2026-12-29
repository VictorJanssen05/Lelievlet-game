// Uitleg staat in voordek.h.
#include "voordek.h"

#include "palen.h"
#include "samen.h"

namespace vletspel {

namespace {
constexpr double VOOR = 6.9, ACHTER = -7.8, SPEELT = 1.0;      // m langs het schip: voor de roef en achter de stuurhut; en zo ver mag hij weglopen met de tros
constexpr double REIK = 4.0;                                   // m van zijn hand tot de paal: zo ver gooit hij de lus
constexpr double BUITEN = 0.05;                                // m: de paal staat buiten het boord
constexpr double PER_M = 0.12, BLIJFT = 0.2;                   // een meter verder telt als zoveel rad opzij; en zoveel beter moet een andere paal zijn
constexpr double ONDER_KOP = 0.15, DUN = 0.2, ZELFDE = 0.35;   // m onder de kop ligt de lus; dikker is geen paal; dichter bij elkaar is dezelfde
constexpr double BOVEN_WATER = 1.2;                            // m, bij een paal waarvan we de hoogte niet weten
constexpr double WAL_Y = 0.26, WAL_R = 0.12;                   // m: de bolders op zijn eigen steiger
constexpr double TOUW = 0.016, BOORD_R = 0.107;                // m, zoals in vlet_avontuur.cpp
constexpr double STRAKS = 2.0;                                 // s vooruit kijken bij het kiezen van de lijn
constexpr double PAKT = 0.35;                                  // s
constexpr double VAART = 0.6;                                  // m/s: langzamer maakt hij aan zijn eigen steiger gewoon vast
const char* const KORT[4] = {"koplijn", "voorspring", "achterspring", "achterlandvast"};
}  // namespace

VletSpel::Binnen::Motorplek* VletSpel::Binnen::Voordek::schip() const {
	Motorplek* m = b.te_voet ? b.schip() : nullptr;
	return m && m->hut && m->dek->aan_boord && m->wacht() && !b.samen->race() ? m : nullptr;
}

int VletSpel::Binnen::Voordek::eind(const Motorplek& m, double ruim) const {
	const double x = m.dek->lok.x;
	return m.dek->binnen() ? -1 : x > VOOR - ruim ? 0 : x < ACHTER + ruim ? 1 : -1;
}

const char* VletSpel::Binnen::Voordek::naam(int nr) { return KORT[nr & 3]; }
bool VletSpel::Binnen::Voordek::los(const Motorplek& m, int nr) { return !m.wacht()->trossen.lijnen[static_cast<size_t>(nr)].vast; }

void VletSpel::Binnen::Voordek::vind(const Motorplek& m, const Vector3& ik, double reik, const double* kijk, Doel& doel) const {
	const Vector2 heen = kijk ? Vector2(-std::cos(*kijk), std::sin(*kijk)) : Vector2();
	const Doel was = doel;
	double best = 1e9;
	doel.er = false;
	const auto kan = [&](const Vector3& wal, const Vector3& bolder, double straal, bool sluis) {
		const double dx = wal.x - ik.x, dz = wal.z - ik.z, d = std::hypot(dx, dz);
		if (d > reik) return;
		const Vector3 l = m.dek->naar_schip(wal);
		if (absf(l.x) < m.voor && absf(l.z) < m.breed + straal + BUITEN && m.hut->top(l.x, l.z) == m.hut->top(l.x, l.z)) return;      // onder het schip
		double hoe = (kijk ? std::acos(clampf((dx * heen.x + dz * heen.y) / maxf(d, 0.01), -1.0, 1.0)) : 0.0) + PER_M * d;
		if (was.er && was.wal.distance_to(wal) < ZELFDE) hoe -= BLIJFT;
		if (hoe >= best) return;
		best = hoe;
		doel = {wal, bolder, straal, true, sluis};
	};
	for (const Paalplek& p : PALEN) {
		if (absf(p.x - ik.x) > reik || absf(p.z - ik.z) > reik) continue;
		kan(Vector3(p.x, p.top - ONDER_KOP, p.z), Vector3(), p.r, false);
	}
	for (const Vorm& v : b.vormen) {      // en wat er los van de steigers staat, zoals bij de oefenpontons
		if (v.boot || v.r > DUN || v.a.distance_to(v.b) > 0.01 || v.a.distance_to(Vector2(ik.x, ik.z)) > reik) continue;
		bool al = false;
		for (const Paalplek& p : PALEN) al = al || std::hypot(p.x - v.a.x, p.z - v.a.y) < ZELFDE;
		if (!al) kan(Vector3(v.a.x, b.plas.peil(v.a.x, v.a.y, b.env.sim_time) + BOVEN_WATER, v.a.y), Vector3(), v.r, false);
	}
	for (const boten::Trossen::Lijn& l : m.wacht()->trossen.lijnen) kan(l.thuis_wal + Vector3(0.0, WAL_Y, 0.0), Vector3(), WAL_R, false);
	if (b.plas.op_route(ik.x) && b.plas.route->sluizen.kolk(Vector2(ik.x, ik.z)) >= 0) {
		const Vector3 bolder = b.plas.route->sluizen.bolder(Vector2(ik.x, ik.z));
		kan(b.plas.route->sluizen.over_rand(bolder), bolder, 0.0, true);
	}
}

/// Ligt de paal straks voorbij de bolder, dan een landvast; ligt hij dan meer naar het midden van het schip, dan een spring. Vooruit varend is dat voorop dus al gauw de spring.
int VletSpel::Binnen::Voordek::past(const Motorplek& m, int waar, const Vector3& wal) const {
	const int land = waar == 0 ? 0 : 3, spring = waar == 0 ? 1 : 2;
	const double over = m.dek->naar_schip(wal).x - m.wacht()->trossen.lijnen[static_cast<size_t>(spring)].thuis_bolder.x - m.boot->snelheid().dot(m.boot->houding().kolom(0)) * STRAKS;
	return (waar == 0 ? over : -over) > 0.0 ? land : spring;
}

void VletSpel::Binnen::Voordek::kies_lijn(const Motorplek& m, int waar) {
	const int land = waar == 0 ? 0 : 3, spring = waar == 0 ? 1 : 2;
	if (kiest && los(m, lijn)) return;
	kiest = false;
	int wil = lijn == land || lijn == spring ? lijn : spring;
	if (doel.er) wil = past(m, waar, doel.wal);
	lijn = los(m, wil) ? wil : wil == land ? spring : land;
}

void VletSpel::Binnen::Voordek::meld_los() {
	for (Motorplek& m : b.motorboten) {
		boten::Wachtschip* const w = m.wacht();
		if (!w || w->trossen.uitgelopen < 0) continue;
		if (b.aan_stuur == static_cast<int>(&m - b.motorboten.data()) || (b.te_voet && m.dek && m.dek->aan_boord)) b.meters.bericht = std::string("De ") + KORT[w->trossen.uitgelopen & 3] + " is op en ligt los";
		w->trossen.uitgelopen = -1;
	}
}

void VletSpel::Binnen::Voordek::stap(double dt, double kijk, bool gooit) {
	if (lijn < 0) return;
	Motorplek* const m = schip();
	const int waar = m ? eind(*m, SPEELT) : -1, land = waar == 1 ? 3 : 0, spring = waar == 1 ? 2 : 1;
	if (waar < 0 || motor != static_cast<int>(m - b.motorboten.data()) || (lijn < 2) != (waar == 0) || (!los(*m, land) && !los(*m, spring))) return leg_weg();
	vind(*m, Vector3(b.loper.x, b.loper.y, b.loper.z), REIK, &kijk, doel);
	if (!gooit || !los(*m, lijn)) kies_lijn(*m, waar);
}

bool VletSpel::Binnen::Voordek::vastmaken() {
	Motorplek* const m = schip();
	if (!m) return false;
	boten::Wachtschip& w = *m->wacht();
	if (heeft()) {
		if (doel.er && b.samen->neem_lijnen(motor)) b.meters.bericht = w.leg_om(lijn, doel.wal, doel.straal, doel.sluis, doel.bolder);
		else if (doel.er) {      // een ander vaart: die rekent het schip uit, en dus ook deze lijn
			b.samen->vraag_tros({doel.sluis ? net::Tros::SLUIS : net::Tros::PAAL, 0, motor, lijn, {doel.wal.x, doel.wal.y, doel.wal.z}, {doel.bolder.x, doel.bolder.y, doel.bolder.z}, doel.straal});
			b.meters.bericht = w.zin_om(lijn, doel.sluis);
		}
		leg_weg();
		return true;
	}
	const int bij = b.bolder_bij(), waar = eind(*m);
	if (bij >= 0 && !los(*m, bij)) return false;      // losgooien
	const boten::Ligging& thuis = b.ligging(*m);
	if (bij >= 0 && thuis.thuis && m->boot->vaart() < VAART) return false;      // aan zijn eigen steiger: meteen vast
	if (bij < 0 && (waar < 0 || !b.meters.dek_sleep.empty())) return false;
	const int land = (bij >= 0 ? bij > 1 : waar == 1) ? 3 : 0, spring = land == 3 ? 2 : 1;
	if (!los(*m, land) && !los(*m, spring)) return false;
	motor = static_cast<int>(m - b.motorboten.data());
	lijn = los(*m, spring) ? spring : land;
	kiest = false;
	pakt = 0.0;
	doel.er = false;
	return true;
}

bool VletSpel::Binnen::Voordek::anders() {
	Motorplek* const m = heeft() ? schip() : nullptr;
	if (!m) return false;
	const int ander = lijn < 2 ? 1 - lijn : 5 - lijn;
	if (!los(*m, ander)) b.meters.bericht = std::string("De ") + KORT[ander] + " ligt al vast";
	else {
		lijn = ander;
		kiest = true;
	}
	return true;
}

void VletSpel::Binnen::Voordek::vul() {
	meld_los();
	b.meters.tros.clear();
	b.meters.tros_anders.clear();
	Motorplek* const m = schip();
	if (!m) return;
	if (heeft()) {
		b.meters.bolder.clear();
		b.meters.tros = doel.er ? std::string(KORT[lijn]) + (doel.sluis ? " om de bolder" : " om de paal") : "tros wegleggen";
		if (const int ander = lijn < 2 ? 1 - lijn : 5 - lijn; los(*m, ander)) b.meters.tros_anders = std::string("liever de ") + KORT[ander];
		return;
	}
	const int bij = b.bolder_bij(), waar = eind(*m);
	if (bij >= 0 ? !los(*m, bij) || (b.ligging(*m).thuis && m->boot->vaart() < VAART) : waar < 0 || !b.meters.dek_sleep.empty()) return;
	const bool achter = bij >= 0 ? bij > 1 : waar == 1;
	if (!los(*m, achter ? 3 : 0) && !los(*m, achter ? 2 : 1)) return;
	b.meters.bolder.clear();
	b.meters.tros = "tros pakken";
}

Vector3 VletSpel::Binnen::Voordek::hand(int kant) const {
	const auto p = b.lijf.palm_in(b.lijf.stand_nu(), kant);
	const double s = std::sin(b.loper.koers), c = std::cos(b.loper.koers);
	return Vector3(b.loper.x + s * p[0] + c * p[2], b.loper.y + p[1], b.loper.z - c * p[0] + s * p[2]);
}

void VletSpel::Binnen::Voordek::handen(double dt) { pak(b.lijf, pakt, heeft(), dt); }

void VletSpel::Binnen::Voordek::pak(Lijf& l, double& ver, bool heeft, double dt) const {
	ver = move_toward(ver, heeft ? 1.0 : 0.0, dt / PAKT);
	if (ver <= 0.0) return;
	const std::array<double, 3> waar[2] = {{0.24, 0.98, -0.20}, {0.38, 1.12, 0.16}};      // de bos links, het stuk dat hij gooit rechts
	const AanBoord::Boot& stand = b.houdingen.boot[0];
	const std::vector<float>* const greep[2] = {&stand.maat[0][1], &stand.maat[0][0]};
	l.houd(smoothstep(0.0, 1.0, ver), waar, greep);
}

void VletSpel::Binnen::Voordek::teken(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) const {
	const int nr = static_cast<int>(&m - b.motorboten.data());
	if (heeft() && nr == motor && pakt >= 0.5) {
		const Basis terug = st.basis.inverse();
		const double s = std::sin(b.loper.koers), c = std::cos(b.loper.koers);
		bos(m, st, lijn, doel.er ? &doel.wal : nullptr, terug * (hand(1) - st.plek), terug * (hand(0) - st.plek), terug * Vector3(s, 0.0, -c), terug * Vector3(c, 0.0, s), uit);
	}
	if (!b.samen->aan()) return;
	for (const Samen::Ander& a : b.samen->anderen) {
		const net::LoperStaat& q = a.toen.loper;
		if (!a.er || !a.toen.te_voet || !a.lijf || q.dek != nr || q.tros < 0 || a.tros < 0.5) continue;
		const Vector3 opzij(std::cos(q.koers), 0.0, std::sin(q.koers)), dwars(-opzij.z, 0.0, opzij.x);      // zijn plek en koers zijn al in de assen van het schip
		const auto hand_van = [&](int kant) {
			const auto p = a.lijf->palm_in(a.lijf->stand_nu(), kant);
			return Vector3(q.x, q.y + p[1], q.z) + opzij * p[0] + dwars * p[2];
		};
		bos(m, st, q.tros, nullptr, hand_van(1), hand_van(0), opzij, dwars, uit);
	}
}

void VletSpel::Binnen::Voordek::bos(const Motorplek& m, const Stand3& st, int nr, const Vector3* paal, const Vector3& r, const Vector3& l, const Vector3& opzij, const Vector3& dwars, std::vector<Houding>& uit) const {
	boten::Trossen::Lijn q = m.wacht()->trossen.lijnen[static_cast<size_t>(nr)];
	if (q.vast) return;      // hij legde hem net vast
	boten::Trossen::naar_kant(q, paal ? *paal : st.basis * r + st.plek, m.boot->plek(), GD_PI * 0.5 - m.boot->koers());
	lus(uit, q.bolder, BOORD_R, TOUW);
	if (q.bolder.distance_to(q.uit) > 0.05) maak_lijn(uit, q.bolder, q.uit, TOUW);
	touw(uit, q.uit, r, clampf(q.uit.distance_to(r) * 0.2, 0.05, 0.5), TOUW, 10);
	touw(uit, r, l, 0.18, TOUW, 5);
	for (int i = 0; i < 3; i++) {      // drie lussen die uit zijn linkerhand hangen
		Vector3 vorige = l;
		for (int k = 1; k <= 9; k++) {
			const double a = GD_TAU * k / 9.0;
			const Vector3 p = l + opzij * (0.13 * std::sin(a)) + dwars * (0.03 * (i - 1) * std::sin(a * 0.5)) - Vector3(0.0, (0.25 + 0.03 * i) * (1.0 - std::cos(a)), 0.0);
			maak_lijn(uit, vorige, p, TOUW);
			vorige = p;
		}
	}
}

}  // namespace vletspel
