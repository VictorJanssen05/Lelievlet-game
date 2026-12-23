extends SceneTree
## Regression tests for VLM LU pivot rejection.
## Run: godot --headless --path . --script res://tests/test_vlm_solver_guards.gd

var failures := 0


func _assert(condition: bool, message: String) -> void:
	print("  [PASS] " if condition else "  [FAIL] ", message)
	if not condition:
		failures += 1


func _init() -> void:
	print("=== VLM AIC/LU numerical guards ===")
	_assert(not SailVLM.pivot_is_usable(0.0, 1.0), "Reject an exactly singular pivot")
	_assert(not SailVLM.pivot_is_usable(1e-10, 1.0), "Reject a pivot below the relative tolerance")
	_assert(SailVLM.pivot_is_usable(1e-4, 1.0), "Accept a well-scaled pivot")
	_assert(not SailVLM.pivot_is_usable(1e31, 1.0), "Reject overflow-scale pivot values")

	_test_tabel()

	print("\n%s: %d failure(s)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


## SailVLM rekent gedeelde randen maar een keer uit. De tabel moet gelijk zijn aan elke ring los, segment voor segment.
func _test_tabel() -> void:
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var boot := BoatPhysics.new()
	boot.load_config()
	boot.init_geometry(model)
	var vlm := boot.vlm
	var wind := func(_p: Vector3) -> Vector3: return Vector3(-3.0, 0.1, 2.5)
	for zeilen: Array in [[true, true], [true, false], [false, true]]:
		vlm._build_sail_panels(boot.main_cloth.pos, vlm.n_main_u, vlm.n_main_v, 0, 0, wind, zeilen[0])
		vlm._build_sail_panels(boot.jib_cloth.pos, vlm.n_jib_u, vlm.n_jib_v, vlm.n_main, vlm.n_main_v, wind, zeilen[1])
		vlm._rebuild_aic_and_lu()
		var ergst := 0.0
		var grootst := 0.0
		for k in vlm.n_total:
			var p := Vector3(vlm._col_xyz[k * 3], vlm._col_xyz[k * 3 + 1], vlm._col_xyz[k * 3 + 2])
			for m in vlm.n_total:
				var goed := Vector3.ZERO
				if vlm._panel_active[k] and vlm._panel_active[m]:
					for seg in 4:
						var a := _hoek(vlm, m, seg)
						var b := _hoek(vlm, m, (seg + 1) % 4)
						var kern: float = vlm._seg_cr0[m * 4 + seg]
						goed += _biot_savart(p, a, b, kern)
						goed -= _biot_savart(p, a * Vector3(1, -1, 1), b * Vector3(1, -1, 1), kern)
				grootst = maxf(grootst, goed.length())
				ergst = maxf(ergst, goed.distance_to(vlm._v_mat[k * vlm.n_total + m]))
		_assert(vlm._lu_valid and grootst > 0.1 and ergst < 1e-5 * grootst, "Tabel gelijk aan losse ringen (grootzeil %s, fok %s): verschil %.7f van %.2f" % [zeilen[0], zeilen[1], ergst, grootst])


func _hoek(vlm: SailVLM, m: int, i: int) -> Vector3:
	var si := m * 4 + i
	return Vector3(vlm._seg_ax[si], vlm._seg_ay[si], vlm._seg_az[si])


func _biot_savart(p: Vector3, a: Vector3, b: Vector3, kern: float) -> Vector3:
	var r1 := p - a
	var r2 := p - b
	var c := r1.cross(r2)
	return c * ((b - a).dot(r1 / r1.length() - r2 / r2.length()) / (4.0 * PI * (c.length_squared() + kern)))
