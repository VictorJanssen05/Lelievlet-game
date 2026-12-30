// Waar de landvasten van de motorboten heen gaan: naar de wal zoals die er echt ligt, aan welke kant dat ook is. Per boot staat hier alleen waar de
// lijnen aan boord vastzitten; de rest wordt gezocht op de loopkaart en tussen de palen. Van de Avontuur zijn het echte touwen (boten/trossen.cpp), en
// die gaan alleen om een paal of een bolder (Victor, 2026-12-30); een kleine boot legt zijn lijn overal neer.
#include "voordek.h"

namespace vletspel {

namespace {
using boten::Ligging;
constexpr double STUK = 0.1, KIJK_SCHIP = 4.0, KIJK_BOOT = 2.5;      // m: zo fijn en zo ver vanaf het boord zoeken we de wal; bij de Avontuur de palen
constexpr double OP_DE_WAL = 0.2;                         // m vanaf de rand ligt de lus
constexpr double PAAL_BIJ = 1.3, PAAL_ACHTER = 1.0;       // m van de plek op de wal: een paal zo dichtbij is beter; en zoveel verder van de boot dan de rand mag hij staan
constexpr double PAAL_LIJN = 1.2, LUS = 0.03;             // m boven het water om een paal, en boven de grond
constexpr double VERLEGD = 0.3, GEDRAAID = 0.03;          // m en rad: zoveel anders ligt hij voor we opnieuw zoeken
constexpr double SCHIP_X[4] = {16.5, 1.0, -1.0, -16.5};   // m langs het schip waar koplijn, voorspring, achterspring en achterlandvast het liefst heen gaan
constexpr double SCHEEF = 9.0, DWARS_TELT = 0.8, WERPT = 12.0;      // m langs het schip mag de paal daar vandaan staan; een meter verder weg telt zo zwaar; m van de bolder aan boord
constexpr double VOORUIT = 1.3;                           // m langs de wal, zo ver wijst een lijn van een kleine boot naar voren of naar achteren
constexpr double SPREID = 0.35, SPREID_BOEG = 0.8;        // m opzij: ligt hij met zijn kont of zijn kop naar de wal, dan wijzen de twee lijnen uit elkaar
constexpr int LANGSZIJ = 4;                               // van de 13 plekken langs een kleine boot: op zoveel moet er wal naast liggen, anders ligt hij er met een eind naartoe
constexpr double TOUW = 0.007;                            // m, straal
constexpr int STUKJES = 10, SLAG = 9;

/// Waar de lijnen van een open boot vastzitten, gemeten aan het model: op de boeg en achter op het boord. z = naar de kant van de wal.
struct Ogen { const char* sleutel; Vector3 voor, achter; };
const Ogen OGEN[] = {
	{"rib", {1.55, 0.44, 0.10}, {-0.80, 0.31, 0.66}}, {"baldur", {2.25, 0.68, 0.05}, {-1.45, 0.37, 0.48}}, {"thor", {3.61, 1.10, 0.0}, {-3.15, 0.72, 1.10}},
	{"whaly", {2.75, 0.65, 0.20}, {-1.00, 0.44, 0.78}}, {"animal", {3.48, 0.58, 0.40}, {-1.00, 0.35, 0.70}},
	{"jeugd", {1.83, 0.43, 0.05}, {-1.06, 0.39, 0.55}},
	{"aphrodite", {2.30, 1.04, 1.17}, {-3.14, 0.73, 0.815}},
};
}  // namespace

/// Van (x, z) in de boot langs richting (rx, rz), ook in de boot: de rand van de wal, of niets.
bool VletSpel::Binnen::wal_langs(const Motorplek& m, const Vector2& van, const Vector2& r, double kijk, Vector3& uit, double& ver) const {
	const Vector3 p = m.boot->plek(), f = m.boot->houding().kolom(0), s = m.boot->houding().kolom(2);
	const auto op = [&](double d) { const Vector2 q = van + r * d; return Vector2(p.x + f.x * q.x + s.x * q.y, p.z + f.z * q.x + s.z * q.y); };
	for (double d = 0.0; d <= kijk; d += STUK) {
		const Vector2 q = op(d);
		if (!kaart.droog(q.x, q.y)) continue;
		const Vector2 verder = op(d + OP_DE_WAL), hier = kaart.droog(verder.x, verder.y) ? verder : q;
		uit = Vector3(hier.x, kaart.op(hier.x, hier.y).hoogte, hier.y);
		ver = d;
		return true;
	}
	return false;
}

/// Vanaf het boord recht opzij, x m langs de boot.
bool VletSpel::Binnen::wal_opzij(const Motorplek& m, double x, double kant, double kijk, Vector3& uit, double& ver) const {
	return wal_langs(m, Vector2(x, kant * m.breed), Vector2(0.0, kant), kijk, uit, ver);
}

/// Staat er vlak bij deze plek op de wal een paal, dan gaat de lijn daar omheen.
bool VletSpel::Binnen::paal_bij(const Motorplek& m, Vector3& wal, double& straal) const {
	const Vector2 w(wal.x, wal.z), hier(m.boot->plek().x, m.boot->plek().z);
	const Vector3 s = m.boot->houding().kolom(2);
	const auto opzij = [&](const Vector2& q) { return (q.x - hier.x) * s.x + (q.y - hier.y) * s.z; };
	const double rand = opzij(w), kant = signf(rand);
	double best = PAAL_BIJ;
	bool uit = false;
	for (const Vorm& v : vormen) {
		if (v.boot || v.r > 0.3 || v.a.distance_to(v.b) > 0.01) continue;
		const double d = v.a.distance_to(w), z = opzij(v.a) * kant;
		if (d >= best || z < m.breed + v.r || z > absf(rand) + PAAL_ACHTER) continue;
		best = d;
		uit = true;
		straal = v.r;
		wal = Vector3(v.a.x, plas.peil(v.a.x, v.a.y, env.sim_time) + PAAL_LIJN, v.a.y);
	}
	return uit;
}

/// Hoe de Avontuur hier aan de wal ligt. Bij zijn eigen steiger nemen we de bolders daar.
const boten::Ligging& VletSpel::Binnen::ligging(const Motorplek& m) const {
	const Vector3 p = m.boot->plek();
	const double k = m.boot->koers();
	Meerlijnen& l = m.meer;
	if (l.gezocht && std::hypot(p.x - l.plek.x, p.z - l.plek.z) < VERLEGD && absf(wrapf(k - l.koers, -GD_PI, GD_PI)) < GEDRAAID) return l.waar;
	l.gezocht = l.oud = true;
	l.plek = p;
	l.koers = k;
	Ligging& uit = l.waar = Ligging();
	if (m.wacht() && m.wacht()->trossen.bij_huis(p, GD_PI * 0.5 - k, uit)) return uit;
	if (m.hut) return zoek_punten(m, uit), uit;
	const double kijk = KIJK_BOOT;
	double telt[2] = {}, ver = 0.0;
	int raak[2] = {};
	Vector3 plek;
	for (int zij = 0; zij < 2; zij++) for (int i = 0; i <= 12; i++) if (wal_opzij(m, lerpf(m.achter, m.voor, i / 12.0), zij == 0 ? -1.0 : 1.0, kijk, plek, ver)) telt[zij] += kijk + STUK - ver, raak[zij]++;
	const int zij = telt[1] >= telt[0] ? 1 : 0;
	if (raak[zij] < LANGSZIJ) return uit;
	uit.kant = zij == 1 ? 1.0 : -1.0;
	return uit;
}

/// De Avontuur: elke lijn naar de paal of bolder die daarvoor het beste staat, allemaal aan de kant waar de meeste passen.
void VletSpel::Binnen::zoek_punten(const Motorplek& m, boten::Ligging& uit) const {
	std::vector<Vastpunt> bij;
	voordek->punten(m, m.boot->plek(), m.voor + WERPT, bij);
	Ligging kan[2];
	double hoe_goed[2] = {};
	for (int zij = 0; zij < 2; zij++) {
		Ligging& l = kan[zij];
		l.kant = zij == 1 ? 1.0 : -1.0;
		for (size_t i = 0; i < 4; i++) {
			const Vector3 bolder = m.wacht()->trossen.lijnen[i].thuis_bolder;
			double best = SCHEEF;
			for (const Vastpunt& v : bij) {
				const Vector3 p = m.dek->naar_schip(v.wal);
				const double af = p.z * l.kant - m.breed;
				if (v.sluis || af < v.straal || af > KIJK_SCHIP || std::hypot(p.x - bolder.x, p.z - bolder.z * l.kant) > WERPT) continue;
				const double hoe = absf(p.x - SCHIP_X[i]) + DWARS_TELT * af;
				if (hoe >= best) continue;
				best = hoe;
				l.er[i] = l.paal[i] = true;
				l.wal[i] = v.wal;
				l.straal[i] = v.straal;
			}
			if (l.er[i]) hoe_goed[zij] += 1.0 + (SCHEEF - best) / SCHEEF;
		}
	}
	if (hoe_goed[0] > 0.0 || hoe_goed[1] > 0.0) uit = kan[hoe_goed[1] >= hoe_goed[0] ? 1 : 0];
}

/// De lijnen van een kleine motorboot die vastligt: langszij een van de boeg en een van achter, en anders twee
/// van het eind dat naar de wal ligt. In de assen van de boot.
void VletSpel::Binnen::maak_meerlijnen(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) const {
	uit.clear();
	if (!m.boot->vast) return;
	const Basis terug = st.basis.inverse();
	for (const Meerlijnen::Lijn& q : meerlijnen(m)) {
		const Vector3 wal = terug * (q.wal - st.plek);
		touw(uit, q.oog, wal, clampf(q.oog.distance_to(wal) * 0.05, 0.02, 0.12), TOUW, STUKJES);
		lus(uit, wal, q.straal + TOUW, TOUW);
	}
}

/// Ligt een vastgelegde boot ook echt ergens aan vast? Alleen lijnen die je ziet houden hem.
bool VletSpel::Binnen::aan_lijnen(const Motorplek& m) const {
	const boten::Wachtschip* w = m.wacht();
	return w ? w->trossen.aantal_vast() > 0 : !meerlijnen(m).empty();
}

const std::vector<Meerlijnen::Lijn>& VletSpel::Binnen::meerlijnen(const Motorplek& m) const {
	const Ogen* ogen = nullptr;
	for (const Ogen& o : OGEN) if (m.sleutel == o.sleutel) ogen = &o;
	const Ogen zelf{"", {m.voor - 0.3, 0.6, 0.1}, {m.achter + 0.3, 0.5, m.breed * 0.7}};
	if (!ogen) ogen = &zelf;      // een nieuwe boot die nog niet in de lijst staat ligt aan zijn uiteinden vast
	const double kant = ligging(m).kant;
	Meerlijnen& l = m.meer;
	if (l.oud) {
		l.oud = false;
		l.lijnen.clear();
		const auto erbij = [&](const Vector3& oog, const Vector3& wal) {
			Meerlijnen::Lijn q{oog, wal, 0.05};
			if (!paal_bij(m, q.wal, q.straal)) q.wal.y += LUS;
			l.lijnen.push_back(q);
		};
		Vector3 wal;
		double ver = 0.0;
		for (const bool voor : {true, false}) {
			const Vector3 oog = voor ? ogen->voor : ogen->achter;
			bool er = false;
			for (double mee = VOORUIT; kant != 0.0 && !er && mee > -0.1; mee -= 0.325) er = wal_opzij(m, oog.x + (voor ? mee : -mee), kant, KIJK_BOOT, wal, ver);
			if (er) erbij(Vector3(oog.x, oog.y, oog.z * kant), wal);
		}
		double eind[2] = {1e9, 1e9};
		for (const int voor : {0, 1}) if (kant == 0.0 && wal_langs(m, Vector2((voor ? ogen->voor : ogen->achter).x, 0.0), Vector2(voor ? 1.0 : -1.0, 0.0), KIJK_BOOT, wal, ver)) eind[voor] = ver;
		const bool boeg_eerst = eind[1] < eind[0];
		for (const double zij : {-1.0, 1.0}) {
			if (minf(eind[0], eind[1]) > 1e8) break;
			const Vector3 o = boeg_eerst ? ogen->voor : ogen->achter, oog(o.x, o.y, o.z * zij);
			if (wal_langs(m, Vector2(oog.x, oog.z + zij * (boeg_eerst ? SPREID_BOEG : SPREID)), Vector2(boeg_eerst ? 1.0 : -1.0, 0.0), KIJK_BOOT, wal, ver)) erbij(oog, wal);
		}
	}
	return l.lijnen;
}

/// Een touw van a naar b dat zoveel m doorhangt.
void VletSpel::Binnen::touw(std::vector<Houding>& uit, const Vector3& a, const Vector3& b, double hang, double r, int n) {
	Vector3 vorige = a;
	for (int k = 1; k <= n; k++) {
		const double f = static_cast<double>(k) / n;
		Vector3 p = a.lerp(b, f);
		p.y -= hang * 4.0 * f * (1.0 - f);
		maak_lijn(uit, vorige, p, r);
		vorige = p;
	}
}

/// Een slag om een bolder of paal.
void VletSpel::Binnen::lus(std::vector<Houding>& uit, const Vector3& p, double straal, double r) {
	for (int i = 0; i < SLAG; i++) {
		const double a = GD_TAU * i / SLAG, b = GD_TAU * (i + 1) / SLAG;
		maak_lijn(uit, p + Vector3(std::cos(a) * straal, 0.0, std::sin(a) * straal), p + Vector3(std::cos(b) * straal, 0.0, std::sin(b) * straal), r);
	}
}

}  // namespace vletspel
