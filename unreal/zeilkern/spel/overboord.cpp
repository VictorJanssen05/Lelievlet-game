// Over het boord stappen: eerst een plan van voetstappen, dan gaan zijn heupen, romp en knieën vanzelf mee (Lijf::verzet).
#include "overboord.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr double STAP = 0.30, OVER = 0.50;            // s per stap, en per been dat over het boord gaat
constexpr double SPREID = 0.11;                       // m: zo ver staan zijn voeten naast de lijn waarover hij gaat
constexpr double BINNEN = 0.57, BUITEN = 0.26;        // m van het boord: binnen is de vloer smaller en steken zijn tenen uit, buiten staat hij er vlak achter
constexpr double TRAAG = 0.50;                        // s per m, zodat een voet nooit wegschiet
constexpr double PAS = 0.55;                          // m, een gewone stap in de boot
constexpr double TENEN = 0.11;                        // m die zijn hiel dan omhoog gaat
constexpr double VRIJ = 0.22;                         // m: zo hoog gaat zijn enkel over het boord
constexpr double ZWEMT = 0.65, HIJS = 0.75;           // s per m naar de boot toe, en s om zich op te trekken
constexpr double OP_BOORD = 0.20, HANDEN = 0.27;      // m: zo hoog gaan zijn heupen over het boord, en zo ver uit elkaar houdt hij zich vast
constexpr double NALOOP = 0.07;                       // s
constexpr double SNEL = 7.0;                          // m/s: sneller gaat een hand niet, gezien vanaf zijn heupen
constexpr double NA_UIT = 0.25, NA_IN = 0.55;         // s na de laatste stap; gaat hij zitten, dan komen zijn handen als laatste op hun plek
constexpr double VER = 6.5;                           // m: verder is het geen overstappen meer; van de voorsteven tot de stuurman, met de boot een eind van de kant
double glad(double a, double b, double x) { return smoothstep(a, b, x); }

double kijkt(const std::vector<float>& h) { return std::atan2(-h[8], h[6]); }      // rad naar links vanaf de x-as

/// De houding met zijn heupen op nul en recht vooruit.
std::vector<float> kaal(const Lijf& lijf, const std::vector<float>& h) {
	const std::array<double, 3> m = lijf.heup_in(h);
	const Basis om(Vector3(0.0, 1.0, 0.0), -kijkt(h));
	return in_assen_van(h, {om, om * Vector3(-m[0], -m[1], -m[2])});
}
/// Elk bot weer precies haaks en zo groot als in maat: elk beeld verder rekenen met het vorige maakt een kleine fout anders steeds groter.
void haaks(std::vector<float>& h, const std::vector<float>& maat) {
	for (size_t i = 0; i + 11 < h.size(); i += 12) {
		const auto as = [i](const std::vector<float>& s, size_t k) { return Vector3(s[i + k * 3], s[i + k * 3 + 1], s[i + k * 3 + 2]); };
		const Vector3 x = as(h, 0).normalized(), y = (as(h, 1) - x * as(h, 1).dot(x)).normalized();
		const Vector3 z = x.cross(y) * (as(maat, 0).cross(as(maat, 1)).dot(as(maat, 2)) < 0.0 ? -1.0 : 1.0);
		const Vector3 nieuw[3] = {x * as(maat, 0).length(), y * as(maat, 1).length(), z * as(maat, 2).length()};
		for (size_t k = 0; k < 3; k++) {
			h[i + k * 3] = static_cast<float>(static_cast<double>(nieuw[k].x));
			h[i + k * 3 + 1] = static_cast<float>(static_cast<double>(nieuw[k].y));
			h[i + k * 3 + 2] = static_cast<float>(static_cast<double>(nieuw[k].z));
		}
	}
}
Vector3 v3(const std::array<double, 3>& p) { return Vector3(p[0], p[1], p[2]); }
double been(const Lijf& lijf, const std::vector<float>& staat, int k) { return (v3(lijf.heup_in(staat)) - v3(lijf.enkel_in(staat, k))).length(); }
}

std::vector<float> in_assen_van(const std::vector<float>& stand, const Stand3& om) {
	std::vector<float> uit(stand.size());
	for (size_t i = 0; i + 2 < stand.size(); i += 3) {
		const Vector3 v(stand[i], stand[i + 1], stand[i + 2]), w = i % 12 == 9 ? om * v : om.basis * v;
		uit[i] = static_cast<float>(static_cast<double>(w.x));
		uit[i + 1] = static_cast<float>(static_cast<double>(w.y));
		uit[i + 2] = static_cast<float>(static_cast<double>(w.z));
	}
	return uit;
}

void Overboord::begin(bool naar_wal, bool uit_water) {
	loopt = true;
	uit = naar_wal;
	nat = uit_water && !uit;
	klaar_gezet = bij_deur = false;
	houding_was.clear();
	hand_over = 0.0;
	t = 0.0;
	deel_zit = uit ? 1.0 : 0.0;
}

void Overboord::begin_bij(const Vector2& waar) {
	begin(false, true);
	bij_deur = true;
	deur = waar;
}

/// Waar zijn voeten komen. z en w: hoe hij zit en staat, op de kaart.
void Overboord::plan(const Lijf& lijf, const Stand& z, const Stand& w, const Stand3& boot, const Bootrand& rand) {
	const Basis terug = boot.basis.transposed();
	const auto in_boot = [&](const Vector3& p) { return Voetplek{terug * (p - boot.plek), true}; };
	const Vector3 hz = v3(lijf.heup_in(z)), hw = v3(lijf.heup_in(w));
	const Vector3 door = bij_deur ? boot * Vector3(deur.x, 0.0, 0.0) : hz;      // vanaf hier gaat het recht naar buiten
	const Vector3 buitenwaarts = boot.basis * Vector3(0.0, 0.0, signf(deur.y));
	const Vector2 van(door.x, door.z), naar_wal = Vector2(hw.x, hw.z) - van, recht = Vector2(buitenwaarts.x, buitenwaarts.z).normalized();
	const Vector2 weg = bij_deur ? recht * maxf(naar_wal.dot(recht), 0.0) : naar_wal;
	const double ver = weg.length();
	stappen.clear();
	if (ver > VER || ver < 0.2) {
		loopt = false;
		return;
	}
	const Vector2 d = weg / ver;
	// waar hij over het boord gaat
	double boord = ver;
	for (double s = 0.0; s < ver; s += 0.02) {
		const Vector2 p = van + d * s, ab = rand.b - rand.a;
		if (p.distance_to(rand.a + ab * clampf((p - rand.a).dot(ab) / maxf(ab.dot(ab), 1e-6), 0.0, 1.0)) > rand.r) {
			boord = s;
			break;
		}
	}
	Vector3 ez[2], ew[2];
	double langs[2];
	for (int k = 0; k < 2; k++) {
		ez[k] = v3(lijf.enkel_in(z, k));
		ew[k] = v3(lijf.enkel_in(w, k));
		langs[k] = (Vector2(ez[k].x, ez[k].z) - van).dot(d);
	}
	const double binnen = boord - BINNEN, buiten = clampf(maxf(boord + BUITEN, ver - 0.5), 0.0, ver);
	const double vloer = 0.5 * (ez[0].y + ez[1].y), grond = 0.5 * (ew[0].y + ew[1].y);
	const double hier = kijkt(z), daar = kijkt(w), heen = std::atan2(-d.y, d.x) + (uit ? 0.0 : GD_PI);
	zit_was = hier;
	wal_was = daar;
	draai_om = heen;
	om_zit = std::remainder(heen - hier, 2.0 * GD_PI);
	om_wal = std::remainder(heen - daar, 2.0 * GD_PI);
	const Vector2 links = uit ? Vector2(d.y, -d.x) : Vector2(-d.y, d.x);      // als hij oversteekt
	const auto plek = [&](double s, int k, double y) {
		const Vector2 p = van + d * s + links * (k == 0 ? SPREID : -SPREID);
		return Vector3(p.x, y, p.y);
	};
	double nu = 0.0;
	Vector3 stond[2] = {uit ? ez[0] : ew[0], uit ? ez[1] : ew[1]};
	const auto stap = [&](int k, const Vector3& p, bool aan_boord, bool over) {
		const double lang = maxf(over ? OVER : STAP, (p - stond[k]).length() * TRAAG);
		stond[k] = p;
		stappen.push_back({k, aan_boord ? in_boot(p) : Voetplek{p, false}, nu, lang, over});
		nu += lang;
	};
	const double midden = 0.5 * (langs[0] + langs[1]);
	const int rijen = std::max(1, static_cast<int>(std::ceil(std::fabs(binnen - midden) / PAS)));
	if (uit) {
		for (int k = 0; k < 2; k++) begin_voet[k] = in_boot(ez[k]);
		const int eerst = langs[0] > langs[1] ? 0 : 1;
		nu = 0.22;      // eerst gaat zijn gewicht naar zijn voeten
		for (int i = 1; i <= rijen; i++) for (const int k : {eerst, 1 - eerst}) stap(k, plek(midden + (binnen - midden) * i / rijen, k, vloer), true, false);
		stap(eerst, plek(buiten, eerst, grond), false, true);
		stap(1 - eerst, ew[1 - eerst], false, true);
		stap(eerst, ew[eerst], false, false);
	} else {
		for (int k = 0; k < 2; k++) begin_voet[k] = {ew[k], false};
		const int eerst = (Vector2(ew[0].x, ew[0].z) - van).dot(d) > (Vector2(ew[1].x, ew[1].z) - van).dot(d) ? 0 : 1;      // de achterste
		nu = 0.05;
		if (nat) {      // eerst zwemt hij erheen, met zijn handen aan het boord trekt hij zich op, en dan zwaait hij zijn benen eroverheen
			const double lang = 0.3 + ZWEMT * std::fabs(ver - boord - BUITEN);
			for (int k = 0; k < 2; k++) {
				stappen.push_back({k, in_boot(plek(boord + BUITEN, k, grond)), nu, lang, false});
				const Vector2 h = van + d * (boord - 0.03) + links * (k == 0 ? HANDEN : -HANDEN);
				rand_hand[k] = in_boot(Vector3(h.x, (boot * Vector3(0.0, rand.hoog, 0.0)).y + 0.02, h.y)).p;
			}
			hijst = nu + lang;
			nu = hijst + 0.6 * HIJS;
			stappen.push_back({eerst, in_boot(plek(binnen, eerst, vloer)), nu, 1.4 * OVER, true});
			zwaait = nu + 1.3 * OVER;
			stappen.push_back({1 - eerst, in_boot(plek(binnen, 1 - eerst, vloer)), zwaait, 1.4 * OVER, true});
			nu = zwaait + 1.4 * OVER;
		} else {
			stap(eerst, plek(buiten, eerst, grond), false, false);
			stap(1 - eerst, plek(buiten, 1 - eerst, grond), false, false);
			stap(eerst, plek(binnen, eerst, vloer), true, true);
			stap(1 - eerst, plek(binnen, 1 - eerst, vloer), true, true);
		}
		if (bij_deur) {      // van het boord schuin naar zijn plek
			const Vector3 ver_van[2] = {plek(binnen, 0, vloer), plek(binnen, 1, vloer)};
			const int n = std::max(1, static_cast<int>(std::ceil(((ez[0] + ez[1] - ver_van[0] - ver_van[1]) * 0.5).length() / PAS)));
			for (int i = 1; i < n; i++) for (const int k : {eerst, 1 - eerst}) stap(k, ver_van[k].lerp(ez[k], static_cast<double>(i) / n), true, false);
		} else for (int i = rijen - 1; i > 0; i--) for (const int k : {eerst, 1 - eerst}) stap(k, plek(midden + (binnen - midden) * i / rijen, k, vloer), true, false);
		for (const int k : {eerst, 1 - eerst}) stap(k, ez[k], true, false);
	}
	duur = nu + (uit ? NA_UIT : NA_IN);
}

/// Waar zijn enkel nu is; los: 0 op de grond, 1 midden in een stap.
Vector3 Overboord::voet_nu(int k, const Stand3& boot, double rand_y, double& los) const {
	Vector3 p = op_kaart(begin_voet[k], boot);
	los = 0.0;
	for (const Stap& s : stappen) {
		if (s.voet != k || t <= s.van_t) continue;
		const Vector3 naar = op_kaart(s.naar, boot);
		const double f = clampf((t - s.van_t) / s.duur, 0.0, 1.0);
		if (f >= 1.0) {
			p = naar;
			continue;
		}
		const double g = s.over ? glad(0.20, 0.85, f) : glad(0.0, 1.0, f), op = s.over ? glad(0.0, 0.40, f) * (1.0 - glad(0.70, 1.0, f)) : glad(0.0, 0.42, f) * (1.0 - glad(0.58, 1.0, f));      // eerst omhoog, dan pas over het boord
		const double top = s.over ? maxf(rand_y + VRIJ, maxf(p.y, naar.y) + 0.08) : maxf(p.y, naar.y) + 0.07;
		Vector3 q = p.lerp(naar, g);
		q.y = lerpf(q.y, top, op);
		p = q;
		los = op;
	}
	return p;
}

Overboord::Stand Overboord::volg(double dt, Lijf& lijf, const Stand& zit, const Stand3& zitplek, const Stand& staat, const Stand3& walplek, const Stand3& boot, const Bootrand& rand, bool in_boot) {
	const Stand3& eigen = in_boot ? zitplek : walplek;
	// rekenen op de kaart, maar vanaf de boot: dan blijven de getallen klein
	const Vector3 nul = boot.plek;
	const auto dichtbij = [&](Stand3 s) {
		s.plek = s.plek - nul;
		return s;
	};
	const Vector2 nul2(nul.x, nul.z);
	const Stand3 b = dichtbij(boot);
	const Bootrand r{rand.a - nul2, rand.b - nul2, rand.r, rand.hoog};
	const Stand z = in_assen_van(zit, dichtbij(zitplek)), w = in_assen_van(staat, dichtbij(walplek));
	if (!klaar_gezet) {
		plan(lijf, z, w, b, r);
		nul_was = nul;
		klaar_gezet = true;
	}
	for (Stap& s : stappen) if (!s.naar.boot) s.naar.p = s.naar.p + (nul_was - nul);
	for (Voetplek& v : begin_voet) if (!v.boot) v.p = v.p + (nul_was - nul);
	nul_was = nul;
	t += dt;
	if (t >= duur && (hand_over < SNEL * dt || t > duur + 0.5)) loopt = false;
	if (!loopt) {
		deel_zit = uit ? 0.0 : 1.0;
		return in_boot ? zit : staat;
	}

	const auto volgt = [](double& was, double nu_) { return was += std::remainder(nu_ - was, 2.0 * GD_PI); };      // nooit een heel rondje
	const double hier = volgt(zit_was, kijkt(z)), daar = volgt(wal_was, kijkt(w));
	const double einde = duur - (uit ? NA_UIT : NA_IN), op = uit ? glad(0.0, 0.75, t) : 1.0 - glad(einde - 0.65, einde + 0.2, t);      // 1: hij is van zijn plek
	const double rand_y = maxf((b * Vector3(0.0, r.hoog, 0.0)).y, 0.0);
	deel_zit = 1.0 - op;
	double los[2];
	Vector3 e[2] = {voet_nu(0, b, rand_y, los[0]), voet_nu(1, b, rand_y, los[1])};
	for (int k = 0; k < 2; k++) e[k] = e[k].lerp(v3(lijf.enkel_in(uit ? w : z, k)), glad(einde - 0.25, einde + 0.25, t));      // waar hij straks staat of zit beweegt zelf ook al
	const double trede = e[0].y - e[1].y;      // staat zijn ene voet een stuk hoger, dan gaat hij op de tenen van de andere
	if (!nat) e[trede > 0.0 ? 1 : 0].y += TENEN * glad(0.25, 0.60, std::fabs(trede));

	// waar hij heen kijkt
	// zit hij bijna met zijn rug naar waar hij heen stapt, dan blijft hij dezelfde kant op draaien, ook als de boot wiebelt
	const double heen_z = hier + volgt(om_zit, draai_om - hier), heen_w = daar + volgt(om_wal, draai_om - daar);
	const double draai = uit ? lerpf(hier, heen_z, glad(0.12, 0.85, t)) + (daar - heen_w) * glad(einde - 0.6, einde, t)
							 : lerpf(daar, heen_w, glad(0.0, 0.5, t)) + (hier - heen_z) * glad(einde - 0.75, einde, t);

	// zijn heupen boven zijn voeten, en zo hoog als zijn benen toelaten
	const Vector3 hz = v3(lijf.heup_in(z)), hw = v3(lijf.heup_in(w));
	const double wal = uit ? glad(einde - 0.5, einde + 0.2, t) : 1.0 - glad(0.0, 0.45, t);
	const auto midden_van = [&](const Stand& s) { return (v3(lijf.enkel_in(s, 0)) + v3(lijf.enkel_in(s, 1))) * 0.5; };
	const double g0 = 1.0 - 0.7 * los[0], g1 = 1.0 - 0.7 * los[1];      // op het been dat staat
	Vector3 heup = (e[0] * g0 + e[1] * g1) / (g0 + g1);
	const Vector3 naast_z = hz - midden_van(z), naast_w = hw - midden_van(w);
	heup = heup + Vector3(naast_z.x, 0.0, naast_z.z) * (1.0 - op) + Vector3(naast_w.x, 0.0, naast_w.z) * wal;
	const double lang = 0.985 * minf(been(lijf, w, 0), been(lijf, w, 1));
	double hoog = 1e9;
	for (int k = 0; k < 2; k++) {
		const double naast = std::hypot(heup.x - e[k].x, heup.z - e[k].z);
		hoog = minf(hoog, e[k].y + std::sqrt(maxf(0.09, lang * lang - naast * naast)) + 0.25 * los[k]);
	}
	const double op_rand = nat ? glad(hijst, hijst + HIJS, t) : 0.0, erin = nat ? glad(zwaait + 0.1, zwaait + 1.2 * OVER, t) : 1.0;
	if (nat) hoog = lerpf(lerpf(hw.y, rand_y + OP_BOORD, op_rand), hoog, erin);
	heup.y = lerpf(lerpf(hoog, hz.y, 1.0 - op), hw.y, wal);

	Verzet v;
	const Stand doel = lijf.tussen(kaal(lijf, z), kaal(lijf, w), nat ? minf(op, 1.0 - 0.7 * erin) : op);      // eenmaal binnenboord zwemmen zijn armen niet meer
	// beweegt hij zittend en staand allebei met zijn arm, dan kan de kortste draai ineens andersom zijn; zo zwaait de arm dan om in plaats van te springen
	if (houding_was.size() != doel.size()) houding_was = doel;
	double mee = maxf(1.0 - std::exp(-dt / NALOOP), glad(duur - 0.2, duur - 0.02, t));
	const auto handen_uiteen = [&](const Stand& p, const Stand& q) {
		double ver = 0.0;
		for (int k = 0; k < 2; k++) ver = maxf(ver, (v3(lijf.palm_in(p, k)) - v3(lijf.palm_in(q, k))).length());
		return ver;
	};
	const auto verder = [&](double f) {
		Stand s = lijf.tussen(houding_was, doel, f);
		haaks(s, doel);
		return s;
	};
	Stand volgende = verder(mee);
	for (int keer = 0; keer < 8; keer++) {      // een arm die omzwaait gaat niet gelijk op met f
		const double hand = handen_uiteen(volgende, houding_was);
		if (hand <= SNEL * dt * 1.02) break;
		mee *= clampf(SNEL * dt / hand, 0.3, 0.95);
		volgende = verder(mee);
	}
	houding_was.swap(volgende);
	hand_over = handen_uiteen(doel, houding_was);
	const Stand& basis = houding_was;
	v.schuif[0] = heup.x, v.schuif[1] = heup.y, v.schuif[2] = heup.z;
	v.draai = draai;
	v.buk = 0.75 * std::sin(GD_PI * op) + 0.22 * maxf(los[0], los[1]) * op * (1.0 - wal);
	if (nat) {
		v.buk += 0.85 * op_rand * (1.0 - erin);
		const double pakt = glad(hijst - 0.15, hijst + 0.20, t) * (1.0 - glad(zwaait, zwaait + 0.8 * OVER, t));
		for (size_t k = 0; k < 2; k++) {
			const Vector3 h = b * rand_hand[k];
			v.hand[k].f = pakt;
			v.hand[k].plek = {h.x, h.y, h.z};
			v.hand[k].knik = pakt;
		}
	}
	for (size_t k = 0; k < 2; k++) v.enkel[k][0] = e[k].x, v.enkel[k][1] = e[k].y, v.enkel[k][2] = e[k].z;
	const Basis terug = eigen.basis.transposed();
	return in_assen_van(lijf.verzet(basis, v), {terug, terug * (nul - eigen.plek)});
}

}  // namespace vletspel
