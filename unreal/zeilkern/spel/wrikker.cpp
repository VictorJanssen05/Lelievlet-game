// Wrikken in beeld (wrikker.h).
#include "wrikker.h"

#include <algorithm>
#include <cmath>

#include "overboord.h"
#include "vuist.h"

namespace vletspel {

namespace {
struct Boot { Vector3 gat, rust; double dek, x; };      // het hart van de riem in het wrikgat, waar zijn handvat ligt (gereedschap/wrikriem.py), en waar hij staat: hoe hoog, en m voor het handvat
const Boot BOOT[2] = {{{-2.730, 0.640, 0.290}, {1.374, 0.414, 0.460}, 0.31, 0.36}, {{-2.970, 0.720, 0.300}, {1.25, 0.405, 0.55}, 0.38, 0.36}};
constexpr double BINNEN = 1.02;                         // m riem binnenboord: van het handvat tot het wrikgat
constexpr double HELLING = 0.66, SLAG = 0.40;           // rad: hoe schuin hij ligt, en hoe ver hij zwaait
constexpr double PERIODE = 1.6;                         // s heen en weer
constexpr double INVAL = 0.55;                          // rad: zo schuin staat het blad op zijn beweging
constexpr double DUUR = 1.6;                            // s van zitten tot wrikken
constexpr double TIL = 0.45;                            // m: zo hoog gaat de riem over de banken heen
constexpr double GIEK_OPZIJ = 0.15;                     // rad
constexpr double ENKEL = 0.085, STAAT = 0.13;           // m: zijn enkel boven het dek, en hoe ver zijn voeten uit het midden staan
double glad(double x) { return zeil::smoothstep(0.0, 1.0, x); }
}

double Wrikker::giek_opzij() const { return GIEK_OPZIJ * glad(klaar); }

Stand3 Wrikker::rust(bool schouw) { return {Basis(), BOOT[schouw ? 1 : 0].rust}; }

void Wrikker::volg(double dt, bool schouw, bool aan, double wrik, double stuur) {
	if (schouw != is_schouw) klaar = slag = 0.0;
	is_schouw = schouw;
	klaar = zeil::move_toward(klaar, aan ? 1.0 : 0.0, dt / DUUR);
	plek = rust(schouw);
	if (klaar <= 0.0) {
		slag = fase = 0.0;
		return;
	}
	const Boot& b = BOOT[schouw ? 1 : 0];
	const bool wrikt = klaar >= 1.0 && std::fabs(wrik) > 0.01;
	slag = zeil::move_toward(slag, wrikt ? SLAG * (0.35 + 0.65 * std::fabs(wrik)) : 0.0, dt * 0.6);
	if (slag > 0.0) fase = std::fmod(fase + dt * GD_TAU / PERIODE, GD_TAU);
	if (wrikt) kant = zeil::move_toward(kant, wrik < 0.0 ? -1.0 : 1.0, dt * 5.0);      // achteruit: het blad staat andersom schuin
	const double theta = 0.35 * stuur + slag * std::sin(fase), beta = HELLING + 0.04 * slag / SLAG * std::sin(2.0 * fase);      // het handvat beschrijft een platte acht
	as = Vector3(-std::cos(beta) * std::cos(theta), -std::sin(beta), std::cos(beta) * std::sin(theta));
	const Vector3 zij = Vector3(0.0, 1.0, 0.0).cross(as).normalized(), achter = (Vector3(-1.0, 0.0, 0.0) + as * as.x).normalized();
	const double a = INVAL * zeil::clampf(std::cos(fase) * 4.0, -1.0, 1.0) * kant * std::min(1.0, slag / (0.35 * SLAG));      // bij elk keerpunt draait hij de riem om
	const Vector3 normaal = (achter * std::cos(a) + zij * std::sin(a)).normalized(), x = as * -1.0;
	const Stand3 wrikt_nu{Basis(x, normaal, x.cross(normaal)), b.gat - as * BINNEN};
	const double f = glad(klaar);
	const Vector3 langs = Vector3(1.0, 0.0, 0.0).lerp(x, f).normalized(), dwars = langs.cross(Vector3(0.0, 1.0, 0.0).lerp(normaal, f)).normalized();
	plek = {Basis(langs, dwars.cross(langs), dwars), plek.plek.lerp(wrikt_nu.plek, f) + Vector3(0.0, TIL * std::sin(GD_PI * f), 0.0)};
	grip[0] = wrikt_nu.plek + as * 0.21;      // links verder langs de riem dan rechts
	grip[1] = wrikt_nu.plek + as * 0.05;
}

std::vector<float> Wrikker::sta(double dt, const Lijf& mal, const std::vector<float>& zat, const std::vector<float>* const (&dicht)[2]) {
	if (!heeft_lijf) lijf = mal;
	heeft_lijf = true;
	lijf.volg(dt, {});
	const Boot& b = BOOT[is_schouw ? 1 : 0];
	const double midden = b.gat.z + 0.06, zwaai = grip[1].z - b.gat.z;
	const double x = b.gat.x + std::cos(HELLING) * BINNEN + b.x;
	const Stand3 waar{Basis(Vector3(0.0, 1.0, 0.0), GD_PI), Vector3(x, b.dek, midden)};      // met zijn gezicht naar achteren
	const std::vector<float> staat = in_assen_van(lijf.stand_nu(), waar);
	Verzet v;
	v.schuif[0] = -0.05;
	v.schuif[1] = -0.05 - 0.25 * diep;
	v.schuif[2] = 0.45 * zwaai;      // zijn voeten blijven staan, zijn lijf gaat met de riem mee
	v.draai = -0.35 * zwaai;
	v.buk = 0.08 + 0.50 * diep;
	for (int k = 0; k < 2; k++) {
		const double kant_nu = k == 0 ? 1.0 : -1.0;      // hij kijkt naar achteren: links is stuurboord
		v.enkel[k][0] = x + (k == 0 ? -0.10 : 0.08);
		v.enkel[k][1] = b.dek + ENKEL;
		v.enkel[k][2] = midden + kant_nu * STAAT;
		Verzet::Hand& h = v.hand[k];
		h.f = h.knik = 1.0;
		h.plek = {grip[k].x, grip[k].y, grip[k].z};
		if (!dicht[k] || dicht[k]->empty()) continue;
		const Vector3 duim = as * -1.0, naar(-0.5, 0.0, -kant_nu), dwars = (naar - duim * naar.dot(duim)).normalized();      // van opzij om de steel
		vuist[k] = *dicht[k];
		draai_vuist(mal, vuist[k], k, {dwars.x, dwars.y, dwars.z}, {duim.x, duim.y, duim.z});
		h.zoals = &vuist[k];
	}
	const std::vector<float> uit = lijf.verzet(staat, v);
	return klaar >= 1.0 ? uit : mal.tussen(zat, uit, glad(klaar));
}

}  // namespace vletspel
