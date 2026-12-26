// Gemaakt uit scripts/physics/hull_volume.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "model_data.h"

namespace zeil {

class HullVolume {
public:
	// The open hull's inside, measured from the real 3D hull mesh (data/lelievlet.json, part "hull").
	// Pure physics: no nodes, no rendering. Boat local: +X = bow, +Y = up, +Z = starboard.
	//
	// - width: half-width of the hull skin per boat-local (x, y), from rasterising every hull triangle
	//   onto a 0.05 x 0.02 m grid. Used by the lake shader (no lake inside the boat) and the bilge sheet.
	// - samples: points that fill the inside (one per 0.10 x 0.05 x 0.04 m cell, at a low-discrepancy offset
	//   inside its cell, so the level-vs-volume curve is smooth). Shipped water fills the lowest samples
	//   by world height: that gives the free surface (level, world-horizontal) and the water's centre of
	//   gravity exactly, for any heel and trim (Archimedes / hydrostatics of a free liquid surface).

	static constexpr double X0 = -2.90;
	static constexpr double X1 = 2.90;
	static constexpr double Y0 = -0.36;
	static constexpr double Y1 = 0.72;
	static constexpr int64_t NX = 117;  // 0.05 m per column
	static constexpr int64_t NY = 55;  // 0.02 m per row
	static constexpr double DXG = (X1 - X0) / getal(NX - 1);
	static constexpr double DYG = (Y1 - Y0) / getal(NY - 1);
	// Raster van deze romp: standaard dat van de lelievlet, een ander model geeft zijn eigen maten (meta "raster").
	double x0 = X0;
	double x1 = X1;
	double y0 = Y0;
	double y1 = Y1;
	double dxg = DXG;
	double dyg = DYG;
	static constexpr double SKIN = 0.006;  // m, plate thickness: the water ends on the inner skin
	static constexpr double RHO = 1000.0;  // kg/m3, fresh water (Kralingse Plas)
	static constexpr double VDX = 0.10;
	static constexpr double VDZ = 0.05;
	static constexpr double VDY = 0.04;
	PackedFloat32Array width;  // NX * NY, half-width of the outer skin (m), 0 = no hull
	PackedVector3Array samples;
	double sample_vol = VDX * VDZ * VDY;
	double interior_volume = 0.0;
	bool built = false;
	// result of the last solve_free_surface()
	double level_local_h = -GD_INF;  // free-surface height above the boat origin, along world-up (m)
	Vector3 water_cg = Vector3::ZERO;  // boat local (m)
	double water_mass = 0.0;  // kg actually placed (rounded to whole samples)
	double i_free_surface = 0.0;  // m^4, 2nd moment of the free-surface area about its own centre, across the heel direction
	double free_surface_area = 0.0;  // m^2
	PackedFloat32Array _h;
	bool build(ModelData& model);
	// Half-width of the hull skin at boat-local (x, y), bilinear (the GPU texture lookup does the same).
	double half_width(double x, double y);
	// True when the boat-local point lies inside the hull (inside the skin, below the sheer).
	bool is_inside(const Vector3& p, ModelData& model);
	void _build_samples(ModelData& model);
	// Place `kg` of water in the hull with the given attitude (`up_local` = world-up seen in boat-local axes).
	// The water takes the lowest samples by world height: level, centre of gravity and free-surface inertia.
	void solve_free_surface(const Vector3& up_local, double kg);
};

}  // namespace zeil
