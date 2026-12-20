extends SceneTree

const SailVLMClass = preload("res://scripts/physics/sail_vlm.gd")
## Tests the orthogonal force decomposition used for per-panel sail diagnostics.
## Run: godot --headless --path . --script res://tests/test_vlm_force_decomposition.gd

var failures := 0

func _assert(condition: bool, message: String) -> void:
	print("  [PASS] " if condition else "  [FAIL] ", message)
	if not condition:
		failures += 1

func _near(a: float, b: float, tolerance: float = 1e-5) -> bool:
	return absf(a - b) <= tolerance

func _init() -> void:
	print("=== VLM per-panel lift/drag/span decomposition ===")
	var flow := Vector3(10.0, 0.0, 0.0)
	var span := Vector3(0.0, 1.0, 0.0)
	var normal := Vector3(0.0, 0.0, 1.0)
	var force := Vector3(12.0, 3.0, -8.0)
	var parts: Dictionary = SailVLMClass.decompose_panel_force(force, flow, span, normal)
	_assert(parts.valid, "Build a valid local flow/span basis")
	var reconstructed: Vector3 = parts.lift + parts.drag + parts.span
	_assert(reconstructed.distance_to(force) < 1e-5, "Lift + drag + span exactly reconstruct the original panel force")
	_assert(_near(parts.drag.dot(span), 0.0), "Drag is orthogonal to the span direction")
	_assert(_near(parts.lift.dot(flow), 0.0), "Lift is orthogonal to local relative airflow")
	_assert(_near(parts.span.dot(flow), 0.0), "Spanwise component is orthogonal to local relative airflow")
	_assert(_near(parts.lift.dot(parts.span), 0.0), "Lift and span components are mutually orthogonal")
	var fallback: Dictionary = SailVLMClass.decompose_panel_force(force, flow, flow, normal)
	_assert(fallback.valid, "Use panel normal when span is parallel to airflow")
	_assert((fallback.lift + fallback.drag + fallback.span).distance_to(force) < 1e-5, "Fallback basis also reconstructs the original force")
	var degenerate: Dictionary = SailVLMClass.decompose_panel_force(force, Vector3.ZERO, span, normal)
	_assert(not degenerate.valid, "Mark zero-flow decomposition as undefined rather than inventing lift or drag")
	print("\n%s: %d failure(s)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)
