// Waar je aan klust: een van de vletten die binnen staan, de giek of de riem, en wat daarbij hoort.
#include "helling.h"
#include "klus.h"
#include "loods.h"

namespace vletspel {

using namespace eigen;

namespace {
constexpr double HOUT_R = 1.3;                    // m, zo dicht bij de giek of riem klus je daaraan, als je ernaar kijkt
}

/// De vlet op zijn plek omdraaien: aan de kant van de muur kun je er niet bij.
void VletSpel::Binnen::Klus::draai_om() {
	if (is_hout()) return tip("De " + naam() + " ligt zo prima.");
	if (waar == GEEN) return tip("Er staat geen vlet binnen.");
	if (waar == TWEEDE) b.loods->draai_om();
	else b.helling->draai_om();
	raak = {};
	gaaf = {};
	donker = 1.6;
	tip("Hup, met z'n allen: omgedraaid!");
}

// ------------------------------------------------------------------ waar je aan klust
int VletSpel::Binnen::Klus::boot() const { return waar == BOOT ? b.boot_nr : waar == TWEEDE ? b.loods->tweede.nr : -1; }
bool VletSpel::Binnen::Klus::aan_eigen() const { return waar == BOOT ? b.eigen->vaart() : waar == TWEEDE && b.loods->is_eigen(boot()); }

BootSchade* VletSpel::Binnen::Klus::schade() {
	if (is_hout()) return stuk().schade.get();
	return aan_eigen() ? &b.eigen->schade : boot() == boten::RESERVE ? &b.loods->schade : nullptr;
}
Schade& VletSpel::Binnen::Klus::staat() { return is_hout() ? stuk().staat : boot() == boten::RESERVE ? b.loods->staat : b.eigen->p.vlet; }
Romp& VletSpel::Binnen::Klus::vorm() { return is_hout() ? stuk().vorm : b.eigen->romp; }
Stand3 VletSpel::Binnen::Klus::stand_van() { return is_hout() ? stuk().plek : stand(waar == TWEEDE ? b.loods->beeld.boot : b.beeld.boot); }
double VletSpel::Binnen::Klus::vuil() const { return aan_eigen() ? b.eigen->p.vlet.vuil : 0.0; }
std::string VletSpel::Binnen::Klus::naam() const { return is_hout() ? HOUT_INFO[waar - EERSTE_HOUT].naam : aan_eigen() ? b.eigen->p.vlet.naam : waar == GEEN ? "vlet" : (*b.vloot)[boot()].naam; }
std::string VletSpel::Binnen::Klus::wie() const { return is_hout() || boot() == boten::RESERVE ? "De " + naam() : naam(); }

/// Het houtwerk waar je naar kijkt en vlakbij staat, anders de dichtstbijzijnde vlet die binnen staat. Terwijl je werkt verandert dat niet.
void VletSpel::Binnen::Klus::kies_waar() {
	if (in.werk && waar != GEEN) return;
	const helling::Plek p = mijn_plek();
	const helling::Erf& erf = b.helling->erf;
	const auto ver = [&](int plek) { return plek < 0 ? 1e9 : helling::tot_lijn(p, helling::kiellijn(helling::LOODS_PLEK[plek], helling::VLET)); };
	const double mijn = ver(b.helling->klusbaar() ? erf.plek : -1), andere = ver(b.loods->tweede.plek);
	int best = std::fmin(mijn, andere) > 1e8 ? GEEN : mijn < andere ? BOOT : TWEEDE;
	for (int i = 0; i < HOUTSTUKKEN; i++) {
		const HoutInfo& h = HOUT_INFO[i];
		double x = 0.0, z = 0.0;
		b.helling->t.naar_kaart({clampf(p.a, h.a - h.half, h.a + h.half), h.d}, x, z);
		const double dx = x - b.loper.x, dz = z - b.loper.z, l = std::hypot(dx, dz);
		if (l < HOUT_R && (-std::cos(kijk_y) * dx + std::sin(kijk_y) * dz) > 0.4 * l) best = EERSTE_HOUT + i;
	}
	if (best == waar) return;
	if (BootSchade* s = schade()) s->wijs_aan(nullptr);
	raak = {};
	waar = best;
}

}  // namespace vletspel
