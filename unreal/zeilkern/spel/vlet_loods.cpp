// De oude schrammen op de reservevlet, en de klussende scouts neerzetten (scripts/gameplay/vloot_haven.gd en loods_klussers.gd).
#include "../eigen/zeiler.h"
#include "loods.h"

#include <algorithm>
#include <ctime>

#include "klus.h"
#include "samen.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double SCHUIF = 0.2;                                          // m: zoveel verschilt de plek van een oude schram per keer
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
	schrammen(4711);
}

/// zaad bepaalt waar ze precies zitten en hoe ze eruitzien.
void VletSpel::Binnen::Loods::schrammen(int zaad) {
	staat = {};
	for (int i = 0; i < 4; i++) eigen::oude_schram(staat, b.eigen->huid, OUD[i].zone, OUD[i].x + SCHUIF * ((zaad / 7 + 37 * i) % 41 - 20) / 20.0, OUD[i].kant, OUD[i].hard, zaad + 97 * i);
	schade.neem_over(staat);
}

void VletSpel::Binnen::Loods::bewaar(eigen::Profiel& p) const {
	if (!b.helling->er) return;
	p.loods[0] = staat;
	for (int i = 0; i < eigen::HOUTSTUKKEN; i++) p.loods[1 + i] = b.klus->hout[i].staat;
}

void VletSpel::Binnen::Loods::neem_over(const eigen::Profiel& p) {
	if (!b.helling->er) return;
	const auto te_doen = [](const eigen::Schade& s) { return !s.deuken.empty() || std::any_of(s.plekken.begin(), s.plekken.end(), [](const eigen::SchadePlek& q) { return q.stap != eigen::KLAAR; }); };
	const int zaad = static_cast<int>(std::time(nullptr) % 90000);
	if (te_doen(p.loods[0])) schade.neem_over(staat = p.loods[0]);
	else schrammen(zaad);
	for (int i = 0; i < eigen::HOUTSTUKKEN; i++) {
		Klus::Hout& h = b.klus->hout[i];
		h.schade->neem_over(h.staat = te_doen(p.loods[1 + i]) ? p.loods[1 + i] : eigen::oud_hout(static_cast<eigen::HoutStuk>(i), zaad + i));
	}
}

void VletSpel::Binnen::Loods::verder(double dt) {
	if (!b.helling->er) return;
	if (schade.verder(dt) > 0 && schade.bewaar(staat)) b.eigen->veranderd();      // de verf is droog: die plek is weg
	if (tweede.plek >= 0 && tweede.plek == b.helling->erf.plek) tweede.plek = tweede.plek == RESERVE_PLEK ? VRIJE_PLEK : RESERVE_PLEK;      // net tegelijk neergezet
	zet_boot();
	zet_scouts(dt);
	b.helling->zet_thuis(dt, scouts);
	if (b.plas.route) b.sluiswacht.stap(dt, b.plas.route->sluizen, b.mijn_plek(), b.env.sim_time, b.lijf, b.boot_nr, scouts);
}

int VletSpel::Binnen::Loods::vrije_plek() const {
	if (!b.samen->doet_mee()) return tweede.plek == RESERVE_PLEK ? VRIJE_PLEK : RESERVE_PLEK;
	for (int i = VRIJE_PLEK; i < PLEKKEN; i++) if (!b.helling->buur(i)) return i;
	return -1;
}

void VletSpel::Binnen::Loods::geef_in_hand(AndereLoper& l, int spul, bool bank) {
	const std::array<double, 3> q = l.lijf->hand();
	const Stand3 mens{draai_y(GD_PI * 0.5 - l.koers), vec(l.plek)};
	const eigen::SpulSoort soort = eigen::spul_soort(spul);
	const bool blok = soort == eigen::SCHUURPAPIER || soort == eigen::VERF;      // een schuurblok of kwast; de rest is het model uit je eigen hand, en dat wijst langs -z
	l.vast = blok ? std::string("loods_werk_") + eigen::SPUL[spul].sleutel : soort == eigen::SOP || soort == eigen::SPONS ? "loods_hand_spons" : std::string("loods_hand_") + eigen::SPUL[spul].sleutel;
	const Stand3 hand = mens * Stand3{draai_z(bank ? BANK_HOOK : ROMP_HOOK), Vector3(q[0], q[1], q[2])};
	l.hand = houding(blok ? hand : hand * Stand3{draai_y(-GD_PI * 0.5), Vector3(0.0, 0.0, 0.0)});
}

void VletSpel::Binnen::Loods::zet_scouts(double dt) {
	scouts.clear();
	const Helling& h = *b.helling;
	LoodsDrukte nu;
	nu.jij = b.te_voet ? h.t.naar_terrein(b.loper.x, b.loper.z) : h.t.naar_terrein(b.vlet.pos.x, b.vlet.pos.z);
	if (afstand(nu.jij, {7.8, -15.8}) > ZICHT) return;
	nu.te_voet = b.te_voet;
	nu.klust = b.klus->bezig();
	nu.kar = (h.erf.vrij && h.erf.kar.a < 17.0) || (h.ander.vrij && h.ander.kar.a < 17.0);
	for (int i = 0; i < PLEKKEN; i++) nu.bezet[i] = i == tweede.plek || i == h.erf.plek || h.buur(i);
	klussers.verder(dt, nu);
	const bool binnen = nu.jij.a > LOODS_A0 && nu.jij.a < LOODS_A1 && nu.jij.d > LOODS_D0 && nu.jij.d < LOODS_D1;
	if (!binnen && !h.deuren_op_een_kier()) return;      // dicht: van buiten zie je ze niet
	for (size_t i = 0; i < klussers.wie.size(); i++) {
		const Klusser& w = klussers.wie[i];
		if (!lijven[i]) lijven[i] = std::make_unique<Lijf>(b.lijf);
		lijven[i]->word(300u + static_cast<uint32_t>(i));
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
		if (w.werk.spul != eigen::NIETS_VAST && w.pad.empty()) geef_in_hand(l, w.werk.spul, bank);
		scouts.push_back(l);
	}
}

const std::vector<AndereLoper>& VletSpel::klussers() const { return b->loods->scouts; }

}  // namespace vletspel
