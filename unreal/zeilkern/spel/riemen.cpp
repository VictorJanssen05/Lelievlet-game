// Het jeugdbestuursbootje roeien in beeld (riemen.h). De maten komen uit het model en staan in de assen van de boot; verandert de lengte in
// gereedschap/jeugd/maak_jeugd.py, kijk dan ook hier en in zitjes.cpp.
#include "riemen.h"

#include "roeier.h"
#include "vlet_binnen.h"
#include "vuist.h"
#include "zitjes.h"

namespace vletspel {

namespace {
const Zitje STUURT{{-0.485, 0.215, -0.29}, 0.0, 0.60, -0.135}, ROEIT{{-0.393, 0.215, 0.0}, 0.0, 0.56, -0.135};      // op het achterdek, voeten in de kuip
const Vector3 HELMSTOK(-0.866, 0.536, 0.0);               // waar hij de helmstok vasthoudt, met de motor recht
constexpr double DIEP = 0.05, HOOG = 0.15;                // m: het midden van het blad onder en boven water
constexpr double LIGT = -0.07;                            // rad: opgeborgen, met het blad op het hogere voordek
constexpr double PLONS = 90.0;                            // druppels, zoals in roei_beeld.cpp
constexpr double UIT = boten::Roeiboot::UITSLAG, BUITEN = boten::Roeiboot::BUITEN;
double zij(int k) { return k == 1 ? 1.0 : -1.0; }
double glad(double w) { return smoothstep(0.0, 1.0, w); }
}

void zet_jeugd_houding(AanBoord& houdingen, Lijf& lijf) {
	const auto voorbeeld = houdingen.motor.find("whaly");
	if (voorbeeld == houdingen.motor.end()) return;
	const AanBoord::Stand zit = zit_op(lijf, voorbeeld->second, STUURT);
	std::vector<float> vuist = zit;
	draai_vuist(lijf, vuist, 1, {-0.35, -0.35, 0.85}, {1.0, 0.0, 0.0});      // van boven om de helmstok, zijn duim naar het eind
	Verzet v;
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> e = lijf.enkel_in(zit, k);
		std::copy(e.begin(), e.end(), v.enkel[k]);
	}
	v.hand[1].f = 1.0;
	v.hand[1].knik = 1.0;
	v.hand[1].plek = {HELMSTOK.x, HELMSTOK.y, HELMSTOK.z};
	v.hand[1].zoals = &vuist;
	houdingen.motor["jeugd"] = lijf.verzet(zit, v);
}

Vector3 Riemen::blad(int k, const Vector3& dol) const {
	return Vector3(dol.x + BUITEN * std::sin(hoek), 0.0, zij(k) * (dol.z + BUITEN * std::cos(hoek)));
}

bool Riemen::volg(double dt, const boten::Roeiboot* echt, const double* w, const double (&water)[2]) {
	constexpr double DOL_Y = 0.394;
	const double klaar = w[boten::W_TRIM];
	weg = 1.0 - klaar;
	double wil = w[boten::W_DEUR], in[2] = {};
	if (echt) for (int k = 0; k < 2; k++) in[k] = echt->diep(k);
	else {
		Roeier::Slag s;
		tijd += dt;
		Roeier::slag_van(tijd, klaar > 0.99 && absf(w[boten::W_HENDEL]) > 0.05 ? signf(w[boten::W_HENDEL]) : 0.0, s);
		wil = s.x;
		in[0] = in[1] = s.diep ? 1.0 : 0.0;
	}
	x += (wil - x) * minf(1.0, dt * (echt ? 60.0 : 12.0));
	hoek = lerpf(UIT, -UIT, x) * klaar;
	for (int k = 0; k < 2; k++) {
		diep[k] = move_toward(diep[k], in[k], dt / 0.18);
		const double hart = water[k] + lerpf(HOOG, -DIEP, glad(diep[k]));
		neer[k] = lerpf(std::asin(clampf((DOL_Y - hart) / BUITEN, 0.05, 0.60)), LIGT, weg);
	}
	const bool nu = maxf(in[0], in[1]) > 0.0, plons = nu && !was;
	was = nu;
	return plons;
}

const std::vector<float>& Riemen::zit(Lijf& lijf, const std::vector<float>& zat, const Stand3 (&riem)[2], const std::vector<float>* const (&dicht)[2]) {
	const AanBoord::Stand roeit = zit_op(lijf, zat, ROEIT);
	Verzet v;
	v.buk = lerpf(0.02, 0.38, glad(x));      // met zijn rug erbij, de handvatten van zich af
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> e = lijf.enkel_in(roeit, k);
		std::copy(e.begin(), e.end(), v.enkel[k]);
		const Vector3 binnen = riem[k].basis * Vector3(0.0, 0.0, -zij(k)), p = riem[k] * Vector3(0.0, 0.0, -zij(k) * boten::Roeiboot::BINNEN), naar(0.9, -0.3, 0.0);
		const Vector3 dwars = (naar - binnen * naar.dot(binnen)).normalized();
		Verzet::Hand& h = v.hand[k];
		h.f = 1.0;
		h.knik = 1.0;
		h.plek = {p.x, p.y, p.z};
		if (!dicht[k] || dicht[k]->empty()) continue;
		vuist[k] = *dicht[k];
		draai_vuist(lijf, vuist[k], k, {dwars.x, dwars.y, dwars.z}, {binnen.x, binnen.y, binnen.z});
		h.zoals = &vuist[k];
	}
	stand = lijf.verzet(roeit, v);
	const double f = glad(clampf((0.75 - weg) / 0.70, 0.0, 1.0));
	if (f < 1.0) stand = lijf.tussen(zat, stand, f);      // niet als hij er al is: staat een pols een halve slag anders dan bij het sturen, dan kan de draai daar omslaan
	return stand;
}

/// De riemen van een boot die ze heeft: hun stand in w (Beeldwaarde), en de spetters. st: hoe de boot ligt.
void VletSpel::Binnen::volg_riemen(size_t nr, double dt, const Stand3& st, double* w) {
	const Motorplek& m = motorboten[nr];
	const auto dol = std::find_if(m.delen.begin(), m.delen.end(), [](const Motorplek::Deel& d) { return d.naam == "riem_sb"; });
	if (dol == m.delen.end()) return;
	std::shared_ptr<Riemen>& r = motor_beeld[nr].riemen;
	if (!r) r = std::make_shared<Riemen>();
	double water[2];
	for (int k = 0; k < 2; k++) {
		const Vector3 b = r->blad(k, dol->plek), p = st * b;
		water[k] = clampf((plas.water_y(env, p.x, p.z, beeld.tijd) - p.y) / maxf(0.5, st.basis.kolom(1).y), -0.35, 0.35);
	}
	const bool plons = r->volg(dt, m.boot->roeiboot(), w, water);
	w[B_RIEM_WEG] = r->weg;
	w[B_RIEM_HOEK] = r->hoek;
	w[B_RIEM_BB] = r->neer[0];
	w[B_RIEM_SB] = r->neer[1];
	if (!plons || dt <= 0.0 || !wil_aan(SPETTERS)) return;
	for (int k = 0; k < 2; k++) {
		Vector3 p = st * r->blad(k, dol->plek);
		p.y = plas.water_y(env, p.x, p.z, beeld.tijd) + 0.03;
		spetters.gooi(p, m.boot->snelheid() + Vector3(0.0, 1.0, 0.0), PLONS * 0.25);
	}
}

/// Alleen in een boot met riemen: de motor omhoog en de riemen uit, of andersom.
void VletSpel::Binnen::wissel_riemen(Motorplek& m) {
	boten::Roeiboot* r = m.boot->roeiboot();
	if (!r) return;
	r->roeien = !r->roeien;
	meters.bericht = r->roeien ? "Roeien: de motor gaat omhoog" : "De motor gaat weer in het water";
}

}  // namespace vletspel
