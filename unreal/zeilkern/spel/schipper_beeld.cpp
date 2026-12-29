// Wie er in een motorboot aan het stuur zit of staat, en waar het stuurwiel, de helmstok en de gashendel voor hem zijn; zijn handen doet rijder.cpp.
#include "eigen.h"
#include "meevaren.h"
#include "samen.h"
#include "uiterlijk.h"

namespace vletspel {

namespace {
Stand3 omgekeerd(const Stand3& s) {
	const Basis t = s.basis.transposed();
	return {t, t * (s.plek * -1.0)};
}
}

/// Wie er aan het stuur zit: jij, de speler die hem vaart, of iemand van de groep. delen: hoe alles nu staat, in de boot.
void VletSpel::Binnen::zet_schipper(MotorBeeld& uit, int nr, double dt, const std::vector<Stand3>& delen, const double* waarden) {
	const auto stand = houdingen.motor.find(uit.sleutel);
	if (stand == houdingen.motor.end()) return;
	const Motorplek& m = motorboten[static_cast<size_t>(nr)];
	const auto zoek = [&](const char* naam) {
		for (size_t k = 0; k < m.delen.size(); k++) if (m.delen[k].naam == naam) return static_cast<int>(k);
		return -1;
	};
	const int man = zoek("man"), wiel = zoek("wiel"), motor = zoek(uit.sleutel == "aphrodite" ? "roer" : "motor"), stuur = wiel >= 0 ? wiel : motor;
	if (man < 0) return;
	const auto recht = [&](int k) {      // met alles in het midden
		Vector3 p;
		for (; k >= 0; k = m.delen[static_cast<size_t>(k)].ouder) p = p + m.delen[static_cast<size_t>(k)].plek;
		return Stand3{Basis(), p};
	};
	const Stand3 van_man = omgekeerd(delen[static_cast<size_t>(man)]);
	Stuurwerk w;
	if (stuur >= 0) {
		w.soort = wiel >= 0 ? Stuurwerk::WIEL : Stuurwerk::STOK;
		w.rust = omgekeerd(recht(man)) * recht(stuur);
		w.nu = van_man * (wiel >= 0 ? recht(wiel) : delen[static_cast<size_t>(motor)]);
	}
	if (wiel >= 0 && !m.delen[static_cast<size_t>(wiel)].draai.empty()) {
		const Motorplek::Draai& d = m.delen[static_cast<size_t>(wiel)].draai[0];
		w.as = d.as;
		w.hoek = d.maal * waarden[d.wat];
	}
	if (const Hendel* q = hendel_van(uit.sleutel)) if (const int k = zoek(q->deel); k >= 0) {
		w.hendel = true;
		w.hendel_vast = q->vast;
		w.opzij = q->opzij;
		w.draai = q->draai;
		w.knop = van_man * (delen[static_cast<size_t>(k)] * q->knop);
	}
	w.gas = waarden[boten::W_HENDEL];
	w.hoog = uit.boot.plek.y;
	if (!uit.mensen) uit.mensen = std::make_shared<Bemanning>();
	const Houding& h = uit.boot;
	Gevoel g = uit.mensen->voel(dt, h.x.x, h.x.y, h.x.z, h.z.y);
	w.helling = g.helling;
	zoek_buur(g, h);
	const std::vector<float>* zo = &stand->second;
	if (uit.riemen && uit.riemen->weg < 1.0 && zoek("riem_bb") >= 0) {      // aan de riemen
		const auto& maat = houdingen.boot[0].maat[0];
		const std::vector<float>* const dicht[2] = {&maat[1], &maat[0]};      // zoals in roei_beeld.cpp
		const Stand3 riem[2] = {van_man * delen[static_cast<size_t>(zoek("riem_bb"))], van_man * delen[static_cast<size_t>(zoek("riem_sb"))]};
		zo = &uit.riemen->zit(lijf, stand->second, riem, dicht);
		w = Stuurwerk();
	}
	uit.mensen->stuur_motor(dt, *zo, lijf, g, nr, w);
	mee->teken(nr, dt, *uit.mensen, van_man, g);
	if (!uit.bemand) uit.mensen->verberg(0);
	if (nr == aan_stuur) return uit.mensen->kleed(eigen->p.zeiler);
	for (const Samen::Ander& a : samen->anderen) if (a.er && a.toen.motor == nr && !a.toen.te_voet && a.uiterlijk) uit.mensen->kleed(a.uiterlijk->zeiler);
}

}  // namespace vletspel
