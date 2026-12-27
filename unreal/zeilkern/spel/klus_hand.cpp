// Hoe je handen bewegen bij het klussen: de slag van elk gereedschap, dopen in de pot, en het stof en de druppels.
#include "klus_hand.h"

namespace vletspel {

using namespace eigen;

namespace {
const Vector3 RUST(0.23, -0.21, -0.50), LINKS(-0.25, -0.30, -0.52);                       // in de assen van de camera
const Vector3 ELLEBOOG_R(0.36, -0.56, 0.05), ELLEBOOG_L(-0.42, -0.62, 0.05), POLS(0.0, 0.0, 0.10);
constexpr double DOOP_T = 0.75, PAK_T = 0.3;                                              // s
constexpr int KORRELS = 26;
constexpr double KORREL_T = 0.9;                                                          // s

Basis draai_x(double h) { return Basis(Vector3(1.0, 0.0, 0.0), h); }
/// Zoals Basis.from_euler in Godot.
Basis euler(double x, double y, double z) { return draai_y(y) * draai_x(x) * draai_z(z); }

/// Een deel k van de draai van a naar b.
Basis meng_stand(const Basis& a, const Basis& b, double k) {
	const Basis d = a.transposed() * b;
	const Vector3 as(d.m[2][1] - d.m[1][2], d.m[0][2] - d.m[2][0], d.m[1][0] - d.m[0][1]);
	const double cosinus = clampf((d.m[0][0] + d.m[1][1] + d.m[2][2] - 1.0) * 0.5, -1.0, 1.0), hoek = std::acos(cosinus);
	if (hoek < 1e-5) return b;
	Vector3 om = as.normalized();
	if (as.length() < 1e-4) om = Vector3(std::sqrt(maxf(0.0, (d.m[0][0] + 1.0) * 0.5)), std::sqrt(maxf(0.0, (d.m[1][1] + 1.0) * 0.5)), std::sqrt(maxf(0.0, (d.m[2][2] + 1.0) * 0.5))).normalized();      // een halve slag
	return (a * Basis(om, hoek * k)).orthonormalized();
}

/// Een mouw van de elleboog naar de pols.
Stand3 leg_arm(const Stand3& cam, const Vector3& pols, const Vector3& elleboog) {
	const Vector3 y = pols - elleboog;
	const double l = maxf(y.length(), 0.001);
	const Vector3 n = y * (1.0 / l), x = n.cross(cam.basis.kolom(2)).normalized();
	return {Basis(x, y, x.cross(n)), (pols + elleboog) * 0.5};
}

double tempo(SpulSoort s) {      // rad/s van de slag
	switch (s) {
	case SCHUURPAPIER: return 19.0;
	case VERF: return 6.5;
	case KLOP: return 15.0;
	case VLAM: return 3.0;
	default: return 9.0;
	}
}
}

double KlusHand::los() {
	zaad = zaad * 1664525u + 1013904223u;
	return (zaad >> 8) / 16777216.0;
}

void KlusHand::neem(int spul) {
	if (spul == id) return;
	id = spul;
	pak_t = PAK_T;
	doop_t = 0.0;
}

void KlusHand::doop() {
	if (doop_t <= 0.0 && twee_handen()) doop_t = DOOP_T;
}

void KlusHand::verder(double dt, const Stand3& cam, const Doel& bij, bool bezig, double loopt) {
	t += dt;
	pak_t = maxf(0.0, pak_t - dt);
	doop_t = maxf(0.0, doop_t - dt);
	const SpulSoort s = soort();
	const Vector3 deining(std::sin(t * 1.3) * 0.004 + std::sin(t * 8.5) * 0.010 * loopt, std::cos(t * 1.7) * 0.004 - absf(std::cos(t * 8.5)) * 0.014 * loopt, 0.0);
	const Vector3 weg(0.0, -0.28 * smoothstep(0.0, PAK_T, pak_t), 0.0);
	links = cam * Stand3{euler(0.0, -0.25, 0.10), LINKS + deining * 0.8 + weg};
	arm_l = leg_arm(cam, links * POLS, cam * ELLEBOOG_L);

	Vector3 doel = cam * (RUST + deining + weg);
	Basis stand = cam.basis * euler(0.45, 0.30, -0.15);
	const bool werkt = bezig && doop_t <= 0.0 && bij.er && s != GEEN_SPUL;
	if (doop_t > 0.0) {      // naar de pot in je linkerhand en weer terug
		const double k = smoothstep(0.0, 0.8, std::sin(GD_PI * (1.0 - doop_t / DOOP_T))), diep = s == VERF ? 0.17 : 0.04;
		doel = doel.lerp(links * Vector3(0.0, diep - 0.05 + 0.02 * std::sin(t * 22.0), 0.02), k);
		stand = meng_stand(stand, cam.basis * euler(-1.15, 0.35, 0.0), k);
	} else if (bij.er && s != GEEN_SPUL) {
		const Vector3 n = bij.normaal;
		Vector3 langs = bij.langs;
		if (langs.dot(cam.basis.kolom(0)) < 0.0) langs = -langs;
		Vector3 dwars = n.cross(langs);
		if (dwars.dot(cam.basis.kolom(1)) < 0.0) dwars = -dwars;
		Vector3 slag;
		if (werkt) {
			fase += dt * tempo(s);
			switch (s) {
			case SCHUURPAPIER: slag = langs * (std::sin(fase) * 0.045) + dwars * (std::sin(fase * 0.31) * 0.012); break;
			case VERF: slag = langs * (std::sin(fase) * 0.055) + dwars * (std::sin(fase * 0.37) * 0.010); break;
			case VLAM: slag = langs * (std::sin(fase) * 0.05) + dwars * (std::cos(fase * 0.7) * 0.03); break;
			case KLOP: slag = n * (maxf(0.0, std::sin(fase)) * 0.07); break;
			default: slag = (langs * std::sin(fase) + dwars * std::cos(fase)) * 0.034;
			}
		}
		const double af = werkt ? 0.0 : 0.055;      // zweeft er vlak voor als je nog niet drukt
		const Vector3 vingers = (dwars * 0.86 - langs * 0.50).normalized();
		stand = Basis(vingers.cross(n).normalized(), n, -vingers).orthonormalized();
		const Vector3 daar = bij.punt + slag;
		if (s == VERF) {      // kwast onder 45 graden, met de haren op de romp
			stand = Basis(stand.kolom(0), -GD_PI * 0.25) * stand;
			doel = daar + n * (0.004 + af) - stand * Vector3(0.0, -0.030, -0.140);
		} else if (s == VLAM) {      // recht op het staal gericht, 12 cm ervandaan
			const Vector3 x = dwars.cross(n).normalized();
			stand = Basis(x, n.cross(x), n);
			doel = daar + n * (0.33 + af);
		} else if (s == KLOP) doel = daar + n * (0.082 + af) - stand * Vector3(0.0, 0.0, -0.16);      // de kop zit 16 cm voor je hand
		else doel = daar + n * ((s == SCHUURPAPIER ? 0.049 : 0.058) + af);
	}
	const double glad = eerste ? 1.0 : 1.0 - std::exp(-dt * (werkt ? 30.0 : 12.0));
	eerste = false;
	rechts = {meng_stand(rechts.basis, stand.orthonormalized(), glad), rechts.plek.lerp(doel, glad)};
	arm_r = leg_arm(cam, rechts * POLS, cam * ELLEBOOG_R);
	vlam = werkt && s == VLAM;
	stuif(dt, werkt && (s == SCHUURPAPIER || s == SOP || s == SPONS), bij);
}

void KlusHand::stuif(double dt, bool aan, const Doel& bij) {
	for (size_t i = 0; i < korrels.size();) {
		Korrel& k = korrels[i];
		k.oud += dt;
		k.snel.y = k.snel.y - 0.9 * dt;
		k.plek = k.plek + k.snel * dt;
		if (k.oud < KORREL_T) i++;
		else {
			k = korrels.back();
			korrels.pop_back();
		}
	}
	if (!aan) return;
	stof_kleur = soort() == SCHUURPAPIER ? bij.stof : 0xBFE0EB;
	for (korrel_t += dt; korrel_t > 0.0; korrel_t -= KORREL_T / KORRELS) {
		if (korrels.size() >= KORRELS) continue;
		const auto kant = [this] { return Vector3(los() * 2.0 - 1.0, los() * 2.0 - 1.0, los() * 2.0 - 1.0); };
		const Vector3 heen = (Vector3(0.0, -1.0, 0.0) + kant() * 0.8).normalized();
		korrels.push_back({bij.punt + bij.normaal * 0.012 + kant() * 0.03, heen * (0.03 + 0.13 * los()), 0.0});
	}
}

void KlusHand::maak(KlusBeeld& uit) const {
	const std::string sleutel = id >= 0 ? SPUL[id].sleutel : "";
	uit.hand[0] = houding(rechts);
	uit.hand[1] = houding(links);
	uit.arm[0] = houding(arm_r);
	uit.arm[1] = houding(arm_l);
	uit.hand[1].zichtbaar = uit.arm[1].zichtbaar = twee_handen();
	uit.vast = id < 0 ? "" : "loods_hand_" + (soort() == SOP || soort() == SPONS ? std::string("spons") : sleutel);
	const bool emmer = soort() == SOP || soort() == SPONS;
	uit.pot = !twee_handen() ? "" : "loods_spul_" + (emmer ? std::string("water") : sleutel);
	uit.pot_stand = houding(links * Stand3{draai_y(-GD_PI * 0.5), Vector3(0.0, emmer ? -0.31 : -0.185, -0.045)});
	uit.schuim = soort() == SOP;
	const double groot = 1.0 + 0.10 * std::sin(t * 47.0) + 0.06 * std::sin(t * 83.0);
	uit.vlam = houding(rechts * Stand3{basis_schaal(Vector3(groot, groot, groot)), Vector3(0.0, -0.048, -0.212)});
	uit.vlam.zichtbaar = vlam;
	uit.stof.clear();
	for (const Korrel& k : korrels) uit.stof.push_back(punt(k.plek));
	uit.stof_kleur = stof_kleur;
}

}  // namespace vletspel
