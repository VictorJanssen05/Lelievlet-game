// Wie er te voet is bij samen zeilen: aan wal, in het water of aan dek van een schip dat iemand vaart. Aan dek gaat het om de plek op dat
// schip. Zou je de plek op de kaart sturen, dan schuift hij bij de anderen naar achteren zodra het schip vaart, want ieder ziet het op een ander moment.
#include "frituur.h"
#include "helling.h"
#include "klus.h"
#include "loods.h"
#include "meevaren.h"
#include "samen.h"
#include "uiterlijk.h"
#include "voordek.h"

namespace vletspel {

int VletSpel::Binnen::Samen::vaart_mee(const Ander& a) { return a.er && a.toen.te_voet && a.toen.loper.soort == LijfStand::ZIT ? a.toen.loper.dek : -1; }

net::LoperStaat VletSpel::Binnen::Samen::mijn_loper() const {
	if (b.mee->zit()) return b.mee->mijn_staat();
	int spul = eigen::NIETS_VAST;
	const LijfStand l = b.helling->bezig() ? b.helling->mijn_stand : b.klus->mijn_stand(spul);
	if (b.frituur->heeft()) spul = net::SPUL_BAMI;
	net::LoperStaat uit{b.loper.x, b.loper.y, b.loper.z, b.loper.koers, l.vaart, l.buk, l.soort, spul, -1};
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		const Motorplek& m = b.motorboten[i];
		if (!m.dek || !m.dek->aan_boord) continue;
		uit.dek = static_cast<int>(i);
		uit.x = m.dek->lok.x;
		uit.y = m.dek->lok.y;
		uit.z = m.dek->lok.z;
		uit.koers -= m.boot->koers();
		uit.tros = b.voordek->in_hand();
	}
	return uit;
}

void VletSpel::Binnen::Samen::maak_lopers() {
	lopers.clear();
	for (Ander& a : anderen) {
		const net::Speler* s = klant.zoek(a.id);
		if (!a.er || !a.toen.te_voet || !s) continue;
		const net::LoperStaat& l = a.toen.loper;
		Vector3 p(l.x, l.y, l.z);
		double koers = l.koers;
		const int mee = vaart_mee(a);
		if (mee >= 0) {
			if (mee >= static_cast<int>(b.motorboten.size()) || b.mee->op_plek(mee, a.id) < 0) continue;
			const Motorplek& m = b.motorboten[mee];
			p = vletspel::stand(b.motor_beeld[mee].boot) * p;
			koers += m.boot->koers();
		} else if (l.dek >= 0) {
			if (l.dek >= static_cast<int>(b.motorboten.size()) || !b.motorboten[l.dek].dek) continue;
			const Motorplek& m = b.motorboten[l.dek];
			p = m.dek->naar_kaart(p);
			koers += m.boot->koers();
		}
		lopers.push_back({{p.x, p.y, p.z}, koers, a.lijf.get(), s->naam, s->boot, a.uiterlijk ? a.uiterlijk->zeiler : eigen::Zeiler(), "", {}});
		lopers.back().roept = a.roept;
		lopers.back().zit = mee >= 0;
		if (mee < 0) b.frituur->arm_van(a.id, *a.lijf, l.spul == net::SPUL_BAMI, lopers.back().plek, koers);
		if (l.spul >= 0 && l.spul != net::SPUL_BAMI && l.vaart < 0.3) b.loods->geef_in_hand(lopers.back(), *a.lijf, l.spul, l.buk > 0.5, a.gereedschap);
	}
}

std::string VletSpel::Binnen::Samen::op_plank() const {
	for (const AndereLoper& l : lopers) if (aan() && l.plek.y > 1.0 && b.kaart.plank_op(l.plek.x, l.plek.z)) return l.naam;
	return "";
}

}  // namespace vletspel
