// Een medespeler stapt in of uit een open boot: we horen alleen dat hij ineens te voet is, of ineens weer vaart. Hoe het eruitziet staat in overboord.cpp.
#include "helling.h"
#include "meevaren.h"
#include "samen.h"

namespace vletspel {

void VletSpel::Binnen::Samen::teken_overstap(double dt) {
	for (Ander& a : anderen) {
		if (!a.er || a.boot_nr < 0 || a.boot_nr >= static_cast<int>(b.anderen.size())) {
			a.gezien = false;
			a.over.stop();
			continue;
		}
		const AndereBoot& u = b.anderen[static_cast<size_t>(a.boot_nr)];
		const net::LoperStaat& l = a.toen.loper;
		const int mee = vaart_mee(a) < static_cast<int>(b.motorboten.size()) ? vaart_mee(a) : -1, plek = mee >= 0 ? b.mee->op_plek(mee, a.id) : -1;      // vaart hij mee, dan zit hij net zo goed in een boot
		const size_t wie = static_cast<size_t>(plek + 1);
		const bool loopt = a.toen.te_voet && mee < 0, zwemt = l.soort == LijfStand::ZWEM || l.soort == LijfStand::CRAWL_NR, op_land = loopt && l.dek < 0;
		const int motor = mee >= 0 ? mee : a.toen.motor < static_cast<int>(b.motorboten.size()) ? a.toen.motor : -1;
		if (a.gezien && loopt != a.liep && a.lijf && !a.toen.droog && b.open_boot(loopt ? a.motor_was : motor)) {
			a.over_boot = loopt ? a.motor_was : motor;
			if (loopt ? op_land && !zwemt : a.stond) a.over.begin(loopt, a.zwom);
		}
		if (op_land) a.wal = {draai_y(GD_PI * 0.5 - l.koers), Vector3(l.x, l.y, l.z)};
		a.stond = op_land;
		a.zwom = op_land && zwemt;
		if (a.over.bezig() && (a.over.gaat_uit() != loopt || a.toen.droog)) a.over.stop();
		Lijf* const zit = u.mensen && !u.mensen->wie.empty() ? u.mensen->wie[0].lijf.get() : nullptr;
		if (a.over.bezig()) b.stap_over(a.over, dt, a.over_boot, u.boot, u.schouw, loopt ? nullptr : zit, a.zat, *a.lijf, a.wal, wie);
		if (!loopt && motor < 0 && zit && u.bemand) a.zat = zit->stand_nu();
		if (!loopt && motor >= 0) if (const auto& m = b.motor_beeld[static_cast<size_t>(motor)].mensen; m && wie < m->wie.size() && m->wie[wie].lijf) a.zat = m->wie[wie].lijf->stand_nu();
		if (!loopt) a.motor_was = motor;
		a.liep = loopt;
		a.gezien = true;
	}
}

}  // namespace vletspel
