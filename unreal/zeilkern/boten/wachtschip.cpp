// Uitleg staat in wachtschip.h.
#include "wachtschip.h"

namespace boten {

static constexpr double HENDEL = 1.0 / 3.0;      // per s: van stil naar vol gas in 3 s, en even rustig terug (Victor, 2026-12-29)
static constexpr double UIT = Vaarwater::ROER_SNEL / Vaarwater::ROER_MAX;      // per s: het wiel draait nooit sneller dan het roer kan volgen
static constexpr double PLAS_DIEP = 2.0;      // m: zo diep is de Kralingse Plas ongeveer overal (Victor, 2026-12-30); hier raakt het anker de grond
static constexpr double NAAR = WachtschipPhysics::RUDDER_MAX / Vaarwater::ROER_MAX;      // wie zelf rekent stuurt met hooguit 35 graden
static constexpr double HUT_TIJD = 8.0;                 // s om de stuurhut te strijken of op te zetten

static constexpr double PUNT_OM = 0.5;                  // m tussen de punten langs de romp waarmee hij de oever voelt

/// De punten uit Godot liggen 2,4 m uit elkaar, twee aan twee (stuurboord, bakboord). Daar schiet de hoek van een muur tussendoor, en dan zit
/// het schip vast. Hier komen er punten tussen, ook langs de kop en de kont.
static Variant dicht_op_elkaar(const Variant& ruw) {
	Variant uit = Variant::lijst({});
	const auto rij = [&](const Vector2& a, const Vector2& b) {
		const int n = maxi(1, static_cast<int64_t>(std::ceil(a.distance_to(b) / PUNT_OM)));
		for (int i = 0; i < n; i++) uit.append(a + (b - a) * (static_cast<double>(i) / n));
	};
	std::vector<Vector2> kant[2];
	for (const Variant& p : ruw) kant[Vector2(p).y > 0.0 ? 0 : 1].push_back(p);
	if (kant[0].size() != kant[1].size() || kant[0].size() < 2) return ruw;
	for (size_t i = 0; i + 1 < kant[0].size(); i++) rij(kant[0][i], kant[0][i + 1]);
	rij(kant[0].back(), kant[1].back());
	for (size_t i = kant[1].size() - 1; i > 0; i--) rij(kant[1][i], kant[1][i - 1]);
	rij(kant[1].front(), kant[0].front());
	return uit;
}

Wachtschip::Wachtschip(const Variant& maten) : lijn_maten(maten["lijnen"]) {
	boot.zet(maten);
	water.schip(boot, maten);
	std::vector<Vector2> p;
	for (const Variant& v : boot.omtrek) p.push_back(v);
	rand = bolle_rand(p);
	boot.omtrek = dicht_op_elkaar(boot.omtrek);
}

Massa Wachtschip::massa() const { return {boot.massa * 1.05, boot.massa + getal(boot.vorm["my"]), boot.massa * std::pow(0.25 * getal(boot.vorm["lwl"]), 2.0) + getal(boot.vorm["jz"])}; }

void Wachtschip::geef_stoot(const Lichaam& l) {
	const Vector3 v = snelheid() + Vector3(l.d_vaart.x, 0.0, l.d_vaart.y);
	boot.pos += Vector3(l.d_plek.x, 0.0, l.d_plek.y);
	boot.yaw -= l.d_koers;
	boot.r += l.d_draait;
	neem_vaart(v);
}

Vector3 Wachtschip::snelheid() const {
	WachtschipPhysics& b = const_cast<WachtschipPhysics&>(boot);
	return b.forward() * boot.u + b.starboard() * boot.v;
}

void Wachtschip::neem_vaart(const Vector3& w) {
	boot.u = w.dot(boot.forward());
	boot.v = w.dot(boot.starboard());
}

std::vector<Vector2> Wachtschip::romprand() const {
	std::vector<Vector2> uit;
	WachtschipPhysics& b = const_cast<WachtschipPhysics&>(boot);
	const Vector3 f = b.forward(), s = b.starboard();
	for (const Variant& v : boot.omtrek) {
		const Vector2 p = v;
		uit.push_back(Vector2(boot.pos.x + f.x * p.x + s.x * p.y, boot.pos.z + f.z * p.x + s.z * p.y));
	}
	return uit;
}

bool Wachtschip::op_zijn_plek(double ruim) const { return std::hypot(boot.pos.x - thuis.x, boot.pos.z - thuis.z) < ruim; }

void Wachtschip::zet_neer(double x, double z, double koers_) {
	boot.reset_state(x, z, GD_PI * 0.5 - koers_);
	boot.lever = boot.rudder_cmd = boot.rpm = boot.speed = 0.0;
	boot.lijn_kracht = Vector3();
	boot.running = false;
	anker = Anker();
	if (trossen.lijnen.empty()) {
		thuis = Vector3(x, 0.0, z);
		thuis_yaw = boot.yaw;
		trossen.lees(lijn_maten, thuis, thuis_yaw);
	}
	Ligging daar;
	trossen.zet_alle(false);
	if (op_zijn_plek(0.5) && trossen.bij_huis(boot.pos, boot.yaw, daar)) trossen.leg(daar, boot.pos, boot.yaw);
}

void Wachtschip::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) {
	const double gas_nu = boot.lever;
	if (bemand) {
		boot.lever = clampf(gas_nu + clampf(in.gas, -1.0, 1.0) * HENDEL * STAP, -1.0, 1.0);
		if (in.neutraal || (gas_nu != 0.0 && signf(gas_nu) != signf(boot.lever))) boot.lever = 0.0;      // hij klikt in het midden
		// Sturen draait het roer, loslaten laat het staan waar het staat (Victor, 2026-12-29). De stick bepaalt hoe snel het draait.
		const double nu = boot.rudder_cmd;
		boot.rudder_cmd = std::isnan(in.roer_naar) ? clampf(nu + clampf(in.stuur, -1.0, 1.0) * UIT * STAP, -1.0, 1.0) : move_toward(nu, clampf(in.roer_naar, -1.0, 1.0) * NAAR, UIT * STAP);
		if (!boot.running) boot.start_engine();
	} else {
		boot.lever = 0.0;      // het roer blijft staan
		boot.stop_engine();
	}
	hut = move_toward(hut, hut_doel, STAP / HUT_TIJD);
	boot.hut_f = hut;
	trossen.vlieg(STAP);
	boot.lijn_kracht = vast || trossen.aantal_vast() == 0 ? Vector3() : trossen.kracht(boot, trossen.alles_vast() && trossen.aan_huis() && op_zijn_plek(3.0), STAP);
	for (const Variant& l : trek) {      // sleeplijnen
		const Vector3 p = l[0], f = l[1];
		const double fx = f.dot(boot.forward()), fy = f.dot(boot.starboard());
		boot.lijn_kracht += Vector3(fx, fy, p.x * fy - p.z * fx);
	}
	// vast aan de kant mag de motor draaien, maar niet in de versnelling
	const double hendel = boot.lever;
	if (vast && absf(hendel) > WachtschipPhysics::NEUTRAL) boot.lever = 0.0;
	boot.last_impact = 0.0;
	water.werk(boot, plas, env, STAP);
	if (plas) onder_boeg = plas->op_route(boot.pos.x) ? water.diepte : minf(water.diepte, PLAS_DIEP);
	boot.lijn_kracht += anker.stap(boot, onder_boeg, STAP);
	boot.step(env, plas, STAP);
	boot.lever = hendel;
	meters();
	// alle lijnen vast en ingehaald: hij ligt weer stil op zijn plek
	const double scheef = wrapf(boot.yaw - thuis_yaw, -GD_PI, GD_PI), om = absf(scheef) > GD_PI * 0.5 ? GD_PI : 0.0;      // hij mag ook andersom liggen
	if (!vast && !trossen.zelf_gezet() && trossen.alles_vast() && trossen.aan_huis() && op_zijn_plek(0.25) && absf(absf(scheef) - om) < 0.03 && boot.speed < 0.1) maak_vast(thuis, GD_PI * 0.5 - thuis_yaw - om);
}

void Wachtschip::houd_vast(const Vector3& p, double k) {
	boot.pos = Vector3(p.x, 0.0, p.z);
	boot.yaw = GD_PI * 0.5 - k;
	boot.u = boot.v = boot.r = boot.speed = 0.0;
}

/// Olie, koelwater en dynamo, zoals de meters in de stuurhut ze laten zien.
void Wachtschip::meters() {
	const double rpm = boot.rpm;
	if (!boot.running) {
		olie = move_toward(olie, 0.0, STAP * 2.0);
		temperatuur += (14.0 - temperatuur) * STAP / 900.0;
		ampere = lerpf(ampere, 0.0, STAP * 3.0);
		laadtijd = 0.0;
		return;
	}
	laadtijd += STAP;
	olie = clampf(1.7 + 2.6 * clampf((rpm - 450.0) / 1700.0, 0.0, 1.0) - 0.5 * clampf((temperatuur - 40.0) / 40.0, 0.0, 1.0), 0.0, 5.0);
	const double last = clampf(boot.engine_q / maxf(WachtschipPhysics::net_torque_nm(rpm), 1.0), 0.0, 1.0), doel = 78.0 + 8.0 * last * clampf((rpm - 1800.0) / 800.0, 0.0, 1.0);
	temperatuur += (doel - temperatuur) * STAP / (temperatuur < doel ? 60.0 : 120.0);
	ampere = lerpf(ampere, 3.0 + 22.0 * std::exp(-laadtijd / 40.0), STAP * 2.0);
}

void Wachtschip::waarden(Stand& s) const {
	s.w[W_ROER] = boot.rudder;
	s.w[W_HUT] = hut;
	s.w[W_SCHROEF] = boot.rpm / 60.0 / boot.keerkoppeling * static_cast<double>(boot.gear) * GD_TAU * WachtschipPhysics::PROP_HAND;
	s.w[W_HENDEL] = boot.lever;
	s.w[W_TOEREN] = boot.rpm;
	s.w[W_KOERS] = -boot.yaw;
}

std::string Wachtschip::wissel_alles(const Ligging& waar) {
	if (vast || trossen.aantal_vast() > 0) {
		vast = false;
		trossen.zet_alle(false);
		return "Alle landvasten los, je vaart vrij";
	}
	if (boot.speed > 0.4) return "Eerst stilliggen, dan vastmaken";
	if (waar.kant == 0.0) return "Hier is geen paal of bolder dichtbij genoeg";
	if (waar.thuis) {
		int n = 0;
		trossen.richt_los(waar);
		for (int i = 0; i < static_cast<int>(trossen.lijnen.size()); i++) n += trossen.zet(i, true, boot) ? 1 : 0;
		if (n > 0) return trossen.alles_vast() ? "Alle landvasten vast. De bemanning haalt ze in" : std::to_string(n) + " landvasten vast";
	}
	lijnen_aan(waar);
	maak_vast(plek(), koers());
	return "De Avontuur ligt vast";
}

std::string Wachtschip::vast_in_sluis(const Vector3 rand[2], const Vector3 bolder[2]) {
	if (boot.speed > 0.4) return "Eerst stilliggen, dan vastmaken";
	if (trossen.lijnen.size() < 4) return "";
	Ligging daar;      // het schip ligt met deze kant aan de kade
	daar.kant = (bolder[0] - boot.pos).dot(boot.starboard()) < 0.0 ? -1.0 : 1.0;
	trossen.richt_los(daar);
	trossen.om_bolder(0, rand[0], bolder[0], boot);
	trossen.om_bolder(3, rand[1], bolder[1], boot);
	return "Vast. Je bemanning houdt de lijnen in de hand";
}

std::string Wachtschip::wissel_lijn(int i, const Ligging& waar) {
	if (i < 0 || i >= static_cast<int>(trossen.lijnen.size())) return "";
	Trossen::Lijn& l = trossen.lijnen[static_cast<size_t>(i)];
	std::string naam = l.naam;
	naam[0] = static_cast<char>(naam[0] - 'a' + 'A');
	if (l.vast) {
		trossen.zet(i, false, boot);
		vast = false;
		return naam + (trossen.aantal_vast() > 0 ? " los" : " los, je vaart vrij");
	}
	if (vast) return "Hij ligt hier al vast";      // en hier kan deze lijn nergens heen
	trossen.richt_los(waar);
	if (waar.kant == 0.0 || !waar.er[i]) return naam + ": geen paal of bolder dichtbij genoeg";
	return trossen.zet(i, true, boot) ? naam + " vast" : naam + ": te ver weg, of nog te veel vaart";
}

std::string Wachtschip::leg_om(int i, const Vector3& wal, double straal, bool sluis, const Vector3& bolder) {
	if (i < 0 || i >= static_cast<int>(trossen.lijnen.size())) return "";
	trossen.leg_om(i, wal, straal, sluis, bolder, boot);
	return zin_om(i, sluis);
}

std::string Wachtschip::zin_om(int i, bool sluis) const {
	std::string naam = trossen.lijnen[static_cast<size_t>(i)].naam;
	naam[0] = static_cast<char>(naam[0] - 'a' + 'A');
	return naam + (sluis || trossen.lijnen[static_cast<size_t>(i)].straal < 0.09 ? " om de bolder" : " om de paal");
}

bool Wachtschip::verstel(int i, double hoe, double s) {
	if (!trossen.verstel(i, hoe, s)) return false;
	vast = false;      // hij ligt niet meer stil vastgezet, maar echt aan zijn lijnen
	return true;
}

std::string Wachtschip::wissel_hut() {
	hut_doel = hut_doel > 0.5 ? 0.0 : 1.0;
	return hut_doel > 0.5 ? "De stuurhut gaat omlaag" : "De stuurhut gaat omhoog";
}

}  // namespace boten
