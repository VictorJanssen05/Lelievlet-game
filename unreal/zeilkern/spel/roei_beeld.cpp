// Wanneer er geroeid wordt: de fokkenmaat en de derde op de voorste doft, jij aan het roer of aan de wrikriem; en in de boten van andere spelers (roeier.h).
#include "helling.h"

namespace vletspel {

namespace {

constexpr double PLONS = 90.0;      // druppels per blad dat het water in gaat

/// De twee roeiers, en de vierde achterin.
void zet_roeiers(Roeier& r, Bemanning& m, const AanBoord& houdingen, const Lijf& mal, int aantal) {
	const auto& maat = houdingen.boot[0].maat[0];
	const std::vector<float>* const dicht[2] = {&maat[1], &maat[0]};      // aan stuurboord houdt de fokkenmaat de schoot links vast, aan bakboord rechts
	Lijf reken = mal;
	for (int k = 0; k < 2; k++) {
		const Opvarende& o = m.wie[k == 1 ? 1 : 2];
		if (o.zichtbaar) o.lijf->zet(r.roei(k, reken, o.lijf->stand_nu(), maat[k], dicht));
	}
	const Opvarende& vierde = m.wie[3];
	if (aantal > 3 && vierde.zichtbaar) vierde.lijf->zet(r.achterin(reken, vierde.lijf->stand_nu()));
}

/// Hoe hoog het water bij elk blad staat, in de assen van de boot.
template <class Water> void peil(const Roeier& r, const Stand3& boot, double (&uit)[2], const Water& hoogte) {
	for (int k = 0; k < 2; k++) {
		const Vector3 b = r.blad(k), p = boot * Vector3(b.x, 0.0, b.z);
		uit[k] = clampf((hoogte(p.x, p.z) - p.y) / maxf(0.5, (boot.basis * Vector3(0.0, 1.0, 0.0)).y), -0.35, 0.45);
	}
}

}  // namespace

void VletSpel::Binnen::teken_roeien(double dt) {
	const Overstap &maat = mensen.gang(1), &derde = mensen.gang(2);
	bool aan = !film && !schouw && !te_voet && aan_stuur < 0 && vast == 0 && sleper < 0 && !helling->droog() && ja(invoer["roeistand"]) && maxf(vlet.main_hoist, vlet.jib_hoist) < 0.05 && !overboord.bezig();
	if (!roeier.bezig()) {      // eerst de zeilen op de giek, en iedereen op zijn plek
		aan = aan && beeld.kant == 1;
		for (const Overstap* g : {&maat, &derde}) aan = aan && !g->onderweg() && g->bij_mast() <= 0.0;
		for (int i = 1; i < 3; i++) aan = aan && !stootwillen.bezig_met(i) && !(hozer.bezig() && hozer.wie == i) && !(zwaardhand.bezig() && zwaardhand.wie == i);
	}
	Roeier::Slag s{vlet.roei_x, vlet.roei_diep, absf(getal(invoer["roei"])) > 0.0, {}};
	peil(roeier, stand(beeld.boot), s.water, [&](double x, double z) { return plas.water_y(env, x, z, beeld.tijd); });
	roeier.volg(dt, aan, s);
	for (int k = 0; k < 2; k++) {
		beeld.deel[ROEI_BB + k] = houding(roeier.riem(k));
		beeld.deel[ROEI_BB + k].zichtbaar = !schouw;
		beeld.deel[DOL_BB + k] = houding(roeier.dol(k));
		beeld.deel[DOL_BB + k].zichtbaar = roeier.bezig();
	}
	if (!roeier.bezig()) return;
	zet_roeiers(roeier, mensen, houdingen, lijf, nieuw.aan_boord);
	const bool plons = s.diep && !blad_was;
	blad_was = s.diep;
	if (!plons || !roeier.klaar() || !wil_aan(SPETTERS)) return;
	const Stand3 boot = stand(beeld.boot);
	for (int k = 0; k < 2; k++) {
		Vector3 p = boot * roeier.blad(k);
		p.y = plas.water_y(env, p.x, p.z, beeld.tijd) + 0.03;
		spetters.gooi(p, vlet.get_boat_basis() * Vector3(vlet.u, 1.0, vlet.v), PLONS * 0.25);
	}
}

void VletSpel::Binnen::roei_ander(AndereBoot& uit, double dt) {
	if (!uit.roeit && !uit.roeier) return;
	if (!uit.roeier) uit.roeier = std::make_shared<Roeier>();
	Roeier& r = *uit.roeier;
	uit.roei_tijd += dt;
	Roeier::Slag s;
	Roeier::slag_van(uit.roei_tijd, uit.wrik, s);
	peil(r, stand(uit.boot), s.water, [&](double x, double z) { return plas.water_y(env, x, z, beeld.tijd); });
	r.volg(dt, uit.roeit && uit.scouts > 2, s);
	for (int k = 0; k < 2; k++) {
		uit.roeiriem[k] = houding(r.riem(k));
		uit.dol[k] = houding(r.dol(k));
	}
	if (r.bezig()) return zet_roeiers(r, *uit.mensen, houdingen, lijf, uit.scouts);
	uit.roeier.reset();
}

}  // namespace vletspel
