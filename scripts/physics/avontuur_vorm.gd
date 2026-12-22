class_name AvontuurVorm
extends RefCounted
## Scant eenmalig het echte 3D-model van wachtschip Avontuur (res://assets/schepen/avontuur.glb)
## om alle rompvorm-, roer-, schroef-, botsings- en windvanggegevens direct uit de 3D-driehoeken te halen.
## Puur meetkunde/fysica, geen UI. Resultaat wordt statisch gecached zodat het spel maar één keer scant.

const MODEL_PAD := "res://assets/schepen/avontuur.glb"
const RHO := 1000.0

## Bovenbouw-onderdelen die verdwijnen/zakken wanneer de stuurhut wordt gestreken (toets U)
const HUT_BOVEN := {
	"Dak": true,
	"Voorraam0": true, "Voorraam1": true, "Voorraam2": true,
	"Achterraam0": true, "Achterraam1": true, "Achterraam2": true,
	"ZijwandBB": true, "ZijwandSB": true,
	"DeurBovenBB": true, "DeurBovenSB": true,
}

## Kleine 3D-tekst / interieurdelen die niets toevoegen aan de buitenomtrek voor windvang
const WIND_OVERSLAAN := {
	"Schroef": true,
	"Stuurwiel": true,
	"Handel": true,
	"Naam_AVONTUUR_BB": true, "Naam_AVONTUUR_SB": true,
	"ENI_02304822_BB": true, "ENI_02304822_SB": true,
	"Achter_Naam_0": true, "Achter_Naam_1": true,
}

static var _cache: Dictionary = {}


static func haal() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	_cache = _scan_model()
	return _cache


static func _scan_model() -> Dictionary:
	if not ResourceLoader.exists(MODEL_PAD):
		return _fallback()
	var sc: PackedScene = ResourceLoader.load(MODEL_PAD) as PackedScene
	if sc == null:
		return _fallback()
	var root := sc.instantiate() as Node3D
	if root == null:
		return _fallback()

	# 1. Verzamel alle MeshInstance3D-nodes met hun totale transformatie t.o.v. de scheepswortel
	var meshes: Array = []
	_verzamel_meshes(root, Transform3D.IDENTITY, meshes)

	# 2. Onderwaterromp scannen uit mesh "Romp" (y < 0): z_max(x, y) raster zonder dubbeltelling van binnenvlakken
	const UW_X0 := -12.6
	const UW_X1 := 12.2
	const UW_DX := 0.20
	const UW_Y0 := -1.80
	const UW_DY := 0.05
	var uw_nx := int(ceilf((UW_X1 - UW_X0) / UW_DX))
	var uw_ny := int(ceilf((0.0 - UW_Y0) / UW_DY))
	var zmax := PackedFloat32Array()
	zmax.resize(uw_nx * uw_ny)

	# Botsingsomtrek van de romp nabij de waterlijn / boeiing (y in [-0.2, 1.8])
	var hull_b := PackedFloat32Array()
	hull_b.resize(uw_nx)
	var x_bow_max := -1e9
	var x_stern_min := 1e9

	# Roer onderwater (y < 0)
	const R_X0 := -14.2
	const R_X1 := -12.3
	const R_DX := 0.05
	const R_Y0 := -1.20
	const R_DY := 0.05
	var r_nx := int(ceilf((R_X1 - R_X0) / R_DX))
	var r_ny := int(ceilf((0.0 - R_Y0) / R_DY))
	var r_grid := PackedByteArray()
	r_grid.resize(r_nx * r_ny)

	# Windvang boven water (y > 0): bit 1 = vast schip, bit 2 = strijkbare bovenkant stuurhut
	const W_X0 := -14.0
	const W_X1 := 12.8
	const W_DX := 0.35
	const W_Y1 := 4.20
	const W_DY := 0.10
	var w_nx := int(ceilf((W_X1 - W_X0) / W_DX))
	var w_ny := int(ceilf(W_Y1 / W_DY))
	var w_lat := PackedByteArray()
	w_lat.resize(w_nx * w_ny)

	const F_Z0 := -2.50
	const F_Z1 := 2.50
	const F_DZ := 0.10
	var f_nz := int(ceilf((F_Z1 - F_Z0) / F_DZ))
	var w_front := PackedByteArray()
	w_front.resize(f_nz * w_ny)

	var prop_pos := Vector3(-12.0, -0.51, 0.0)
	var prop_r := 0.375

	for entry: Dictionary in meshes:
		var naam: String = entry["naam"]
		var mi: MeshInstance3D = entry["node"]
		var xf: Transform3D = entry["xf"]
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue

		if naam == "Schroef":
			prop_pos = xf.origin
			var r_max := 0.0
			for s in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for vp in verts:
					var p := xf * vp
					var rad := Vector2(p.y - prop_pos.y, p.z - prop_pos.z).length()
					if rad > r_max:
						r_max = rad
			if r_max > 0.1:
				prop_r = r_max
			continue

		var is_romp := (naam == "Romp")
		var is_roer := (naam == "Roer")
		var do_wind := not WIND_OVERSLAAN.has(naam)
		var w_bit := 2 if HUT_BOVEN.has(naam) else 1

		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()

			# Transformeer vertices eenmalig per surface
			var wv := PackedVector3Array()
			wv.resize(verts.size())
			for vi in verts.size():
				var p := xf * verts[vi]
				wv[vi] = p
				if is_romp:
					if p.x > x_bow_max:
						x_bow_max = p.x
					if p.x < x_stern_min:
						x_stern_min = p.x
					if p.y >= -0.20 and p.y <= 1.85:
						var hix := int((p.x - UW_X0) / UW_DX)
						if hix >= 0 and hix < uw_nx:
							var az := absf(p.z)
							if az > hull_b[hix]:
								hull_b[hix] = az

			var n_tris := (idxs.size() / 3) if not idxs.is_empty() else (wv.size() / 3)
			for ti in n_tris:
				var a: Vector3
				var b: Vector3
				var c: Vector3
				if not idxs.is_empty():
					a = wv[idxs[ti * 3]]
					b = wv[idxs[ti * 3 + 1]]
					c = wv[idxs[ti * 3 + 2]]
				else:
					a = wv[ti * 3]
					b = wv[ti * 3 + 1]
					c = wv[ti * 3 + 2]

				var min_y := minf(a.y, minf(b.y, c.y))
				var max_y := maxf(a.y, maxf(b.y, c.y))

				if is_romp and min_y < 0.0 and max_y > UW_Y0:
					_raster_zmax(a, b, c, UW_X0, UW_DX, uw_nx, UW_Y0, UW_DY, uw_ny, zmax)
				elif is_roer and min_y < 0.0 and max_y > R_Y0:
					_raster_mask(a.x, a.y, b.x, b.y, c.x, c.y, R_X0, R_DX, r_nx, R_Y0, R_DY, r_ny, r_grid, 1)

				if do_wind and max_y > 0.0 and min_y < W_Y1:
					_raster_mask(a.x, a.y, b.x, b.y, c.x, c.y, W_X0, W_DX, w_nx, 0.0, W_DY, w_ny, w_lat, w_bit)
					_raster_mask(a.z, a.y, b.z, b.y, c.z, c.y, F_Z0, F_DZ, f_nz, 0.0, W_DY, w_ny, w_front, w_bit)

	root.free()

	# 3. Verwerk onderwaterromp per kolom -> gegroepeerde stroken (0,40 m) + hydrostatische & traagheidswaarden
	var wet_s := 0.0
	var vol_uw := 0.0
	var lcb_num := 0.0
	var a_lat_uw := 0.0
	var x_clr_num := 0.0
	var x_body_min := 1e9
	var x_body_max := -1e9
	var bwl_half := 0.0
	var draft_body := 0.0
	var draft_max := 0.0
	var my_tot := 0.0
	var myr_tot := 0.0
	var jz_tot := 0.0

	var col_d_body := PackedFloat32Array()
	var col_d_fin := PackedFloat32Array()
	var col_my := PackedFloat32Array()
	col_d_body.resize(uw_nx)
	col_d_fin.resize(uw_nx)
	col_my.resize(uw_nx)

	for ix in uw_nx:
		var x := UW_X0 + (float(ix) + 0.5) * UW_DX
		var d_body := 0.0
		var d_fin := 0.0
		var max_z := 0.0
		var min_y := 0.0
		var perim := 0.0
		var has_pz := false
		var pz := 0.0
		var base := ix * uw_ny
		for iy in uw_ny:
			var z := zmax[base + iy]
			if z > 1e-4:
				var y := UW_Y0 + (float(iy) + 0.5) * UW_DY
				min_y = minf(min_y, y - 0.5 * UW_DY)
				if z > 0.20:
					d_body += UW_DY
					var dv := 2.0 * z * UW_DX * UW_DY
					vol_uw += dv
					lcb_num += x * dv
					if z > max_z:
						max_z = z
					if not has_pz:
						perim += 2.0 * z
						has_pz = true
					else:
						perim += 2.0 * Vector2(UW_DY, z - pz).length()
					pz = z
				else:
					d_fin += UW_DY
		var d_tot := d_body + d_fin
		col_d_body[ix] = d_body
		col_d_fin[ix] = d_fin
		if d_tot > 1e-4:
			a_lat_uw += d_tot * UW_DX
			x_clr_num += x * d_tot * UW_DX
			wet_s += perim * UW_DX + 2.0 * d_fin * UW_DX
			if max_z > 0.35:
				x_body_min = minf(x_body_min, x)
				x_body_max = maxf(x_body_max, x)
				bwl_half = maxf(bwl_half, max_z)
				draft_body = maxf(draft_body, d_body)
			draft_max = maxf(draft_max, -min_y)
			# Lokale toegevoegde dwarsmassa: ronde romp + diepe platte stalen vinnen (loefbijter / achterscheg)
			var my_i := RHO * UW_DX * (
				0.5 * PI * d_body * d_body * 0.90
				+ PI * maxf(d_tot * d_tot - d_body * d_body, 0.0) * 0.65
			)
			col_my[ix] = my_i
			my_tot += my_i
			myr_tot += my_i * x
			jz_tot += my_i * x * x

	# Groepeer elke 2 kolommen (0,40 m) in compacte dwarsstroomstroken voor snelle 60 Hz physics
	var strips: Array = []
	var ix := 0
	while ix < uw_nx:
		var ix1 := mini(ix + 2, uw_nx)
		var cnt := float(ix1 - ix)
		var sx := 0.0
		var sb := 0.0
		var sf := 0.0
		for j in range(ix, ix1):
			sx += UW_X0 + (float(j) + 0.5) * UW_DX
			sb += col_d_body[j]
			sf += col_d_fin[j]
		if sb + sf > 1e-4:
			strips.append(Vector4(sx / cnt, UW_DX * cnt, sb / cnt, sf / cnt))
		ix = ix1

	var lwl := maxf(x_body_max - x_body_min, 10.0)
	var bwl := maxf(2.0 * bwl_half, 2.0)
	var t_body := maxf(draft_body, 0.5)
	var cb := clampf(vol_uw / maxf(lwl * bwl * t_body, 1.0), 0.45, 0.92)
	var x_clr := x_clr_num / maxf(a_lat_uw, 1e-3)
	var lcb_x := lcb_num / maxf(vol_uw, 1e-3)

	# 4. Roer-eigenschappen uit gescande 3D-roermesh
	var rudder_a := 0.0
	var rudder_x_num := 0.0
	var rudder_ymin := 0.0
	for rix in r_nx:
		var rx := R_X0 + (float(rix) + 0.5) * R_DX
		var rbase := rix * r_ny
		for riy in r_ny:
			if r_grid[rbase + riy] != 0:
				var da := R_DX * R_DY
				rudder_a += da
				rudder_x_num += rx * da
				rudder_ymin = minf(rudder_ymin, R_Y0 + (float(riy) + 0.5) * R_DY)
	var rudder_x := rudder_x_num / maxf(rudder_a, 1e-4) if rudder_a > 0.05 else -12.5
	var rudder_span := maxf(-rudder_ymin, 0.4)
	var rudder_ar := (rudder_span * rudder_span) / maxf(rudder_a, 0.05)
	var rudder_lift := 6.13 * rudder_ar / (rudder_ar + 2.25)

	# 5. Windvang-stroken (stuurhut omhoog vs. gestreken)
	var wind_a_lat_up := 0.0
	var wind_x_num_up := 0.0
	var wind_a_lat_dn := 0.0
	var wind_x_num_dn := 0.0
	var wind_strips: Array = []
	var wix := 0
	while wix < w_nx:
		var wix1 := mini(wix + 2, w_nx)
		var a_up := 0.0
		var a_dn := 0.0
		var wx_num := 0.0
		var w_cnt := 0.0
		for j in range(wix, wix1):
			var wx := W_X0 + (float(j) + 0.5) * W_DX
			var wbase := j * w_ny
			var c_up := 0.0
			var c_dn := 0.0
			for wiy in w_ny:
				var bits := w_lat[wbase + wiy]
				if bits != 0:
					var da := W_DX * W_DY
					c_up += da
					if (bits & 1) != 0:
						c_dn += da
			a_up += c_up
			a_dn += c_dn
			wx_num += wx * maxf(c_up, 1e-4)
			w_cnt += maxf(c_up, 1e-4)
		if a_up > 0.01:
			var xm := wx_num / w_cnt
			wind_strips.append(Vector3(xm, a_up, a_dn))
			wind_a_lat_up += a_up
			wind_x_num_up += xm * a_up
			wind_a_lat_dn += a_dn
			wind_x_num_dn += xm * a_dn
		wix = wix1

	var wind_a_front_up := 0.0
	var wind_a_front_dn := 0.0
	for k in w_front.size():
		var bits := w_front[k]
		if bits != 0:
			var da := F_DZ * W_DY
			wind_a_front_up += da
			if (bits & 1) != 0:
				wind_a_front_dn += da

	# 6. Botsingsomtrek langs de gescande romprand (24 punten)
	var hull_pts: Array = []
	var lo_x := maxf(x_stern_min + 0.6, -12.0)
	var hi_x := minf(x_bow_max - 0.6, 12.0)
	for k in 11:
		var hx := lerpf(lo_x, hi_x, float(k) / 10.0)
		var hix := clampi(int((hx - UW_X0) / UW_DX), 0, uw_nx - 1)
		var hb := hull_b[hix]
		if hb < 0.2:
			hb = bwl_half * 0.6
		hull_pts.append(Vector2(hx, hb))
		hull_pts.append(Vector2(hx, -hb))
	hull_pts.append(Vector2(x_bow_max, 0.0))
	hull_pts.append(Vector2(x_stern_min, 0.0))

	return {
		"bron_geladen": true,
		"len": x_bow_max - x_stern_min,
		"lwl": lwl,
		"bwl": bwl,
		"draft_body": t_body,
		"draft_max": draft_max,
		"vol_uw": vol_uw,
		"cb": cb,
		"lcb_x": lcb_x,
		"wet_s": wet_s,
		"a_lat_uw": a_lat_uw,
		"x_clr": x_clr,
		"my": my_tot,
		"myr": myr_tot,
		"jz": jz_tot,
		"strips": strips,
		"rudder_a": rudder_a,
		"rudder_x": rudder_x,
		"rudder_ar": rudder_ar,
		"rudder_lift": rudder_lift,
		"prop_d": 2.0 * prop_r,
		"prop_pos": prop_pos,
		"wind_a_lat_up": wind_a_lat_up,
		"wind_x_ce_up": wind_x_num_up / maxf(wind_a_lat_up, 1e-3),
		"wind_a_front_up": wind_a_front_up,
		"wind_a_lat_dn": wind_a_lat_dn,
		"wind_x_ce_dn": wind_x_num_dn / maxf(wind_a_lat_dn, 1e-3),
		"wind_a_front_dn": wind_a_front_dn,
		"wind_strips": wind_strips,
		"hull_pts": hull_pts,
	}


static func _verzamel_meshes(n: Node, parent_xf: Transform3D, out: Array) -> void:
	var xf := parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
	if n is MeshInstance3D:
		out.append({"naam": n.name, "node": n, "xf": xf})
	for c in n.get_children():
		_verzamel_meshes(c, xf, out)


static func _raster_zmax(a: Vector3, b: Vector3, c: Vector3, x0: float, dx: float, nx: int,
		y0: float, dy: float, ny: int, grid: PackedFloat32Array) -> void:
	var denom := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
	if absf(denom) < 1e-10:
		return
	var minx := maxi(0, int(floorf((minf(a.x, minf(b.x, c.x)) - x0) / dx)))
	var maxx := mini(nx - 1, int(floorf((maxf(a.x, maxf(b.x, c.x)) - x0) / dx)))
	var miny := maxi(0, int(floorf((minf(a.y, minf(b.y, c.y)) - y0) / dy)))
	var maxy := mini(ny - 1, int(floorf((maxf(a.y, maxf(b.y, c.y)) - y0) / dy)))
	if minx > maxx or miny > maxy:
		return
	var inv := 1.0 / denom
	var by_cy := b.y - c.y
	var cx_bx := c.x - b.x
	var cy_ay := c.y - a.y
	var ax_cx := a.x - c.x
	for ix in range(minx, maxx + 1):
		var px := x0 + (float(ix) + 0.5) * dx
		var pxc := px - c.x
		var base := ix * ny
		for iy in range(miny, maxy + 1):
			var py := y0 + (float(iy) + 0.5) * dy
			var pyc := py - c.y
			var w1 := (by_cy * pxc + cx_bx * pyc) * inv
			if w1 < -1e-4:
				continue
			var w2 := (cy_ay * pxc + ax_cx * pyc) * inv
			if w2 < -1e-4 or w1 + w2 > 1.0001:
				continue
			var z := absf(w1 * a.z + w2 * b.z + (1.0 - w1 - w2) * c.z)
			var idx := base + iy
			if z > grid[idx]:
				grid[idx] = z


static func _raster_mask(ax: float, ay: float, bx: float, by: float, cx: float, cy: float,
		x0: float, dx: float, nx: int, y0: float, dy: float, ny: int,
		grid: PackedByteArray, bit: int) -> void:
	var denom := (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
	if absf(denom) < 1e-10:
		return
	var minx := maxi(0, int(floorf((minf(ax, minf(bx, cx)) - x0) / dx)))
	var maxx := mini(nx - 1, int(floorf((maxf(ax, maxf(bx, cx)) - x0) / dx)))
	var miny := maxi(0, int(floorf((minf(ay, minf(by, cy)) - y0) / dy)))
	var maxy := mini(ny - 1, int(floorf((maxf(ay, maxf(by, cy)) - y0) / dy)))
	if minx > maxx or miny > maxy:
		return
	var inv := 1.0 / denom
	var by_cy := by - cy
	var cx_bx := cx - bx
	var cy_ay := cy - ay
	var ax_cx := ax - cx
	for ix in range(minx, maxx + 1):
		var px := x0 + (float(ix) + 0.5) * dx
		var pxc := px - cx
		var base := ix * ny
		for iy in range(miny, maxy + 1):
			var py := y0 + (float(iy) + 0.5) * dy
			var pyc := py - cy
			var w1 := (by_cy * pxc + cx_bx * pyc) * inv
			if w1 < -1e-4:
				continue
			var w2 := (cy_ay * pxc + ax_cx * pyc) * inv
			if w2 < -1e-4 or w1 + w2 > 1.0001:
				continue
			grid[base + iy] = grid[base + iy] | bit


## Nood-terugval als het 3D-bestand niet gevonden wordt (komt normaal niet voor).
static func _fallback() -> Dictionary:
	var strips: Array = []
	var dx := 23.6 / 10.0
	for i in 10:
		var x := -11.8 + dx * (float(i) + 0.5)
		var d := 0.95 * (0.55 if absf(x) > 9.9 else 1.0)
		strips.append(Vector4(x, dx, d, 0.0))
	var hull_pts: Array = []
	for k in 11:
		var x := lerpf(-11.5, 11.5, float(k) / 10.0)
		var f := 1.0
		if absf(x) > 9.9:
			f = sqrt(maxf(1.0 - pow((absf(x) - 9.9) / 2.6, 2.0), 0.0))
		hull_pts.append(Vector2(x, 2.3 * f))
		hull_pts.append(Vector2(x, -2.3 * f))
	hull_pts.append(Vector2(12.5, 0.0))
	hull_pts.append(Vector2(-12.5, 0.0))
	return {
		"bron_geladen": false,
		"len": 25.0, "lwl": 23.6, "bwl": 4.6, "draft_body": 0.95, "draft_max": 0.95,
		"vol_uw": 72.0, "cb": 0.70, "lcb_x": 0.0, "wet_s": 118.0,
		"a_lat_uw": 21.0, "x_clr": 0.0,
		"my": 30100.0, "myr": 0.0, "jz": 977800.0,
		"strips": strips,
		"rudder_a": 0.95, "rudder_x": -12.0, "rudder_ar": 0.80, "rudder_lift": 1.60,
		"prop_d": 0.75, "prop_pos": Vector3(-12.0, -0.51, 0.0),
		"wind_a_lat_up": 58.0, "wind_x_ce_up": -1.2, "wind_a_front_up": 12.0,
		"wind_a_lat_dn": 55.0, "wind_x_ce_dn": -0.9, "wind_a_front_dn": 10.0,
		"wind_strips": [Vector3(-1.2, 58.0, 55.0)],
		"hull_pts": hull_pts,
	}
