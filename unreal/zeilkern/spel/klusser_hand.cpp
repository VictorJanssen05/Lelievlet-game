// Hoe een klussende scout zijn gereedschap vasthoudt: het schuurpapier ligt op het hout of tegen de romp, de haren van de kwast raken de verf, en hij strijkt
// langs de boot heen en weer. Ook voor andere spelers die klussen. In de assen van wie er werkt: x waar hij heen kijkt, y omhoog, z naar rechts.
#include "helling.h"
#include "klus.h"
#include "loods.h"
#include "samen.h"

namespace vletspel {

using namespace eigen;

namespace {
constexpr double BANK_HOOK = 0.35, ROMP_HOOK = 1.25;                    // rad, als hij even niet werkt: haren of papier omlaag, of naar voren
constexpr double DRAAI = 0.2;                                           // zoveel van de draai per beeld
constexpr double HOOG = 1.20, LAAG = 0.75, HOOG_STAP = 0.05, RAND = 0.05;    // m boven zijn voeten: daar zoekt hij een vlak stuk
constexpr double BEREIK = 0.95, NAAST = 0.45;                           // m, tot de romp; en zo ver kan het hout van zijn hand af liggen
constexpr double STEUN = 0.060;                                         // m van zijn handpalm tot de romp: zijn vingertoppen raken hem
constexpr double VERSCHUIF = 0.08, VERSCHUIF_V = 0.35;                  // m en rad/s: langzaam een stukje verder

/// m van zijn handpalm tot waar het gereedschap raakt.
double lengte(SpulSoort s) {
	switch (s) {
	case SCHUURPAPIER: return 0.024;
	case VERF: return 0.10;
	case VLAM: return 0.33;
	default: return 0.062;
	}
}

int zone_van(int spul) { return spul == VERF_ROOD ? ROOD : spul == VERF_GEEL ? GEEL : spul == VERF_BEIGE ? BEIGE : -1; }

/// Een punt van een romp of een stuk hout, in de assen van wie ervoor staat.
template <class V> V vlak_in(const Stand3& mens, const Stand3& s, const Romp::Raak& q) {
	const Basis terug = mens.basis.inverse();
	return {true, terug * (s * Vector3(q.punt.x, q.punt.y, q.punt.z) - mens.plek), (terug * (s.basis * Vector3(q.normaal.x, q.normaal.y, q.normaal.z))).normalized()};
}
}

/// Bovenop het hout op de werkbank of de schragen, midden erop.
VletSpel::Binnen::Loods::Vlak VletSpel::Binnen::Loods::hout_voor(const Stand3& mens, const Vector3& hand) const {
	for (const Klus::Hout& h : b.klus->hout) {
		const Vector3 p = h.plek.basis.inverse() * (mens * hand - h.plek.plek);
		if (absf(p.y) > NAAST || absf(p.z) > NAAST) continue;
		const Romp::Raak q = h.vorm.raak({p.x, 0.4, 0.0}, {0.0, -1.0, 0.0}, 0.8);
		if (q.er) return vlak_in<Vlak>(mens, h.plek, q);
	}
	return {};
}

/// De dichtstbijzijnde romp recht voor hem.
VletSpel::Binnen::Loods::Vlak VletSpel::Binnen::Loods::romp_voor(const Stand3& mens, double hoog, double opzij, int* zone) const {
	Vlak uit;
	const auto kijk = [&](const Houding& waar) {
		const Stand3 s = stand(waar);
		const Basis om = s.basis.inverse();
		const Vector3 v = om * (mens * Vector3(0.0, hoog, opzij) - s.plek), h = (om * mens.basis.kolom(0)).normalized();
		const Romp::Raak q = b.eigen->romp.raak({v.x, v.y, v.z}, {h.x, h.y, h.z}, BEREIK);
		if (!q.er) return;
		const Vlak n = vlak_in<Vlak>(mens, s, q);
		if (uit.er && uit.punt.x < n.punt.x) return;
		uit = n;
		if (zone) *zone = q.zone;
	};
	if (beeld.kaal && !beeld.schouw) kijk(beeld.boot);
	if (b.helling->erf.plek >= 0 && !(*b.vloot)[b.boot_nr].schouw) kijk(b.beeld.boot);
	return uit;
}

/// Waar de romp vlak is, niet op een rand of een naad, en rode verf op het rood. 0: nergens.
double VletSpel::Binnen::Loods::zoek_hoogte(const Stand3& mens, int spul) const {
	double vlak = 0.0;
	for (double y = HOOG; y > LAAG; y -= HOOG_STAP) {
		int zone = -1;
		const Vlak v = romp_voor(mens, y, 0.15, &zone), op = romp_voor(mens, y + RAND, 0.15), neer = romp_voor(mens, y - RAND, 0.15);
		if (!v.er || !op.er || !neer.er || v.normaal.dot(op.normaal) < 0.97 || v.normaal.dot(neer.normaal) < 0.97) continue;
		if (zone_van(spul) < 0 || zone == zone_van(spul)) return y;
		if (vlak <= 0.0) vlak = y;
	}
	return vlak;
}

void VletSpel::Binnen::Loods::geef_in_hand(AndereLoper& l, Lijf& lijf, int spul, bool bank, Werkhand& was) {
	const Stand3 mens{draai_y(GD_PI * 0.5 - l.koers), vec(l.plek)};
	const SpulSoort soort = spul_soort(spul);
	const bool blok = soort == SCHUURPAPIER || soort == VERF;      // een schuurblok of kwast; de rest is het model uit je eigen hand, en dat wijst langs -z
	l.vast = blok ? std::string("loods_werk_") + SPUL[spul].sleutel : soort == SOP || soort == SPONS ? "loods_hand_spons" : std::string("loods_hand_") + SPUL[spul].sleutel;
	std::array<double, 3> q = lijf.hand();
	Basis wil = draai_z(bank ? BANK_HOOK : ROMP_HOOK);
	if (lijf.doet() == LijfStand::SCHUUR || lijf.doet() == LijfStand::KWAST) {
		const double slag = (soort == VERF ? 0.08 : 0.06) * std::sin(GD_TAU * lijf.rondje()) + VERSCHUIF * std::sin(VERSCHUIF_V * b.env.sim_time + l.koers);
		if (!bank && (was.spul != spul || was.koers != l.koers || was.plek.x != l.plek.x || was.plek.z != l.plek.z)) was.hoog = zoek_hoogte(mens, spul);
		was.spul = spul;
		was.koers = l.koers;
		was.plek = l.plek;
		const Vlak v = bank ? hout_voor(mens, Vector3(q[0], q[1], q[2] + slag)) : was.hoog > 0.0 ? romp_voor(mens, was.hoog, q[2] + slag) : Vlak();
		if (v.er) {
			const Vector3 z = (Vector3(0.0, 0.0, 1.0) - v.normaal * v.normaal.z).normalized(), p = v.punt + v.normaal * lengte(soort);
			wil = Basis(v.normaal.cross(z), v.normaal, z);
			const std::array<double, 3> l0 = lijf.palm_in(lijf.stand_nu(), 0);
			const Vlak steun = bank ? Vlak() : romp_voor(mens, l0[1], l0[2]);      // met zijn andere hand steunt hij tegen de romp
			const Vector3 s = steun.punt + steun.normaal * STEUN;
			const std::array<double, 3> links{s.x, s.y, s.z};
			lijf.werk_op({p.x, p.y, p.z}, steun.er ? &links : nullptr);
			q = lijf.hand();
		}
	}
	Basis& hoe = was.stand;
	hoe = Basis(hoe.kolom(0).lerp(wil.kolom(0), DRAAI), hoe.kolom(1).lerp(wil.kolom(1), DRAAI), hoe.kolom(2).lerp(wil.kolom(2), DRAAI)).orthonormalized();
	const Stand3 hand = mens * Stand3{hoe, Vector3(q[0], q[1], q[2])};
	l.hand = houding(blok ? hand : hand * Stand3{draai_y(-GD_PI * 0.5), Vector3(0.0, 0.0, 0.0)});
}

}  // namespace vletspel
