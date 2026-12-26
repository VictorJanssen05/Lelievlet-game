// Gemaakt uit scripts/physics/hull_volume.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "hull_volume.h"

namespace zeil {

bool HullVolume::build(ModelData& model) {
	PackedVector3Array v;
	PackedInt32Array idx;
	if (!model.lees_onderdeel("hull", v, idx)) {
		return false;
	}
	Variant rs = model.meta.get("raster", Variant::lijst({X0, X1, Y0, Y1}));
	x0 = getal(rs[0]);
	x1 = getal(rs[1]);
	y0 = getal(rs[2]);
	y1 = getal(rs[3]);
	dxg = (x1 - x0) / getal(NX - 1);
	dyg = (y1 - y0) / getal(NY - 1);
	width.resize(NX * NY);
	width.fill(0.0);
	// rasterise every triangle onto the (x, y) grid: |z| on the triangle at each grid point it covers
	int64_t ntri = idx.size() / 3;
	if (true) {
		for (int64_t t = 0; t < ntri; t++) {
			Vector3 a = v[idx[3 * t]];
			Vector3 b = v[idx[3 * t + 1]];
			Vector3 c = v[idx[3 * t + 2]];
			double det = (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y);
			if (absf(det) < 1e-12) {
				continue;  // seen edge-on from the side: its edges belong to the neighbours
			}
			int64_t i0 = maxi(0, geheel(std::ceil((minf(a.x, minf(b.x, c.x)) - x0) / dxg)));
			int64_t i1 = mini(NX - 1, geheel(std::floor((maxf(a.x, maxf(b.x, c.x)) - x0) / dxg)));
			int64_t j0 = maxi(0, geheel(std::ceil((minf(a.y, minf(b.y, c.y)) - y0) / dyg)));
			int64_t j1 = mini(NY - 1, geheel(std::floor((maxf(a.y, maxf(b.y, c.y)) - y0) / dyg)));
			for (int64_t ix = i0; ix < i1 + 1; ix++) {
				double px = x0 + getal(ix) * dxg;
				for (int64_t iy = j0; iy < j1 + 1; iy++) {
					double py = y0 + getal(iy) * dyg;
					double l1 = ((b.y - c.y) * (px - c.x) + (c.x - b.x) * (py - c.y)) / det;
					double l2 = ((c.y - a.y) * (px - c.x) + (a.x - c.x) * (py - c.y)) / det;
					double l3 = 1.0 - l1 - l2;
					if (l1 < -1e-6 || l2 < -1e-6 || l3 < -1e-6) {
						continue;
					}
					int64_t k = iy * NX + ix;
					width[k] = maxf(width[k], absf(l1 * a.z + l2 * b.z + l3 * c.z));
				}
			}
		}
	}
	_build_samples(model);
	built = true;
	return true;
}

// Half-width of the hull skin at boat-local (x, y), bilinear (the GPU texture lookup does the same).
double HullVolume::half_width(double x, double y) {
	double fx = clampf((x - x0) / dxg, 0.0, getal(NX - 1));
	double fy = (y - y0) / dyg;
	if (fy < 0.0 || fy > getal(NY - 1)) {
		return 0.0;
	}
	int64_t ix = mini(geheel(fx), NX - 2);
	int64_t iy = mini(geheel(fy), NY - 2);
	double ux = fx - getal(ix);
	double uy = fy - getal(iy);
	double a = lerpf(width[iy * NX + ix], width[iy * NX + ix + 1], ux);
	double b = lerpf(width[(iy + 1) * NX + ix], width[(iy + 1) * NX + ix + 1], ux);
	return lerpf(a, b, uy);
}

// True when the boat-local point lies inside the hull (inside the skin, below the sheer).
bool HullVolume::is_inside(const Vector3& p, ModelData& model) {
	if (p.y > model.st_at(p.x, 2)) {
		return false;
	}
	return absf(p.z) < half_width(p.x, p.y) - SKIN;
}

void HullVolume::_build_samples(ModelData& model) {
	samples = PackedVector3Array();
	double g1 = 0.8191725134;
	double g2 = 0.6710436067;
	double g3 = 0.5497004779;  // R3 low-discrepancy sequence
	int64_t k = 0;
	double x = x0;
	while (x < x1) {
		double ys = model.st_at(x + VDX * 0.5, 2);
		double y = y0;
		while (y < ys) {
			double z = -1.0;
			while (z < 1.0) {
				k += 1;
				Vector3 p = Vector3(x + VDX * fposmod(0.5 + g1 * k, 1.0), y + VDY * fposmod(0.5 + g2 * k, 1.0), z + VDZ * fposmod(0.5 + g3 * k, 1.0));
				if (is_inside(p, model)) {
					samples.append(p);
				}
				z += VDZ;
			}
			y += VDY;
		}
		x += VDX;
	}
	interior_volume = getal(samples.size()) * sample_vol;
	_h.resize(samples.size());
}

// Place `kg` of water in the hull with the given attitude (`up_local` = world-up seen in boat-local axes).
// The water takes the lowest samples by world height: level, centre of gravity and free-surface inertia.
void HullVolume::solve_free_surface(const Vector3& up_local, double kg) {
	int64_t n = geheel(std::round(kg / RHO / sample_vol));
	if (n <= 0 || samples.is_empty()) {
		level_local_h = -GD_INF;
		water_mass = 0.0;
		water_cg = Vector3::ZERO;
		i_free_surface = 0.0;
		free_surface_area = 0.0;
		return;
	}
	n = mini(n, samples.size());
	Vector3 up = up_local.normalized();
	for (int64_t i = 0; i < samples.size(); i++) {
		_h[i] = up.dot(samples[i]);
	}
	PackedFloat32Array hs = _h.duplicate();
	hs.sort();
	double lev = 0.5 * (hs[n - 1] + hs[mini(n, hs.size() - 1)]);
	level_local_h = lev;
	// horizontal axis across the heel: world-horizontal direction in the boat's transverse plane
	Vector3 across = Vector3(0.0, 0.0, 1.0) - up * up.z;
	across = across.length() > 1e-6 ? across.normalized() : Vector3(0.0, 0.0, 1.0);
	Vector3 s = Vector3::ZERO;
	int64_t cnt = 0;
	double layer = VDY * 1.0;  // samples within one cell height below the surface form the free surface
	int64_t fs_n = 0;
	double fs_s = 0.0;
	double fs_s2 = 0.0;
	for (int64_t i = 0; i < samples.size(); i++) {
		if (_h[i] <= lev) {
			s += samples[i];
			cnt += 1;
			if (_h[i] > lev - layer) {
				double c = across.dot(samples[i]);
				fs_n += 1;
				fs_s += c;
				fs_s2 += c * c;
			}
		}
	}
	water_cg = s / getal(maxi(cnt, 1));
	water_mass = getal(cnt) * sample_vol * RHO;
	// each surface-layer sample stands for sample_vol / layer of free-surface area
	double a_per = sample_vol / layer;
	free_surface_area = getal(fs_n) * a_per;
	if (fs_n > 0) {
		double mean = fs_s / getal(fs_n);
		i_free_surface = (fs_s2 / getal(fs_n) - mean * mean) * free_surface_area;
	} else {
		i_free_surface = 0.0;
	}
}

}  // namespace zeil
