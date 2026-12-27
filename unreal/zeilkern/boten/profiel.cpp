// Liftkracht, weerstand en drukpunt per invalshoek, en daarmee de kracht op een profiel.
#include "profiel.h"

namespace boten {

// graden -> waarde, voor alle hoeken tot 180 (ook achteruit varen en een bakke fok)
static const double GROOT_CL[14][2] = {{0, 0}, {5, 0.35}, {10, 0.95}, {14, 1.22}, {18, 1.28}, {24, 1.04}, {30, 0.86}, {45, 0.85}, {60, 0.62}, {90, 0}, {120, -0.55}, {135, -0.7}, {160, -0.35}, {180, 0}};
static const double GROOT_CD[14][2] = {{0, 0.06}, {5, 0.05}, {10, 0.08}, {14, 0.12}, {18, 0.21}, {24, 0.39}, {30, 0.56}, {45, 0.88}, {60, 1.08}, {90, 1.25}, {120, 1.05}, {135, 0.9}, {160, 0.38}, {180, 0.08}};
static const double FOK_CL[14][2] = {{0, 0}, {5, 0.45}, {10, 1.1}, {14, 1.32}, {18, 1.4}, {24, 1.15}, {30, 0.92}, {45, 0.8}, {60, 0.58}, {90, 0}, {120, -0.5}, {135, -0.65}, {160, -0.3}, {180, 0}};
static const double FOK_CD[14][2] = {{0, 0.05}, {5, 0.05}, {10, 0.07}, {14, 0.11}, {18, 0.18}, {24, 0.35}, {30, 0.52}, {45, 0.85}, {60, 1.02}, {90, 1.2}, {120, 0.98}, {135, 0.85}, {160, 0.35}, {180, 0.07}};
static const double ZEIL_DRUKPUNT[14][2] = {{0, 0.25}, {5, 0.27}, {10, 0.29}, {14, 0.31}, {18, 0.33}, {24, 0.39}, {30, 0.43}, {45, 0.47}, {60, 0.49}, {90, 0.5}, {120, 0.51}, {135, 0.53}, {160, 0.65}, {180, 0.75}};
static const double ZWAARD_CL[17][2] = {{0, 0}, {4, 0.24}, {8, 0.48}, {12, 0.72}, {15, 0.82}, {18, 0.74}, {25, 0.58}, {35, 0.5}, {45, 0.46}, {60, 0.35}, {90, 0}, {120, -0.35}, {135, -0.46}, {155, -0.58}, {165, -0.82}, {172, -0.48}, {180, 0}};
static const double ZWAARD_CD[17][2] = {{0, 0.02}, {4, 0.03}, {8, 0.06}, {12, 0.11}, {15, 0.17}, {18, 0.26}, {25, 0.48}, {35, 0.76}, {45, 0.96}, {60, 1.14}, {90, 1.25}, {120, 1.14}, {135, 0.96}, {155, 0.48}, {165, 0.17}, {172, 0.06}, {180, 0.03}};
static const double ROER_CL[17][2] = {{0, 0}, {4, 0.3}, {8, 0.58}, {12, 0.8}, {15, 0.9}, {18, 0.92}, {25, 0.72}, {35, 0.6}, {45, 0.52}, {60, 0.4}, {90, 0}, {120, -0.4}, {135, -0.52}, {155, -0.72}, {165, -0.9}, {172, -0.58}, {180, 0}};
static const double ROER_CD[17][2] = {{0, 0.02}, {4, 0.03}, {8, 0.05}, {12, 0.09}, {15, 0.14}, {18, 0.2}, {25, 0.42}, {35, 0.72}, {45, 0.94}, {60, 1.12}, {90, 1.25}, {120, 1.12}, {135, 0.94}, {155, 0.42}, {165, 0.14}, {172, 0.05}, {180, 0.03}};
static const double ROMP_CL[5][2] = {{0, 0}, {18, 0.3}, {90, 0}, {162, -0.3}, {180, 0}};

Kracht kracht_op(const Profiel& p, const Vaart& st, const Vector3& stroom, const Vector3* eigen) {
	const double cx = -std::cos(p.stand), cy = std::sin(p.stand);
	Vector3 r_b(p.draaipunt.x + p.drukpunt * cx, p.draaipunt.y + p.drukpunt * cy, p.draaipunt.z);
	Kracht uit;
	uit.plek = rechtop(r_b, st.phi);
	const Vector3 punt = eigen ? *eigen : Vector3(st.u - st.r * uit.plek.y, st.v + st.r * uit.plek.x - st.p * uit.plek.z, st.p * uit.plek.y);
	uit.stroom = mee_hellen(stroom - punt, st.phi);
	const double wx = (uit.stroom.x * std::cos(p.draai) - uit.stroom.y * std::sin(p.draai)) * p.sterker, wy = (uit.stroom.x * std::sin(p.draai) + uit.stroom.y * std::cos(p.draai)) * p.sterker;
	const double w2 = wx * wx + wy * wy;
	if (w2 < 1e-8 || p.vlak <= 0.0) return uit;
	const double w = std::sqrt(w2), hx = wx / w, hy = wy / w;
	uit.aanval = std::atan2(cx * hy - cy * hx, cx * hx + cy * hy);
	const double a = absf(uit.aanval), g = a * (180.0 / GD_PI);
	double cl = 0.0, cd = 0.0, arm = p.drukpunt;
	switch (p.soort) {
		case GROOTZEIL:
			cl = uit_tabel(GROOT_CL, g);
			cd = uit_tabel(GROOT_CD, g);
			break;
		case FOK:
			cl = uit_tabel(FOK_CL, g);
			cd = uit_tabel(FOK_CD, g);
			break;
		case ZWAARD:
			cl = uit_tabel(ZWAARD_CL, g);
			cd = uit_tabel(ZWAARD_CD, g) + cl * cl / (GD_PI * 0.65 * p.slank);
			break;
		case ROER:
			cl = uit_tabel(ROER_CL, g);
			cd = uit_tabel(ROER_CD, g) + cl * cl / (GD_PI * 0.65 * p.slank);
			break;
		case ROMP:
			cl = uit_tabel(ROMP_CL, g);
			cd = 1.15 * std::pow(std::sin(a), 2);
			break;
	}
	uit.cl = cl = (uit.aanval >= 0.0 ? 1.0 : -1.0) * cl;
	cd = maxf(0.0, cd);
	if ((p.soort == GROOTZEIL || p.soort == FOK) && p.koorde > 0.0) {      // het drukpunt schuift met de invalshoek over het zeil
		arm = uit_tabel(ZEIL_DRUKPUNT, g) * p.koorde;
		r_b = Vector3(p.draaipunt.x + arm * cx, p.draaipunt.y + arm * cy, p.draaipunt.z);
		uit.plek = rechtop(r_b, st.phi);
	}
	const double q = 0.5 * p.dichtheid * w2 * p.vlak, fx = q * (cd * hx - cl * hy), fy = q * (cd * hy + cl * hx);
	uit.f = rechtop(Vector3(fx, fy, 0.0), st.phi);
	uit.k = uit.plek.y * uit.f.z - uit.plek.z * uit.f.y;
	uit.n = uit.plek.x * uit.f.y - uit.plek.y * uit.f.x;
	uit.druk = 0.5 * p.dichtheid * w2;
	uit.moment = arm * (fx * std::sin(p.stand) + fy * std::cos(p.stand));
	return uit;
}

}  // namespace boten
