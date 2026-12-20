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

	print("\n%s: %d failure(s)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)
