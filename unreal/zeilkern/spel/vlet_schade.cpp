// Schade aan je eigen vlet tijdens het varen: meeluisteren met botsingen, vuil en vaaruren bijhouden, en vertellen wat er misging
// (scripts/gameplay/boot_schade.gd en eigen_vlet.gd). De boten van de club houden nooit iets over.
#include <ctime>

#include "eigen.h"
#include "helling.h"
#include "loods.h"
#include "toetsen.h"

namespace vletspel {

namespace {
constexpr double VUIL_UREN = 9.0;      // zoveel uur varen tot de romp echt toe is aan een sopje
constexpr double KLEINSTE = 0.25;      // m/s: langzamer is dobberen, geen varen
constexpr double ROUTE_X = -780.0;     // m, ten westen hiervan zijn de kades van steen (de vaarroute)

eigen::Stof stof_van(const Variant& ob, double x) {
	const std::string mat = ob.get("mat", "").tekst();
	if (mat == "rubber") return eigen::RUBBER;
	if (mat == "staal") return eigen::STAAL;
	return ob.has("boot") ? eigen::VLET : x < ROUTE_X ? eigen::STEEN : eigen::HOUT;
}
}

void VletSpel::Binnen::Eigen::begin(const std::string& vlet_huid) {
	huid.lees(vlet_huid);
	meter.wis();
	b.vlet.raak_cb = [this](const Variant& ob, const Vector2& l, const Vector2& n, double vn, double vt, double kracht, double deel, double dt) {
		if (!vaart()) return;
		const Vector2 a(ob["a"]), v(ob.get("v", Vector2()));
		int64_t wie = -1;      // wat beweegt is een boot
		if (v.x == 0.0 && v.y == 0.0) wie = (static_cast<int64_t>(std::floor(a.x * 2.0 + 0.5)) + (int64_t{1} << 30)) << 32 | (static_cast<int64_t>(std::floor(a.y * 2.0 + 0.5)) + (int64_t{1} << 30));
		meter.contact(wie, stof_van(ob, a.x), l.x, l.y, n.x, n.y, vn, vt, kracht, deel, dt);
	};
	b.vlet.wal_cb = [this](bool vooruit, double zij, double v, double massa) { if (vaart()) meter.wal(vooruit, zij, v, massa); };
	in_loods = [this] { return (vaart() && b.helling->erf.plek >= 0) || (b.loods->is_eigen(b.loods->tweede.nr) && b.loods->tweede.plek >= 0); };
	beurt = [this] { als_nieuw(); };
}

/// De computer vaart: dat telt niet mee en laat niets na.
bool VletSpel::Binnen::Eigen::demo() const { return (b.les.bezig() && b.les.voordoen) || (b.baan.bezig() && b.baan.voordoen) || b.film; }

void VletSpel::Binnen::Eigen::na_stap(bool gevaren) {
	if (!vaart() || !gevaren || b.helling->kar.vast || demo()) {
		meter.wis();
		return;
	}
	meter.stootwillen = b.stoot == 1;
	meter.stap(STAP);
	const double v = std::hypot(b.vlet.u, b.vlet.v);
	if (b.te_voet || b.aan_stuur >= 0 || b.vast != 0 || v < KLEINSTE) return;
	eigen::EigenVlet& e = p.vlet;
	e.uren += STAP / 3600.0;
	e.meters += v * STAP;
	e.vuil = minf(1.0, e.vuil + STAP / (VUIL_UREN * 3600.0));
}

void VletSpel::Binnen::Eigen::verder(double dt) {
	if (!p.vlet.er) return;
	for (const eigen::Klap& k : meter.haal()) {
		const bool aangevaren = !k.schuur && (k.stof == eigen::VLET || k.stof == eigen::STAAL || k.stof == eigen::BOOT || k.stof == eigen::RUBBER);
		if ((b.vast == 1 || b.vast == 2) && !aangevaren) continue;      // aan de lijnen schommelt hij de hele dag tegen de steiger
		if (!k.schuur && k.v > 0.25) p.vlet.botsingen++;
		const int n = eigen::niveau(eigen::verwerk(p.vlet, k, huid, std::time(nullptr)));
		if (n == 0) continue;
		schade_veranderd();
		if (!k.schuur) b.meters.bericht = eigen::uitleg(k, n, toets_naam(STOOTWILLEN));
	}
	if (gezien != p.vlet.versie) neem_over();
	if (const int klaar = schade.verder(dt)) {
		p.vlet.reparaties += klaar;
		bewaar_schade();
		gezien = p.vlet.versie;
	}
}

void VletSpel::Binnen::Eigen::neem_over() {
	gezien = p.vlet.versie;
	schade.neem_over(p.vlet);
}

void VletSpel::Binnen::Eigen::als_nieuw() {
	eigen::EigenVlet& v = p.vlet;
	v.reparaties += static_cast<int>(v.plekken.size() + v.deuken.size());
	v.plekken.clear();
	v.deuken.clear();
	v.vuil = 0.0;
	schade_veranderd();
}

bool VletSpel::zet_romp(const std::string& glb) {
	if (!b->eigen->romp.lees_glb(glb)) return false;
	b->eigen->neem_over();
	b->loods->schade.neem_over(b->loods->staat);
	return true;
}
const eigen::Romp& VletSpel::romp() const { return b->eigen->romp; }
const eigen::SchadeBeeld& VletSpel::schade() { return b->eigen->schade.beeld(); }
const std::vector<eigen::Kuil>& VletSpel::kuilen(int& versie) const {
	versie = b->eigen->schade.deuk_versie();
	return b->eigen->schade.kuil();
}

void VletSpel::doe_klap(const eigen::Klap& k) {
	Binnen::Eigen& e = *b->eigen;
	if (!e.p.vlet.er || eigen::niveau(eigen::verwerk(e.p.vlet, k, e.huid, std::time(nullptr))) == 0) return;
	e.schade_veranderd();
	e.neem_over();
}

}  // namespace vletspel
