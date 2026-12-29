// Uitleg staat in ole.h. Bij samen zeilen loopt hij bij ieder op de eigen computer; de lijnen zelf doet alleen wie stuurt, en die ziet iedereen (samen_tros.cpp).
#include "ole.h"

#include "samen.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double STAAT_X = 8.1, OPZIJ = 1.35;                 // m: achter het luik op het voordek, en aan de kant van de paal
constexpr double GANG[3][2] = {{7.3, 1.65}, {-4.5, 1.63}, {-7.9, 1.50}};      // m: door het gangboord naar achteren
constexpr double VOOR = 6.4;                                  // m voor het midden begint het voordek
constexpr double REIK = 4.0, ZIET = 12.0;                     // m: zo ver gooit hij, en zo ver weg pakt hij de tros al
constexpr double TEMPO = 1.3, DRAAIT = 5.0, ZAKT = 1.5;       // m/s, rad/s en m/s
constexpr double WEER_VRIJ = 5.0, ZEGT = 4.0;                 // s
constexpr double GAS_ERAF = 1.0, BIJ_SLUIS = 60.0;             // s, en m
constexpr double VERDER = 20.0;                               // m varen na het losgooien
constexpr double LIGT_STIL = 0.4;                                  // m/s
constexpr double ZICHT = 160.0, HOORT = 40.0;                 // m
constexpr uint32_t ZAAD = 410u;
constexpr int BLOND = 3, DONKERBLAUW = 6, GROEN = 2;          // eigen::HAAR en eigen::STOF

}  // namespace

/// Staat er een echte speler op het voordek, of komt die eraan?
bool VletSpel::Binnen::Ole::iemand_voor(const Motorplek& m) const {
	if (b.te_voet && m.dek->aan_boord && !m.dek->binnen() && m.dek->lok.x > VOOR) return true;
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen)
		if (a.er && a.toen.te_voet && a.toen.loper.dek == nr && a.toen.loper.x > VOOR) return true;
	return false;
}

/// Staat hij op zijn plek, en is er op dit schip iets met lijnen te doen? In de kolk houdt de bemanning ze al, en met een sleep eraan of voor anker blijft hij eraf.
bool VletSpel::Binnen::Ole::aan_het_werk(const Motorplek& m) const {
	const boten::Wachtschip& w = *m.wacht();
	const Vector3 p = m.boot->plek();
	if (achter || !pad.empty() || b.bezig() || w.vast || m.boot->vast || w.anker.fase != 0) return false;
	if (b.plas.op_route(p.x) && b.plas.route->sluizen.kolk(Vector2(p.x, p.z)) >= 0) return false;
	return b.slepen->leeg(Slepen::MOTOR + nr) && b.slepen->achter_wie(Slepen::MOTOR + nr) < 0;
}

bool VletSpel::Binnen::Ole::in_reik() const {
	if (lijn < 0 || !doel.er) return false;
	const Vector3 p = b.motorboten[static_cast<size_t>(nr)].dek->naar_schip(doel.wal);
	return std::hypot(p.x - plek.x, p.z - plek.z) < REIK;
}

/// Ligt alleen zijn eigen lijn vast en ligt het schip stil bij een kant, dan kan de rest ook vast.
bool VletSpel::Binnen::Ole::alles_kan(const boten::Wachtschip& w) const {
	if (achter || w.vast || w.trossen.aantal_vast() == 0 || w.vaart() > LIGT_STIL) return false;
	for (const boten::Trossen::Lijn& l : w.trossen.lijnen) if (l.vast && (!l.hand || l.in_sluis)) return false;
	return b.ligging(b.motorboten[static_cast<size_t>(nr)]).kant != 0.0;
}

/// Doet de knop een worp? Ligt het schip al stil langs een kant, dan maakt hij daar meteen alles vast.
bool VletSpel::Binnen::Ole::kan_gooien(const boten::Wachtschip& w) const {
	return w.trossen.aantal_vast() == 0 && in_reik() && (w.vaart() > LIGT_STIL || b.ligging(b.motorboten[static_cast<size_t>(nr)]).kant == 0.0);
}

void VletSpel::Binnen::Ole::gooi(boten::Wachtschip& w) {
	b.meters.bericht = "Ole: " + w.leg_om(lijn, doel.wal, doel.straal, doel.sluis, doel.bolder);
	zegt = std::string(Voordek::naam(lijn)) + " ligt!";
	zegt[0] = static_cast<char>(zegt[0] - 'a' + 'A');
	zegt_t = ZEGT;
	lijn = -1;
	doel.er = false;
}

bool VletSpel::Binnen::Ole::knop(boten::Wachtschip& w) {
	if (nr < 0 || b.aan_stuur != nr) return false;
	if (alles_kan(w)) {
		w.trossen.zet_alle(false);
		b.meters.bericht = w.wissel_alles(b.ligging(b.motorboten[static_cast<size_t>(nr)]));
		return true;
	}
	if (!kan_gooien(w)) return false;
	gooi(w);
	return true;
}

void VletSpel::Binnen::Ole::vul() {
	b.meters.ole.clear();
	const boten::Wachtschip* w = nr >= 0 && b.aan_stuur == nr ? b.motorboten[static_cast<size_t>(nr)].boot->wachtschip() : nullptr;
	if (!w) return;
	if (alles_kan(*w)) b.meters.ole = "Alles vastmaken";
	else if (kan_gooien(*w)) b.meters.ole = std::string("Ole: ") + Voordek::naam(lijn) + (doel.sluis ? " om de bolder" : " om de paal");
}

/// Naar zijn volgende plek, en met zijn gezicht naar de paal of naar voren.
void VletSpel::Binnen::Ole::loop(const Motorplek& m, double dt) {
	const Vector3 paal = doel.er ? m.dek->naar_schip(doel.wal) : Vector3();
	const Vector2 hier(plek.x, plek.z), rust = achter ? Vector2(GANG[2][0], GANG[2][1] * signf(plek.z)) : Vector2(STAAT_X, lijn >= 0 && doel.er ? signf(paal.z) * OPZIJ : lagen > 0 ? clampf(plek.z, -OPZIJ, OPZIJ) : 0.0);      // ligt er een lijn, dan blijft hij erbij
	const Vector2 naar = pad.empty() ? rust : pad.front();
	const double ver = hier.distance_to(naar), stuk = minf(TEMPO * dt, ver);
	double wil = lijn >= 0 && doel.er ? std::atan2(paal.z - plek.z, paal.x - plek.x) : achter ? GD_PI : lagen > 0 ? koers : 0.0;
	double vaart = 0.0;
	if (ver > 0.02) {
		plek.x += (naar.x - hier.x) / ver * stuk;
		plek.z += (naar.y - hier.y) / ver * stuk;
		if (ver > 0.1) {
			wil = std::atan2(naar.y - hier.y, naar.x - hier.x);
			vaart = TEMPO;
		}
	} else if (!pad.empty()) pad.erase(pad.begin());
	const double y = m.hut->top(plek.x, plek.z);
	if (y == y && y < 2.0) plek.y = move_toward(plek.y, y, ZAKT * dt);
	koers += clampf(wrapf(wil - koers, -GD_PI, GD_PI), -DRAAIT * dt, DRAAIT * dt);
	lijf->volg(dt, {LijfStand::GANG, vaart, 0.0});
	b.voordek->pak(*lijf, pakt, lijn >= 0, dt);
}

void VletSpel::Binnen::Ole::stap(double dt) {
	if (nr < 0) for (size_t i = 0; i < b.motorboten.size(); i++) if (b.motorboten[i].hut) nr = static_cast<int>(i);
	if (nr < 0 || dt <= 0.0) return;
	Motorplek& m = b.motorboten[static_cast<size_t>(nr)];
	if (!m.wacht()) return;
	if (!lijf) {
		lijf = std::make_unique<Lijf>(b.lijf);
		lijf->word(ZAAD);
		plek = Vector3(STAAT_X, m.hut->top(STAAT_X, 0.0), 0.0);
	}
	zegt_t = maxf(zegt_t - dt, 0.0);
	// plaats maken, door het gangboord aan de andere kant dan waar jij langs kwam, en weer terug
	const bool vol = iemand_voor(m);
	vrij_t = vol ? 0.0 : vrij_t + dt;
	if (vol != achter && (vol || vrij_t > WEER_VRIJ)) {
		achter = vol;
		double kant = plek.z < 0.0 ? -1.0 : 1.0;
		if (vol && b.te_voet && m.dek->aan_boord) kant = m.dek->lok.z > 0.0 ? -1.0 : 1.0;
		pad.clear();
		for (int i = 0; i < 3; i++) {
			const double* g = GANG[vol ? i : 2 - i];
			if (vol ? g[0] < plek.x + 0.1 : g[0] > plek.x - 0.1) pad.push_back(Vector2(g[0], g[1] * kant));
		}
	}
	// welke paal, en welke lijn
	boten::Trossen& t = m.wacht()->trossen;
	const Vector3 p = m.boot->plek();
	const bool land = Voordek::los(m, 0), spring = Voordek::los(m, 1);
	bool eigen = !land || !spring;            // zijn eerste lijn ligt al, en verder geen
	for (const boten::Trossen::Lijn& l : t.lijnen) if (l.vast && !l.hand) eigen = false;
	if (t.aantal_vast() < lagen) tweede = false;      // de schipper gooide er een los: dan legt hij hem niet meteen terug
	lagen = t.aantal_vast();
	if (t.aantal_vast() > 0) {
		mag = false;
		los_bij = p;
	} else if (p.distance_to(los_bij) > VERDER) mag = tweede = true;
	lijn = -1;
	if (aan_het_werk(m) && (land || spring) && (lagen == 0 || (eigen && tweede))) {
		b.voordek->vind(m, m.dek->naar_kaart(plek), ZIET, nullptr, doel);
		if (doel.er) {
			const int past = b.voordek->past(m, 0, doel.wal), ander = 1 - past;
			lijn = Voordek::los(m, past) ? past : eigen ? -1 : ander;      // een tweede lijn alleen als die daar ook goed ligt
		}
	} else doel.er = false;
	loop(m, dt);
	// uit zichzelf gooit hij als het gas er even af is: dan wil de schipper hier blijven. Met gas erop vaart hij erlangs, en bij een sluis
	// wil hij meestal naar binnen: dan doet Ole het op de knop
	boten::Wachtschip* const w = m.boot->wachtschip();
	uit_t = m.boot->gas() < m.boot->neutraal() ? uit_t + dt : 0.0;
	const bool sluis = b.plas.route && b.plas.route->sluizen.ver(Vector2(p.x, p.z)) < BIJ_SLUIS;
	const bool wil = w && b.aan_stuur == nr && uit_t > GAS_ERAF && !sluis && pakt > 0.9 && in_reik();
	if (wil && (eigen ? w->vaart() < LIGT_STIL : mag)) gooi(*w);
}

void VletSpel::Binnen::Ole::toon(std::vector<AndereLoper>& uit) const {
	if (!lijf || b.film || b.samen->race()) return;
	const Motorplek& m = b.motorboten[static_cast<size_t>(nr)];
	if (m.weg) return;
	const Vector3 p = m.dek->naar_kaart(plek);
	const Vector2 ik = b.mijn_plek();
	const double ver = std::hypot(p.x - ik.x, p.z - ik.y);
	if (ver > ZICHT) return;
	AndereLoper l;
	l.plek = {p.x, p.y, p.z};
	l.koers = m.boot->koers() + koers;
	l.lijf = lijf.get();
	if (zegt_t > 0.0 && ver < HOORT) l.naam = "Ole: " + zegt;
	l.zegt = true;
	l.vloot = b.boot_nr;
	l.kleren.gekozen = true;
	l.kleren.haar = BLOND;
	l.kleren.jas = GROEN;
	l.kleren.broek = DONKERBLAUW;
	uit.push_back(l);
}

void VletSpel::Binnen::Ole::teken(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) const {
	if (!lijf || lijn < 0 || pakt < 0.5 || &m != &b.motorboten[static_cast<size_t>(nr)]) return;
	const Vector3 voor(std::cos(koers), 0.0, std::sin(koers)), dwars(-voor.z, 0.0, voor.x);
	const auto hand = [&](int kant) {
		const auto p = lijf->palm_in(lijf->stand_nu(), kant);
		return Vector3(plek.x, plek.y + p[1], plek.z) + voor * p[0] + dwars * p[2];
	};
	b.voordek->bos(m, st, lijn, doel.er ? &doel.wal : nullptr, hand(1), hand(0), voor, dwars, uit);
}

}  // namespace vletspel
