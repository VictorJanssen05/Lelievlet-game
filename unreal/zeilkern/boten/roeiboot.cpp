// Roeien in een open motorboot (roeiboot.h). Dezelfde som als bij de vlet (_roei_slag in bron/boat_physics.cpp), maar met een man aan twee riemen.
#include "roeiboot.h"

namespace boten {

namespace {
constexpr double DUWT = BoatPhysics::ROEI_N * BoatPhysics::ROEI_STRIJK;      // N op de twee handvatten samen: van je af duwen gaat minder hard dan trekken
constexpr double TREKT = BoatPhysics::ROEI_N;                                 // N, achteruit trekt hij ze naar zich toe
constexpr double VLUG = 2.4, TERUG = 0.9;                                     // m/s, zo snel gaan zijn handen zonder weerstand; en s om de bladen door de lucht terug te brengen
constexpr double BLAD = 0.119;                                                // m2, Cd x oppervlak: 0,55 bij 0,144 m (gemeten aan het model), Cd 1,5
constexpr double WATER = 1000.0;
}

Roeiboot::Roeiboot(const Insteek& water, const Variant& maten) : OpenBoot(water, maten) {
	const auto drie = [&](const char* naam) { const Variant& v = maten[naam]; return Vector3(getal(v[0]), getal(v[1]), getal(v[2])); };
	dol = drie("dol");
	spil = drie("spil");
	roeier = drie("roeier");
	man = drie("man");
	schroef_neer = boot.schroef_plek;
	op_hoek = getal(maten["op"]);
	const Basis stil(Vector3::BACK, boot.stil);
	for (int64_t i = 0; i < boot._pts.size(); i++) {
		const double nx = (stil * boot._nrm[i]).x;
		if ((stil * boot._pts[i]).y < 0.0) demp += BaldurPhysics::C_DEMP * boot._area[i] * nx * nx;
	}
}

void Roeiboot::zet_neer(double px, double pz, double koers) {
	OpenBoot::zet_neer(px, pz, koers);
	roeien = in_water = false;
	op = lucht_t = kracht = 0.0;
	x = van = 0.5;
	boot.schroef_plek = schroef_neer;
}

double Roeiboot::blad(int k, double draai, Vector3& plek, Vector3& naar) const {
	const double kant = k == 1 ? 1.0 : -1.0, hoek = lerpf(UITSLAG, -UITSLAG, x);
	plek = Vector3(dol.x + BUITEN * std::sin(hoek), 0.0, kant * (dol.z + BUITEN * std::cos(hoek)));
	naar = Vector3(std::cos(hoek), 0.0, -kant * std::sin(hoek));
	const Vector3 vaart = boot.vel + boot.omega.cross(boot.basis * plek);
	const double slip = draai * BUITEN - vaart.dot(boot.basis * naar);
	return 0.5 * WATER * BLAD * deel[k] * slip * absf(slip);
}

/// Een stap van de slag. wil: -1..1, vooruit of achteruit; stuur: -1..1, aan die kant gaat het blad minder diep.
void Roeiboot::haal(double wil, double stuur) {
	if (wil == 0.0 && absf(stuur) > 0.15) wil = 0.6;      // alleen sturen: met een riem om
	kracht = wil;
	if (wil == 0.0) {      // rust: de bladen uit het water, de riemen dwars
		in_water = false;
		lucht_t = 0.0;
		x = move_toward(x, 0.5, STAP * 0.6);
		return;
	}
	const double heen = signf(wil), begin = heen > 0.0 ? 0.0 : 1.0, eind = 1.0 - begin;
	if (!in_water) {
		if (lucht_t <= 0.0) van = x;
		lucht_t += STAP;
		x = lerpf(van, begin, smoothstep(0.0, 1.0, lucht_t / TERUG));
		if (lucht_t < TERUG) return;
		in_water = true;
		lucht_t = 0.0;
	}
	const double kant = stuur * heen;      // achteruit roeien stuurt andersom
	deel[0] = clampf(1.0 + 1.3 * kant, 0.0, 1.0);
	deel[1] = clampf(1.0 - 1.3 * kant, 0.0, 1.0);
	// hoe snel de haal gaat volgt uit zijn kracht tegen die van het water; dat evenwicht wordt gezocht door steeds te halveren
	const double ver = absf(x - begin), duwt = (heen > 0.0 ? DUWT : TREKT) * (0.35 + 0.65 * absf(wil)) * clampf(0.45 + 3.5 * minf(ver, 1.0 - ver), 0.0, 1.0) * (0.6 + 0.4 * minf(deel[0], deel[1]));      // met een riem duwt hij met een arm
	double laag = 0.0, hoog = VLUG / BINNEN;
	Vector3 plek[2], naar[2];
	for (int i = 0; i < 14; i++) {
		const double om = 0.5 * (laag + hoog);
		const double water = heen * (blad(0, heen * om, plek[0], naar[0]) + blad(1, heen * om, plek[1], naar[1])) * BUITEN;
		(water < duwt * (1.0 - om * BINNEN / VLUG) * BINNEN ? laag : hoog) = om;
	}
	const double draai = heen * 0.5 * (laag + hoog);
	for (int k = 0; k < 2; k++) {
		const Vector3 f = boot.basis * naar[k] * blad(k, draai, plek[k], naar[k]);
		boot.vel += f / boot.massa_kg * STAP;
		boot.omega += boot._inv_inertia_world() * (boot.basis * plek[k]).cross(f) * STAP;
	}
	x = clampf(x + draai * STAP / (2.0 * UITSLAG), 0.0, 1.0);
	if (absf(x - eind) < 0.001) {
		in_water = false;
		lucht_t = 0.0;
	}
}

void Roeiboot::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) {
	// de demping op golven (C_DEMP) remt langzaam vaart ook in de lengte, veel meer dan het water echt doet: dat gaat er hier weer af
	const Vector3 voor = boot.basis.kolom(0);
	const double u = boot.vel.dot(voor);
	if (!boot.airborne) boot.vel += voor * (demp * u * (1.0 - smoothstep(1.2, 2.5, absf(u))) / boot.massa_kg * STAP);
	op = move_toward(op, roeien ? 1.0 : 0.0, STAP / KLAAR);
	const Vector3 been = schroef_neer - spil;
	const double c = std::cos(-op * op_hoek), s = std::sin(-op * op_hoek);
	boot.schroef_plek = spil + Vector3(c * been.x - s * been.y, s * been.x + c * been.y, been.z);
	if (op <= 0.0) {
		kracht = 0.0;
		return OpenBoot::reken(in, bemand, env, plas, trek);
	}
	if (op >= 1.0 && bemand) haal(clampf(in.gas, -1.0, 1.0), clampf(in.stuur, -1.0, 1.0));
	else haal(0.0, 0.0);
	// hij zit nu midden op het achterdek, verder naar voren dan aan de helmstok
	const Vector3 schuift = (boot.basis * Vector3((roeier.x - man.x) * op, 0.0, 0.0)).cross(Vector3(0.0, -BaldurPhysics::STUURMAN * RibPhysics::G, 0.0));
	boot.omega += boot._inv_inertia_world() * schuift * STAP;
	OpenBoot::reken(in, false, env, plas, trek);      // de motor is uit
}

void Roeiboot::waarden(Stand& s) const {
	OpenBoot::waarden(s);
	s.w[W_TRIM] = smoothstep(0.0, 1.0, op);
	if (op <= 0.0) return;
	s.w[W_ROER] *= 1.0 - op;
	s.w[W_HENDEL] = kracht;      // zo ziet een ander bij samen zeilen welke kant je op roeit
	s.w[W_DEUR] = x;
}

}  // namespace boten
