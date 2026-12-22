class_name HullVolume
extends RefCounted
## The open hull's inside, measured from the real 3D hull mesh (data/lelievlet.json, part "hull").
## Pure physics: no nodes, no rendering. Boat local: +X = bow, +Y = up, +Z = starboard.
##
## - width: half-width of the hull skin per boat-local (x, y), from rasterising every hull triangle
##   onto a 0.05 x 0.02 m grid. Used by the lake shader (no lake inside the boat) and the bilge sheet.
## - samples: points that fill the inside (one per 0.10 x 0.05 x 0.04 m cell, at a low-discrepancy offset
##   inside its cell, so the level-vs-volume curve is smooth). Shipped water fills the lowest samples
##   by world height: that gives the free surface (level, world-horizontal) and the water's centre of
##   gravity exactly, for any heel and trim (Archimedes / hydrostatics of a free liquid surface).

const X0 := -2.90
const X1 := 2.90
const Y0 := -0.36
const Y1 := 0.72
const NX := 117      # 0.05 m per column
const NY := 55       # 0.02 m per row
const DXG := (X1 - X0) / float(NX - 1)
const DYG := (Y1 - Y0) / float(NY - 1)
## Raster van deze romp: standaard dat van de lelievlet, een ander model geeft zijn eigen maten (meta "raster").
var x0 := X0
var x1 := X1
var y0 := Y0
var y1 := Y1
var dxg := DXG
var dyg := DYG
const SKIN := 0.006  # m, plate thickness: the water ends on the inner skin
const RHO := 1000.0  # kg/m3, fresh water (Kralingse Plas)

const VDX := 0.10
const VDZ := 0.05
const VDY := 0.04

var width: PackedFloat32Array = PackedFloat32Array()  # NX * NY, half-width of the outer skin (m), 0 = no hull
var samples: PackedVector3Array = PackedVector3Array()
var sample_vol: float = VDX * VDZ * VDY
var interior_volume: float = 0.0
var built: bool = false

# result of the last solve_free_surface()
var level_local_h: float = -INF          # free-surface height above the boat origin, along world-up (m)
var water_cg: Vector3 = Vector3.ZERO     # boat local (m)
var water_mass: float = 0.0              # kg actually placed (rounded to whole samples)
var i_free_surface: float = 0.0          # m^4, 2nd moment of the free-surface area about its own centre, across the heel direction
var free_surface_area: float = 0.0       # m^2

var _h: PackedFloat32Array = PackedFloat32Array()


func build(model: ModelData) -> bool:
	var mesh := model.get_part_mesh("hull", Vector3.ZERO)
	if mesh == null:
		return false
	var rs: Array = model.meta.get("raster", [X0, X1, Y0, Y1])
	x0 = float(rs[0]); x1 = float(rs[1]); y0 = float(rs[2]); y1 = float(rs[3])
	dxg = (x1 - x0) / float(NX - 1)
	dyg = (y1 - y0) / float(NY - 1)
	width.resize(NX * NY)
	width.fill(0.0)
	# rasterise every triangle onto the (x, y) grid: |z| on the triangle at each grid point it covers
	for si in range(mesh.get_surface_count()):
		var arr := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var indexed := not idx.is_empty()
		var ntri := (idx.size() if indexed else v.size()) / 3
		for t in range(ntri):
			var a: Vector3 = v[idx[3 * t]] if indexed else v[3 * t]
			var b: Vector3 = v[idx[3 * t + 1]] if indexed else v[3 * t + 1]
			var c: Vector3 = v[idx[3 * t + 2]] if indexed else v[3 * t + 2]
			var det := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
			if absf(det) < 1e-12:
				continue  # seen edge-on from the side: its edges belong to the neighbours
			var i0 := maxi(0, int(ceilf((minf(a.x, minf(b.x, c.x)) - x0) / dxg)))
			var i1 := mini(NX - 1, int(floorf((maxf(a.x, maxf(b.x, c.x)) - x0) / dxg)))
			var j0 := maxi(0, int(ceilf((minf(a.y, minf(b.y, c.y)) - y0) / dyg)))
			var j1 := mini(NY - 1, int(floorf((maxf(a.y, maxf(b.y, c.y)) - y0) / dyg)))
			for ix in range(i0, i1 + 1):
				var px := x0 + float(ix) * dxg
				for iy in range(j0, j1 + 1):
					var py := y0 + float(iy) * dyg
					var l1 := ((b.y - c.y) * (px - c.x) + (c.x - b.x) * (py - c.y)) / det
					var l2 := ((c.y - a.y) * (px - c.x) + (a.x - c.x) * (py - c.y)) / det
					var l3 := 1.0 - l1 - l2
					if l1 < -1e-6 or l2 < -1e-6 or l3 < -1e-6:
						continue
					var k := iy * NX + ix
					width[k] = maxf(width[k], absf(l1 * a.z + l2 * b.z + l3 * c.z))
	_build_samples(model)
	built = true
	return true


## Half-width of the hull skin at boat-local (x, y), bilinear (the GPU texture lookup does the same).
func half_width(x: float, y: float) -> float:
	var fx := clampf((x - x0) / dxg, 0.0, float(NX - 1))
	var fy := (y - y0) / dyg
	if fy < 0.0 or fy > float(NY - 1):
		return 0.0
	var ix := mini(int(fx), NX - 2)
	var iy := mini(int(fy), NY - 2)
	var ux := fx - float(ix)
	var uy := fy - float(iy)
	var a := lerpf(width[iy * NX + ix], width[iy * NX + ix + 1], ux)
	var b := lerpf(width[(iy + 1) * NX + ix], width[(iy + 1) * NX + ix + 1], ux)
	return lerpf(a, b, uy)


## True when the boat-local point lies inside the hull (inside the skin, below the sheer).
func is_inside(p: Vector3, model: ModelData) -> bool:
	if p.y > model.st_at(p.x, 2):
		return false
	return absf(p.z) < half_width(p.x, p.y) - SKIN


func _build_samples(model: ModelData) -> void:
	samples = PackedVector3Array()
	var g1 := 0.8191725134; var g2 := 0.6710436067; var g3 := 0.5497004779  # R3 low-discrepancy sequence
	var k := 0
	var x := x0
	while x < x1:
		var ys := model.st_at(x + VDX * 0.5, 2)
		var y := y0
		while y < ys:
			var z := -1.0
			while z < 1.0:
				k += 1
				var p := Vector3(x + VDX * fposmod(0.5 + g1 * k, 1.0), y + VDY * fposmod(0.5 + g2 * k, 1.0), z + VDZ * fposmod(0.5 + g3 * k, 1.0))
				if is_inside(p, model):
					samples.append(p)
				z += VDZ
			y += VDY
		x += VDX
	interior_volume = float(samples.size()) * sample_vol
	_h.resize(samples.size())


## Place `kg` of water in the hull with the given attitude (`up_local` = world-up seen in boat-local axes).
## The water takes the lowest samples by world height: level, centre of gravity and free-surface inertia.
func solve_free_surface(up_local: Vector3, kg: float) -> void:
	var n := int(roundf(kg / RHO / sample_vol))
	if n <= 0 or samples.is_empty():
		level_local_h = -INF
		water_mass = 0.0
		water_cg = Vector3.ZERO
		i_free_surface = 0.0
		free_surface_area = 0.0
		return
	n = mini(n, samples.size())
	var up := up_local.normalized()
	for i in range(samples.size()):
		_h[i] = up.dot(samples[i])
	var hs := _h.duplicate()
	hs.sort()
	var lev := 0.5 * (hs[n - 1] + hs[mini(n, hs.size() - 1)])
	level_local_h = lev
	# horizontal axis across the heel: world-horizontal direction in the boat's transverse plane
	var across := Vector3(0.0, 0.0, 1.0) - up * up.z
	across = across.normalized() if across.length() > 1e-6 else Vector3(0.0, 0.0, 1.0)
	var s := Vector3.ZERO
	var cnt := 0
	var layer := VDY * 1.0    # samples within one cell height below the surface form the free surface
	var fs_n := 0; var fs_s := 0.0; var fs_s2 := 0.0
	for i in range(samples.size()):
		if _h[i] <= lev:
			s += samples[i]
			cnt += 1
			if _h[i] > lev - layer:
				var c := across.dot(samples[i])
				fs_n += 1; fs_s += c; fs_s2 += c * c
	water_cg = s / float(maxi(cnt, 1))
	water_mass = float(cnt) * sample_vol * RHO
	# each surface-layer sample stands for sample_vol / layer of free-surface area
	var a_per := sample_vol / layer
	free_surface_area = float(fs_n) * a_per
	if fs_n > 0:
		var mean := fs_s / float(fs_n)
		i_free_surface = (fs_s2 / float(fs_n) - mean * mean) * free_surface_area
	else:
		i_free_surface = 0.0
