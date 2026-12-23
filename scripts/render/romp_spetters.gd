class_name RompSpetters
extends MultiMeshInstance3D
## Spetters van de RIB en de Baldur (uit tools/kielzog/matlab/golfsimulatie.html). Druppels waar de romp met meer dan 1,2 m/s het water in slaat; de wind neemt ze mee.

const N := 900
const DREMPEL := 1.2      # m/s

var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _oud := PackedFloat32Array()
var _duur := PackedFloat32Array()
var _maat := PackedFloat32Array()
var _volgende := 0
var _rest := 0.0
var _r := RandomNumberGenerator.new()


func _init() -> void:
	_r.seed = 5
	for l in [_p, _v, _oud, _duur, _maat]:
		l.resize(N)
	_oud.fill(1.0)
	_duur.fill(1.0)
	var vlak := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
varying float oud;
void vertex() {
	oud = INSTANCE_CUSTOM.x;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5);
	ALBEDO = vec3(0.80, 0.84, 0.86);
	ALPHA = (1.0 - oud) * 0.55 * smoothstep(0.5, 0.1, r);
}"
	vlak.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = vlak
	multimesh.instance_count = N
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 1
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)


## rib = null: er vaart geen motorboot, de laatste druppels vallen nog.
func werk_bij(dt: float, rib: RibPhysics, env: EnvState) -> void:
	for i in rib._pts.size() if rib != null else 0:
		var arm := rib.basis * rib._pts[i]
		var q := rib.pos + arm
		var h := env.water_height(q.x, q.z, env.sim_time)
		if q.y > h + 0.10 or q.y < h - 0.35:
			continue
		var vel := rib.vel + rib.omega.cross(arm)
		var n := rib.basis * rib._nrm[i]
		if rib._nrm[i].y > 0.0:      # naar buiten, het water in (de RIB bewaart ze naar binnen)
			n = -n
		var klap := (vel - env.wave_orbital_vel(q.x, q.z, 0.0, env.sim_time)).dot(n)
		if klap <= DREMPEL:
			continue
		_rest += minf(6.0 * (klap - DREMPEL) * (klap - DREMPEL), 60.0) * dt * 2.0
		var opzij := rib.basis.z * signf(rib._pts[i].z)
		while _rest >= 1.0:
			_rest -= 1.0
			var j := _volgende
			_volgende = (_volgende + 1) % N
			_p[j] = Vector3(q.x, h + 0.04, q.z) + opzij * 0.45 + rib.basis.x * _r.randf_range(-0.2, 0.2)
			_v[j] = vel * 0.55 + opzij * klap * _r.randf_range(0.4, 1.1) + Vector3(_r.randf_range(-0.5, 0.5), 0.6 + klap * _r.randf_range(0.2, 0.7), _r.randf_range(-0.5, 0.5))
			_oud[j] = 0.0
			_duur[j] = _r.randf_range(0.5, 1.2)
			_maat[j] = _r.randf_range(0.03, 0.10)
	var wind := env.wind_vec() * env.wind_speed
	for i in N:
		if _oud[i] >= 1.0:
			continue
		_oud[i] = minf(1.0, _oud[i] + dt / _duur[i])
		var v := _v[i]
		v.x += (wind.x - v.x) * 0.8 * dt
		v.z += (wind.y - v.z) * 0.8 * dt
		v.y -= 9.81 * dt
		_v[i] = v
		_p[i] += v * dt
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _maat[i] * (1.0 + 2.0 * _oud[i])), _p[i]))
		multimesh.set_instance_custom_data(i, Color(_oud[i], 0, 0))
