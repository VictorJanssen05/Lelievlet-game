// Beginnen op de steiger van Maasgroep 18 naast je boot, en van daar in een andere boot stappen. Waar alles ligt staat in ligplaatsen.cpp.
#include "eigen.h"
#include "helling.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double INSTAP = 3.0, INSTAP_ZWEM = 4.5, HOOG = 2.6;      // m, zoals bij je eigen boot (vlet_wal.cpp)
constexpr double ACHTER_JE = 1.0;                                  // m: zoveel telt een boot achter je rug verder weg
constexpr double WACHT = 3.0;                                      // s op de server
constexpr double ZICHT_STUK = 0.5, ZICHT_RUIM = 0.6;              // m langs de blik van de camera, en ruimte naast een schip
constexpr double ZICHT_HOEK = 0.05, ZICHT_VOORKEUR = 0.4;         // rad; zoveel liever naar de ene kant, anders springt de camera heen en weer
constexpr double SPRONG = 0.45;                                    // m van de rand van de steiger waar je begint
}

VletSpel::Binnen::Ligplaatsen::Ligt VletSpel::Binnen::Ligplaatsen::leg_klaar() {
	if (plas() && b.boot_nr == boten::RESERVE) {      // die gaat terug naar de loods
		const bool club = b.loods->tweede.club;
		b.neem_tuig(b.gekozen = b.loods->tweede.nr);
		b.als_club = club;
	}
	if (b.loods->tweede.nr != boten::RESERVE) b.loods->herstel();
	if (!b.samen->doet_mee()) b.slepen->vergeet();      // alles ligt weer op zijn plek
	gelegd = true;
	elders.fill(false);
	opzij.fill(false);
	for (int i = 0; i < aantal(); i++) leg_neer(i, box(i));
	const Ligt& l = ligt[static_cast<size_t>(mijn())];
	b.start["plek"] = Variant::lijst({l.p.x, 0.0, l.p.y});
	b.start["koers"] = rad_to_deg(GD_PI * 0.5 - l.yaw);
	return l;
}

/// Op het hart van de steiger, recht achter de spiegel; bij de Njord op de dwarse tak.
void VletSpel::Binnen::Ligplaatsen::naar_steiger() {
	const helling::Terrein& t = grond();
	const Vector2 p(b.vlet.pos.x, b.vlet.pos.z);
	const helling::Plek boot = t.naar_terrein(p.x, p.y);
	const bool langs = plas() && boot.d > 38.0;
	double x = 0.0, z = 0.0;
	t.naar_kaart(langs ? helling::Plek{boot.a + 0.5, 37.9} : helling::Plek{12.0 + (boot.a < 12.0 ? -SPRONG : SPRONG), boot.d}, x, z);
	b.te_voet = true;
	b.loper.zet(b.kaart, x, z, std::atan2(p.x - x, -(p.y - z)), 0.0);
	b.lijf.volg(0.0, b.loper.stand());
	b.laat_vlet_los();
}

std::string VletSpel::Binnen::Ligplaatsen::naam(int nr) const { return is_eigen(nr) ? b.eigen->p.vlet.naam : (*b.vloot)[nr].naam; }

int VletSpel::Binnen::Ligplaatsen::bij_boot() const {
	if (!b.te_voet || !kan() || b.helling->bezig()) return -1;
	const Vector2 ik(b.loper.x, b.loper.z), kijkt(std::sin(b.loper.koers), -std::cos(b.loper.koers));
	const auto rug = [&](const Vector2& p) { return !b.loper.zwemt && kijkt.dot(p - ik) < 0.0 ? ACHTER_JE : 0.0; };      // er kan aan allebei de kanten een boot liggen
	double ver = 1e9, best = 1e9;
	int uit = -1;
	Vector2 plek;
	for (int i = 0; i < aantal(); i++) {
		Ligt daar;
		if (!leeg(i, daar) || absf(b.loper.y - b.plas.water_y(b.env, daar.p.x, daar.p.y, b.env.sim_time)) > HOOG) continue;
		const double l = tot(i, daar), telt = l + rug(daar.p);
		if (l < (b.loper.zwemt ? INSTAP_ZWEM : INSTAP) && telt < best) best = telt, ver = l, uit = i, plek = daar.p;
	}
	if (uit < 0 || (b.kan_in() && b.tot_boot() + rug(Vector2(b.vlet.pos.x, b.vlet.pos.z)) < best) || (b.loods->bij_boot() && b.loods->tot() < ver)) return -1;
	return liever_motor(b.kan_motorboot(), ver, plek) ? -1 : uit;
}

bool VletSpel::Binnen::Ligplaatsen::liever_motor(int motor, double ver, const Vector2& p) const {
	if (motor < 0) return false;
	const Motorplek& m = b.motorboten[static_cast<size_t>(motor)];
	if (m.dek && m.dek->aan_boord) return true;
	const Vector2 kijkt(std::sin(b.loper.koers), -std::cos(b.loper.koers)), naar = p - Vector2(b.loper.x, b.loper.z);
	if (kan() && !b.loper.zwemt && kijkt.dot(naar) > 0.3 * naar.length()) return false;
	return m.tot(b.loper.x, b.loper.z) < ver - b.half_breed;
}

void VletSpel::Binnen::Ligplaatsen::stap_in(int nr) {
	if (!b.samen->doet_mee()) return neem(nr);
	wil_oud = b.boot_nr;
	wil = nr;      // de server moet het goed vinden: misschien stapt een ander er net in
	wil_t = WACHT;
	leeg(nr, wil_ligt);
	b.samen->kies_boot(nr, true);
}

void VletSpel::Binnen::Ligplaatsen::laat(int nr, const Ligt& waar) {
	const size_t k = static_cast<size_t>(nr);
	leg_neer(nr, waar);
	teken(nr);
	elders[k] = was[k] = ziet[k] = true;      // meteen: er kan een lijn aan vastzitten
	opzij[k] = false;
	vaart[k] = waar.vaart;
	if (waar.vast == 0 && b.samen->reken_ik(Slepen::LIGGER + nr)) b.slepen->maak_los(Slepen::LIGGER + nr);
}

/// Jij zit nu in deze boot, en wat je achterlaat blijft liggen waar het lag, vast of los. Stond het op de kar of in de loods, dan leggen de scouts het
/// terug in zijn box.
void VletSpel::Binnen::Ligplaatsen::neem(int nr) {
	const bool samen = b.samen->doet_mee();
	Ligt daar = samen ? wil_ligt : ligt[static_cast<size_t>(nr)];
	if (!samen && b.slepen->drijft(nr)) daar.vast = 0, daar.vaart = vaart[static_cast<size_t>(nr)];
	BoatPhysics& v = b.vlet;
	const Helling& h = *b.helling;
	const bool op_kant = h.kar.vast || h.droog() || h.erf.plek >= 0;
	b.helling->los();
	const Vector2 p(v.pos.x, v.pos.z);
	const Vector3 snel = v.get_world_velocity();
	const Ligt hier{p, v.yaw, v.pos.y - b.plas.water_y(b.env, p.x, p.y, b.env.sim_time), b.landvasten, b.vast, Vector2(snel.x, snel.z)};
	int oude = -1;
	if (samen) {
		net::MotorStaat s;
		if (wil_oud >= 0 && wil_oud < aantal() && wil_oud != nr && !op_kant && b.samen->ligt_op(net::MOTORBOTEN + wil_oud, s)) oude = wil_oud;
		b.slepen->vergeet_eigen();      // volg_lijnen legt ze straks aan de goede boot
	} else {
		if (oude = mijn(); oude >= 0) {
			if (op_kant) b.slepen->eigen_weg();
			b.slepen->verhuis({{Slepen::EIGEN, Slepen::LIGGER + oude}, {Slepen::LIGGER + nr, Slepen::TUSSEN}});
		} else {      // de reservevlet gaat terug naar de loods
			const Loods::Tweede& t = b.loods->tweede;
			if (const int terug = tweede(); t.plek < 0 && terug >= 0) leg_neer(terug, {t.p, t.yaw, t.diep, t.lijnen, t.vast}), elders[static_cast<size_t>(terug)] = true;
			b.loods->herstel();
			b.slepen->eigen_weg();
			b.slepen->verhuis({{Slepen::LIGGER + nr, Slepen::TUSSEN}});
		}
		const int vloot = is_eigen(nr) ? b.eigen->p.vlet.plek : nr;
		b.neem_tuig(vloot);
		b.gekozen = vloot;
		b.als_club = plas() && nr != EIGEN && b.loods->is_eigen(vloot);
	}
	zet_neer(daar);
	ziet[static_cast<size_t>(nr)] = false;
	if (oude >= 0) laat(oude, op_kant ? box(oude) : hier);
	b.slepen->verhuis({{Slepen::TUSSEN, Slepen::EIGEN}});
	if (b.sleper >= 0) b.vast = 0, b.landvasten.clear();
	b.te_voet = false;
	b.invoer["sheet"] = 0.55;
	b.invoer["jib_sheet"] = 0.5;
	b.meters.bericht = "Aan boord van de " + naam(nr);
}

/// Je boot ligt nu hier, met de zeilen omlaag. Weten we niet hoe hij vastlag, dan gaan de lijnen naar de kant die er is.
void VletSpel::Binnen::Ligplaatsen::zet_neer(const Ligt& daar) {
	BoatPhysics& v = b.vlet;
	b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	b.invoer["rif"] = 0.0;
	v.zet_rif(0.0);
	v.reset_state(daar.p.x, daar.p.y, GD_PI * 0.5 - daar.yaw);
	v.main_hoist = v.jib_hoist = 0.0;
	v.pos.y = b.plas.water_y(b.env, daar.p.x, daar.p.y, b.env.sim_time) + daar.diep;
	b.op_nieuwe_plek();
	v.obstacles = Variant::lijst({});      // daar zit deze boot zelf nog bij
	b.vast = daar.lijnen.empty() && daar.vast != 3 ? 0 : daar.vast;      // na slepen drijft hij los
	b.landvasten = daar.lijnen;
	if (daar.vast != 0 && daar.lijnen.empty()) b.vast = b.zoek_wal(b.landvasten);
	const Vector2 voor(std::cos(v.yaw), -std::sin(v.yaw));
	v.u = daar.vaart.dot(voor);
	v.v = daar.vaart.dot(Vector2(voor.y, -voor.x));
}

void VletSpel::zet_start_steiger() {
	b->start["steiger"] = true;
	b->gewone_wind();
	b->begin();
	b->meng_beeld(1.0, 0.0);
	b->lees_meters();
}

/// Aan boord van je zeilboot: de kleinste hoek opzij van recht achter de boot, waarbij er geen groot schip dat vastligt tussen jou en de camera zit.
double VletSpel::Binnen::Ligplaatsen::vrij_zicht(double afstand) const {
	const Punt &p = b.beeld.boot.plek, &x = b.beeld.boot.x;
	const Vector2 ik(p.x, p.z);
	const double achter = std::atan2(-x.z, x.x) + GD_PI;      // zoals KijkRichting in VletCamera.cpp
	std::vector<Vorm> schepen;
	for (const Motorplek& m : b.motorboten) {
		if (m.weg || !m.boot->vast || !(m.dek || m.sleutel == "thor" || m.sleutel == "aphrodite")) continue;      // over een RIB kijk je heen
		const Vorm v = m.vorm();
		if (wedstrijd::afstand_lijnstuk(ik, v.a, v.b) < v.r + ZICHT_RUIM + afstand) schepen.push_back(v);
	}
	if (schepen.empty()) return 0.0;
	const auto vrij = [&](double hoek) {
		const Vector2 naar(std::cos(achter + hoek), -std::sin(achter + hoek));
		for (double d = 0.0; d <= afstand + ZICHT_STUK; d += ZICHT_STUK)
			for (const Vorm& v : schepen) if (wedstrijd::afstand_lijnstuk(ik + naar * minf(d, afstand), v.a, v.b) < v.r + ZICHT_RUIM) return false;
		return true;
	};
	for (double hoek = 0.0; hoek < GD_PI; hoek += ZICHT_HOEK) {
		if (vrij(hoek)) return hoek;
		if (hoek > ZICHT_VOORKEUR && vrij(ZICHT_VOORKEUR - hoek)) return ZICHT_VOORKEUR - hoek;
	}
	return GD_PI;
}

double VletSpel::schuin_achter(double afstand) const {
	if (!b->ligplaatsen->kan() || b->aan_stuur >= 0) return 0.0;
	if (!b->te_voet) return b->ligplaatsen->vrij_zicht(afstand);
	if (!b->ligplaatsen->plas()) return 0.0;      // daar ligt niets groots achter je
	const helling::Plek p = b->helling->t.naar_terrein(b->loper.x, b->loper.z);
	return std::fabs(p.a - 12.0) < 1.5 && p.d > 5.0 && p.d < 37.0 ? 1.35 : 0.0;
}

int VletSpel::gekozen_boot() const { return b->loods->club_boot(); }

}  // namespace vletspel
