// Het zeildoek voor het beeld: een vloeiend net door de punten van de berekening, en een bakke fok die om de mast heen ligt.
// De krachten merken hier niets van: die komen uit zeilkern/bron/sail_cloth.cpp.
#include "doekrand.h"
#include "opdoek.h"
#include "vlet_binnen.h"

namespace vletspel {

namespace {

constexpr double MAST = 0.08, OPZIJ = 0.17, ACHTER = 0.25;      // m: zo ver blijft het doek voor het hart van de mast (die is 0,045 dik), en waar dat opzij afloopt
constexpr int GLAD = 3;             // zo vaak wordt de deuk van de mast over het doek eromheen uitgesmeerd

/// Hoe zwaar elk punt van de berekening meetelt in elk punt van het beeld. De lijn erdoorheen is een kubische spline, dus zonder knik;
/// recht: rechte stukken ertussen, zoals Godot tekent.
std::vector<double> gewichten(int64_t van, int naar, bool recht) {
	const size_t n = static_cast<size_t>(van) + 1;
	std::vector<double> uit((static_cast<size_t>(naar) + 1) * n, 0.0);
	for (size_t k = 0; k < n; k++) {      // de spline door een punt op 1 en de rest op 0
		std::vector<double> bocht(n, 0.0), c(n, 0.0), d(n, 0.0);
		const auto y = [&](size_t i) { return i == k ? 1.0 : 0.0; };
		if (!recht) {
			for (size_t i = 1; i + 1 < n; i++) {
				const double deel = 4.0 - c[i - 1];
				c[i] = 1.0 / deel;
				d[i] = (6.0 * (y(i + 1) - 2.0 * y(i) + y(i - 1)) - d[i - 1]) / deel;
			}
			for (size_t i = n - 1; i-- > 1;) bocht[i] = d[i] - c[i] * bocht[i + 1];
		}
		for (size_t j = 0; j <= static_cast<size_t>(naar); j++) {
			const double f = static_cast<double>(j) / naar * static_cast<double>(van);
			const size_t i = std::min(static_cast<size_t>(f), n - 2);
			const double t = f - static_cast<double>(i), s = 1.0 - t;
			uit[j * n + k] = s * y(i) + t * y(i + 1) + ((s * s * s - s) * bocht[i] + (t * t * t - t) * bocht[i + 1]) / 6.0;
		}
	}
	return uit;
}

/// Waar een punt van de fok hoort als de mast in de weg staat: ervoor langs. Verder opzij mag het doek steeds verder naar achteren, dus een
/// achterlijk dat van de ene naar de andere kant gaat, ligt met een ruime bocht om de mast heen in plaats van erdoor.
Vector3 om_de_mast(const Vector3& p, double mx) {
	const double opzij = p.z / OPZIJ, voor = mx - ACHTER + (ACHTER + MAST) * std::exp(-opzij * opzij * opzij * opzij);
	return Vector3(maxf(p.x, voor), p.y, p.z);
}

}  // namespace

/// Van het net uit vlet.json (dat van Godot) naar een fijner net: een zeillat of een naad is dan niet meer als hoek te zien.
void Tuig::verfijn(int fijn_u, int fijn_v) {
	for (ZeilVorm& w : vorm) {
		for (std::vector<float>* uv : {&w.uv_bb, &w.uv_sb}) {
			const std::vector<float> oud = *uv;
			uv->clear();
			for (int j = 0; j <= fijn_v; j++) {
				const double fv = static_cast<double>(j) / fijn_v * nv;
				const int j0 = std::min(static_cast<int>(fv), nv - 1);
				for (int i = 0; i <= fijn_u; i++) {
					const double fu = static_cast<double>(i) / fijn_u * nu;
					const int i0 = std::min(static_cast<int>(fu), nu - 1);
					for (int k = 0; k < 2; k++) {
						const auto w0 = [&](int a, int b) { return static_cast<double>(oud[static_cast<size_t>((b * (nu + 1) + a) * 2 + k)]); };
						uv->push_back(static_cast<float>(lerpf(lerpf(w0(i0, j0), w0(i0 + 1, j0), fu - i0), lerpf(w0(i0, j0 + 1), w0(i0 + 1, j0 + 1), fu - i0), fv - j0)));
					}
				}
			}
		}
	}
	nu = fijn_u;
	nv = fijn_v;
	leg_driehoeken();
}

void Tuig::leg_driehoeken() {
	for (ZeilVorm& w : vorm) {
		w.driehoeken_bb.clear();
		w.driehoeken_sb.clear();
		for (int j = 0; j < nv; j++) {
			for (int i = 0; i < nu; i++) {
				const int a = j * (nu + 1) + i, o = a + nu + 1;
				for (const int k : {a, o, a + 1, a + 1, o, o + 1}) w.driehoeken_bb.push_back(k);
				for (const int k : {a, a + 1, o, a + 1, o + 1, o}) w.driehoeken_sb.push_back(k);
			}
		}
	}
}

/// Het doek van de berekening op het net van het beeld, met de randen precies langs giek en gaffel (BoatBuilder._update_fsi_sail_mesh).
void VletSpel::Binnen::maak_zeil(Zeil& uit, SailCloth& doek, double hijs, const Stand3* giek_st, const Stand3* gaffel_st, double elev) {
	const size_t cu = static_cast<size_t>(doek.nu), cv = static_cast<size_t>(doek.nv), rij = cu + 1;
	const PackedVector3Array& p = doek.pos;
	Doeknet& net = doeknet[giek_st ? 0 : 1];
	if (net.nu != nu || net.nv != nv || net.v.size() != (static_cast<size_t>(nv) + 1) * (cv + 1)) net = {nu, nv, gewichten(doek.nu, nu, zoals_godot), gewichten(doek.nv, nv, zoals_godot)};
	const auto langs = [&](size_t j, int i) {      // punt i van het beeld op rij j van de berekening
		Vector3 q;
		for (size_t k = 0; k <= cu; k++) q += p[static_cast<int64_t>(j * rij + k)] * net.u[static_cast<size_t>(i) * rij + k];
		return q;
	};
	const double h0 = giek_st ? doek.luff_off / std::cos(elev) - doek.head_dy * std::tan(elev) : 0.0;
	const double onderlijk = giek_st ? p[0].distance_to(p[doek.nu]) : 0.0;
	const double dicht = zoals_godot ? 0.0 : opdoek::dicht(hijs);
	const Vector3 pak = opdoek::pak_hart(p[0], plat, schouw);
	std::vector<Vector3> v(static_cast<size_t>((nu + 1) * (nv + 1))), kolom(cv + 1);
	for (int i = 0; i <= nu; i++) {
		const double uf = static_cast<double>(i) / nu;
		for (size_t j = 0; j <= cv; j++) kolom[j] = langs(j, i);
		const Vector3 &onder = kolom[0], &boven = kolom[cv];
		Vector3 voet, kop, laag, top;      // laag en top: voet en kop als het zeil opgedoekt is
		if (giek_st) {
			voet = *giek_st * Vector3(-doek.luff_off - uf * onderlijk, doek.foot_dy, 0.0);
			if (doek.losse_broek) voet += (onder - p[0].lerp(p[doek.nu], uf)) * clampf(hijs, 0.0, 1.0);
			kop = *gaffel_st * Vector3(-doek.head_dy + doek.kop_uitwijking(uf), h0 + uf * doek.gaff_len, 0.0);
			if (!zoals_godot) kop = *gaffel_st * Vector3(doekrand::onder_gaffel(schouw, h0 + uf * doek.gaff_len), h0 + uf * doek.gaff_len, 0.0);
			if (dicht > 0.0) {
				const double deel = uf * onderlijk / doek.gaff_len, y = h0 + minf(deel, 1.0) * doek.gaff_len;
				laag = *giek_st * Vector3(-doek.luff_off - uf * onderlijk, opdoek::op_giek(doek.losse_broek, doek.foot_dy), 0.0);
				top = opdoek::bovenkant(laag, *gaffel_st * Vector3(doekrand::onder_gaffel(schouw, y), y, 0.0), deel);
			}
		}
		for (int j = 0; j <= nv; j++) {
			const double vf = static_cast<double>(j) / nv;
			Vector3 q;
			for (size_t k = 0; k <= cv; k++) q += kolom[k] * net.v[static_cast<size_t>(j) * (cv + 1) + k];
			if (hijs < 0.999) q = onder.lerp(q, maxf(hijs, 0.03));      // gestreken: het doek zakt op het onderlijk
			if (giek_st) q += voet.lerp(kop, vf) - onder.lerp(boven, vf * (hijs < 0.999 ? maxf(hijs, 0.03) : 1.0));
			if (dicht > 0.0) q = q.lerp(giek_st ? opdoek::groot(laag, top, uf, vf) : opdoek::fok(pak, uf, vf), dicht);
			v[static_cast<size_t>(j * (nu + 1) + i)] = q;
		}
	}
	if (!giek_st && !zoals_godot) {
		langs_stag(v, schouw, 1.0 - dicht);
		langs_mast(v, vlet.mast_x_local);
	}
	zeil_af(uit, v, vorm[0]);      // hetzelfde net voor beide zeilen
}

/// Legt het voorlijk van de fok vlak achter de voorstag; het doek erachter schuift steeds minder mee. sterk: 0 als hij in het pakketje zit.
void VletSpel::Binnen::langs_stag(std::vector<Vector3>& v, bool is_schouw, double sterk) const {
	const size_t rij = static_cast<size_t>(nu) + 1;
	for (size_t j = 0; j + rij <= v.size(); j += rij) {
		const Vector3 weg(doekrand::voorlijk(is_schouw, v[j].y) - v[j].x, 0.0, -v[j].z);
		for (size_t i = 0; i < rij; i++) v[j + i] += weg * sterk * doekrand::mee(static_cast<double>(i) / nu);
	}
}

/// De leuvers: haakjes die de fok aan de voorstag houden. In het model loopt de stag langs y en zit het doek aan de kant van +x.
void VletSpel::Binnen::maak_leuvers(std::vector<Houding>& uit, const std::vector<Punt>& fok) const {
	const doekrand::Stag& stag = doekrand::STAG[schouw ? 1 : 0];
	const Vector3 y = Vector3(-stag.helling, 1.0, 0.0).normalized(), x(-y.y, y.x, 0.0);
	uit.clear();
	for (int i = 1; i <= stag.leuvers; i++) {      // op dezelfde plek in het voorlijk als de ogen in het plaatje van het zeil
		const double f = static_cast<double>(i) / (stag.leuvers + 1) * nv;
		const int j = static_cast<int>(f);
		const size_t k = static_cast<size_t>(j * (nu + 1));
		Vector3 oog = vec(fok[k]).lerp(vec(fok[k + static_cast<size_t>(nu) + 1]), f - j);
		oog.y = lerpf(oog.y, vlet.jib_cloth.pos[0].y + opdoek::leuver(i), opdoek::dicht(vlet.jib_hoist));      // gestreken liggen ze op elkaar
		oog.x = doekrand::voorlijk(schouw, oog.y);
		oog.z *= 1.0 - opdoek::dicht(vlet.jib_hoist);
		uit.push_back(houding({Basis(x, y, x.cross(y)), oog - x * doekrand::ACHTER_STAG}));
	}
}

/// Legt de fok om de mast als hij erdoorheen zou gaan. Het voorlijk zit aan het stag en blijft waar het is.
void VletSpel::Binnen::langs_mast(std::vector<Vector3>& v, double mx) const {
	const size_t rij = static_cast<size_t>(nu) + 1;
	std::vector<Vector3> weg(v.size());
	bool raakt = false;
	for (size_t k = 0; k < v.size(); k++) {
		weg[k] = om_de_mast(v[k], mx) - v[k];
		raakt |= weg[k].x > 0.0;
	}
	if (!raakt) return;
	for (int keer = 0; keer < GLAD; keer++) {      // het doek ernaast geeft mee
		const std::vector<Vector3> was = weg;
		for (size_t k = 0; k < v.size(); k++) {
			const size_t i = k % rij, j = k / rij, hoog = static_cast<size_t>(nv);
			if (i == 0) { weg[k] = Vector3(); continue; }
			const Vector3 rond = (was[k - 1] + was[i < rij - 1 ? k + 1 : k] + was[j > 0 ? k - rij : k] + was[j < hoog ? k + rij : k]) * 0.25;
			weg[k] = was[k] * 0.5 + rond * 0.5;
		}
	}
	for (size_t k = 0; k < v.size(); k++) if (k % rij != 0) v[k] = om_de_mast(v[k] + weg[k], mx);
}

/// Punten en normalen van een zeil naar buiten toe.
void VletSpel::Binnen::zeil_af(Zeil& uit, const std::vector<Vector3>& v, const ZeilVorm& vorm) {
	std::vector<Vector3> n(v.size());
	const std::vector<int32_t>& d = vorm.driehoeken_bb;
	for (size_t t = 0; t + 2 < d.size(); t += 3) {
		const size_t a = static_cast<size_t>(d[t]), b = static_cast<size_t>(d[t + 1]), c = static_cast<size_t>(d[t + 2]);
		const Vector3 k = (v[c] - v[a]).cross(v[b] - v[a]);
		n[a] += k;
		n[b] += k;
		n[c] += k;
	}
	uit.punten.resize(v.size());
	uit.normalen.resize(v.size());
	for (size_t i = 0; i < v.size(); i++) {
		uit.punten[i] = punt(v[i]);
		uit.normalen[i] = punt(n[i].length_squared() > 1e-10 ? n[i].normalized() : Vector3(0.0, 0.0, 1.0));
	}
}

}  // namespace vletspel
