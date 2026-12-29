// Wie de hendel van het zwaard pakt: met zijn drieen of vieren aan boord van de vlet degene op de middelste bank (zwaardhand.h). De schouw heeft zijzwaarden zonder hendel.
#include "helling.h"

namespace vletspel {

namespace {
constexpr double EIND = 0.40;      // m van het draaipunt van de hendel tot waar je hem vastpakt
}

int VletSpel::Binnen::middelste() const {
	if (const int m = mensen.midden(beeld.kant); m > 0 && Zitplan::thuis(m, schouw) == MIDDELSTE) return m;
	return nieuw.aan_boord == Bemanning::PLEKKEN && beeld.kant == 0 ? 3 : schouw ? 1 : 2;      // met zijn vieren zit er steeds een ander in het midden
}

void VletSpel::Binnen::teken_zwaardhand(double dt) {
	if (!zwaardhand.bezig()) zwaardhand.wie = middelste();
	const int wie = zwaardhand.wie;
	const Overstap& gang = mensen.gang(wie);
	const bool mag = !film && !schouw && aan_stuur < 0 && !te_voet && !helling->droog() && nieuw.aan_boord > 2 && wie == middelste() && !gang.onderweg() && gang.duikt() < 0.1 && gang.hangt() < 0.3 && !hozer.bezig() && !roeier.bezig() && !stootwillen.bezig_met(wie) && !overboord.bezig();
	const Houding& h = beeld.deel[HENDEL];
	zwaardhand.volg(dt, vlet.zwaard_standen[0], mag, {h.plek.x + EIND * h.y.x, h.plek.y + EIND * h.y.y, h.plek.z + EIND * h.y.z});
	const Opvarende& o = mensen.wie[static_cast<size_t>(wie)];
	if (!zwaardhand.bezig() || !o.zichtbaar || schouw) return;
	const auto& maat = houdingen.boot[0].maat[0];
	o.lijf->zet(zwaardhand.pak(lijf, o.lijf->stand_nu(), {&maat[1], &maat[0]}));
}

}  // namespace vletspel
