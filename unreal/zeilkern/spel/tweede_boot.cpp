// De boot die jij hebt laten staan: wisselen met de reservevlet uit de loods en weer terug (scripts/gameplay/vloot_haven.gd en loods_mode.gd).
#include "loods.h"
#include "samen.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double INSTAP = 3.0, INSTAP_ZWEM = 4.5, HOOG = 2.6;      // m, zoals bij je eigen boot (vlet_wal.cpp)
constexpr double DICHTBIJ = 25.0;                                  // m: verder weg hoeft de botsing het niet te weten
constexpr double RUIMTE = 7.0;                                     // m tussen twee boten
}

bool VletSpel::Binnen::Loods::ligt() const { return tweede.plek < 0 && !b.bezig() && !b.samen->doet_mee(); }

std::string VletSpel::Binnen::Loods::naam(int nr) const { return is_eigen(nr) && !(nr == b.boot_nr ? b.als_club : tweede.club) ? b.eigen->p.vlet.naam : (*b.vloot)[nr].naam; }

Vector2 VletSpel::Binnen::Loods::hartlijn() const {
	const Tuig& t = b.tuigen[(*b.vloot)[tweede.nr].schouw ? 1 : 0];
	return Vector2(std::cos(tweede.yaw), -std::sin(tweede.yaw)) * (t.half_lang - t.half_breed);
}

double VletSpel::Binnen::Loods::tot() const {
	const Vector2 half = hartlijn();
	return wedstrijd::afstand_lijnstuk(Vector2(b.loper.x, b.loper.z), tweede.p - half, tweede.p + half);
}

bool VletSpel::Binnen::Loods::bij_boot() const {
	if (!b.te_voet || !ligt() || absf(b.loper.y - beeld.boot.plek.y) > HOOG) return false;
	const double ver = tot();
	if (ver >= (b.loper.zwemt ? INSTAP_ZWEM : INSTAP) || (b.kan_in() && b.tot_boot() < ver)) return false;
	const int motor = b.kan_motorboot();
	return motor < 0 || b.motorboten[motor].tot(b.loper.x, b.loper.z) >= ver - b.half_breed;
}

void VletSpel::Binnen::Loods::stap_in() {
	const Helling& h = *b.helling;
	if (h.erf.plek < 0 && (h.kar.vast || h.erf.vrij)) {
		b.meters.bericht = "Je andere boot staat nog op de kar";
		return;
	}
	if (h.erf.plek < 0 && b.vast != 1 && b.vast != 2) {
		b.meters.bericht = "Maak eerst je andere boot vast";
		return;
	}
	wissel();
	b.te_voet = false;
	b.invoer["sheet"] = 0.55;
	b.invoer["jib_sheet"] = 0.5;
	b.meters.bericht = "Aan boord van de " + naam(b.boot_nr) + ". Gooi eerst los";
}

void VletSpel::Binnen::Loods::wissel() {
	const Tweede nu = tweede;
	Helling& h = *b.helling;
	BoatPhysics& v = b.vlet;
	tweede = {};
	tweede.nr = b.boot_nr;
	tweede.club = b.als_club;
	tweede.plek = h.erf.plek;
	tweede.boeg_achter = h.kar.boeg_land;
	h.erf.plek = -1;
	if (tweede.plek < 0) {
		tweede.p = Vector2(v.pos.x, v.pos.z);
		tweede.yaw = v.yaw;
		tweede.diep = v.pos.y - b.plas.water_y(b.env, v.pos.x, v.pos.z, b.env.sim_time);
		tweede.vast = b.vast;
		tweede.lijnen = b.landvasten;
	}
	b.neem_tuig(nu.nr);
	b.als_club = nu.club;
	b.gekozen = nu.nr;
	b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	h.zet_droog(false);
	v.reset_state(nu.p.x, nu.p.y, GD_PI * 0.5 - nu.yaw);
	v.main_hoist = v.jib_hoist = 0.0;
	if (nu.plek < 0) v.pos.y = b.plas.water_y(b.env, nu.p.x, nu.p.y, b.env.sim_time) + nu.diep;
	b.op_nieuwe_plek();
	b.vast = nu.plek < 0 ? nu.vast : 1;
	b.landvasten = nu.lijnen;
	zet_boot();
}

void VletSpel::Binnen::Loods::herstel() {
	tweede = {};
	if (b.helling->erf.plek == tweede.plek) tweede.plek = VRIJE_PLEK;
	zet_boot();
}

void VletSpel::Binnen::Loods::terug() {
	if (b.gekozen == boten::RESERVE) b.gekozen = tweede.nr;
	if (b.boot_nr == boten::RESERVE) b.neem_boot(b.gekozen);
	herstel();
}

/// Ligt de tweede boot waar jij begint, dan gaat hij weg: jij neemt zijn plek in.
void VletSpel::Binnen::Loods::maak_ruimte(double x, double z) {
	if (tweede.plek >= 0 || tweede.p.distance_to(Vector2(x, z)) > RUIMTE) return;
	if (b.boot_nr == boten::RESERVE) b.neem_tuig(b.gekozen = tweede.nr);
	herstel();
}

void VletSpel::Binnen::Loods::hinder(const Vector2& bij, Variant& uit) const {
	if (!ligt() || tweede.p.distance_to(bij) > DICHTBIJ) return;
	const Vector2 half = hartlijn();
	uit.append(Variant::boek({{"a", tweede.p - half}, {"b", tweede.p + half}, {"r", b.tuigen[beeld.schouw ? 1 : 0].half_breed}, {"v", Vector2()}, {"boot", true}}));
}

void VletSpel::Binnen::Loods::romp(std::vector<Loper::Romp>& uit) const {
	if (!ligt()) return;
	const Vector2 half = hartlijn(), a = tweede.p - half, c = tweede.p + half;
	uit.push_back({a.x, a.y, c.x, c.y, b.tuigen[beeld.schouw ? 1 : 0].half_breed});
}

/// Hoe hij eruitziet en waar hij is.
void VletSpel::Binnen::Loods::zet_boot() {
	if (!b.helling->er) return;
	const bool schouw = (*b.vloot)[tweede.nr].schouw;
	const Tuig& t = b.tuigen[schouw ? 1 : 0];
	const bool nieuw = tweede.nr != getoond;
	if (nieuw) {
		getoond = tweede.nr;
		beeld.uiterlijk = std::make_shared<Uiterlijk>(b.eigen->romp, b.eigen->huid);
	}
	Uiterlijk& u = *beeld.uiterlijk;
	u.leen = schade_tweede();
	u.boot = eigen_tweede() ? b.eigen->scherm.uiterlijk() : EigenBeeld();
	u.vuil = u.boot.er ? b.eigen->p.vlet.vuil : 0.0;
	beeld.vloot = tweede.nr;
	beeld.bemand = false;
	beeld.scouts = 1;
	beeld.stil = true;
	beeld.kaal = tweede.plek >= 0;
	beeld.sleeplijn.clear();
	const double water = beeld.kaal ? 0.0 : b.plas.water_y(b.env, tweede.p.x, tweede.p.y, b.env.sim_time);
	if (nieuw || !beeld.kaal) {
		b.meet_tuigen();
		b.maak_ander(beeld, {tweede.p, tweede.yaw, water + tweede.diep}, t, {{0.0, 0.0}});
	}
	if (beeld.kaal) {
		const Stand& s = LOODS_PLEK[tweede.plek];
		beeld.boot = houding(b.helling->stel({s.a, s.d}, boot_hoogte(maat()), s.hoek + (tweede.boeg_achter ? GD_PI : 0.0)));
		return;
	}
	const Basis om = draai_y(tweede.yaw).inverse();
	const Vector3 hier(tweede.p.x, water + tweede.diep, tweede.p.y);
	for (const Landvast& l : tweede.lijnen) maak_lijn(beeld.sleeplijn, l.oog, om * (l.wal - hier), 0.008);
}

const AndereBoot& VletSpel::tweede_boot() const { return b->loods->beeld; }
bool VletSpel::tweede_te_zien() const { return b->helling->er && (b->loods->beeld.kaal || b->loods->ligt()); }
bool VletSpel::in_reserve() const { return b->vloot == &boten::DE_PLAS && b->boot_nr == boten::RESERVE; }
const eigen::SchadeBeeld& VletSpel::reserve_schade() { return b->loods->schade.beeld(); }

}  // namespace vletspel
