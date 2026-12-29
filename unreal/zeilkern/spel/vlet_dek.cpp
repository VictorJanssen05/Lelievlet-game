// Rondlopen op de Thor en de Avontuur: meebewegen met het schip, het stuur pakken en weer loslaten (scripts/gameplay/thor_mode.gd).
// Waar je kunt staan rekenen wal/scheepsdek.cpp en wal/avontuurdek.cpp uit.
#include "vlet_binnen.h"

namespace vletspel {

/// Het schip waar je op of vlak naast loopt, of niets.
VletSpel::Binnen::Motorplek* VletSpel::Binnen::schip() {
	Motorplek* beste = nullptr;
	double ver = 0.0;
	for (Motorplek& m : motorboten) {
		if (!m.dek || !te_voet) continue;
		if (m.dek->aan_boord) return &m;
		const double d = m.tot(loper.x, loper.z);
		if (!beste || d < ver) {
			ver = d;
			beste = &m;
		}
	}
	return beste;
}

/// Het schip staat nu in beeld zoals op tijdstip t: neem de schipper mee, en doe de deur.
void VletSpel::Binnen::draag(double t, double dt) {
	for (int i = 0; i < static_cast<int>(motorboten.size()); i++) {
		Motorplek& m = motorboten[i];
		if (!m.dek) continue;
		const boten::Motorboot::Stand s = m.boot->stand(t);
		m.dek->zet(s.basis, s.plek);
		if (m.hut) stel_hut(m, s.w[boten::W_HUT]);
		if (!te_voet) m.dek->aan_boord = false;
		if (m.dek->aan_boord) {
			const Vector3 p = m.dek->naar_kaart(m.dek->lok);
			loper.x = p.x;
			loper.y = p.y;
			loper.z = p.z;
			loper.koers += wrapf(m.boot->koers() - m.dek_koers, -GD_PI, GD_PI);
		}
		m.dek_koers = m.boot->koers();
		m.dek->verder(dt);
		m.boot->iemand = m.dek->aan_boord;
	}
}

/// Van het stuur af: je staat erachter, in de kajuit, en het schip vaart door zoals de hendel staat.
void VletSpel::Binnen::laat_stuur_los() {
	Motorplek& m = motorboten[aan_stuur];
	const boten::Motorboot::Stand s = m.boot->stand(1.0);
	aan_stuur = -1;
	te_voet = true;
	loper.zet(kaart, s.plek.x, s.plek.z, m.boot->koers(), 0.0);
	loper.zwemt = false;
	m.dek->zet(s.basis, s.plek);
	m.dek->lok = m.dek->stuurplek;
	m.dek->aan_boord = m.boot->iemand = true;
	m.dek_koers = m.boot->koers();
	lijf.volg(0.0, loper.stand());
	draag(1.0, 0.0);
	meters.bericht = m.hut ? "Je staat in de stuurhut. Links en rechts is een deur" : "Je staat in de kajuit. De deur is achter je";
}

void VletSpel::Binnen::meters_dek() {
	const Motorplek* m = schip();
	meters.op_dek = m && m->dek->aan_boord;
	meters.bij_wiel = m && m->dek->bij_wiel();
	meters.in_kajuit = m && m->dek->binnen();
}

}  // namespace vletspel
