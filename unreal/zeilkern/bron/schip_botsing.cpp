// Gemaakt uit scripts/physics/schip_botsing.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "schip_botsing.h"

namespace zeil {

// Botsen van een motorschip (Avontuur, Thor) met kade, steigers, boten en de wal: veer + demping + wrijving op
// punten langs de romp. Alles in bootassen: x = vooruit, y = stuurboord.

// Punten langs de rand van een romp met lengte `len`, breedte `br` en afgeronde kop en kont over `rond` meter.
Variant SchipBotsing::omtrek(double len_, double br, double rond_voor, double rond_achter, double x_mid) {
	Variant out = Variant::lijst({});
	for (int64_t k = 0; k < 13; k++) {
		double x = lerpf(-len_ * 0.5, len_ * 0.5, k / 12.0);
		double ro = x > 0.0 ? rond_voor : rond_achter;
		double f = 1.0;
		if (ro > 0.0 && absf(x) > len_ * 0.5 - ro) {
			f = std::sqrt(maxf(1.0 - std::pow((absf(x) - (len_ * 0.5 - ro)) / ro, 2.0), 0.0));
		}
		out.append(Vector2(x + x_mid, br * 0.5 * f));
		out.append(Vector2(x + x_mid, -br * 0.5 * f));
	}
	return out;
}

// -> {x, y, n: kracht en moment, raak: bool, klap: m/s}. `v` = (u, v, r); r positief = naar stuurboord draaien.
Variant SchipBotsing::krachten(const Vector3& pos, const Vector3& f3, const Vector3& s3, const Vector3& v, Variant pts, Variant obstakels, LakeData* lake, double stijf, double demp) {
	double fx = 0.0;
	double fy = 0.0;
	double fn = 0.0;
	double klap = 0.0;
	bool raak = false;
	for (Variant pt : pts) {
		Vector2 p = pt;
		Vector2 wp = Vector2(pos.x, pos.z) + Vector2(f3.x, f3.z) * p.x + Vector2(s3.x, s3.z) * p.y;
		Vector2 push = Vector2::ZERO;
		double depth = 0.0;
		Vector2 ander = Vector2::ZERO;  // snelheid van waar je tegenaan komt
		for (Variant ob : obstakels) {
			Vector2 a = ob["a"];
			Vector2 ab = (Vector2(ob["b"])) - a;
			double tt = clampf((wp - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0);
			Vector2 dv = wp - (a + ab * tt);
			double dd = dv.length();
			double rr = getal(ob["r"]);
			if (dd < rr && dd > 1e-5 && rr - dd > depth) {
				depth = rr - dd;
				push = dv / dd;
				ander = Vector2(ob.get("v", Vector2::ZERO));
			}
		}
		if (lake != nullptr) {
			double sdf = lake->land_sdf(wp.x, wp.y);
			if (sdf > -0.6 && sdf + 0.6 > depth) {
				depth = sdf + 0.6;
				Vector2 gr = lake->land_grad(wp.x, wp.y);
				ander = Vector2::ZERO;
				push = gr.length() > 1e-5 ? -gr.normalized() : Vector2::ZERO;
			}
		}
		if (depth <= 0.0 || push == Vector2::ZERO) {
			continue;
		}
		raak = true;
		// snelheid van dit punt (bootassen) langs de normaal
		double pvx = v.x - v.z * p.y - (ander.x * f3.x + ander.y * f3.z);
		double pvy = v.y + v.z * p.x - (ander.x * s3.x + ander.y * s3.z);
		Vector2 nb = Vector2(push.x * f3.x + push.y * f3.z, push.x * s3.x + push.y * s3.z);
		double vn = pvx * nb.x + pvy * nb.y;
		klap = maxf(klap, -vn);
		double fm = maxf(0.0, stijf * depth - demp * vn);
		// wrijving langs de wand (stootkussens, wrijfhout)
		Vector2 vt = Vector2(pvx, pvy) - nb * vn;
		Vector2 f = nb * fm - vt * minf(0.3 * fm, demp / 3.0 * vt.length()) / maxf(vt.length(), 1e-4);
		fx += f.x;
		fy += f.y;
		fn += p.x * f.y - p.y * f.x;
	}
	return Variant::boek({{"x", fx}, {"y", fy}, {"n", fn}, {"raak", raak}, {"klap", klap}});
}

}  // namespace zeil
