// Rekenstap van een lichte boot (scripts/physics4/p4_solver.gd, p4_hull.gd, p4_stability.gd en boat_physics4.gd).
#include "lichte_boot.h"

#include "vuile_wind.h"
#include "zeilen.h"

namespace boten {

static constexpr double G = 9.81, WATER = 1000.0, MENS = 75.0, MENS_Z = -0.40, MENS_X[] = {-1.90, -0.60, 0.40};
static constexpr double ROER_X = -2.65, ROER_Z = 0.33, TRAAG_GIEK = 18.0, TRAAG_FOK = 3.5, KANT = 2.2;
static constexpr double AFDUWEN = 350.0, HAAK = 6.0, VOORIN = 1.2;      // N met twee man, m tot de wal waar het nog kan, en m voor het midden
// helling in graden -> hoe ver het drijfpunt opschuift, m
static const double OPRICHT[][2] = {{0, 0.0}, {5, 0.075}, {10, 0.155}, {20, 0.295}, {30, 0.365}, {38, 0.340}, {45, 0.250}, {55, 0.090}, {65, -0.080}};

struct LichteBoot::Druk {
	double fx = 0.0, fy = 0.0, k = 0.0, n = 0.0;
	Zeilen zeil;
	void bij(const Kracht& f) {
		fx += f.f.x;
		fy += f.f.y;
		k += f.k;
		n += f.n;
	}
};

void LichteBoot::leg(double px, double pz, double kompas) {
	const double stap_was = rekenstap, kg = romp_kg;
	const int wie = mensen;
	*this = LichteBoot();
	rekenstap = stap_was;
	romp_kg = kg;
	mensen = wie;
	x = -pz;
	y = px;
	psi = kompas;
}

void LichteBoot::duw(const Vector2& kracht, double voor) {
	const Vector2 f = naar_boot(-kracht.y, kracht.x, psi);
	duw_f += f;
	duw_n += f.y * voor;
}

Vector2 LichteBoot::snelheid() const {
	const Vector2 w = naar_wereld(u, v, psi);
	return Vector2(w.y, -w.x);
}

Massa LichteBoot::massa() const {
	const double m = romp_kg + mensen * MENS;
	return {1.08 * m, 1.85 * m, 1.5 * 3100.0};
}

void LichteBoot::stoot(const Lichaam& l) {
	const Vector2 w = snelheid() + l.d_vaart;
	x -= l.d_plek.y;
	y += l.d_plek.x;
	psi = hoek(psi + l.d_koers);
	r += l.d_draait;
	const Vector2 b = naar_boot(-w.y, w.x, psi);
	u = b.x;
	v = b.y;
}

static double romp_weerstand(double u, double phi) {
	const double nat = 7.8 + 1.2 * std::sin(absf(phi)), vmax = 1.25 * std::sqrt(4.70);
	return -(0.5 * WATER * (0.0075 + 0.0055 * 0.25) * nat * u * absf(u) + signf(u) * 260.0 * std::pow(minf(absf(u) / vmax, 2.0), 4.5) + signf(u) * 0.5 * WATER * 0.025 * nat * std::pow(std::sin(phi), 2) * u * absf(u));
}

LichteBoot::Druk LichteBoot::krachten(const Stand& s, double roer, double zwaard, const Wind& w, const Vector2& wal, const std::vector<Buur>& buren) const {
	const Vaart st{s.s[4], s.s[5], s.s[6], s.s[7], s.s[3]};
	Vector2 wind(w.x, w.y);
	if (!buren.empty()) wind = vuile_wind(w.x, w.y, s.s[0], s.s[1], s.s[2], buren);
	const Vector2 w2 = naar_boot(wind.x, wind.y, s.s[2]);
	Druk uit;
	uit.fx = romp_weerstand(st.u, st.phi) + wal.x + duw_f.x;
	uit.fy = wal.y + duw_f.y;
	uit.n = afduw_n + duw_n;
	// rechtop komen: vorm van de romp, de bemanning en demping
	uit.k = -romp_kg * G * (signf(st.phi) * uit_tabel(OPRICHT, rad_to_deg(absf(st.phi)))) - 220.0 * st.p - 180.0 * st.p * absf(st.p);
	for (int i = 0; i < mensen; i++) uit.k += rechtop(Vector3(MENS_X[i], bemanning, MENS_Z), st.phi).y * (MENS * G);
	for (int i = 0; i < 7; i++) uit.bij(kracht_op({ROMP, Vector3(-2.35 + 0.67 * (i + 0.5), 0.22 * std::sin(st.phi), 0.18), 0.0, 0.0, 0.0, i < 2 ? 0.28 : 0.22, WATER}, st, Vector3()));
	const double diep = 0.5 * clampf(zwaard, 0.0, 1.0), recht = diep * maxf(0.25, std::cos(st.phi)), vlak = diep * 0.45;
	uit.bij(kracht_op({ZWAARD, Vector3(0.39, 0.0, 0.28 + 0.5 * diep), 0.0, 0.0, 0.0, vlak, WATER, maxf(0.15, recht * recht / maxf(1e-4, vlak))}, st, Vector3()));
	const Vector3 zog(0.88 * st.u, 0.80 * (st.v + st.r * ROER_X) - st.p * ROER_Z, 0.0);
	uit.bij(kracht_op({ROER, Vector3(ROER_X, 0.0, ROER_Z), clampf(roer * 0.6, -deg_to_rad(35.0), deg_to_rad(35.0)), 0.0, 0.0, 0.20, WATER, 1.6}, st, Vector3(), &zog));
	if (gestreken) return uit;
	uit.zeil = zeilen(st, giek, giek_v, fok, fok_v, bak_kant, Vector3(w2.x, w2.y, 0.0));
	uit.bij(uit.zeil.onder);
	uit.bij(uit.zeil.boven);
	uit.bij(uit.zeil.fok);
	return uit;
}

/// Draait een zeil verder tot zijn schoot strak komt; geeft de draaisnelheid terug waarmee hij in de schoot viel, of 0.
static double scharnier(double& stand, double& snel, double moment, double traag, double hooguit, double dt) {
	snel += moment / traag * dt;
	stand += snel * dt;
	if (absf(stand) <= hooguit) return 0.0;
	const double kant = signf(stand);
	stand = kant * hooguit;
	if (snel * kant <= 0.0) return 0.0;
	const double klap = snel;
	snel = 0.0;
	return klap;
}

void LichteBoot::een_stap(double roer, double groot_max, double fok_max, double zwaard, const Wind& w, const Vector2& wal, const std::vector<Buur>& buren, double dt) {
	double mens_i = 0.0, mens_j = 0.0;
	for (int i = 0; i < mensen; i++) {
		const double mx = MENS_X[i];
		mens_i += MENS * (bemanning * bemanning + MENS_Z * MENS_Z);
		mens_j += MENS * (mx * mx + bemanning * bemanning);
	}
	const double m = romp_kg + mensen * MENS, m_u = m + 0.08 * m, m_v = m + 0.85 * m, j_x = 1.25 * (650.0 + mens_i), j_z = 1.5 * (3100.0 + mens_j);
	const auto helling = [&](const Stand& s, const Druk& f) {
		const double ps = s.s[2], uu = s.s[4], vv = s.s[5], rr = s.s[7];
		return Stand{{uu * std::cos(ps) - vv * std::sin(ps), uu * std::sin(ps) + vv * std::cos(ps), rr, s.s[6], (f.fx + m_v * vv * rr) / m_u, (f.fy - m_u * uu * rr) / m_v, f.k / j_x,
				(f.n - (0.85 * m - 0.08 * m) * uu * vv) / j_z}};
	};
	const auto verder = [](const Stand& a, const Stand& b, double h) {
		Stand uit = a;
		for (int i = 0; i < 8; i++) uit.s[i] += h * b.s[i];
		return uit;
	};
	const auto druk = [&](const Stand& s) { return krachten(s, roer, zwaard, w, wal, buren); };
	const Stand s0{{x, y, psi, phi, u, v, p, r}};
	const Druk f = druk(s0);
	const Stand k1 = helling(s0, f), s1 = verder(s0, k1, 0.5 * dt), k2 = helling(s1, druk(s1)), s2 = verder(s0, k2, 0.5 * dt), k3 = helling(s2, druk(s2)), s3 = verder(s0, k3, dt), k4 = helling(s3, druk(s3));
	Stand s = s0;
	for (int i = 0; i < 8; i++) s.s[i] += dt / 6.0 * (k1.s[i] + 2.0 * k2.s[i] + 2.0 * k3.s[i] + k4.s[i]);
	x = s.s[0];
	y = s.s[1];
	psi = hoek(s.s[2]);
	phi = s.s[3];
	u = s.s[4];
	v = s.s[5];
	p = s.s[6];
	r = s.s[7];
	const double klap = scharnier(giek, giek_v, f.zeil.giek_moment, TRAAG_GIEK, clampf(groot_max, 0.0, GIEK_MAX), dt);
	if (absf(klap) > 1.2) {      // klapgijp: de boot krijgt een duw
		p += signf(klap) * TRAAG_GIEK * absf(klap) / j_x;
		r -= signf(klap) * 0.5 * TRAAG_GIEK * absf(klap) / j_z;
	}
	if (bak_kant == 0) {
		scharnier(fok, fok_v, f.zeil.fok_moment, TRAAG_FOK, clampf(fok_max, 0.0, GIEK_MAX), dt);
	} else {
		fok = f.zeil.fok_stand;
		fok_v = 0.0;
	}
	const Vector3 wa = f.zeil.onder_los.stroom;
	schijn = std::sqrt(getal(wa.x) * wa.x + getal(wa.y) * wa.y);
	schijn_hoek = f.zeil.wind_van;
	invalshoek = f.zeil.onder.aanval;
	groot_kracht = Vector2(f.zeil.onder.f.x + f.zeil.boven.f.x, f.zeil.onder.f.y + f.zeil.boven.f.y).length();
	fok_kracht = Vector2(f.zeil.fok.f.x, f.zeil.fok.f.y).length();
	gevaren = true;
}

void LichteBoot::stap(const Bediening& in, EnvState& env, const LakeData* plas, const std::vector<Buur>& buren, double dt) {
	const double t = env.sim_time, gx = y, gz = -x, ws = env.wind_speed * env.gust_at(gx, gz, t);
	const Vector2 richting = env.wind_vec_at(gx, gz, t);
	const Wind wind{-richting.y * ws, richting.x * ws};
	Vector2 wal;      // de oever duwt terug
	afduw_n = 0.0;
	aan_land = false;
	if (plas != nullptr) {
		const double sdf = plas->land_sdf(gx, gz);
		if (sdf > -KANT) {
			aan_land = true;
			const Vector2 op = plas->land_grad(gx, gz), nu = snelheid();
			const double duw = 2600.0 * (sdf + KANT);
			const Vector2 f = naar_boot(op.y * duw + 900.0 * nu.y, -op.x * duw - 900.0 * nu.x, psi);
			wal = Vector2(clampf(f.x, -8000.0, 8000.0), clampf(f.y, -8000.0, 8000.0));
		}
		if (std::isfinite(in.afduwen) && sdf > -HAAK) {
			const Vector2 f = naar_boot(std::cos(in.afduwen) * AFDUWEN, std::sin(in.afduwen) * AFDUWEN, psi);
			wal += f;
			afduw_n = f.y * VOORIN;
		}
	}
	if (!in.bak) bak_kant = 0;
	else if (bak_kant == 0) bak_kant = gevaren && schijn_hoek < 0.0 ? -1 : 1;
	// de bemanning schuift vanzelf naar de hoge kant
	const double hoog = gevaren && signf(schijn_hoek) != 0.0 ? signf(schijn_hoek) : 1.0;
	const double doel = hoog * 0.6 * clampf(maxf(0.0, -phi * hoog) / 0.21, 0.0, 1.0);
	bemanning += clampf(doel - bemanning, -0.6 * dt, 0.6 * dt);
	rest += clampf(dt, 0.0, 0.05);
	bool duwde = false;
	while (rest >= rekenstap) {
		rest -= rekenstap;
		een_stap(in.roer, minf(GIEK_MAX, 0.08 + in.schoot * 1.4), 0.1 + in.fokkenschoot * 1.1, in.zwaard, wind, wal, buren, rekenstap);
		duwde = true;
	}
	if (duwde) duw_f = Vector2(), duw_n = 0.0;
	const Vector2 nu = plek();
	const double vx = std::cos(yaw()) * 2.2, vz = -std::sin(yaw()) * 2.2, voor = env.water_height(nu.x + vx, nu.y + vz, t), achter = env.water_height(nu.x - vx, nu.y - vz, t);
	hoogte = 0.5 * (voor + achter) + 0.04;
	duik = std::atan2(voor - achter, 4.4);
}

}  // namespace boten
