// De reservevlet op zijn bokken en de klussende scouts neerzetten (scripts/gameplay/vloot_haven.gd en loods_klussers.gd).
#include "loods.h"

#include "klus.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double ZICHT = 45.0;                                          // m: van verder weg zie je ze niet
constexpr double BANK_HOOK = 0.35, ROMP_HOOK = 1.25;                    // rad: haren of papier omlaag op de bank, naar voren tegen een romp
constexpr eigen::Zone ROOD = eigen::ROOD, GEEL = eigen::GEEL, BEIGE = eigen::BEIGE;
/// Oude schrammen: zone, x, kant, en hoe hard het ging (0..1). De meeste aan de kant waar je ruimte hebt.
const struct { eigen::Zone zone; double x, kant, hard; } OUD[] = {{ROOD, 0.9, -1.0, 0.88}, {GEEL, -0.5, -1.0, 0.52}, {BEIGE, -1.5, -1.0, 0.45}, {ROOD, 0.0, 1.0, 0.52}};
/// Huid en haar; ze dragen alle drie een blauwe overall.
constexpr int HUID[Klussers::AANTAL] = {1, 3, 1}, HAAR[Klussers::AANTAL] = {1, 0, 3}, BLAUW = 6;
}

void VletSpel::Binnen::Loods::begin() {
	if (!b.helling->er) return;
	staat = {};
	for (int i = 0; i < 4; i++) eigen::oude_schram(staat, b.eigen->huid, OUD[i].zone, OUD[i].x, OUD[i].kant, OUD[i].hard, 4711 + 97 * i);
	schade.neem_over(staat);
	zet_vlet();
}

void VletSpel::Binnen::Loods::zet_vlet() {
	const Stand& s = LOODS_PLEK[RESERVE_PLEK];
	b.klus->beeld.reserve = houding(b.helling->stel({s.a, s.d}, boot_hoogte(VLET), s.hoek + (boeg_achter ? GD_PI : 0.0)));
}

void VletSpel::Binnen::Loods::draai_om() {
	boeg_achter = !boeg_achter;
	zet_vlet();
}

void VletSpel::Binnen::Loods::verder(double dt) {
	if (!b.helling->er) return;
	if (schade.verder(dt) > 0) schade.bewaar(staat);      // de verf is droog: die plek is weg
	zet_scouts(dt);
}

void VletSpel::Binnen::Loods::zet_scouts(double dt) {
	scouts.clear();
	const Helling& h = *b.helling;
	LoodsDrukte nu;
	nu.jij = b.te_voet ? h.t.naar_terrein(b.loper.x, b.loper.z) : h.t.naar_terrein(b.vlet.pos.x, b.vlet.pos.z);
	if (afstand(nu.jij, {7.8, -15.8}) > ZICHT) return;
	nu.te_voet = b.te_voet;
	nu.klust = b.klus->bezig();
	nu.kar = h.erf.vrij && h.erf.kar.a < 17.0;
	for (int i = 0; i < PLEKKEN; i++) nu.bezet[i] = i == RESERVE_PLEK || i == h.erf.plek;
	klussers.verder(dt, nu);
	for (size_t i = 0; i < klussers.wie.size(); i++) {
		const Klusser& w = klussers.wie[i];
		if (!lijven[i]) lijven[i] = std::make_unique<Lijf>(b.lijf);
		const bool bank = w.werk.boot < 0;
		const LijfStand::Soort werk = eigen::spul_soort(w.werk.spul) == eigen::SCHUURPAPIER ? LijfStand::SCHUUR : LijfStand::KWAST;
		lijven[i]->volg(dt, {w.werkt ? werk : LijfStand::GANG, w.vaart, w.werkt && bank ? 1.0 : 0.0});
		AndereLoper l;
		double x = 0.0, z = 0.0;
		h.t.naar_kaart(w.p, x, z);
		l.plek = {x, KADE + 0.05, z};
		l.koers = h.t.koers(std::cos(w.hoek), std::sin(w.hoek));
		l.lijf = lijven[i].get();
		l.naam = w.zegt;
		l.vloot = b.boot_nr;
		l.kleren.huid = HUID[i];
		l.kleren.haar = HAAR[i];
		l.kleren.jas = l.kleren.broek = BLAUW;
		l.kleren.gekozen = true;
		if (w.werk.spul != eigen::NIETS_VAST && w.pad.empty()) {
			const std::array<double, 3> q = lijven[i]->hand();
			const Stand3 mens{draai_y(GD_PI * 0.5 - l.koers), vec(l.plek)};
			l.vast = std::string("loods_werk_") + eigen::SPUL[w.werk.spul].sleutel;
			l.hand = houding(mens * Stand3{draai_z(bank ? BANK_HOOK : ROMP_HOOK), Vector3(q[0], q[1], q[2])});
		}
		scouts.push_back(l);
	}
}

const std::vector<AndereLoper>& VletSpel::klussers() const { return b->loods->scouts; }
const eigen::SchadeBeeld& VletSpel::reserve_schade() { return b->loods->schade.beeld(); }

}  // namespace vletspel
