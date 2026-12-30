// Uitleg staat in voordek.h.
#include "voordek.h"

#include "samen.h"

namespace vletspel {

namespace {
constexpr double VOOR = 6.9, ACHTER = -7.8, SPEELT = 1.0;      // m langs het schip: voor de roef en achter de stuurhut; en zo ver mag hij weglopen met de tros
constexpr double REIK = 4.0, ZIET = 12.0;                      // m van zijn hand tot de paal: zo ver gooit hij de lus, en zo ver weg kan hij hem al kiezen
constexpr double TOUW = 0.016, BOORD_R = 0.107;                // m, zoals in vlet_avontuur.cpp
constexpr double STRAKS = 2.0;                                 // s vooruit kijken bij het kiezen van de lijn
constexpr double PAKT = 0.35, EVEN = 0.1, BERICHT = 0.2;        // s; zo lang trekt hij door na een beeld met de knop; en om de zoveel tijd een bericht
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

void VletSpel::Binnen::Voordek::vind(const Motorplek& m, const Vector3& ik, double reik, Kiezer& kiezer, Doel& uit) const {
	std::vector<Vastpunt> bij;
	std::vector<Vector3> waar;
	punten(m, ik, reik, bij);
	for (const Vastpunt& v : bij) waar.push_back(v.wal);
	const int nr = kiezer.kies(waar, ik, nullptr, 0);
	uit = nr >= 0 ? bij[static_cast<size_t>(nr)] : Doel();
}

bool VletSpel::Binnen::Voordek::in_reik() const { return doel.er && std::hypot(doel.wal.x - b.loper.x, doel.wal.z - b.loper.z) <= REIK; }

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

void VletSpel::Binnen::Voordek::stap(double dt, double kijk, int kies, bool gooit) {
	if (lijn < 0) return;
	Motorplek* const m = schip();
	const int waar = m ? eind(*m, SPEELT) : -1, land = waar == 1 ? 3 : 0, spring = waar == 1 ? 2 : 1;
	if (waar < 0 || motor != static_cast<int>(m - b.motorboten.data()) || (lijn < 2) != (waar == 0) || (!los(*m, land) && !los(*m, spring))) return leg_weg();
	const Vector3 ik(b.loper.x, b.loper.y, b.loper.z);
	punten(*m, ik, ZIET, anderen);
	std::vector<Vector3> plek;
	for (const Vastpunt& v : anderen) plek.push_back(v.wal);
	const int nr = kiezer.kies(plek, ik, &kijk, kies);
	doel = nr >= 0 ? anderen[static_cast<size_t>(nr)] : Doel();
	if (!kiezer.zelf) wacht = false;          // de paal waar hij op wachtte is voorbij
	if (!gooit || !los(*m, lijn)) kies_lijn(*m, waar);
	if (wacht && !gooit && in_reik()) gooi(*m);
}

/// De lus gaat eromheen, met hoeveel vaart het schip ook langskomt.
void VletSpel::Binnen::Voordek::gooi(const Motorplek& m) {
	std::string naam = KORT[lijn];
	naam[0] = static_cast<char>(naam[0] - 'a' + 'A');
	if (b.samen->neem_lijnen(motor)) m.boot->wachtschip()->leg_om(lijn, doel.wal, doel.straal, doel.sluis, doel.bolder);
	else b.samen->vraag_tros({doel.sluis ? net::Tros::SLUIS : net::Tros::PAAL, 0, motor, lijn, {doel.wal.x, doel.wal.y, doel.wal.z}, {doel.bolder.x, doel.bolder.y, doel.bolder.z}, doel.straal});      // een ander vaart: die rekent het schip uit, en dus ook deze lijn
	b.meters.bericht = naam + doel.om();
	leg_weg();
}

int VletSpel::Binnen::Voordek::vaste_lijn() {
	Motorplek* const m = heeft() ? nullptr : schip();
	const int bij = m ? b.bolder_bij() : -1;
	return bij >= 0 && !los(*m, bij) ? bij : -1;
}

void VletSpel::Binnen::Voordek::verstel(double hoe, double dt) {
	stuurt = maxf(stuurt - dt, 0.0);
	const int nr = absf(hoe) > 0.1 ? vaste_lijn() : -1;
	if (nr < 0) return;
	const int s = static_cast<int>(schip() - b.motorboten.data());
	if (b.samen->neem_lijnen(s)) schip()->boot->wachtschip()->verstel(nr, hoe, EVEN);
	else if (stuurt <= 0.0) {
		b.samen->vraag_tros({hoe > 0.0 ? net::Tros::STRAKKER : net::Tros::LOSSER, 0, s, nr});
		stuurt = BERICHT;
	}
}

bool VletSpel::Binnen::Voordek::vastmaken() {
	Motorplek* const m = schip();
	if (!m) return false;
	if (heeft()) {
		if (!doel.er) leg_weg();
		else if (in_reik()) gooi(*m);
		else if (wacht) wacht = false;
		else {                                // hij is er nog niet: klaarstaan, en dan vanzelf
			wacht = true;
			kiezer.houd();
		}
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
	doel.er = wacht = false;
	kiezer.vergeet();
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
	b.meters.tros_kies = false;
	b.meters.lijn_m = 0.0;
	Motorplek* const m = schip();
	if (!m) return;
	if (heeft()) {
		b.meters.bolder.clear();
		b.meters.tros = !doel.er ? "tros wegleggen" : wacht ? "toch niet gooien" : std::string(KORT[lijn]) + doel.om() + (in_reik() ? "" : " zodra het kan");
		b.meters.tros_kies = anderen.size() > 1;
		if (const int ander = lijn < 2 ? 1 - lijn : 5 - lijn; los(*m, ander)) b.meters.tros_anders = std::string("liever de ") + KORT[ander];
		return;
	}
	if (const int vast = vaste_lijn(); vast >= 0) b.meters.lijn_m = m->wacht()->trossen.lijnen[static_cast<size_t>(vast)].lengte;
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
